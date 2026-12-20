/*  test_rdf_store.pl - plunit tests for storage/prolog/rdf_store.pl and
    the Pearltrees import policy.  All data is made up (tests/fixtures/rdf).

    Run from the repository root:
        swipl -g "run_tests" -t halt tests/prolog/test_rdf_store.pl
*/

:- use_module(library(plunit)).
:- use_module(library(semweb/rdf_db)).
:- use_module(library(readutil)).
:- use_module('../../storage/prolog/rdf_store').
:- use_module('../../plugins/pearltrees/prolog/pearltrees').

:- prolog_load_context(directory, D),
   atom_concat(D, '/../fixtures/rdf', F0),
   absolute_file_name(F0, F),
   asserta(fixture_dir(F)).

fixture(Name, Path) :-
    fixture_dir(D), atomic_list_concat([D, '/', Name], Path).

fresh_store(Dir) :-
    tmp_file(rdfstore, Dir),
    make_directory(Dir).

open_store(Dir) :-
    fixture_dir(Root),
    rdf_store_open(Dir, [import_root(Root)]).

with_store(Goal) :-
    fresh_store(Dir),
    setup_call_cleanup(open_store(Dir), call(Goal, Dir), rdf_store_close),
    delete_directory_and_contents(Dir).

%   Snapshot of a store directory, subdirectories included: sorted
%   RelativePath-Contents pairs.  The lock file is left out.
dir_snapshot(Dir, Snap) :-
    findall(Rel-C,
            ( directory_member(Dir, P, [recursive(true)]),
              exists_file(P),
              atom_concat(Dir, Rel, P),
              \+ sub_atom(Rel, _, _, 0, '/lock'),
              read_file_to_string(P, C, []) ),
            Snap0),
    msort(Snap0, Snap).

store_text(Dir, Text) :-
    dir_snapshot(Dir, Snap),
    pairs_values(Snap, Cs),
    atomic_list_concat(Cs, Text).

pt(L, IRI) :- atom_concat('http://www.pearltrees.com/rdf/0.1/#', L, IRI).

:- begin_tests(rdf_store).

test(import_restart_query) :-
    fresh_store(Dir),
    fixture('pearltrees_synthetic.rdf', F),
    open_store(Dir),
    pearltrees_import(F, pt_example, Report),
    rdf_store_close,
    open_store(Dir),
    rdf_store_count(pt_example, N),
    findall(T, pearltrees_tree(pt_example, T), Ts),
    findall(I, pearltrees_parent(pt_example, I, 'https://www.pearltrees.com/t/example-child/id101'), Is),
    findall(Ti, pearltrees_title(pt_example, 'https://www.pearltrees.com/t/example-child/id101', Ti), Tis),
    rdf_store_close,
    delete_directory_and_contents(Dir),
    memberchk(kept(N), Report),
    assertion(N > 0),
    assertion(length(Ts, 2)),
    assertion(Is == ['https://www.pearltrees.com/t/example-child/id101#item2']),
    assertion(Tis == ['Child collection']).

%   Every accepted triple must come back after a restart, including when
%   a graph is imported twice (the journal then holds a retract and a
%   second set of asserts).
test(restart_keeps_every_triple) :-
    fresh_store(Dir),
    fixture('pearltrees_synthetic.rdf', F),
    open_store(Dir),
    pearltrees_import(F, g, _),
    pearltrees_import(F, g, [kept(K)|_]),
    findall(t(S,P,O), rdf(S,P,O,g), L0), msort(L0, Before),
    rdf_store_close,
    open_store(Dir),
    findall(t(S,P,O), rdf(S,P,O,g), L1), msort(L1, After),
    rdf_store_close,
    delete_directory_and_contents(Dir),
    length(Before, K),
    assertion(After == Before).

test(typed_and_language_literals_kept) :-
    with_store([_]>>( fixture('pearltrees_synthetic.rdf', F),
                      pearltrees_import(F, g, _),
                      pt(lastUpdate, P),
                      once(rdf(_, P, literal(type(_, _)), g)),
                      once(rdf(_, _, literal(lang(en, _)), g)) )).

