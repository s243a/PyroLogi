% expression_conversion.pl - Expression conversion utilities
% Author: John Creighton (extracted from boolean_logic.pl)
% Date: May 26, 2025

:- encoding(utf8).

:- module(expression_conversion, [
    % Main conversion predicates
    to_standard/2,
    to_unicode/2,
    convert_operators/3,
    
    % Simple string conversion utilities (for fallback/performance)
    expr_to_string_simple/2,
    enhanced_term_string_simple/2,
    term_to_string_simple_safe/2
]).

% Import required modules
:- use_module('../boolean_operators').


% ----------------------
% Expression Conversion Utilities
% ----------------------

% Convert operators in an expression
convert_operators(Expr, Direction, Result) :-
    (atomic(Expr) ->
        Result = Expr
    ; Expr = ~X ->
        convert_operators(X, Direction, ConvX),
        (Direction = ascii_to_unicode ->
            Result = ¬ConvX
        ;
            Result = ~ConvX
        )
    ; Expr = ¬X ->
        convert_operators(X, Direction, ConvX),
        (Direction = unicode_to_ascii ->
            Result = ~ConvX
        ;
            Result = ¬ConvX
        )
    ; Expr = (X & Y) ->
        convert_operators(X, Direction, ConvX),
        convert_operators(Y, Direction, ConvY),
        (Direction = ascii_to_unicode ->
            Result = (ConvX ∧ ConvY)
        ;
            Result = (ConvX & ConvY)
        )
    ; Expr = (X ∧ Y) ->
        convert_operators(X, Direction, ConvX),
        convert_operators(Y, Direction, ConvY),
        (Direction = unicode_to_ascii ->
            Result = (ConvX & ConvY)
        ;
            Result = (ConvX ∧ ConvY)
        )
    ; Expr = (X v Y) ->
        convert_operators(X, Direction, ConvX),
        convert_operators(Y, Direction, ConvY),
        (Direction = ascii_to_unicode ->
            Result = (ConvX ∨ ConvY)
        ;
            Result = (ConvX v ConvY)
        )
    ; Expr = (X ∨ Y) ->
        convert_operators(X, Direction, ConvX),
        convert_operators(Y, Direction, ConvY),
        (Direction = unicode_to_ascii ->
            Result = (ConvX v ConvY)
        ;
            Result = (ConvX ∨ ConvY)
        )
    ; Expr = (X ==> Y) ->
        convert_operators(X, Direction, ConvX),
        convert_operators(Y, Direction, ConvY),
        (Direction = ascii_to_unicode ->
            Result = (ConvX → ConvY)
        ;
            Result = (ConvX ==> ConvY)
        )
    ; Expr = (X → Y) ->
        convert_operators(X, Direction, ConvX),
        convert_operators(Y, Direction, ConvY),
        (Direction = unicode_to_ascii ->
            Result = (ConvX ==> ConvY)
        ;
            Result = (ConvX → ConvY)
        )
    ; Expr = (X <=> Y) ->
        convert_operators(X, Direction, ConvX),
        convert_operators(Y, Direction, ConvY),
        (Direction = ascii_to_unicode ->
            Result = (ConvX ↔ ConvY)
        ;
            Result = (ConvX <=> ConvY)
        )
    ; Expr = (X ↔ Y) ->
        convert_operators(X, Direction, ConvX),
        convert_operators(Y, Direction, ConvY),
        (Direction = unicode_to_ascii ->
            Result = (ConvX <=> ConvY)
        ;
            Result = (ConvX ↔ ConvY)
        )
    ;
        % Unknown structure, leave as-is
        Result = Expr
    ).

% ----------------------
% Alias Translation - UPDATED for ==> and Unicode arrows
% ----------------------

% Convert from Unicode to standard ASCII symbols
to_standard(¬X, ~Y) :- !, to_standard(X, Y).
to_standard(X ∧ Y, A & B) :- !, to_standard(X, A), to_standard(Y, B).
to_standard(X ∨ Y, A v B) :- !, to_standard(X, A), to_standard(Y, B).
to_standard(X → Y, A ==> B) :- !, to_standard(X, A), to_standard(Y, B).
to_standard(X ↔ Y, A <=> B) :- !, to_standard(X, A), to_standard(Y, B).
to_standard(X, X) :- atomic(X), !.  % Base case for atomic expressions
to_standard(~X, ~Y) :- !, to_standard(X, Y).
to_standard(X & Y, A & B) :- !, to_standard(X, A), to_standard(Y, B).
to_standard(X v Y, A v B) :- !, to_standard(X, A), to_standard(Y, B).
to_standard(X ==> Y, A ==> B) :- !, to_standard(X, A), to_standard(Y, B).
to_standard(X <=> Y, A <=> B) :- !, to_standard(X, A), to_standard(Y, B).

% Convert to preferred Unicode symbols for presentation
to_unicode(~X, ¬Y) :- !, to_unicode(X, Y).
to_unicode(X & Y, A ∧ B) :- !, to_unicode(X, A), to_unicode(Y, B).
to_unicode(X v Y, A ∨ B) :- !, to_unicode(X, A), to_unicode(Y, B).
to_unicode(X ==> Y, A → B) :- !, to_unicode(X, A), to_unicode(Y, B).
to_unicode(X <=> Y, A ↔ B) :- !, to_unicode(X, A), to_unicode(Y, B).
to_unicode(X, X) :- atomic(X), !.  % Base case for atomic expressions

% ----------------------
% String Conversion Utilities
% ----------------------

% Convert expression to string representation
% Simple string conversion utilities (lightweight alternatives)
expr_to_string_simple(Expr, String) :-
    enhanced_term_string_simple(Expr, String).

enhanced_term_string_simple(Expr, String) :-
    (atomic(Expr) ->
        atom_string(Expr, String)
    ;
        term_string(Expr, String)
    ).

term_to_string_simple_safe(Term, String) :-
    catch(
        term_string(Term, String),
        Error,
        (format('Warning: term_string failed for ~w: ~w~n', [Term, Error]),
         String = "conversion_failed")
    ).
