% espresso_cubes.pl - Pure-Prolog Espresso-II style two-level minimizer
%
% The default ("prolog") implementation behind espresso_prolog:minimize/2.
% It works on cubes, so it never enumerates the truth table:
%
%   1. collect the expression's variables (atoms other than true/false),
%      in standard order, the same order the C bridge uses,
%   2. build the ON-set F as a cover of cubes straight from the expression,
%      and the OFF-set R as the complement of F,
%   3. run Espresso's loop: EXPAND each cube to a prime against R,
%      IRREDUNDANT to drop cubes the others cover, REDUCE each cube to the
%      smallest cube that still covers what only it covers, and repeat
%      while the cover gets cheaper (fewer cubes, then fewer literals);
%      when it stops getting cheaper, one LAST_GASP try,
%   4. turn the best cover back into an OR of AND-terms, literals in
%      variable order, the same shape as the C bridge's answer.
%
% A cube is a list with one entry per variable: 1 (the variable), 0 (its
% negation) or 2 (absent). A cover is a list of cubes: their OR.
%
% Like the C program, the answer is a heuristic minimum: always equivalent
% to the input, usually but not always the fewest cubes possible.

:- encoding(utf8).

:- module(espresso_cubes, [
    espresso_cubes_minimize/2,   % espresso_cubes_minimize(+Expr, -Result)
    espresso_cubes_minimize/3,   % espresso_cubes_minimize(+Expr, -Result, +Options)
    expr_cover/3,                % expr_cover(+Expr, +Vars, -Cover)
    cover_complement/3,          % cover_complement(+Cover, +NumVars, -Complement)
    cover_tautology/1,           % cover_tautology(+Cover)
    cover_to_expr/3,             % cover_to_expr(+Cover, +Vars, -Expr)
    cover_cost/2                 % cover_cost(+Cover, -Cubes-Literals)
]).

:- use_module('../boolean_operators.pl').
:- use_module(espresso_pla, [expr_variables/2]).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(pairs)).
:- use_module(library(yall)).   % lambdas here use no outside variables

%% espresso_cubes_minimize(+Expr, -Result)
espresso_cubes_minimize(Expr, Result) :-
    espresso_cubes_minimize(Expr, Result, []).

%% espresso_cubes_minimize(+Expr, -Result, +Options)
%  Options: max_cubes(N) (default 100000), the most cubes any cover built
%  along the way may hold; one that would be larger throws
%  resource_error(espresso_cubes). It bounds the size of covers, not the
%  running time. The limit holds for this call only: the exported cover
%  helpers, called on their own, have none.
espresso_cubes_minimize(Expr, Result, Options) :-
    (   memberchk(max_cubes(Max), Options)
    ->  must_be(positive_integer, Max)
    ;   Max = 100000
    ),
    expr_variables(Expr, Vars),
    length(Vars, N),
    (   catch(b_getval(espresso_cubes_budget, Old), _, fail)
    ->  true
    ;   Old = none
    ),
    b_setval(espresso_cubes_budget, Max),   % undone on failure or error
    expr_cover(Expr, Vars, F0),
    minimize_cover(F0, N, F),
    b_setval(espresso_cubes_budget, Old),
    cover_to_expr(F, Vars, Result).

%% minimize_cover(+OnSet, +NumVars, -Cover)
%  Espresso's main loop on a cover with no don't-cares.
minimize_cover(F0, N, F) :-
    (   F0 == []
    ->  F = []
    ;   cover_complement(F0, N, R),
        (   R == []
        ->  universe(N, U), F = [U]
        ;   expand(F0, R, F1),
            irredundant(F1, F2),
            espresso_loop(F2, R, 25, F)
        )
    ).

espresso_loop(F, _, 0, F) :- !.
espresso_loop(F, R, K, Best) :-
    reduce(F, G0),
    expand(G0, R, G1),
    irredundant(G1, G),
    cover_cost(F, CF),
    cover_cost(G, CG),
    K1 is K - 1,
    (   CG @< CF
    ->  espresso_loop(G, R, K1, Best)
    ;   last_gasp(F, R, H),
        cover_cost(H, CH),
        CH @< CF
    ->  espresso_loop(H, R, K1, Best)
    ;   Best = F
    ).

