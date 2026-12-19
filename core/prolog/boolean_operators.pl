% boolean_operators.pl - Module for Boolean logic operators and basic operations
% Author: Claude (originally by John Creighton)
% Date: May 17, 2025
%
% This module centralizes all Boolean operator definitions and basic operations
% on Boolean expressions, including decomposition and composition.

:- encoding(utf8).

:- module(boolean_operators, [
    % Export operator declarations
    op(300, fy, ~),
    op(400, xfy, &),
    op(500, xfy, 'v'),
    op(600, xfy, ==>),
    op(650, xfy, <=>),
    op(300, fy, '¬'),
    op(400, xfy, '∧'),
    op(500, xfy, '∨'),
    op(600, xfy, '→'),
    op(650, xfy, '↔'),
    
    % Export operator predicates
    (~)/1,
    (&)/2,
    ('v')/2,
    (==>)/2,
    (<=>)/2,
    ('¬')/1,
    ('∧')/2,
    ('∨')/2,
    ('→')/2,
    ('↔')/2,
    
    % Export operations on expressions
    or_terms/2,
    compose_or/2,
    and_terms/2,
    compose_and/2,
    extract_literals/2,
    sort_expression/2,
    is_literal/1,
    is_conjunction/1,
    is_disjunction/1,
    is_negation/1,
    is_implication/1,
    is_equivalence/1,
    
    % Export variable extraction predicates
    extract_variables/2,
    extract_all_variables/2,
    expression_complexity/2,
    expression_complexity/3,
    expression_complexity_varargs/1,
    % Export basic distribution operations
    distribute_and/3
]).

% Define operators 
:- op(300, fy, ~).        % Negation
:- op(400, xfy, &).       % Conjunction
:- op(500, xfy, 'v').     % Disjunction
:- op(600, xfy, ==>).     % Implication
:- op(650, xfy, <=>).     % Equivalence

% Define Unicode aliases
:- op(300, fy, '¬').      % Unicode negation
:- op(400, xfy, '∧').     % Unicode conjunction
:- op(500, xfy, '∨').     % Unicode disjunction
:- op(600, xfy, '→').     % Unicode implication arrow
:- op(650, xfy, '↔').     % Unicode equivalence arrow

% Define predicate versions of the operators
% Fixed to avoid singleton variable warnings
% By using Prolog's call-through syntax

% ASCII operators
~(X) :- call(~X).
&(X, Y) :- call(X & Y).
'v'(X, Y) :- call(X v Y).
==>(X, Y) :- call(X ==> Y).
<=>(X, Y) :- call(X <=> Y).

% Unicode operators
'¬'(X) :- call(¬X).
'∧'(X, Y) :- call(X ∧ Y).
'∨'(X, Y) :- call(X ∨ Y).
'→'(X, Y) :- call(X → Y).
'↔'(X, Y) :- call(X ↔ Y).

% ----------------------
% Expression Decomposition and Composition Operations
% ----------------------

% Decompose an OR expression into a list of terms
or_terms(X v Y, [X|Rest]) :- !,
    or_terms(Y, Rest).
or_terms(Term, [Term]).

% Compose an OR expression from a list of terms
compose_or([X], X) :- !.
compose_or([X|Xs], X v Result) :-
    compose_or(Xs, Result).
compose_or([], false).  % Empty OR is false

% Decompose an AND expression into a list of terms
and_terms(X & Y, [X|Rest]) :- !,
    and_terms(Y, Rest).
and_terms(Term, [Term]).

% Compose an AND expression from a list of terms
compose_and([X], X) :- !.
compose_and([X|Xs], X & Result) :-
    compose_and(Xs, Result).
compose_and([], true).  % Empty AND is true

% Extract all literals from a term (with support for both operators & and ∧)
extract_literals(Term, Literals) :-
    (Term = (X & Y) ->
        extract_literals(X, XLiterals),
        extract_literals(Y, YLiterals),
        append(XLiterals, YLiterals, Literals), !
    ; Term = (X ∧ Y) ->  % Unicode version
        extract_literals(X, XLiterals),
        extract_literals(Y, YLiterals),
        append(XLiterals, YLiterals, Literals), !
    ;
        % Base case: a literal (variable, negated variable, or constant)
        Literals = [Term], !
    ).

% ----------------------
% Expression Type Checkers
% ----------------------

% Check if expression is a literal (atom or negated atom)
is_literal(X) :-
    atomic(X), !.
is_literal(~X) :-
    atomic(X), !.
is_literal(¬X) :-   % Unicode version
    atomic(X), !.

% Check if expression is a conjunction
is_conjunction(_X & _Y) :- !.
is_conjunction(_X ∧ _Y) :- !.  % Unicode version

% Check if expression is a disjunction
is_disjunction(_X v _Y) :- !.
is_disjunction(_X ∨ _Y) :- !.  % Unicode version

% Check if expression is a negation
is_negation(~_X) :- !.
is_negation(¬_X) :- !.  % Unicode version

% Check if expression is an implication
is_implication(_X ==> _Y) :- !.
is_implication(_X → _Y) :- !.  % Unicode version

% Check if expression is an equivalence
is_equivalence(_X <=> _Y) :- !.
is_equivalence(_X ↔ _Y) :- !.  % Unicode version

