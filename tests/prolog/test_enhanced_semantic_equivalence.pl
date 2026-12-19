% test_enhanced_semantic_equivalence.pl - enhanced_semantically_equivalent/2
% (core/prolog/prototyped_code/enhanced_semantic_equivalence.pl) against
% brute-force truth tables.
%
% Run from the repository root:
%   swipl -g run_tests -t halt tests/prolog/test_enhanced_semantic_equivalence.pl
%
% init.pl (the normal entry point) is loaded first, to check that this
% module and plunit can be loaded together. Errors aren't caught: a crash
% fails a test instead of passing as "not equivalent".

:- encoding(utf8).

:- use_module(library(plunit)).
:- ensure_loaded('../../init.pl').
:- use_module('../../core/prolog/boolean_operators').
:- load_files('../../core/prolog/prototyped_code/enhanced_semantic_equivalence.pl',
              [silent(true)]).
:- use_module(library(random), [random_member/2, set_random/1]).  % not maybe/2

% ---------------------------------------------------------------------
% Reference: evaluate an expression over atoms a, b, c by brute force.
% ---------------------------------------------------------------------

ref_eval(true, _, true) :- !.
ref_eval(false, _, false) :- !.
ref_eval(V, Env, B) :- atom(V), !, memberchk(V-B, Env).
ref_eval(~X, Env, B) :- !, ref_eval(X, Env, BX), ref_not(BX, B).
ref_eval(X & Y, Env, B) :- !, ref_eval(X, Env, BX), ref_eval(Y, Env, BY),
    ( BX == true, BY == true -> B = true ; B = false ).
ref_eval(X v Y, Env, B) :- !, ref_eval(X, Env, BX), ref_eval(Y, Env, BY),
    ( (BX == true ; BY == true) -> B = true ; B = false ).
ref_eval(X ==> Y, Env, B) :- !, ref_eval(~X v Y, Env, B).
ref_eval(X <=> Y, Env, B) :- !, ref_eval(X, Env, BX), ref_eval(Y, Env, BY),
    ( BX == BY -> B = true ; B = false ).

ref_not(true, false).
ref_not(false, true).

envs(Env) :-
    member(A, [true, false]), member(B, [true, false]), member(C, [true, false]),
    Env = [a-A, b-B, c-C].

ref_equivalent(X, Y) :-
    forall(envs(Env), ( ref_eval(X, Env, V), ref_eval(Y, Env, V) )).

% Random expressions over a, b, c up to depth D.
rand_expr(0, E) :- !, random_member(E, [a, b, c, ~a, ~b, ~c]).
rand_expr(D, E) :-
    D1 is D - 1,
    random_member(Op, [leaf, not, and, or, implies, iff]),
    (   Op == leaf -> rand_expr(0, E)
    ;   Op == not -> rand_expr(D1, X), E = ~X
    ;   rand_expr(D1, X), rand_expr(D1, Y),
        ( Op == and -> E = (X & Y)
        ; Op == or -> E = (X v Y)
        ; Op == implies -> E = (X ==> Y)
        ; E = (X <=> Y) )
    ).

es_equal(X, Y) :- enhanced_semantically_equivalent(X, Y), !.

% v1 v v2 v ... v vN against the same disjunction in reverse order.
reversed_disjunction(N, X, Y) :-
    numlist(1, N, Is),
    maplist([I, V]>>atom_concat(v, I, V), Is, Vs),
    foldl([V, A0, A]>>(A = (A0 v V)), Vs, false, X),
    reverse(Vs, Rs),
    foldl([V, A0, A]>>(A = (A0 v V)), Rs, false, Y).

:- begin_tests(enhanced_semantic_equivalence).

test(and_vs_or, fail) :- es_equal(a & b, a v b).
test(different_atoms, fail) :- es_equal(a, b).
test(de_morgan) :- es_equal(~(a & b), ~a v ~b).
test(double_factoring) :-
    es_equal((a & b) v (a & c) v (d & b) v (d & c), (a v d) & (b v c)).
test(method_reported, M == canonical_form) :-
    enhanced_semantically_equivalent(a & b, b & a, M), !.

test(plunit_keeps_run_tests) :-
    predicate_property(user:run_tests, imported_from(plunit)).

% With 16 variables the semantic and canonical checks raise and the truth
% table declines, so only the disagreement fallback can answer. Before
% Dec 2026 the method-reporting version called a predicate that doesn't
% exist there, and a catch-all hid it.
test(fallback_reached) :-
    reversed_disjunction(16, X, Y),
    es_equal(X, Y).

test(fallback_method_reported, M == disagreement_analysis) :-
    reversed_disjunction(16, X, Y),
    enhanced_semantically_equivalent(X, Y, M), !.

% 800 random pairs of depth <= 3 on two seeds (half of the form
% X vs X v (X & Z)): the answer matches the truth tables.
test(random_pairs_match_truth_tables, Misses == []) :-
    findall(miss(X, Y),
            ( member(Seed, [7, 11]),
              set_random(seed(Seed)),
              findall(X0-Y0,
                      ( between(1, 400, I), rand_expr(3, X0),
                        (   I mod 2 =:= 0
                        ->  rand_expr(2, Z), Y0 = (X0 v (X0 & Z))
                        ;   rand_expr(3, Y0)
                        ) ),
                      Pairs),
              member(X-Y, Pairs),
              ( es_equal(X, Y) -> Got = true ; Got = false ),
              ( ref_equivalent(X, Y) -> Want = true ; Want = false ),
              Got \== Want ),
            Misses).

:- end_tests(enhanced_semantic_equivalence).
