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
% force, and for 4 variables nearly always. When the espresso program is
% installed, the C bridge's answers must have the right truth table too,
% and both answers' costs are printed side by side.

:- encoding(utf8).

:- use_module('../../core/prolog/boolean_operators').
:- use_module('../../core/prolog/algorithms/espresso_pla').
:- use_module('../../core/prolog/algorithms/espresso_cubes').
:- use_module('../../core/prolog/algorithms/espresso_prolog').
:- use_module(library(plunit)).
:- use_module(library(apply)).
:- use_module(library(lists)).
:- use_module(library(random)).
:- use_module(library(yall)).

% ---------------------------------------------------------------------
% Helpers
% ---------------------------------------------------------------------

vars(2, [a, b]).
vars(3, [a, b, c]).
vars(4, [a, b, c, d]).
vars(5, [a, b, c, d, e]).

env([], []).
env([V|Vs], [V-B|E]) :- member(B, [false, true]), env(Vs, E).

% Truth table of Expr over Vars, as a list of true/false (row order of env/2)
table(Expr, Vars, T) :-
    findall(V, ( env(Vars, Env), eval_expr(Expr, Env, V) ), T).

% Function number Mask over Vars as its minterm sum (or false)
function_expr(Vars, Mask, Expr) :-
    findall(Env, env(Vars, Env), Rows),
    findall(T, ( nth0(I, Rows, Env), Mask /\ (1 << I) =\= 0,
                 maplist([V-B, L]>>(B == true -> L = V ; L = ~V), Env, Ls),
                 join(Ls, &, T) ),
            Ts),
    (   Ts == [] -> Expr = false ; join(Ts, v, Expr) ).

% The same function as a product of maxterms (exercises the OFF-set path)
function_pos(Vars, Mask, Expr) :-
    findall(Env, env(Vars, Env), Rows),
    findall(T, ( nth0(I, Rows, Env), Mask /\ (1 << I) =:= 0,
                 maplist([V-B, L]>>(B == true -> L = ~V ; L = V), Env, Ls),
                 join(Ls, v, T) ),
            Ts),
    (   Ts == [] -> Expr = true ; join(Ts, &, Expr) ).

join([X], _, X) :- !.
join([X|Xs], Op, T) :- join(Xs, Op, T0), T =.. [Op, X, T0].

sop(true) :- !.
sop(false) :- !.
sop(X v Y) :- !, product(X), sop(Y).
sop(X) :- product(X).
product(X & Y) :- !, literal(X), product(Y).
product(X) :- literal(X).
literal(~X) :- !, atom(X), X \== true, X \== false.
literal(X) :- atom(X), X \== true, X \== false.

% Cost of a sum of products: cubes-literals
expr_cost(true, 1-0) :- !.
expr_cost(false, 0-0) :- !.
expr_cost(E, NC-NL) :-
    or_list(E, Ps), length(Ps, NC),
    foldl([P, A0, A]>>(and_list(P, Ls), length(Ls, K), A is A0 + K), Ps, 0, NL).

or_list(X v Y, [X|Ys]) :- !, or_list(Y, Ys).
or_list(X, [X]).
and_list(X & Y, [X|Ys]) :- !, and_list(Y, Ys).
and_list(X, [X]).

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
    table(Expr, Vars, T0),
    table(R, Vars, T1),
    (   T0 == T1 -> true
    ;   format(user_error, "~nwrong: ~q => ~q~n", [Expr, R]), fail
    ),
    (   sop(R) -> true
    ;   format(user_error, "~nnot a sum of products: ~q => ~q~n", [Expr, R]), fail
    ).

% ... and as small as the exact minimum
check_minimal(Vars, Expr) :-
    check_correct(Vars, Expr, R),
    table(Expr, Vars, T),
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
    table(Expr, Vars, T),
    exact_cost(Vars, T, BC-BL),
    expr_cost(R, C-L),
    (   C-L == BC-BL -> M = M0
    ;   C =< BC + 1 -> M is M0 + 1
    ;   format(user_error, "~nfar from minimal: ~q => ~q (~w, best ~w)~n",
               [Expr, R, C-L, BC-BL]), fail
    ).

% ... and the C bridge's answer too; adds both costs to a running total.
% Both are heuristics, so neither has to beat the other.
check_vs_c(Vars, Expr, P0-C0, P-C) :-
    check_correct(Vars, Expr, R),
    espresso_minimize(Expr, RC),
    table(Expr, Vars, T0),
    table(RC, Vars, T1),
    (   T0 == T1 -> true
    ;   format(user_error, "~nC bridge wrong: ~q => ~q~n", [Expr, RC]), fail
    ),
    expr_cost(R, PC-PL), expr_cost(RC, CC-CL),
    P0 = n(N0, Pc0, Pl0, Pf0), C0 = n(N0, Cc0, Cl0, Cf0),
    N is N0 + 1,
    Pc is Pc0 + PC, Pl is Pl0 + PL, Cc is Cc0 + CC, Cl is Cl0 + CL,
    ( PC-PL @< CC-CL -> Pf is Pf0 + 1, Cf = Cf0
    ; CC-CL @< PC-PL -> Cf is Cf0 + 1, Pf = Pf0
    ; Pf = Pf0, Cf = Cf0 ),
    P = n(N, Pc, Pl, Pf), C = n(N, Cc, Cl, Cf).