test(private_fields_dropped) :-
    fresh_store(Dir),
    fixture('pearltrees_synthetic.rdf', F),
    open_store(Dir),
    with_output_to(string(Out), pearltrees_import(F, g, Report)),
    findall(P, rdf(_, P, _, g), Ps0), sort(Ps0, Ps),
    rdf_store_close,
    store_text(Dir, Text),
    delete_directory_and_contents(Dir),
    memberchk(dropped(Dropped), Report),
    pairs_keys(Dropped, DroppedPs),
    assertion(memberchk('http://xmlns.com/foaf/0.1/mbox', DroppedPs)),
    assertion(memberchk('http://rdfs.org/sioc/ns#ip_address', DroppedPs)),
    assertion(\+ memberchk('http://xmlns.com/foaf/0.1/mbox', Ps)),
    assertion(\+ sub_atom(Text, _, _, _, 'secret-marker')),
    assertion(\+ sub_atom(Text, _, _, _, '203.0.113.77')),
    assertion(\+ sub_string(Out, _, _, _, "secret-marker")),
    assertion(\+ sub_string(Out, _, _, _, "203.0.113.77")).

test(malformed_import_changes_nothing) :-
    fresh_store(Dir),
    fixture('pearltrees_synthetic.rdf', Good),
    fixture('pearltrees_truncated.rdf', Bad),
    open_store(Dir),
    pearltrees_import(Good, g, _),
    rdf_store_count(g, N0),
    rdf_store_close,
    dir_snapshot(Dir, S0),
    open_store(Dir),
    catch(pearltrees_import(Bad, g, _), error(rdf_import_error(R), _), true),
    rdf_store_count(g, N1),
    rdf_store_count('_staging_g', NS),
    rdf_store_close,
    dir_snapshot(Dir, S1),
    delete_directory_and_contents(Dir),
    assertion(nonvar(R)),
    assertion(R = parse_problems(_)),
    assertion(N1 == N0),
    assertion(NS == 0),
    assertion(S1 == S0).

test(unexpected_predicate_refused) :-
    fresh_store(Dir),
    fixture('pearltrees_synthetic.rdf', Good),
    fixture('pearltrees_unexpected_field.rdf', Odd),
    open_store(Dir),
    pearltrees_import(Good, g, _),
    rdf_store_close,
    dir_snapshot(Dir, S0),
    open_store(Dir),
    catch(pearltrees_import(Odd, g, _), error(rdf_import_error(R), _), true),
    rdf_store_close,
    dir_snapshot(Dir, S1),
    delete_directory_and_contents(Dir),
    assertion(R == unexpected_predicate('http://purl.org/dc/elements/1.1/subject')),
    assertion(S1 == S0).

test(reimport_replaces_graph) :-
    with_store([_]>>( fixture('pearltrees_synthetic.rdf', F),
                      pearltrees_import(F, g, [kept(N1)|_]),
                      pearltrees_import(F, g, [kept(N2)|_]),
                      rdf_store_count(g, N),
                      N1 == N2, N == N1 )).

test(outside_import_root_refused, throws(error(rdf_import_error(outside_import_root), _))) :-
    with_store([_]>>rdf_store_import('/etc/hostname', g, [allow([])], _)).

test(sibling_prefix_refused, throws(error(rdf_import_error(outside_import_root), _))) :-
    fixture_dir(D),
    atom_concat(D, '_other/x.rdf', P),
    with_store([_]>>rdf_store_import(P, g, [allow([])], _)).

test(dotdot_refused, throws(error(rdf_import_error(outside_import_root), _))) :-
    fixture_dir(D),
    atom_concat(D, '/../fixtures_secret.rdf', P),
    with_store([_]>>rdf_store_import(P, g, [allow([])], _)).

test(size_limit, throws(error(rdf_import_error(too_large(_, 100)), _))) :-
    fresh_store(Dir),
    fixture_dir(Root),
    fixture('pearltrees_synthetic.rdf', F),
    setup_call_cleanup(rdf_store_open(Dir, [import_root(Root), max_bytes(100)]),
                       pearltrees_import(F, g, _),
                       rdf_store_close),
    delete_directory_and_contents(Dir).

test(triple_limit, throws(error(rdf_import_error(too_many_triples(_, 5)), _))) :-
    fresh_store(Dir),
    fixture_dir(Root),
    fixture('pearltrees_synthetic.rdf', F),
    setup_call_cleanup(rdf_store_open(Dir, [import_root(Root), max_triples(5)]),
                       pearltrees_import(F, g, _),
                       rdf_store_close),
    delete_directory_and_contents(Dir).

