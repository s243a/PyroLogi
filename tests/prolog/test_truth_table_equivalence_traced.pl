% test_truth_table_equivalence_traced.pl - the traced truth-table check
% (core/prolog/prototyped_code/truth_table_equivalence_traced.pl) against
% brute-force truth tables.
%
% Run from the repository root:
%   swipl -g run_tests -t halt tests/prolog/test_truth_table_equivalence_traced.pl
%
% init.pl (the normal entry point) is loaded first, to check that this
% module and plunit can be loaded together.

:- encoding(utf8).

:- use_module(library(plunit)).
:- ensure_loaded('../../init.pl').
:- use_module('../../core/prolog/boolean_operators').
:- use_module('../../core/prolog/prototyped_code/truth_table_equivalence_traced', []).
:- use_module(library(random), [random_member/2, set_random/1]).  % not maybe/2

% Tracing as loaded, before any test touches it.
:- (   truth_table_equivalence_traced:trace_enabled(true)
   ->  nb_setval(tt_traced_default, on)
   ;   nb_setval(tt_traced_default, off)
   ).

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

tt_equal(X, Y) :-
    catch(truth_table_equivalence_traced:truth_table_equivalent(X, Y), _, fail), !.

:- begin_tests(truth_table_equivalence_traced,
               [ setup(truth_table_equivalence_traced:disable_tracing) ]).

test(tracing_off_by_default, D == off) :- nb_getval(tt_traced_default, D).

test(plunit_keeps_run_tests) :-
    predicate_property(user:run_tests, imported_from(plunit)).

test(de_morgan) :- tt_equal(~(a & b), ~a v ~b).
test(and_vs_or, fail) :- tt_equal(a & b, a v b).
test(different_variables, fail) :- tt_equal(a, b).
test(absorption) :- tt_equal(a v (a & b), a).

% 800 random pairs of depth <= 3 on two seeds (half of the form
% X vs X v (X & Z)): the answer matches the reference truth tables.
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
              ( tt_equal(X, Y) -> Got = true ; Got = false ),
              ( ref_equivalent(X, Y) -> Want = true ; Want = false ),
              Got \== Want ),
            Misses).

:- end_tests(truth_table_equivalence_traced).
