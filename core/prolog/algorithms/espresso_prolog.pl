% espresso_prolog.pl - Prolog implementation of the Espresso logic minimization algorithm
% Author: Claude (Updated to use centralized boolean_operators module)
% Date: May 14, 2025 (pure-Prolog minimizer rewritten Dec 2026: espresso_cubes.pl)

% Enable UTF-8 encoding
:- encoding(utf8).

:- module(espresso_prolog, [
    % Main interface
    minimize/2,                    % minimize(+Expr, -Result)
    
    % Configuration
    trace_espresso/1,             % trace_espresso(+Flag)
    set_espresso_implementation/1, % set_espresso_implementation(+Type)
    
    % Testing/Debug (optional exports)
    test_espresso/1,              % test_espresso(+Expr)
    test_all_implementations/1,    % test_all_implementations(+Expr)
    detect_available_implementations/0,
    set_espresso_c_bridge/1        % set_espresso_c_bridge(+ScriptPath)
]).

% Import boolean_operators module for operator definitions and expression operations
:- use_module('../boolean_operators.pl').
:- use_module(espresso_pla, [espresso_minimize/2, espresso_available/0,
                             espresso_c_bridge/1, set_espresso_c_bridge/1]).
:- use_module(espresso_cubes, [espresso_cubes_minimize/2]).

% Make trace flag dynamic so it can be changed
:- dynamic trace_espresso_flag/1.
:- assertz(trace_espresso_flag(false)).

% Allow selection of implementation method
:- dynamic espresso_implementation/1.
:- assertz(espresso_implementation(prolog)). % Default to Prolog implementation

% Enable or disable tracing
trace_espresso(Flag) :-
    retractall(trace_espresso_flag(_)),
    assertz(trace_espresso_flag(Flag)).

% Set implementation type (prolog, c_bridge, batch_bridge)
set_espresso_implementation(Type) :-
    retractall(espresso_implementation(_)),
    assertz(espresso_implementation(Type)),
    (trace_espresso_flag(true) -> 
        format('Espresso implementation set to: ~w~n', [Type])
    ; true).

% Trace predicate for debugging
trace_msg(Message) :-
    trace_espresso_flag(true),
    format('~w~n', [Message]), !.
trace_msg(_).

% Main entry point - select appropriate implementation
minimize(Expr, Result) :-
    espresso_implementation(Type),
    (Type = prolog ->
        minimize_prolog(Expr, Result)
    ; Type = c_bridge ->
        minimize_c_bridge(Expr, Result)
    ; Type = batch_bridge ->
        minimize_batch_bridge(Expr, Result)
    ;
        % Default to Prolog implementation
        minimize_prolog(Expr, Result)
    ).

% Pure-Prolog implementation: Espresso's expand / irredundant / reduce loop
% on cube covers, in espresso_cubes.pl. Same answer shape as the C bridge:
% an OR of AND-terms with literals in variable order, or true / false.
%
% (Until Dec 2026 this was a stub: expand and reduce returned their input,
% irredundant kept half of the "redundant" cubes, and any two cubes with
% opposite literals were read as true, so XOR minimized to true.)
minimize_prolog(Expr, Result) :-
    trace_msg('Starting Espresso minimization (Prolog implementation)'),
    trace_msg(espresso_concat('Input expression: ', Expr)),
    espresso_cubes_minimize(Expr, Result),
    trace_msg(espresso_concat('Result expression: ', Result)).

% ----------------------
% C Bridge Implementation
% ----------------------

% Both bridges run the Berkeley Espresso C program through
% core/bridges/espresso_c_bridge.sh (or espresso_c_bridge.bat on Windows):
% espresso_pla.pl writes the expression's truth table as a PLA file, the
% script runs espresso on it, and the minimized cover is read back.
% They throw an existence_error if espresso can't be found, rather than
% returning the input unchanged.

% C bridge implementation (Linux/Mac; on Windows it uses the .bat script)
minimize_c_bridge(Expr, Result) :-
    trace_msg('Starting Espresso minimization (C bridge implementation)'),
    trace_msg(espresso_concat('Input expression: ', Expr)),
    espresso_minimize(Expr, Result),
    trace_msg(espresso_concat('C bridge result: ', Result)).

% Batch bridge implementation (Windows): same bridge, .bat script
minimize_batch_bridge(Expr, Result) :-
    trace_msg('Starting Espresso minimization (Batch bridge implementation)'),
    minimize_c_bridge(Expr, Result).

% ----------------------
% Helper Predicates
% ----------------------

% Convert string to term and vice versa for tracing (renamed to avoid conflict)
espresso_concat(Prefix, Term) :-
    term_string(Term, TermStr),
    string_concat(Prefix, TermStr, Result),
    Result.

% ----------------------
% Debug and Testing Functions
% ----------------------

% Examples for testing
test_espresso(Expr) :-
    format('Testing Espresso on: ~w~n', [Expr]),
    trace_espresso(true),
    minimize(Expr, Result),
    format('Result: ~w~n', [Result]).

% Try different implementations
test_all_implementations(Expr) :-
    format('Testing all Espresso implementations on: ~w~n', [Expr]),
    trace_espresso(true),
    
    % Test Prolog implementation
    set_espresso_implementation(prolog),
    format('~nProlog implementation:~n'),
    minimize(Expr, Result1),
    format('Result: ~w~n', [Result1]),
    
    % Test C bridge if available
    catch(
        (set_espresso_implementation(c_bridge),
         format('~nC bridge implementation:~n'),
         minimize(Expr, Result2),
         format('Result: ~w~n', [Result2])),
        _,
        format('C bridge not available~n')
    ),
    
    % Test Batch bridge if available
    catch(
        (set_espresso_implementation(batch_bridge),
         format('~nBatch bridge implementation:~n'),
         minimize(Expr, Result3),
         format('Result: ~w~n', [Result3])),
        _,
        format('Batch bridge not available~n')
    ),
    
    % Reset to default
    set_espresso_implementation(prolog).

% Specific Test Cases
test_special_patterns :-
    writeln('Testing special factoring patterns'),
    test_espresso((a & b) v (a & ~b)),
    test_espresso((a & b & c) v (a & b & ~c)),
    test_espresso((a & b) v (a & c) v (d & b) v (d & c)).

% Detect available implementations
detect_available_implementations :-
    writeln('Detecting available Espresso implementations:'),
    writeln('1. Prolog implementation (always available)'),
    
    espresso_c_bridge(Script),
    (   espresso_available, exists_file(Script)
    ->  format('2. C bridge implementation (available: ~w)~n', [Script])
    ;   espresso_available
    ->  format('2. C bridge implementation (not available: no ~w)~n', [Script])
    ;   writeln('2. C bridge implementation (not available: espresso not found)')
    ).

% Some test cases
test_case_1 :- test_espresso((a & b) v (a & ~b)).
test_case_2 :- test_espresso((a & b & c) v (a & b & ~c)).
test_case_3 :- test_espresso((a & b & c) v (a & b & d) v (a & e & c) v (a & e & d)).