test(literal_length_limit, throws(error(rdf_import_error(bad_object(_)), _))) :-
    fresh_store(Dir),
    fixture_dir(Root),
    fixture('pearltrees_synthetic.rdf', F),
    setup_call_cleanup(rdf_store_open(Dir, [import_root(Root), max_literal_length(5)]),
                       pearltrees_import(F, g, _),
                       rdf_store_close),
    delete_directory_and_contents(Dir).

test(policy_needs_full_iris) :-
    rdf_store_policy_check([allow([pt, 'http://a/b']), drop(['http://a/b'])], Es),
    assertion(Es == [not_iri(pt), in_both('http://a/b')]).

test(pearltrees_policy_is_valid) :-
    pearltrees_policy(P),
    rdf_store_policy_check(P, Es),
    assertion(Es == []).

test(import_root_required, throws(error(rdf_store_error(missing_option(import_root)), _))) :-
    fresh_store(Dir),
    rdf_store_open(Dir, []).

test(staging_graph_not_journaled) :-
    fresh_store(Dir),
    fixture('pearltrees_synthetic.rdf', F),
    open_store(Dir),
    dir_snapshot(Dir, S0),
    rdf_store:parse_into(F, '_staging_probe'),
    rdf_store_count('_staging_probe', N),
    dir_snapshot(Dir, S1),
    rdf_unload_graph('_staging_probe'),
    rdf_store_close,
    delete_directory_and_contents(Dir),
    assertion(N > 0),
    assertion(S1 == S0).

%   A generated, made-up export of 126,000 triples.  With the staging
%   graph still loaded during the commit transaction, SWI-Prolog 9.0.4
%   left a few dozen of these asserts out of the journal.
write_big_export(File) :-
    setup_call_cleanup(open(File, write, Out, [encoding(utf8)]),
                       big_export(Out), close(Out)).

big_export(Out) :-
    format(Out, '<?xml version="1.0" encoding="UTF-8"?>~n<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:pt="http://www.pearltrees.com/rdf/0.1/#">~n', []),
    forall(between(0, 1999, T),
           ( format(Out, '<pt:Tree rdf:about="https://www.pearltrees.com/t/tree~d/id~d"><dc:title>Tree ~d</dc:title><pt:treeId>~d</pt:treeId></pt:Tree>~n', [T,T,T,T]),
             forall(between(0, 14, I),
                    format(Out, '<pt:PagePearl rdf:about="https://www.pearltrees.com/t/tree~d/id~d#item~d"><dc:title>Page ~d.~d</dc:title><pt:parentTree rdf:resource="https://www.pearltrees.com/t/tree~d/id~d"/><pt:posOrder>~d</pt:posOrder></pt:PagePearl>~n', [T,T,I,T,I,T,T,I])) )),
    format(Out, '</rdf:RDF>~n', []).

test(restart_keeps_every_triple_large) :-
    tmp_file(rdfsrc, Src), make_directory(Src),
    atom_concat(Src, '/big.rdf', F),
    write_big_export(F),
    fresh_store(Dir),
    rdf_store_open(Dir, [import_root(Src)]),
    pearltrees_import(F, g, [kept(K)|_]),
    rdf_store_close,
    rdf_store_open(Dir, [import_root(Src)]),
    rdf_store_count(g, N),
    rdf_store_close,
    delete_directory_and_contents(Dir),
    delete_directory_and_contents(Src),
    assertion(K == 126000),
    assertion(N == K).

%   The same triples in two live graphs: both must come back whole.
test(restart_keeps_overlapping_graphs) :-
    tmp_file(rdfsrc, Src), make_directory(Src),
    atom_concat(Src, '/big.rdf', F),
    write_big_export(F),
    fresh_store(Dir),
    rdf_store_open(Dir, [import_root(Src)]),
    pearltrees_import(F, g1, [kept(K1)|_]),
    pearltrees_import(F, g2, [kept(K2)|_]),
    rdf_store_close,
    rdf_store_open(Dir, [import_root(Src)]),
    rdf_store_count(g1, N1),
    rdf_store_count(g2, N2),
    rdf_store_close,
    delete_directory_and_contents(Dir),
    delete_directory_and_contents(Src),
    assertion(K1-K2 == 126000-126000),
    assertion(N1-N2 == K1-K2).

