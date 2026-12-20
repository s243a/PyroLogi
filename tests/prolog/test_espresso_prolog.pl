% test_espresso_prolog.pl - the pure-Prolog Espresso
% (core/prolog/algorithms/espresso_cubes.pl, the default "prolog"
%  implementation of espresso_prolog:minimize/2)
%
% Run from the repository root:
%   swipl -g run_tests -t halt tests/prolog/test_espresso_prolog.pl
%
% Every Boolean function of 2 and of 3 variables, a fixed sample of 4- and
% 5-variable functions, and random expressions with every operator go
% through minimize/2. Each answer must have the input's truth table and be
% a sum of products. For 2 and 3 variables it must also be as small as an
% exact minimum (fewest cubes, then fewest literals) computed here by brute
% force, and for 4 variables nearly always. The comparison with the C
% program is in test_espresso_c_bridge.pl.

:- encoding(utf8).

:- use_module('../../core/prolog/boolean_operators').
:- use_module('../../core/prolog/algorithms/espresso_pla').
:- use_module('../../core/prolog/algorithms/espresso_cubes').
:- use_module('../../core/prolog/algorithms/espresso_prolog').
:- use_module(espresso_test_support).
:- use_module(library(plunit)).
:- use_module(library(apply)).
:- use_module(library(lists)).
:- use_module(library(random)).
:- use_module(library(yall)).

% ---------------------------------------------------------------------
% Helpers (shared ones are in espresso_test_support.pl)
% ---------------------------------------------------------------------

% ---------------------------------------------------------------------
% Exact minimum by brute force (reference for up to 4 variables)
% ---------------------------------------------------------------------

% Cubes over N variables as lists of 0/1/2; a minterm is a cube with no 2
exact_cost(Vars, T, Cost) :-
    length(Vars, N),
    findall(M, ( nth0(I, T, true), row_bits(N, I, M) ), On),
    (   On == []
    ->  Cost = 0-0
    ;   length(T, Len), length(On, Len)
    ->  Cost = 1-0
    ;   primes(On, Primes),
        min_cover(On, Primes, Cost)
    ).

row_bits(N, I, Bits) :-          % same row order as env/2: first var slowest
    numlist(1, N, Ks),
    maplist(row_bit(N, I), Ks, Bits).

row_bit(N, I, K, B) :-
    S is N - K,
    B is (I >> S) /\ 1.

cube_has([], []).
cube_has([X|Xs], [Y|Ys]) :- ( X == 2 -> true ; X == Y ), cube_has(Xs, Ys).

% All prime implicants: every cube inside the ON-set, then the maximal ones
primes(On, Primes) :-
    On = [M|_], length(M, N),
    findall(C, ( length(C, N), trits(C),
                 \+ ( cube_point(C, R), \+ memberchk(R, On) ) ), Imps),
    findall(C, ( member(C, Imps),
                 \+ ( member(D, Imps), D \== C, cube_has(D, C) ) ), Primes).

trits([]).
trits([X|Xs]) :- member(X, [0, 1, 2]), trits(Xs).

cube_point([], []).
cube_point([X|Xs], [Y|Ys]) :- ( X == 2 -> member(Y, [0, 1]) ; Y = X ), cube_point(Xs, Ys).

cube_lits(C, K) :- exclude(==(2), C, Ls), length(Ls, K).

% Fewest primes covering On, then fewest literals
min_cover(On, Primes, NC-NL) :-
    length(Primes, P),
    between(1, P, NC),
    findall(L, ( length(S, NC), subseq(Primes, S),
                 \+ ( member(M, On), \+ ( member(C, S), cube_has(C, M) ) ),
                 maplist(cube_lits, S, Ks), sum_list(Ks, L) ),
            Ls),
    Ls \== [], !,
    min_list(Ls, NL).

subseq(_, []) :- !.
subseq([X|Xs], [X|Ys]) :- subseq(Xs, Ys).
subseq([_|Xs], Ys) :- Ys = [_|_], subseq(Xs, Ys).

% ---------------------------------------------------------------------
% Checks
% ---------------------------------------------------------------------

% Equivalent and a sum of products
check_correct(Vars, Expr, R) :-
    minimize(Expr, R),
    truth_table(Expr, Vars, T0),
    truth_table(R, Vars, T1),
    (   T0 == T1 -> true
    ;   format(user_error, "~nwrong: ~q => ~q~n", [Expr, R]), fail
    ),
    ( sum_of_products(R) -> true
    ;   format(user_error, "~nnot a sum of products: ~q => ~q~n", [Expr, R]), fail
    ).

% ... and as small as the exact minimum
check_minimal(Vars, Expr) :-
    check_correct(Vars, Expr, R),
    truth_table(Expr, Vars, T),
    exact_cost(Vars, T, Best),
    expr_cost(R, Cost),
    (   Cost == Best -> true
    ;   format(user_error, "~nnot minimal: ~q => ~q (~w, best ~w)~n",
               [Expr, R, Cost, Best]), fail
    ).