%% last_gasp(+F, +R, -G)
%  Espresso's LAST_GASP: reduce every cube on its own (against all the
%  others, not one after another), grow each reduced cube towards the
%  other reduced cubes, and offer the new primes to IRREDUNDANT alongside
%  the old ones: the prime the usual EXPAND heuristic picks, and every
%  other prime above the reduced cube (looked for among at most 200 cubes).
%  This gets out of local minima such as cyclic covers.
last_gasp(F, R, G) :-
    findall(C1, ( select(C, F, Others), reduce_cube(C, Others, C1), C1 \== C ),
            Reduced),
    length(F, LF),
    budget(Max),
    foldl(gasp_primes(F, Reduced, R, LF, Max), Reduced, 0-[], _-New0),
    New0 \== [],
    reverse(New0, New),
    append(F, New, F1),
    irredundant(F1, G).

% New primes for one reduced cube, added one at a time so the cover
% never passes the budget
gasp_primes(F, Reduced, R, LF, Max, C1, S0, S) :-
    expand_cube(C1, Reduced, R, P1),
    primes_above(C1, R, 200, Ps),
    foldl(add_new_prime(F, LF, Max), [P1|Ps], S0, S).

add_new_prime(F, LF, Max, P, K0-Acc, K-Acc1) :-
    (   ( memberchk(P, F) ; memberchk(P, Acc) )
    ->  K = K0, Acc1 = Acc
    ;   K is K0 + 1,
        (   Max \== inf, LF + K > Max
        ->  resource_error(espresso_cubes)
        ;   true
        ),
        Acc1 = [P|Acc]
    ).

%% cover_cost(+Cover, -Cubes-Literals)
cover_cost(F, NC-NL) :-
    length(F, NC),
    foldl([C, A0, A]>>(cube_literals(C, L), A is A0 + L), F, 0, NL).

cube_literals(C, L) :-
    foldl([X, A0, A]>>(X == 2 -> A = A0 ; A is A0 + 1), C, 0, L).

% ----------------------------------------------------------------------
% Expression to cover
% ----------------------------------------------------------------------

%% expr_cover(+Expr, +Vars, -Cover)
%  The ON-set of Expr over Vars as a cover with no cube inside another.
expr_cover(Expr, Vars, Cover) :-
    length(Vars, N),
    length(Idx, N),
    foldl([I, I0, I1]>>(I = I0, I1 is I0 + 1), Idx, 1, _),
    pairs_keys_values(Pairs, Vars, Idx),
    cov(Expr, true, Pairs, N, Cover).

% cov(+Expr, +Polarity, +VarIndex, +N, -Cover)
% Polarity false gives the cover of ~Expr (negation pushed inward).
cov(X, _, _, _, _) :- var(X), !, instantiation_error(X).
cov(true, P, _, N, C) :- !, const_cover(P, N, C).
cov(false, P, _, N, C) :- !, negate(P, NP), const_cover(NP, N, C).
cov(X, P, Ix, N, [Cube]) :- atom(X), !,
    memberchk(X-I, Ix),
    (P == true -> B = 1 ; B = 0),
    literal_cube(N, I, B, Cube).
cov(~X, P, Ix, N, C) :- !, negate(P, NP), cov(X, NP, Ix, N, C).
cov('¬'(X), P, Ix, N, C) :- !, negate(P, NP), cov(X, NP, Ix, N, C).
cov(X & Y, P, Ix, N, C) :- !, cov_and_or(P, X, Y, Ix, N, C).
cov('∧'(X, Y), P, Ix, N, C) :- !, cov_and_or(P, X, Y, Ix, N, C).
cov(X v Y, P, Ix, N, C) :- !, negate(P, NP), cov_and_or(NP, ~X, ~Y, Ix, N, C).
cov('∨'(X, Y), P, Ix, N, C) :- !, cov(X v Y, P, Ix, N, C).
cov(X ==> Y, P, Ix, N, C) :- !, cov(~X v Y, P, Ix, N, C).
cov('→'(X, Y), P, Ix, N, C) :- !, cov(~X v Y, P, Ix, N, C).
cov(X <=> Y, P, Ix, N, C) :- !, cov((X & Y) v (~X & ~Y), P, Ix, N, C).
cov('↔'(X, Y), P, Ix, N, C) :- !, cov(X <=> Y, P, Ix, N, C).
cov(X, _, _, _, _) :- domain_error(boolean_expression, X).

