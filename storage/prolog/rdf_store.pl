/*  rdf_store.pl - persistent RDF store on SWI-Prolog's rdf_persistency

    One process owns a store directory (SWI locks it).  Opening, closing
    and importing share one mutex, so a close waits for a running import
    and imports run one at a time.  Imports are staged:

      1. the file is checked: with every symbolic link in its path
         resolved, it must lie inside the import root (also resolved),
         and its size must be within max_bytes;
      2. it is parsed, with the loader's cache off, into a fresh staging
         graph that is never journaled; any parse error or warning makes
         the import fail.  max_triples is checked after parsing, so it
         does not bound the parser's own memory;
      3. every triple is checked against a policy: subject IRI or blank
         node, predicate an exact IRI the policy allows or drops, object
         an IRI, blank node or literal (plain, typed or language-tagged)
         no longer than max_literal_length;
      4. only then, in one transaction, the target graph's contents are
         replaced by the accepted triples.

    If any step fails, the target graph and the files on disk are left as
    they were, and the staging graph is unloaded.

    The import root is meant to be a trusted local directory on Linux or
    WSL.  Paths are resolved POSIX-style and checked before the file is
    opened, which keeps out links and .. but is not confinement against
    files changed by another process between the check and the read.  Reports and errors give
    counts and predicate IRIs only, never subjects or literal values, and
    parser messages raised while importing are counted, not printed.
*/

:- module(rdf_store,
          [ rdf_store_open/2,             % +Dir, +Options
            rdf_store_close/0,
            rdf_store_import/4,           % +File, +Graph, +Policy, -Report
            rdf_store_count/2,            % +Graph, -Count
            rdf_store_policy_check/2      % +Policy, -Errors
          ]).

:- use_module(library(semweb/rdf_db)).
:- use_module(library(semweb/rdf_persistency)).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(option)).
:- use_module(library(error)).
:- use_module(library(pairs)).
:- use_module(library(uuid)).

:- dynamic   store_dir/1, store_limits/1.
:- thread_local importing/0, import_problem/1.

default_limits([ max_bytes(67108864),           % 64 MB
                 max_triples(2000000),
                 max_literal_length(100000)
               ]).

%!  rdf_store_open(+Dir, +Options) is det.
%
%   Attach the persistent store in Dir (created if missing).  Options:
%   import_root(+Root) (required): imports must come from inside Root;
%   max_bytes(+N), max_triples(+N), max_literal_length(+N).

rdf_store_open(Dir, Options) :-
    with_mutex(rdf_store_lifecycle, open_store(Dir, Options)).

open_store(Dir, Options) :-
    (   store_dir(_) -> throw(error(rdf_store_error(already_open), _)) ; true ),
    option(import_root(Root0), Options),
    !,
    must_be(atomic, Dir),
    absolute_file_name(Root0, Root1, [file_type(directory), access(read)]),
    resolve_path(Root1, Root),
    default_limits(Defaults),
    findall(L, ( member(D, Defaults), functor(D, N, 1), functor(L, N, 1),
                 ( option(L, Options) -> true ; L = D ) ), Limits),
    absolute_file_name(Dir, AbsDir),
    rdf_attach_db(AbsDir, [concurrency(1)]),
    assertz(store_dir(AbsDir)),
    assertz(store_limits([import_root(Root)|Limits])).
open_store(_, _) :-
    throw(error(rdf_store_error(missing_option(import_root)), _)).

%!  rdf_store_close is det.
%
%   Flush and detach the store, and forget all triples in memory.

rdf_store_close :-
    with_mutex(rdf_store_lifecycle, close_store).

close_store :-
    (   store_dir(_)
    ->  rdf_detach_db,
        rdf_reset_db,
        retractall(store_dir(_)),
        retractall(store_limits(_))
    ;   true
    ).

%!  rdf_store_count(+Graph, -Count) is det.

rdf_store_count(Graph, Count) :-
    rdf_statistics(triples_by_graph(Graph, Count)), !.
rdf_store_count(_, 0).

%!  rdf_store_import(+File, +Graph, +Policy, -Report) is det.
%
%   Replace the contents of Graph with the accepted triples of File.
%   Policy is a list with allow(IRIs) and optionally drop(IRIs): triples
%   whose predicate is in drop are left out and counted; a predicate in
%   neither list makes the import fail.  Report is a list:
%   [kept(N), dropped(PredIRI-Count, ...)].  Throws
%   error(rdf_import_error(Reason), _) and leaves Graph unchanged on any
%   problem.

rdf_store_import(File, Graph, Policy, Report) :-
    must_be(atom, Graph),
    rdf_store_policy_check(Policy, PErrors),
    (   PErrors == [] -> true
    ;   throw(error(rdf_import_error(bad_policy(PErrors)), _))
    ),
    with_mutex(rdf_store_lifecycle,
               import_file(File, Graph, Policy, Report)).