%   A saved graph whose name looks like a staging graph is not touched.
test(graph_named_like_staging_survives) :-
    fresh_store(Dir),
    fixture('pearltrees_synthetic.rdf', F),
    open_store(Dir),
    rdf_assert('http://example.org/s', 'http://example.org/p', literal(kept), '_staging_g'),
    rdf_store_close,
    open_store(Dir),
    pearltrees_import(F, g, _),
    rdf_store_close,
    open_store(Dir),
    findall(O, rdf(_, _, O, '_staging_g'), Os),
    rdf_store_close,
    delete_directory_and_contents(Dir),
    assertion(Os == [literal(kept)]).

%   The loader's cache is off: an import adds no files next to the
%   source, even where a .cache directory would let rdf_load/2 write one.
test(no_files_left_in_import_root) :-
    tmp_file(rdfroot, Root), make_directory(Root),
    atom_concat(Root, '/.cache', CacheDir), make_directory(CacheDir),
    fixture('pearltrees_synthetic.rdf', F),
    atom_concat(Root, '/x.rdf', X), copy_file(F, X),
    tree_files(Root, Before),
    fresh_store(Dir),
    setup_call_cleanup(rdf_store_open(Dir, [import_root(Root)]),
                       pearltrees_import(X, g, _),
                       rdf_store_close),
    tree_files(Root, After),
    delete_directory_and_contents(Dir),
    delete_directory_and_contents(Root),
    assertion(After == Before).

tree_files(Dir, Files) :-
    findall(P, directory_member(Dir, P, [recursive(true)]), Ps),
    msort(Ps, Files).

%   A parent directory that is a link to somewhere outside the root.
test(linked_parent_outside_refused, throws(error(rdf_import_error(outside_import_root), _))) :-
    tmp_file(rdfroot, Root), make_directory(Root),
    tmp_file(rdfoutside, Out), make_directory(Out),
    fixture('pearltrees_synthetic.rdf', F),
    atom_concat(Out, '/x.rdf', OutF), copy_file(F, OutF),
    atom_concat(Root, '/linked', Link),
    link_file(Out, Link, symbolic),
    atom_concat(Link, '/x.rdf', Via),
    fresh_store(Dir),
    setup_call_cleanup(rdf_store_open(Dir, [import_root(Root)]),
                       pearltrees_import(Via, g, _),
                       ( rdf_store_close,
                         delete_directory_and_contents(Dir),
                         delete_file(Link),
                         delete_directory_and_contents(Root),
                         delete_directory_and_contents(Out) )).

%   A link that stays inside the root is followed.
test(linked_parent_inside_allowed) :-
    tmp_file(rdfroot, Root), make_directory(Root),
    atom_concat(Root, '/real', Real), make_directory(Real),
    fixture('pearltrees_synthetic.rdf', F),
    atom_concat(Real, '/x.rdf', RealF), copy_file(F, RealF),
    atom_concat(Root, '/linked', Link),
    link_file('real', Link, symbolic),
    atom_concat(Link, '/x.rdf', Via),
    fresh_store(Dir),
    setup_call_cleanup(rdf_store_open(Dir, [import_root(Root)]),
                       pearltrees_import(Via, g, [kept(K)|_]),
                       ( rdf_store_close,
                         delete_directory_and_contents(Dir),
                         delete_file(Link),
                         delete_directory_and_contents(Root) )),
    assertion(K > 0).

%   A close issued while an import runs waits for it to finish.
test(close_waits_for_import) :-
    tmp_file(rdfsrc, Src), make_directory(Src),
    atom_concat(Src, '/big.rdf', F),
    write_big_export(F),
    fresh_store(Dir),
    rdf_store_open(Dir, [import_root(Src)]),
    thread_create(catch(pearltrees_import(F, g, R), E, R = error(E)), Id, []),
    sleep(0.3),
    rdf_store_close,
    thread_join(Id, Status),
    rdf_store_open(Dir, [import_root(Src)]),
    rdf_store_count(g, N),
    rdf_store_close,
    delete_directory_and_contents(Dir),
    delete_directory_and_contents(Src),
    assertion(Status == true),
    assertion(R = [kept(126000)|_]),
    assertion(N == 126000).

test(import_needs_open_store, throws(error(rdf_store_error(not_open), _))) :-
    fixture('pearltrees_synthetic.rdf', F),
    pearltrees_import(F, g, _).

:- end_tests(rdf_store).