% X & Y with polarity true is a product of covers; with polarity false it
% is ~X v ~Y, a union. (X v Y is handled as ~(~X & ~Y).)
cov_and_or(true, X, Y, Ix, N, C) :-
    cov(X, true, Ix, N, CX),
    cov(Y, true, Ix, N, CY),
    cover_product(CX, CY, C).
cov_and_or(false, X, Y, Ix, N, C) :-
    cov(X, false, Ix, N, CX),
    cov(Y, false, Ix, N, CY),
    length(CX, LX), length(CY, LY),
    budget_check_count(LX + LY),
    append(CX, CY, C0),
    scc(C0, C).

negate(true, false).
negate(false, true).

const_cover(true, N, [U]) :- universe(N, U).
const_cover(false, _, []).

universe(N, U) :- length(U, N), maplist(=(2), U).

literal_cube(N, I, B, Cube) :-
    length(Cube, N),
    numlist(1, N, Js),
    maplist(literal_bit(I, B), Js, Cube).

literal_bit(I, B, J, X) :- ( J =:= I -> X = B ; X = 2 ).

% Checked cube by cube, so an oversized product is never built
cover_product(A, B, C) :-
    budget(Max),
    foldl(product_row(B, Max), A, 0-[], _-C0),
    scc(C0, C).

product_row(B, Max, CA, S0, S) :-
    foldl(product_cell(CA, Max), B, S0, S).

product_cell(CA, Max, CB, K0-Acc, K-Acc1) :-
    (   cube_and(CA, CB, X)
    ->  K is K0 + 1,
        (   K > Max -> resource_error(espresso_cubes) ; true ),
        Acc1 = [X|Acc]
    ;   K = K0, Acc1 = Acc
    ).

% The current call's limit, or inf when the helpers are called on their own
budget(Max) :-
    (   catch(b_getval(espresso_cubes_budget, Max0), _, fail), integer(Max0)
    ->  Max = Max0
    ;   Max = inf
    ).

budget_check_count(Expr) :-
    budget(Max),
    (   Max \== inf, Expr > Max
    ->  resource_error(espresso_cubes)
    ;   true
    ).

% ----------------------------------------------------------------------
% Cube operations
% ----------------------------------------------------------------------

%% cube_and(+A, +B, -C) is semidet.  Fails if A and B are disjoint.
cube_and([], [], []).
cube_and([X|Xs], [Y|Ys], [Z|Zs]) :-
    bit_and(X, Y, Z),
    cube_and(Xs, Ys, Zs).

bit_and(2, Y, Y) :- !.
bit_and(X, 2, X) :- !.
bit_and(X, X, X).

cubes_meet(A, B) :- cube_and(A, B, _), !.

%% cube_contains(+A, +B): every point of B is in A.
cube_contains([], []).
cube_contains([X|Xs], [Y|Ys]) :-
    ( X == 2 -> true ; X == Y ),
    cube_contains(Xs, Ys).

% Single-cube containment: drop duplicates and cubes inside another.
scc(F0, F) :-
    sort(F0, F1),
    map_list_to_pairs(cube_literals, F1, P0),
    keysort(P0, P1),
    pairs_values(P1, F2),           % biggest cubes first
    scc_(F2, [], F3),
    reverse(F3, F).

scc_([], Acc, Acc).
scc_([C|Cs], Acc, F) :-
    (   member(D, Acc), cube_contains(D, C)
    ->  scc_(Cs, Acc, F)
    ;   scc_(Cs, [C|Acc], F)
    ).

% Cofactor of F with respect to cube C: the cubes meeting C, with C's
% fixed positions freed.
cofactor(F, C, G) :-
    foldl(cofactor_cube(C), F, [], G0),
    reverse(G0, G).