import_file(File, Graph, Policy, Report) :-
    (   store_limits(Limits) -> true
    ;   throw(error(rdf_store_error(not_open), _))
    ),
    safe_import_file(File, Limits, Path),
    staging_graph(Stage),
    setup_call_cleanup(
        true,
        import_staged(Path, Stage, Graph, Policy, Limits, Report),
        ( rdf_graph(Stage) -> rdf_unload_graph(Stage) ; true )).

import_staged(Path, Stage, Graph, Policy, Limits, Report) :-
    parse_into(Path, Stage),
    option(max_triples(MaxT), Limits),
    rdf_store_count(Stage, NStage),
    (   NStage =< MaxT -> true
    ;   throw(error(rdf_import_error(too_many_triples(NStage, MaxT)), _))
    ),
    option(allow(Allow), Policy),
    option(drop(Drop), Policy, []),
    option(max_literal_length(MaxLen), Limits),
    classify_triples(Stage, Allow, Drop, MaxLen, Dropped),
    findall(t(S, P, O), ( rdf(S, P, O, Stage), \+ memberchk(P, Drop) ), Accepted),
    %   Unload the staging graph before committing.  With SWI-Prolog 9.0.4,
    %   asserting inside rdf_transaction/2 while the same triples are
    %   still loaded in another graph left about 0.2% of the asserts out
    %   of the journal, so they were lost on restart.
    rdf_unload_graph(Stage),
    rdf_transaction(commit(Accepted, Graph), import),
    rdf_store_count(Graph, Kept),
    Report = [kept(Kept), dropped(Dropped)].

commit(Accepted, Graph) :-
    rdf_retractall(_, _, _, Graph),
    forall(member(t(S, P, O), Accepted),
           rdf_assert(S, P, O, Graph)).

%   Parse into a graph that is never journaled.  Messages raised while
%   parsing are counted, not printed, since they can quote the file.

parse_into(Path, Stage) :-
    rdf_persistency(Stage, false),
    retractall(import_problem(_)),
    setup_call_cleanup(
        asserta(importing),
        catch(rdf_load(Path, [graph(Stage), format(xml), silent(true),
                              cache(false)]),
              E, (assertz(import_problem(exception)), parse_exception(E))),
        retractall(importing)),
    findall(K, import_problem(K), Ks),
    retractall(import_problem(_)),
    (   Ks == [] -> true
    ;   length(Ks, N),
        throw(error(rdf_import_error(parse_problems(N)), _))
    ).

parse_exception(error(Formal, _)) :- !,
    ( compound(Formal) -> functor(Formal, F, A), Kind = F/A ; Kind = Formal ),
    throw(error(rdf_import_error(parse_failed(Kind)), _)).
parse_exception(_) :-
    throw(error(rdf_import_error(parse_failed(unknown)), _)).

:- multifile user:message_hook/3.
user:message_hook(_Term, Kind, _Lines) :-
    importing,
    memberchk(Kind, [error, warning]),
    assertz(import_problem(Kind)).

%   A staging graph name that no graph in memory or on disk uses, so
%   switching its persistency off cannot touch an existing graph.

staging_graph(Stage) :-
    repeat,
    uuid(Id),
    atom_concat('_staging_', Id, Stage),
    \+ rdf_graph(Stage),
    \+ ( rdf_graph_property(Stage, _) ),
    !.

%   Check every triple of Stage; fail the import on the first problem.
%   Dropped is a list of PredIRI-Count for the dropped predicates seen.

classify_triples(Stage, Allow, Drop, MaxLen, Dropped) :-
    findall(P, rdf(_, P, _, Stage), Ps0),
    msort(Ps0, Ps),
    clumped_pairs(Ps, PredCounts),
    forall(member(P-_, PredCounts),
           (   memberchk(P, Allow) -> true
           ;   memberchk(P, Drop)  -> true
           ;   throw(error(rdf_import_error(unexpected_predicate(P)), _))
           )),
    include([P-_]>>memberchk(P, Drop), PredCounts, Dropped),
    forall(( rdf(S, P, O, Stage), \+ memberchk(P, Drop) ),
           check_triple(S, P, O, MaxLen)).

clumped_pairs(Sorted, Pairs) :-
    clumped(Sorted, Pairs).

check_triple(S, P, O, MaxLen) :-
    (   resource(S) -> true
    ;   throw(error(rdf_import_error(bad_subject(P)), _))
    ),
    (   iri(P) -> true
    ;   throw(error(rdf_import_error(bad_predicate), _))
    ),
    (   rdf_object_ok(O, MaxLen) -> true
    ;   throw(error(rdf_import_error(bad_object(P)), _))
    ).

