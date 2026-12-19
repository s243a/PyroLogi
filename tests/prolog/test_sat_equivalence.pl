% test_sat_equivalence.pl - sat_equivalent/2 against brute-force truth tables
%
% Run from the repository root:
%   swipl -g run_tests -t halt tests/prolog/test_sat_equivalence.pl
%
% init.pl (the normal entry point) is loaded first, to check that this
% module and plunit can be loaded together.

:- encoding(utf8).

:- use_module(library(plunit)).
:- ensure_loaded('../../init.pl').
:- use_module('../../core/prolog/boolean_operators').
:- use_module('../../core/prolog/prototyped_code/sat_equivalence').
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

:- begin_tests(sat_equivalence).

test(plunit_keeps_run_tests) :-
    predicate_property(user:run_tests, imported_from(plunit)).


test(de_morgan) :- sat_equivalent(~(a & b), ~a v ~b).
test(distribution) :- sat_equivalent(a & (b v c), (a & b) v (a & c)).
test(absorption) :- sat_equivalent(a v (a & b), a).
test(implication) :- sat_equivalent(a ==> b, ~a v b).
test(constants) :- sat_equivalent(a & true, a), sat_equivalent(a v ~true, a).
test(contradiction_unsat, fail) :- sat_solver(a & ~a).
test(not_equivalent, fail) :- sat_equivalent(a & b, a v b).
test(not_equivalent_vars, fail) :- sat_equivalent(a, b).

% 300 random pairs of depth <= 3, half built to be equivalent
% (Y is a rewrite of X), half independent.
test(random_pairs_match_truth_tables, Misses == []) :-
    set_random(seed(20261219)),
    findall(miss(X, Y, Sat, Ref),
            ( between(1, 300, I),
              rand_expr(3, X),
              (   I mod 2 =:= 0 -> Y = ~(~X)
              ;   rand_expr(3, Y)
              ),
              ( sat_equivalent(X, Y) -> Sat = true ; Sat = false ),
              ( ref_equivalent(X, Y) -> Ref = true ; Ref = false ),
              Sat \== Ref ),
            Misses).

:- end_tests(sat_equivalence).
