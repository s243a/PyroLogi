% espresso_test_support.pl - helpers shared by the Espresso tests
% (test_espresso_prolog.pl and test_espresso_c_bridge.pl)
%
% Boolean functions by number, their truth tables, sum-of-products checks,
% cube and literal counts, and seeded random samples.

:- encoding(utf8).

:- module(espresso_test_support, [
    function_vars/2,      % function_vars(+N, -Vars): [a, b, ...] of length N
    truth_table/3,        % truth_table(+Expr, +Vars, -Values)
    function_expr/3,      % function_expr(+Vars, +Mask, -MintermSum)
    function_pos/3,       % function_pos(+Vars, +Mask, -MaxtermProduct)
    sum_of_products/1,    % sum_of_products(+Expr)
    expr_cost/2,          % expr_cost(+SumOfProducts, -Cubes-Literals)
    mixed_expr/2,         % mixed_expr(+Depth, -Expr): random, every operator
    sample_masks/4        % sample_masks(+N, +K, +Seed, -Masks)
]).

:- use_module('../../core/prolog/boolean_operators').
:- use_module('../../core/prolog/algorithms/espresso_pla', [eval_expr/3]).
:- use_module(library(apply)).
:- use_module(library(lists)).
:- use_module(library(random)).
:- use_module(library(yall)).   % lambdas here use no outside variables

function_vars(2, [a, b]).
function_vars(3, [a, b, c]).
function_vars(4, [a, b, c, d]).
function_vars(5, [a, b, c, d, e]).

env([], []).
env([V|Vs], [V-B|E]) :- member(B, [false, true]), env(Vs, E).

% Truth table of Expr over Vars, as a list of true/false; rows in the order
% of all assignments with the first variable changing slowest, false first
truth_table(Expr, Vars, T) :-
    findall(V, ( env(Vars, Env), eval_expr(Expr, Env, V) ), T).

% Function number Mask over Vars as its minterm sum (or false):
% bit I of Mask is row I of the truth table
function_expr(Vars, Mask, Expr) :-
    findall(Env, env(Vars, Env), Rows),
    findall(T, ( nth0(I, Rows, Env), Mask /\ (1 << I) =\= 0,
                 maplist([V-B, L]>>(B == true -> L = V ; L = ~V), Env, Ls),
                 join(Ls, &, T) ),
            Ts),
    (   Ts == [] -> Expr = false ; join(Ts, v, Expr) ).

% The same function as a product of maxterms (or true)
function_pos(Vars, Mask, Expr) :-
    findall(Env, env(Vars, Env), Rows),
    findall(T, ( nth0(I, Rows, Env), Mask /\ (1 << I) =:= 0,
                 maplist([V-B, L]>>(B == true -> L = ~V ; L = V), Env, Ls),
                 join(Ls, v, T) ),
            Ts),
    (   Ts == [] -> Expr = true ; join(Ts, &, Expr) ).

join([X], _, X) :- !.
join([X|Xs], Op, T) :- join(Xs, Op, T0), T =.. [Op, X, T0].

% An OR of ANDs of literals, or a constant
sum_of_products(true) :- !.
sum_of_products(false) :- !.
sum_of_products(X v Y) :- !, product(X), sum_of_products(Y).
sum_of_products(X) :- product(X).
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

% Random expression over a..e with every operator, ASCII and Unicode
mixed_expr(0, Var) :- !, random_member(Var, [a, b, c, d, e]).
mixed_expr(D, E) :-
    D1 is D - 1,
    random_member(Op, [and, or, not, impl, iff, leaf, uand, unot]),
    (   Op == leaf -> random_member(E, [a, b, c, d, e, true, false])
    ;   Op == not  -> mixed_expr(D1, X), E = ~X
    ;   Op == unot -> mixed_expr(D1, X), E = '¬'(X)
    ;   mixed_expr(D1, X), mixed_expr(D1, Y),
        op_term(Op, X, Y, E)
    ).

op_term(and, X, Y, X & Y).
op_term(or, X, Y, X v Y).
op_term(impl, X, Y, X ==> Y).
op_term(iff, X, Y, X <=> Y).
op_term(uand, X, Y, '∧'(X, Y)).

% K function numbers over N variables, seeded
sample_masks(N, K, Seed, Masks) :-
    set_random(seed(Seed)),
    Top is (1 << (1 << N)) - 1,
    length(Masks, K),
    maplist(random_between(0, Top), Masks).