iri(X) :- atom(X), \+ sub_atom(X, 0, _, _, '_:'), X \== ''.
bnode(X) :- atom(X), sub_atom(X, 0, _, _, '_:').
resource(X) :- iri(X), ! .
resource(X) :- bnode(X).

rdf_object_ok(O, _) :- resource(O), !.
rdf_object_ok(literal(L), MaxLen) :- literal_ok(L, MaxLen).

literal_ok(type(T, V), MaxLen) :- !, iri(T), value_ok(V, MaxLen).
literal_ok(lang(L, V), MaxLen) :- !, atom(L), value_ok(V, MaxLen).
literal_ok(V, MaxLen) :- value_ok(V, MaxLen).

value_ok(V, MaxLen) :-
    (   number(V) -> true
    ;   ( atom(V) ; string(V) ),
        atom_length(V, Len),
        Len =< MaxLen
    ).

%!  rdf_store_policy_check(+Policy, -Errors) is det.
%
%   Errors lists what is wrong with Policy: every entry must be a full
%   IRI, and allow and drop must not overlap.

rdf_store_policy_check(Policy, Errors) :-
    (   is_list(Policy), option(allow(Allow), Policy), is_list(Allow)
    ->  option(drop(Drop), Policy, []),
        findall(E, policy_error(Allow, Drop, E), Errors)
    ;   Errors = [missing_allow_list]
    ).

policy_error(Allow, Drop, not_iri(X)) :-
    ( member(X, Allow) ; member(X, Drop) ),
    \+ full_iri(X).
policy_error(Allow, Drop, in_both(X)) :-
    member(X, Allow), memberchk(X, Drop).

full_iri(X) :-
    atom(X),
    ( sub_atom(X, 0, _, _, 'http://') ; sub_atom(X, 0, _, _, 'https://')
    ; sub_atom(X, 0, _, _, 'urn:') ).

%   Import file checks.

safe_import_file(File, Limits, Path) :-
    option(import_root(Root), Limits),
    option(max_bytes(MaxBytes), Limits),
    (   atomic(File) -> true
    ;   throw(error(rdf_import_error(bad_path), _))
    ),
    absolute_file_name(File, Abs),
    (   catch(resolve_path(Abs, Path), _, fail) -> true
    ;   throw(error(rdf_import_error(bad_path), _))
    ),
    (   inside_dir(Path, Root) -> true
    ;   throw(error(rdf_import_error(outside_import_root), _))
    ),
    (   exists_file(Path) -> true
    ;   throw(error(rdf_import_error(no_such_file), _))
    ),
    size_file(Path, Size),
    (   Size =< MaxBytes -> true
    ;   throw(error(rdf_import_error(too_large(Size, MaxBytes)), _))
    ).

%!  resolve_path(+Abs, -Real) is semidet.
%
%   Real is Abs with every symbolic link in every component followed,
%   and . and .. removed, like realpath(3).  Fails after 40 links.

resolve_path(Abs, Real) :-
    atomic_list_concat(Parts, '/', Abs),
    resolve_parts(Parts, [], 40, RevReal),
    reverse(RevReal, RealParts),
    (   RealParts == [] -> Real = '/'
    ;   atomic_list_concat([''|RealParts], '/', Real)
    ).

resolve_parts([], Done, _, Done).
resolve_parts([P|Ps], Done, N, Out) :-
    (   ( P == '' ; P == '.' )
    ->  resolve_parts(Ps, Done, N, Out)
    ;   P == '..'
    ->  ( Done = [_|Up] -> true ; Up = [] ),
        resolve_parts(Ps, Up, N, Out)
    ;   reverse([P|Done], Cur),
        atomic_list_concat([''|Cur], '/', CurPath),
        (   read_link(CurPath, _, Target)
        ->  N > 0, N1 is N - 1,
            atomic_list_concat(TParts, '/', Target),
            (   sub_atom(Target, 0, 1, _, '/')
            ->  Base = []
            ;   Base = Done
            ),
            append(TParts, Ps, Rest),
            resolve_parts(Rest, Base, N1, Out)
        ;   resolve_parts(Ps, [P|Done], N, Out)
        )
    ).

inside_dir(Path, Dir) :-
    (   sub_atom(Dir, _, 1, 0, '/') -> Prefix = Dir
    ;   atom_concat(Dir, '/', Prefix)
    ),
    atom_concat(Prefix, Rest, Path),
    Rest \== '',
    atomic_list_concat(Parts, '/', Rest),
    \+ memberchk('..', Parts).

:- multifile prolog:message//1.
prolog:message(error(rdf_import_error(Reason), _)) -->
    [ 'RDF import refused: ~q'-[Reason] ].
prolog:message(error(rdf_store_error(Reason), _)) -->
    [ 'RDF store: ~q'-[Reason] ].