cofactor_cube(C, D, Acc, [E|Acc]) :-
    cube_and(C, D, _), !,
    maplist([X, Y, Z]>>(X == 2 -> Z = Y ; Z = 2), C, D, E).
cofactor_cube(_, _, Acc, Acc).

% Cofactor on one variable (position J set to B).
cofactor_var(F, J, B, G) :-
    foldl(cofactor_var_cube(J, B), F, [], G0),
    reverse(G0, G).

cofactor_var_cube(J, B, D, Acc, Acc1) :-
    nth1(J, D, X),
    (   X == 2
    ->  Acc1 = [D|Acc]
    ;   X == B
    ->  set_nth1(J, D, 2, E), Acc1 = [E|Acc]
    ;   Acc1 = Acc
    ).

set_bit(J, B, C, D) :- set_nth1(J, C, B, D).

in_list(L, X) :- memberchk(X, L).

meet(C, D, E) :- cube_and(D, C, E).

relatively_essential(F, C) :-
    select(C, F, Rest), !,
    \+ cover_covers(Rest, C).

set_nth1(1, [_|Xs], V, [V|Xs]) :- !.
set_nth1(I, [X|Xs], V, [X|Ys]) :- I1 is I - 1, set_nth1(I1, Xs, V, Ys).

% Pick the splitting variable: the most binate one (appears both ways,
% most often), else the most used one. Fails if every column is free.
split_var(F, J) :-
    F = [C|_], length(C, N),
    numlist(1, N, Js),
    findall(Score-J0,
            ( member(J0, Js),
              column_counts(F, J0, N0, N1),
              N0 + N1 > 0,
              ( N0 > 0, N1 > 0 -> Bin = 1 ; Bin = 0 ),
              Score = s(Bin, N0+N1) ),
            Scored),
    Scored \== [],
    max_member(_-J, Scored).

column_counts(F, J, N0, N1) :-
    foldl(count_column(J), F, 0-0, N0-N1).

count_column(J, C, A0-B0, A-B) :-
    nth1(J, C, X),
    (   X == 0 -> A is A0 + 1, B = B0
    ;   X == 1 -> A = A0, B is B0 + 1
    ;   A = A0, B = B0
    ).

% ----------------------------------------------------------------------
% Tautology and complement (unate recursive paradigm)
% ----------------------------------------------------------------------

%% cover_tautology(+F): F covers every point.
cover_tautology(F) :-
    (   F == []
    ->  fail
    ;   member(C, F), maplist(==(2), C)
    ->  true
    ;   unate_cover(F)
    ->  fail                        % a unate cover is a tautology only with U
    ;   split_var(F, J),
        cofactor_var(F, J, 1, F1), cover_tautology(F1),
        cofactor_var(F, J, 0, F0), cover_tautology(F0)
    ).

unate_cover(F) :-
    F = [C|_], length(C, N),
    forall(between(1, N, J),
           ( column_counts(F, J, N0, N1), ( N0 =:= 0 ; N1 =:= 0 ) )).

%% cover_covers(+F, +C): every point of cube C is in F.
cover_covers(F, C) :-
    cofactor(F, C, G),
    cover_tautology(G).

%% cover_complement(+F, +N, -R): a cover of the points (over N variables)
%  that F leaves out.
cover_complement(F, N, R) :-
    complement(F, N, R0),
    scc(R0, R).

complement([], N, [U]) :- !, universe(N, U).
complement(F, _, []) :- member(C, F), maplist(==(2), C), !.
complement([C], _, R) :- !, demorgan(C, R).
complement(F, N, R) :-
    split_var(F, J),
    cofactor_var(F, J, 1, F1),
    cofactor_var(F, J, 0, F0),
    complement(F1, N, R1),
    complement(F0, N, R0),
    merge_halves(R1, R0, J, R).

% ~(l1 & l2 & ...) = ~l1 v ~l2 v ...
demorgan(C, R) :-
    cube_literals(C, K),
    budget_check_count(K),
    length(C, N),
    findall(D,
            ( nth1(J, C, X), X \== 2,
              B is 1 - X,
              literal_cube(N, J, B, D) ),
            R).

