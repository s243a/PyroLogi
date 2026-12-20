/*  rdf_store.pl - persistent RDF store on SWI-Prolog's rdf_persistency

    One process owns a store directory (SWI locks it).  Imports are staged:

      1. the file is checked (inside the import root, not a symlink,
         size within max_bytes);
      2. it is parsed into a staging graph that is never journaled; any
         parse error or warning makes the import fail;
      3. every triple is checked against a policy: subject IRI or blank
         node, predicate an exact IRI the policy allows or drops, object
         an IRI, blank node or literal (plain, typed or language-tagged)
         no longer than max_literal_length;
      4. only then, in one transaction, the target graph's contents are
         replaced by the accepted triples.

    If any step fails, the target graph and the files on disk are left as
    they were, and the staging graph is unloaded.  Reports and errors give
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
    (   store_dir(_) -> throw(error(rdf_store_error(already_open), _)) ; true ),
    option(import_root(Root0), Options),
    !,
    must_be(atomic, Dir),
    absolute_file_name(Root0, Root, [file_type(directory), access(read)]),
    default_limits(Defaults),
    findall(L, ( member(D, Defaults), functor(D, N, 1), functor(L, N, 1),
                 ( option(L, Options) -> true ; L = D ) ), Limits),
    absolute_file_name(Dir, AbsDir),
    rdf_attach_db(AbsDir, [concurrency(1)]),
    assertz(store_dir(AbsDir)),
    assertz(store_limits([import_root(Root)|Limits])).
rdf_store_open(_, _) :-
    throw(error(rdf_store_error(missing_option(import_root)), _)).

%!  rdf_store_close is det.
%
%   Flush and detach the store, and forget all triples in memory.

rdf_store_close :-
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
    (   store_dir(_) -> true ; throw(error(rdf_store_error(not_open), _)) ),
    must_be(atom, Graph),
    rdf_store_policy_check(Policy, PErrors),
    (   PErrors == [] -> true
    ;   throw(error(rdf_import_error(bad_policy(PErrors)), _))
    ),
    store_limits(Limits),
    safe_import_file(File, Limits, Path),
    staging_graph(Graph, Stage),
    setup_call_cleanup(
        true,
        import_staged(Path, Stage, Graph, Policy, Limits, Report),
        rdf_unload_graph(Stage)).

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
        catch(rdf_load(Path, [graph(Stage), format(xml), silent(true)]),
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

staging_graph(Graph, Stage) :-
    atomic_list_concat(['_staging_', Graph], Stage).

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
    absolute_file_name(File, Path),
    (   inside_dir(Path, Root) -> true
    ;   throw(error(rdf_import_error(outside_import_root), _))
    ),
    (   exists_file(Path) -> true
    ;   throw(error(rdf_import_error(no_such_file), _))
    ),
    (   read_link(Path, _, _)
    ->  throw(error(rdf_import_error(symlink), _))
    ;   true
    ),
    size_file(Path, Size),
    (   Size =< MaxBytes -> true
    ;   throw(error(rdf_import_error(too_large(Size, MaxBytes)), _))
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