% ----------------------
% Variable Extraction Functions
% ----------------------

% Extract all variables from a list of expressions
extract_all_variables(Expressions, UniqueVars) :-
    % Collect variables from all expressions
    extract_variables_from_list(Expressions, [], AllVars),
    % Remove duplicates and sort
    sort(AllVars, UniqueVars).

% Extract variables from a list of expressions
extract_variables_from_list([], Vars, Vars).
extract_variables_from_list([Expr|Rest], Acc, Vars) :-
    extract_variables(Expr, ExprVars),
    append(Acc, ExprVars, NewAcc),
    extract_variables_from_list(Rest, NewAcc, Vars).

% Extract variables from a single expression
extract_variables(Expr, Variables) :-
    extract_variables(Expr, [], Variables).

% Implementation of variable extraction
extract_variables(Expr, Acc, Variables) :-
    % Handle atomic expressions (variables or constants)
    atomic(Expr) ->
        (memberchk(Expr, [true, false]) ->
            % Constants are not variables
            Variables = Acc
        ;
            % Atomic expression is a variable
            (memberchk(Expr, Acc) ->
                Variables = Acc
            ;
                Variables = [Expr|Acc]
            )
        )
    ;
    
    % Handle negation
    Expr = ~SubExpr ->
        extract_variables(SubExpr, Acc, Variables)
    ;
    Expr = ¬SubExpr ->  % Unicode version
        extract_variables(SubExpr, Acc, Variables)
    ;
    
    % Handle binary operators (AND, OR, etc.)
    Expr =.. [Op, Left, Right],
    memberchk(Op, ['&', 'v', '∧', '∨', '==>', '<=>', '→', '↔']) ->
        extract_variables(Left, Acc, LeftVars),
        extract_variables(Right, LeftVars, Variables)
    ;
    
    % Default case
    Variables = Acc.

% ---------------------------------------------------------
% Enhanced Expression Complexity Analysis
% ---------------------------------------------------------

% Helper to flatten nested lists
flatten_args([], []).
flatten_args([H|T], Flattened) :-
    (is_list(H) ->
        flatten_args(H, FlatH),
        flatten_args(T, FlatT),
        append(FlatH, FlatT, Flattened)
    ;
        flatten_args(T, FlatT),
        Flattened = [H|FlatT]
    ).


% Helper for varargs implementation
expression_complexity_varargs(ArgsAndResult) :-
    ArgsAndResult =.. [expression_complexity|Args],
    append(Exprs, [NumVars], Args),
    flatten_args(Exprs, FlatExprs),
    extract_all_variables(FlatExprs, Variables),
    length(Variables, NumVars).

expression_complexity(Expr1, NumVars) :-
    expression_complexity_varargs(expression_complexity(Expr1, NumVars)).
    

% Two expressions convenience wrapper
expression_complexity(Expr1, Expr2, NumVars) :-
    expression_complexity_varargs(expression_complexity(Expr1, Expr2, NumVars)).
% ----------------------
% Additional Helper Functions
% ----------------------

% Sort the terms within a boolean expression for canonical representation
sort_expression(Expr, SortedExpr) :-
    (is_conjunction(Expr) ->
        % Sort the literals within a conjunction
        and_terms(Expr, Terms),
        sort(Terms, SortedTerms),
        compose_and(SortedTerms, SortedExpr), !
    ; is_disjunction(Expr) ->
        % Sort the terms within a disjunction
        or_terms(Expr, Terms),
        sort(Terms, SortedTerms),
        compose_or(SortedTerms, SortedExpr), !
    ; is_negation(Expr) ->
        % For negation, sort the inner expression
        Expr = ~InnerExpr,
        sort_expression(InnerExpr, SortedInner),
        SortedExpr = ~SortedInner, !
    ; is_implication(Expr) ->
        % For implication, sort both sides
        Expr = (Left ==> Right),
        sort_expression(Left, SortedLeft),
        sort_expression(Right, SortedRight),
        SortedExpr = (SortedLeft ==> SortedRight), !
    ; is_equivalence(Expr) ->
        % For equivalence, sort both sides
        Expr = (Left <=> Right),
        sort_expression(Left, SortedLeft),
        sort_expression(Right, SortedRight),
        SortedExpr = (SortedLeft <=> SortedRight), !
    ;
        % Default case: leave as is (literals and constants)
        SortedExpr = Expr
    ).

% Distribute AND over OR expressions (helper for exported function)
distribute_and(X, Y, Result) :-
    % Handle special cases
    X = false -> Result = false, !;
    Y = false -> Result = false, !;
    X = true -> Result = Y, !;
    Y = true -> Result = X, !;
    
    % Distribute X over the terms of Y if Y is an OR
    Y = (Y1 v Y2) ->
        distribute_and(X, Y1, Dist1),
        distribute_and(X, Y2, Dist2),
        Result = (Dist1 v Dist2), !
    ;
    
    % Distribute Y over the terms of X if X is an OR
    X = (X1 v X2) ->
        distribute_and(X1, Y, Dist1),
        distribute_and(X2, Y, Dist2),
        Result = (Dist1 v Dist2), !
    ;
    
    % Base case: both X and Y are atoms or conjunctions
    Result = (X & Y).