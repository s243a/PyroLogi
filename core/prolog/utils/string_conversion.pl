% string_conversion.pl - String conversion utilities for Boolean expressions
% Author: John Creighton (extracted from boolean_logic.pl)
% Date: May 26, 2025

:- encoding(utf8).

:- module(string_conversion, [
    % Main string conversion predicates
    expr_to_string/2,
    expr_to_string_with_prec/3,
    enhanced_term_string/2,
    
    % Helper predicates
    format_binary_op/6,
    term_to_string_safe/2
]).

% Import required modules
:- use_module('../boolean_operators').

% ----------------------
% String Representation With Proper Spacing - UPDATED for ==> and Unicode arrows
% ----------------------

% Main entry point for converting expressions to strings with proper spacing
expr_to_string(Expr, String) :-
    expr_to_string_with_prec(Expr, 0, String).

% Handle different operators with precedence
expr_to_string_with_prec(X, _, String) :- 
    atomic(X), !,
    atom_string(X, String).

% Negation
expr_to_string_with_prec(~X, _ParentPrec, String) :- !,
    expr_to_string_with_prec(X, 300, XString),
    string_concat("~ ", XString, String).

% Conjunction
expr_to_string_with_prec(X & Y, ParentPrec, String) :- !,
    expr_to_string_with_prec(X, 400, XString),
    expr_to_string_with_prec(Y, 400, YString),
    format_binary_op(XString, " & ", YString, 400, ParentPrec, String).

% Disjunction
expr_to_string_with_prec(X v Y, ParentPrec, String) :- !,
    expr_to_string_with_prec(X, 500, XString),
    expr_to_string_with_prec(Y, 500, YString),
    format_binary_op(XString, " v ", YString, 500, ParentPrec, String).

% Implication - UPDATED to use ==>
expr_to_string_with_prec(X ==> Y, ParentPrec, String) :- !,
    expr_to_string_with_prec(X, 600, XString),
    expr_to_string_with_prec(Y, 600, YString),
    format_binary_op(XString, " ==> ", YString, 600, ParentPrec, String).

% Equivalence
expr_to_string_with_prec(X <=> Y, ParentPrec, String) :- !,
    expr_to_string_with_prec(X, 650, XString),
    expr_to_string_with_prec(Y, 650, YString),
    format_binary_op(XString, " <=> ", YString, 650, ParentPrec, String).

% Unicode versions
expr_to_string_with_prec(¬X, _ParentPrec, String) :- !,
    expr_to_string_with_prec(X, 300, XString),
    string_concat("¬ ", XString, String).

expr_to_string_with_prec(X ∧ Y, ParentPrec, String) :- !,
    expr_to_string_with_prec(X, 400, XString),
    expr_to_string_with_prec(Y, 400, YString),
    format_binary_op(XString, " ∧ ", YString, 400, ParentPrec, String).

expr_to_string_with_prec(X ∨ Y, ParentPrec, String) :- !,
    expr_to_string_with_prec(X, 500, XString),
    expr_to_string_with_prec(Y, 500, YString),
    format_binary_op(XString, " ∨ ", YString, 500, ParentPrec, String).

% Unicode arrow for implication - ADDED
expr_to_string_with_prec(X → Y, ParentPrec, String) :- !,
    expr_to_string_with_prec(X, 600, XString),
    expr_to_string_with_prec(Y, 600, YString),
    format_binary_op(XString, " → ", YString, 600, ParentPrec, String).

% Unicode double arrow for equivalence - ADDED
expr_to_string_with_prec(X ↔ Y, ParentPrec, String) :- !,
    expr_to_string_with_prec(X, 650, XString),
    expr_to_string_with_prec(Y, 650, YString),
    format_binary_op(XString, " ↔ ", YString, 650, ParentPrec, String).

% Helper to format binary operations with parentheses if needed
format_binary_op(Left, Op, Right, CurrentPrec, ParentPrec, Result) :-
    (CurrentPrec < ParentPrec -> 
        % Need parentheses
        string_concat("(", Left, Temp1),
        string_concat(Temp1, Op, Temp2),
        string_concat(Temp2, Right, Temp3),
        string_concat(Temp3, ")", Result)
    ;
        % No parentheses needed
        string_concat(Left, Op, Temp),
        string_concat(Temp, Right, Result)
    ).

% Enhanced term_string conversion for boolean expressions (display purposes only)
enhanced_term_string(Term, String) :-
    (compound(Term) -> 
        % For boolean expressions use our custom formatter
        expr_to_string(Term, String)
    ;
        % For simple terms use standard term_string
        term_string(Term, String)
    ).

% Safe term to string conversion with error handling
term_to_string_safe(Term, String) :-
    catch(
        term_string(Term, String),
        Error,
        (format('Warning: term_string failed for ~w: ~w~n', [Term, Error]),
         String = "conversion_failed")
    ).