% x & R1 v ~x & R0, with cubes found in both halves kept free of x.
merge_halves(R1, R0, J, R) :-
    partition(in_list(R0), R1, Both, Only1),
    subtract(R0, Both, Only0),
    maplist(set_bit(J, 1), Only1, L1),
    maplist(set_bit(J, 0), Only0, L0),
    length(Both, LB), length(L1, LL1), length(L0, LL0),
    budget_check_count(LB + LL1 + LL0),
    append([Both, L1, L0], R2),
    scc(R2, R).

% ----------------------------------------------------------------------
% EXPAND
% ----------------------------------------------------------------------

%% expand(+F, +R, -Primes)
%  Grow each cube, biggest first, into a prime implicant that meets no
%  cube of the OFF-set R. Cubes already inside an earlier prime are dropped.
expand(F, R, P) :-
    map_list_to_pairs(cube_literals, F, P0),
    keysort(P0, P1),
    pairs_values(P1, Sorted),
    expand_(Sorted, Sorted, R, [], P0r),
    reverse(P0r, P1r),
    scc(P1r, P).

expand_([], _, _, Acc, Acc).
expand_([C|Cs], All, R, Acc, P) :-
    (   member(D, Acc), cube_contains(D, C)
    ->  expand_(Cs, All, R, Acc, P)
    ;   expand_cube(C, All, R, E),
        expand_(Cs, All, R, [E|Acc], P)
    ).

% Free one literal at a time. Of the literals that can be freed without
% meeting R, free the one whose cube then holds the most cubes of F;
% ties go to the first variable.
expand_cube(C, F, R, E) :-
    findall(Gain-J-C1,
            ( nth1(J, C, X), X \== 2,
              set_nth1(J, C, 2, C1),
              \+ ( member(D, R), cubes_meet(C1, D) ),
              aggregate_all(count, (member(G, F), cube_contains(C1, G)), Gain0),
              Gain is -Gain0 ),
            Cands),
    (   Cands == []
    ->  E = C
    ;   msort(Cands, [_-_-Best|_]),
        expand_cube(Best, F, R, E)
    ).

%% primes_above(+C, +R, +MaxSeen, -Primes)
%  Primes that contain C and meet no cube of R, found by freeing literals
%  in every order, stopping after MaxSeen distinct cubes have been looked at.
primes_above(C, R, Max, Primes) :-
    primes_bfs([C], [C], R, Max, [], Ps0),
    sort(Ps0, Primes).

primes_bfs([], _, _, _, Ps, Ps) :- !.
primes_bfs(_, Seen, _, Max, Ps, Ps) :- length(Seen, L), L >= Max, !.
primes_bfs([C|Queue], Seen, R, Max, Acc, Ps) :-
    findall(C1, ( nth1(J, C, X), X \== 2,
                  set_nth1(J, C, 2, C1),
                  \+ ( member(D, R), cubes_meet(C1, D) ) ),
            Up),
    (   Up == []
    ->  Acc1 = [C|Acc], Queue1 = Queue, Seen1 = Seen
    ;   exclude(in_list(Seen), Up, Fresh0),
        sort(Fresh0, Fresh),
        append(Queue, Fresh, Queue1),
        append(Seen, Fresh, Seen1),
        Acc1 = Acc
    ),
    primes_bfs(Queue1, Seen1, R, Max, Acc1, Ps).

% ----------------------------------------------------------------------
% IRREDUNDANT
% ----------------------------------------------------------------------

%% irredundant(+F, -G)
%  Keep the cubes no other cube set covers (relatively essential), then
%  the fewest of the rest that finish the cover: an exact search when
%  there are few of them, else drop them one at a time, smallest first.
irredundant(F, G) :-
    partition(relatively_essential(F), F, Ess, Red),
    (   Red == []
    ->  G = F
    ;   length(Red, NR),
        (   NR =< 12
        ->  smallest_completion(Ess, Red, Keep)
        ;   greedy_completion(Ess, Red, Keep)
        ),
        append(Ess, Keep, Kept),
        include(in_list(Kept), F, G)
    ).