% ... and at most one cube over the exact minimum; counts misses
check_near_minimal(Vars, Mask, M0, M) :-
    function_expr(Vars, Mask, Expr),
    check_correct(Vars, Expr, R),
    truth_table(Expr, Vars, T),
    exact_cost(Vars, T, BC-BL),
    expr_cost(R, C-L),
    (   C-L == BC-BL -> M = M0
    ;   C =< BC + 1 -> M is M0 + 1
    ;   format(user_error, "~nfar from minimal: ~q => ~q (~w, best ~w)~n",
               [Expr, R, C-L, BC-BL]), fail
    ).

% ---------------------------------------------------------------------
% Tests
% ---------------------------------------------------------------------

:- begin_tests(espresso_prolog).

test(xor_is_not_true) :-
    minimize((~a & b) v (a & ~b), R),
    R == (~a & b v a & ~b).

test(xnor) :-
    minimize((a & b) v (~a & ~b), R),
    R == (~a & ~b v a & b).

test(constants) :-
    minimize(true, T), T == true,
    minimize(false, F), F == false,
    minimize(a v ~a, T2), T2 == true,
    minimize(a & ~a, F2), F2 == false,
    minimize((a ==> b) <=> (~b ==> ~a), T3), T3 == true.

test(merges) :-
    minimize((a & b) v (a & ~b), R1), R1 == a,
    minimize((a & b & c) v (a & b & ~c) v (a & ~b), R2), R2 == a,
    minimize((a ==> b) & (b ==> c) & a, R3), R3 == a & b & c,
    minimize('Has Wings' & x v 'Has Wings' & ~x, R4), R4 == 'Has Wings'.

test(old_patterns_still_equivalent) :-
    Es = [ (a & b) v (a & c),
           (a & b) v (c & b),
           (a & b) v (a & c) v (d & b) v (d & c),
           (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d),
           (a & b & c) v (a & b & d) v (a & b & e) v
           (a & c & d) v (a & c & e) v (a & d & e) v
           (b & c & d) v (b & c & e) v (b & d & e) ],
    forall(member(E, Es), check_correct([a, b, c, d, e], E, _)).

test(all_two_variable_functions) :-
    function_vars(2, Vs),
    forall(between(0, 15, M),
           ( function_expr(Vs, M, E), check_minimal(Vs, E),
             function_pos(Vs, M, P), check_minimal(Vs, P) )).

test(all_three_variable_functions) :-
    function_vars(3, Vs),
    forall(between(0, 255, M),
           ( function_expr(Vs, M, E), check_minimal(Vs, E),
             function_pos(Vs, M, P), check_minimal(Vs, P) )).

% Espresso is a heuristic: on 4 variables it misses the exact minimum for
% about 1 function in 1000 (by one cube or one literal). All must be right;
% at least 99% must be exactly minimal, and none more than one cube over.
test(four_variable_functions_sample) :-
    function_vars(4, Vs),
    sample_masks(4, 300, 20261220, Ms),
    foldl(check_near_minimal(Vs), Ms, 0, Misses),
    (   Misses =< 3 -> true
    ;   format(user_error, "~n~w of 300 not minimal~n", [Misses]), fail
    ).

test(five_variable_functions_sample) :-
    function_vars(5, Vs),
    sample_masks(5, 60, 20261221, Ms),
    forall(member(M, Ms), ( function_expr(Vs, M, E), check_correct(Vs, E, _) )).

test(random_expressions) :-
    numlist(1, 300, Ns),
    set_random(seed(20261222)),
    maplist([_, E]>>mixed_expr(5, E), Ns, Es),
    forall(member(E, Es), check_correct([a, b, c, d, e], E, _)).

test(eight_variable_parity) :-
    Vs = [a, b, c, d, e, f, g, h],
    foldl([V, A, A <=> V]>>true, [b, c, d, e, f, g, h], a, E),
    check_correct(Vs, E, R),
    expr_cost(R, Cost),
    Cost == 128-1024.              % parity has no smaller SOP

test(budget_product, [error(resource_error(espresso_cubes))]) :-
    E = (a v b) & (c v d) & (e v f) & (g v h) & (i v j),
    espresso_cubes_minimize(E, _, [max_cubes(10)]).

test(budget_or_only, [error(resource_error(espresso_cubes))]) :-
    espresso_cubes_minimize(a v b v c v d v e, _, [max_cubes(3)]).

test(budget_complement_of_a_conjunction, [error(resource_error(espresso_cubes))]) :-
    espresso_cubes_minimize(a & b & c & d & e & f, _, [max_cubes(3)]).

test(budget_is_per_call) :-
    catch(espresso_cubes_minimize(a v b v c v d v e, _, [max_cubes(3)]), _, true),
    espresso_cubes_minimize(a, R, [max_cubes(1)]),
    R == a,
    % the helpers on their own have no limit afterwards
    Vs = [a, b, c, d, e, f],
    foldl([V, A, A <=> V]>>true, [b, c, d, e, f], a, P),
    expr_cover(P, Vs, F),
    cover_complement(F, 6, C),
    length(F, 32), length(C, 32).

:- end_tests(espresso_prolog).

