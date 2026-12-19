% test_disagreement_equivalence.pl - disagreement_semantically_equal/2
% (core/prolog/algorithms/disagreement_equivalence.pl) against brute-force
% truth tables.
%
% Run from the repository root:
%   swipl -g run_tests -t halt tests/prolog/test_disagreement_equivalence.pl
%
% Success means "proven equivalent"; failure means "not proven", not
% "different". So the check may fail on an equivalent pair, but it must never
% succeed on two different functions. Errors aren't caught: a crash fails
% the test instead of passing as "not equivalent".
%
% init.pl (the normal entry point) is loaded first, to check that loading
% this module next to plunit leaves plunit's run_tests/0 in place.

:- encoding(utf8).

:- use_module(library(plunit)).
:- ensure_loaded('../../init.pl').
:- use_module('../../core/prolog/boolean_operators').
:- use_module('../../core/prolog/algorithms/disagreement_equivalence',
              [disagreement_semantically_equal/2, configure_method_selection/1]).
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

de_equal(X, Y) :- disagreement_semantically_equal(X, Y), !.

% 800 random pairs of depth <= 3 on seeds 7 and 11; half are X vs X v (X & Z).
random_pair(X, Y) :-
    member(Seed, [7, 11]),
    set_random(seed(Seed)),
    findall(X0-Y0,
            ( between(1, 400, I), rand_expr(3, X0),
              (   I mod 2 =:= 0
              ->  rand_expr(2, Z), Y0 = (X0 v (X0 & Z))
              ;   rand_expr(3, Y0)
              ) ),
            Pairs),
    member(X-Y, Pairs).

:- begin_tests(disagreement_equivalence).

% Each of these was called equivalent before Dec 2026.
test(different_atoms, fail) :- de_equal(a, b).
test(and_vs_or, fail) :- de_equal(a & b, a v b).
test(absorption_shortcut, fail) :- de_equal((a & b) v (~a & c), (a & b) v c).
test(one_way_term_match, fail) :- de_equal(a ==> ~a, ~a v c).

test(plunit_keeps_run_tests) :-
    predicate_property(user:run_tests, imported_from(plunit)).

% The pattern shortcut, when turned on, is only a hint: it can't make a
% non-equivalent pair pass.
test(pattern_shortcut_on_still_sound, Wrong == []) :-
    configure_method_selection([truth_table_threshold(10), bdd_threshold(20),
                                enable_pattern_recognition(true),
                                enable_algebraic_simplification(true),
                                verbose_output(false)]),
    findall(X-Y, ( member(X-Y, [(a & b)-(a v b), ((a & b) v (~a & c))-((a & b) v c)]),
                   de_equal(X, Y) ), Wrong0),
    findall(X-Y, ( random_pair(X, Y), \+ ref_equivalent(X, Y), de_equal(X, Y) ), Wrong1),
    append(Wrong0, Wrong1, Wrong),
    configure_method_selection([truth_table_threshold(10), bdd_threshold(20),
                                enable_pattern_recognition(false),
                                enable_algebraic_simplification(true),
                                verbose_output(false)]).

test(commutative) :- de_equal(a & b, b & a).
test(distributive) :- de_equal((a & b) v (a & c), a & (b v c)).
test(absorption) :- de_equal(a v (a & b), a).

% 400 random pairs of depth <= 3 (half of the form X vs X v (X & Z),
% which are equivalent), on two seeds: no non-equivalent pair may be
% called equivalent.
test(random_pairs_sound, Wrong == []) :-
    findall(X-Y, ( random_pair(X, Y), \+ ref_equivalent(X, Y), de_equal(X, Y) ),
            Wrong).

:- end_tests(disagreement_equivalence).