covers_all(Cover, Cubes) :-
    forall(member(C, Cubes), cover_covers(Cover, C)).

% Fewest cubes first, then fewest literals.
smallest_completion(Ess, Red, Keep) :-
    length(Red, NR),
    between(0, NR, K),
    findall(L-S,
            ( length(S, K), subseq_of(Red, S),
              append(Ess, S, Cover),
              covers_all(Cover, Red),
              cover_cost(S, _-L) ),
            Found),
    Found \== [], !,
    keysort(Found, [_-Keep|_]).

subseq_of(_, []) :- !.
subseq_of([X|Xs], [X|Ys]) :- subseq_of(Xs, Ys).
subseq_of([_|Xs], Ys) :- Ys = [_|_], subseq_of(Xs, Ys).

greedy_completion(Ess, Red, Keep) :-
    map_list_to_pairs(cube_literals, Red, P0),
    keysort(P0, P1),
    reverse(P1, P2),                % smallest cubes tried first
    pairs_values(P2, Order),
    greedy_drop(Order, Ess, Red, Keep).

greedy_drop([], _, Keep, Keep).
greedy_drop([C|Cs], Ess, Cur, Keep) :-
    select(C, Cur, Rest),
    append(Ess, Rest, Others),
    (   cover_covers(Others, C)
    ->  greedy_drop(Cs, Ess, Rest, Keep)
    ;   greedy_drop(Cs, Ess, Cur, Keep)
    ).

% ----------------------------------------------------------------------
% REDUCE
% ----------------------------------------------------------------------

%% reduce(+F, -G)
%  Shrink each cube, biggest first, to the smallest cube holding the
%  points no other cube covers. A cube with no such points is dropped.
reduce(F, G) :-
    map_list_to_pairs(cube_literals, F, P0),
    keysort(P0, P1),
    pairs_values(P1, Order),
    reduce_(Order, Order, G).

reduce_([], Cur, Cur).
reduce_([C|Cs], Cur, G) :-
    selectchk(C, Cur, Others),
    (   reduce_cube(C, Others, C1)
    ->  replace_first(C, Cur, C1, Cur1)
    ;   Cur1 = Others
    ),
    reduce_(Cs, Cur1, G).

reduce_cube(C, Others, C1) :-
    length(C, N),
    cofactor(Others, C, G),
    complement(G, N, Uncovered0),
    convlist(meet(C), Uncovered0, Uncovered),
    Uncovered \== [],
    supercube(Uncovered, C1).

supercube([C|Cs], S) :- foldl(super2, Cs, C, S).

super2(A, B, S) :- maplist([X, Y, Z]>>(X == Y -> Z = X ; Z = 2), A, B, S).

replace_first(Old, [Old|Xs], New, [New|Xs]) :- !.
replace_first(Old, [X|Xs], New, [X|Ys]) :- replace_first(Old, Xs, New, Ys).

% ----------------------------------------------------------------------
% Cover to expression
% ----------------------------------------------------------------------

%% cover_to_expr(+Cover, +Vars, -Expr)
%  An OR of AND-terms, literals in variable order, cubes with fewer
%  literals first (then in a fixed order, so equal covers read the same);
%  false for an empty cover, true for the universe.
cover_to_expr([], _, false) :- !.
cover_to_expr(F, Vars, Expr) :-
    map_list_to_pairs([C, L-C]>>cube_literals(C, L), F, P0),
    msort(P0, P1),
    pairs_values(P1, Sorted),
    maplist(cube_term(Vars), Sorted, Terms),
    (   memberchk(true, Terms)
    ->  Expr = true
    ;   join(Terms, v, Expr)
    ).

cube_term(Vars, Cube, Term) :-
    foldl([B, V, A0, A]>>( B == 1 -> A = [V|A0]
                         ; B == 0 -> A = [~V|A0]
                         ; A = A0 ),
          Cube, Vars, [], Rev),
    reverse(Rev, Lits),
    (   Lits == []
    ->  Term = true
    ;   join(Lits, &, Term)
    ).

join([X], _, X) :- !.
join([X|Xs], Op, T) :- join(Xs, Op, T0), T =.. [Op, X, T0].