% Run check_vs_c/4 on each expression and print the cost totals
compare_with_c(Label, Vars, Exprs) :-
    foldl(check_vs_c(Vars), Exprs, n(0,0,0,0)-n(0,0,0,0), n(N,Pc,Pl,Pf)-n(N,Cc,Cl,Cf)),
    format(user_error,
           "~n~w: ~d functions. Prolog ~d cubes ~d literals (smaller on ~d); C ~d cubes ~d literals (smaller on ~d)~n",
           [Label, N, Pc, Pl, Pf, Cc, Cl, Cf]).

random_expr(_, 0, Var) :- !, random_member(Var, [a, b, c, d, e]).
random_expr(Names, D, E) :-
    D1 is D - 1,
    random_member(Op, [and, or, not, impl, iff, leaf, uand, unot]),
    (   Op == leaf -> random_member(E, [a, b, c, d, e, true, false])
    ;   Op == not  -> random_expr(Names, D1, X), E = ~X
    ;   Op == unot -> random_expr(Names, D1, X), E = '¬'(X)
    ;   random_expr(Names, D1, X), random_expr(Names, D1, Y),
        op_term(Op, X, Y, E)
    ).

op_term(and, X, Y, X & Y).
op_term(or, X, Y, X v Y).
op_term(impl, X, Y, X ==> Y).
op_term(iff, X, Y, X <=> Y).
op_term(uand, X, Y, '∧'(X, Y)).

sample_masks(N, K, Seed, Masks) :-
    set_random(seed(Seed)),
    Top is (1 << (1 << N)) - 1,
    length(Masks, K),
    maplist(random_between(0, Top), Masks).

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
    vars(2, Vs),
    forall(between(0, 15, M),
           ( function_expr(Vs, M, E), check_minimal(Vs, E),
             function_pos(Vs, M, P), check_minimal(Vs, P) )).

test(all_three_variable_functions) :-
    vars(3, Vs),
    forall(between(0, 255, M),
           ( function_expr(Vs, M, E), check_minimal(Vs, E),
             function_pos(Vs, M, P), check_minimal(Vs, P) )).

% Espresso is a heuristic: on 4 variables it misses the exact minimum for
% about 1 function in 1000 (by one cube or one literal). All must be right;
% at least 99% must be exactly minimal, and none more than one cube over.
test(four_variable_functions_sample) :-
    vars(4, Vs),
    sample_masks(4, 300, 20261220, Ms),
    foldl(check_near_minimal(Vs), Ms, 0, Misses),
    (   Misses =< 3 -> true
    ;   format(user_error, "~n~w of 300 not minimal~n", [Misses]), fail
    ).

test(five_variable_functions_sample) :-
    vars(5, Vs),
    sample_masks(5, 60, 20261221, Ms),
    forall(member(M, Ms), ( function_expr(Vs, M, E), check_correct(Vs, E, _) )).

test(random_expressions) :-
    numlist(1, 300, Ns),
    set_random(seed(20261222)),
    maplist([_, E]>>random_expr(_, 5, E), Ns, Es),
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

% The C bridge as a second reference, when espresso is installed: both
% answers must have the input's truth table; their costs are printed.
:- begin_tests(espresso_prolog_vs_c, [condition(espresso_available)]).

test(all_three_variable_functions) :-
    vars(3, Vs),
    findall(E, ( between(0, 255, M), function_expr(Vs, M, E) ), Es),
    compare_with_c('3 variables, all', Vs, Es).

test(four_variable_functions_sample) :-
    vars(4, Vs),
    sample_masks(4, 300, 20261220, Ms),
    findall(E, ( member(M, Ms), function_expr(Vs, M, E) ), Es),
    compare_with_c('4 variables, sample', Vs, Es).

test(five_variable_functions_sample) :-
    vars(5, Vs),
    sample_masks(5, 60, 20261221, Ms),
    findall(E, ( member(M, Ms), function_expr(Vs, M, E) ), Es),
    compare_with_c('5 variables, sample', Vs, Es).

test(random_expressions) :-
    numlist(1, 300, Ns),
    set_random(seed(20261222)),
    maplist([_, E]>>random_expr(_, 5, E), Ns, Es),
    compare_with_c('random expressions', [a, b, c, d, e], Es).

:- end_tests(espresso_prolog_vs_c).
