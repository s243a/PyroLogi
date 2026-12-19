% test_disagreement_method_selector.pl - disagreement_semantically_equal/2 from
% core/prolog/prototyped_code/disagreement_method_selector.pl against brute-force truth tables.
%
% Run from the repository root:
%   swipl -g plunit:run_tests -t halt tests/prolog/test_disagreement_method_selector.pl
% (plunit:, because DNF_boolean_forms_v2.pl, loaded on the way, defines
% its own run_tests/0 in user.)
%
% The selector loads disagreement_method_fixed.pl and picks a method by
% size.
% It may answer "don't know" (fail) on an equivalent pair, but it must
% never call two different functions equivalent.

:- encoding(utf8).

:- use_module(library(plunit)).
:- use_module('../../core/prolog/boolean_operators').
:- load_files('../../core/prolog/prototyped_code/disagreement_method_selector.pl', [silent(true)]).
:- use_module(library(random)).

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

de_equal(X, Y) :- catch(disagreement_semantically_equal(X, Y), _, fail), !.

:- begin_tests(disagreement_prototype).

test(different_atoms, fail) :- de_equal(a, b).
test(and_vs_or, fail) :- de_equal(a & b, a v b).
% Called equivalent before Dec 2026 (one-way term-set comparison).
test(one_way_term_match, fail) :- de_equal(a ==> ~a, ~a v c).
test(commutative) :- de_equal(a & b, b & a).
test(distributive) :- de_equal((a & b) v (a & c), a & (b v c)).

% 800 random pairs of depth <= 3 on two seeds (half of the form
% X vs X v (X & Z)): no non-equivalent pair may be called equivalent.
test(random_pairs_sound, Wrong == []) :-
    findall(X-Y,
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
              \+ ref_equivalent(X, Y),
              de_equal(X, Y) ),
            Wrong).

:- end_tests(disagreement_prototype).
