% simplification_rules.pl - Core Boolean simplification rules
% Author: John Creighton (extracted from boolean_logic.pl)
% Date: May 26, 2025

:- encoding(utf8).

:- module(simplification_rules, [
    simplify_once/2,
    expr_size/2,
    % Export any other rules that might be needed
    special_pattern/2
]).

% Import boolean operators
:- use_module('../../boolean_operators').

% ----------------------
% Single-Step Simplification Rules
% ----------------------

% The simplify_once/2 predicate contains all the core simplification rules
% This runs one round of simplification rules

% 1. COMPLEMENTARY LITERALS (These must come first)
simplify_once(X v ~X, true) :- !.
simplify_once(~X v X, true) :- !.
simplify_once(X & ~X, false) :- !.
simplify_once(~X & X, false) :- !.

% 2. LOGICAL TRUTHS WITH COMPLEMENTARY LITERALS
simplify_once(X & (Y v ~Y), X) :- !.
simplify_once(X & (~Y v Y), X) :- !.
simplify_once((Y v ~Y) & X, X) :- !.
simplify_once((~Y v Y) & X, X) :- !.

% 3. COMPLEMENTARY LITERALS PATTERNS
simplify_once((X & Y) v (X & ~Y), X) :- !.
simplify_once((X & ~Y) v (X & Y), X) :- !.
simplify_once((X & Y & Z) v (X & Y & ~Z), X & Y) :- !.
simplify_once((X & Y & ~Z) v (X & Y & Z), X & Y) :- !.

% 4. IDENTITY LAWS
simplify_once(X1 & true, X1) :- !.
simplify_once(true & X2, X2) :- !.
simplify_once(X3 v false, X3) :- !.
simplify_once(false v X4, X4) :- !.

% 5. DOMINATION LAWS
simplify_once(_ & false, false) :- !.
simplify_once(false & _, false) :- !.
simplify_once(_ v true, true) :- !.
simplify_once(true v _, true) :- !.

% 6. IDEMPOTENT LAWS
simplify_once(X & X, X) :- !.
simplify_once(X v X, X) :- !.

% 7. DOUBLE NEGATION LAW
simplify_once(~(~X), X) :- !.

% 8. DE MORGAN'S LAWS
simplify_once(~(X & Y), ~X v ~Y) :- !.
simplify_once(~(X v Y), ~X & ~Y) :- !.

% 9. ABSORPTION LAWS
simplify_once(X & (X v _), X) :- !.
simplify_once((X v _) & X, X) :- !.
simplify_once(X v (X & _), X) :- !.
simplify_once((X & _) v X, X) :- !.

% 10. DISTRIBUTIVE LAWS
simplify_once(X & (Y v Z), (X & Y) v (X & Z)) :- !.
simplify_once((X v Y) & Z, (X & Z) v (Y & Z)) :- !.

% 11. FACTORING RULES
simplify_once((X & Y) v (X & Z), X & (Y v Z)) :- !.
simplify_once((Y & X) v (Z & X), (Y v Z) & X) :- !.

% 12. IMPLICATION LAWS
simplify_once(X ==> Y, ~X v Y) :- !.
simplify_once(X <=> Y, (X ==> Y) & (Y ==> X)) :- !.
simplify_once(X → Y, ~X v Y) :- !.
simplify_once(X ↔ Y, (X → Y) & (Y → X)) :- !.

% 13. RECURSIVE APPLICATION
simplify_once(~X, ~X1) :- !,
    simplify_once(X, X1).
simplify_once(X & Y, X1 & Y1) :- !,
    simplify_once(X, X1),
    simplify_once(Y, Y1).
simplify_once(X v Y, X1 v Y1) :- !,
    simplify_once(X, X1),
    simplify_once(Y, Y1).
simplify_once(X ==> Y, X1 ==> Y1) :- !,
    simplify_once(X, X1),
    simplify_once(Y, Y1).
simplify_once(X <=> Y, X1 <=> Y1) :- !,
    simplify_once(X, X1),
    simplify_once(Y, Y1).
simplify_once(X → Y, X1 → Y1) :- !,
    simplify_once(X, X1),
    simplify_once(Y, Y1).
simplify_once(X ↔ Y, X1 ↔ Y1) :- !,
    simplify_once(X, X1),
    simplify_once(Y, Y1).

% 14. UNICODE ALIASES
simplify_once(¬X, Result) :- !, simplify_once(~X, Result).
simplify_once(X ∧ Y, Result) :- !, simplify_once(X & Y, Result).
simplify_once(X ∨ Y, Result) :- !, simplify_once(X v Y, Result).

% 15. BASE CASE
simplify_once(X, X).

% ----------------------
% Expression Size Calculation
% ----------------------

% Calculate the size of an expression
expr_size(X, 1) :- atomic(X), !.
expr_size(~X, Size) :- !,
    expr_size(X, XSize),
    Size is XSize + 1.
expr_size(X & Y, Size) :- !,
    expr_size(X, XSize),
    expr_size(Y, YSize),
    Size is XSize + YSize + 1.
expr_size(X v Y, Size) :- !,
    expr_size(X, XSize),
    expr_size(Y, YSize),
    Size is XSize + YSize + 1.
expr_size(X ==> Y, Size) :- !,
    expr_size(X, XSize),
    expr_size(Y, YSize),
    Size is XSize + YSize + 1.
expr_size(X <=> Y, Size) :- !,
    expr_size(X, XSize),
    expr_size(Y, YSize),
    Size is XSize + YSize + 1.
expr_size(X → Y, Size) :- !,
    expr_size(X, XSize),
    expr_size(Y, YSize),
    Size is XSize + YSize + 1.
expr_size(X ↔ Y, Size) :- !,
    expr_size(X, XSize),
    expr_size(Y, YSize),
    Size is XSize + YSize + 1.

% ----------------------
% Special Pattern Functions
% ----------------------

% Special pattern 1: (a & b) v (a & c) -> a & (b v c)
special_pattern((A & B) v (A & C), A & (B v C)) :- !.

% Special pattern 2: (a & b) v (a & ~b) -> a
special_pattern((A & B) v (A & ~B), A) :- !.
special_pattern((A & ~B) v (A & B), A) :- !.

% Special pattern 3: (a & b & c) v (a & b & ~c) -> a & b
special_pattern((A & B & C) v (A & B & ~C), A & B) :- !.
special_pattern((A & B & ~C) v (A & B & C), A & B) :- !.

% Special pattern 4: (a & b) v (a & c) v (d & b) v (d & c) -> (a v d) & (b v c)
special_pattern((A & B) v (A & C) v (D & B) v (D & C), (A v D) & (B v C)) :- !.

% Special pattern 5: Complex factoring
special_pattern((A & B & C) v (A & B & D) v (A & E & C) v (A & E & D),
                A & ((B v E) & (C v D))) :- !.

% Special pattern for logical truths
special_pattern(X & (Y v ~Y), X) :- !.
special_pattern(X & (~Y v Y), X) :- !.
special_pattern((Y v ~Y) & X, X) :- !.
special_pattern((~Y v Y) & X, X) :- !.
