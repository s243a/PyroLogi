% test_robust_hybrid.pl - Test the robust hybrid simplifier
% Author: Claude
% Date: May 12, 2025

% Enable UTF-8 encoding
:- encoding(utf8).

% Load the operator module first to ensure operators are available
:- use_module('../../core/prolog/boolean_operators').

% Ensure core modules are loaded
:- ensure_loaded('../../core/prolog/boolean_logic.pl').
:- ensure_loaded('../../core/prolog/robust_fixed_hybrid_simplifier.pl').

% ----------------------
% Test Configuration
% ----------------------

% Initialize the testing environment
setup_test :-
    % Clear any existing memory
    clear_global_memory,
    
    % Configure for testing
    configure_hybrid([
        trace_simplification(true),    % Enable tracing for debugging
        rule_based_first(true),        % Try rule-based first
        espresso_enabled(true),        % Enable Espresso
        min_espresso_vars(3),          % Low threshold for testing
        min_espresso_terms(5),         % Low threshold for testing
        max_memory_entries(100)        % Memory limit
    ]).

% ----------------------
% Main Tests
% ----------------------

% Run all tests
run_all_tests :-
    setup_test,
    
    writeln('======================================================='),
    writeln('          ROBUST HYBRID SIMPLIFIER TESTS               '),
    writeln('======================================================='),
    
    % Test common expressions that shouldn't cause problems
    test_basic_patterns,
    
    % Test expressions known to cause oscillation
    test_oscillation_patterns,
    
    % Test memory system
    test_memory_system,
    
    writeln(''),
    writeln('All tests completed!').

% Test common patterns
test_basic_patterns :-
    writeln(''),
    writeln('Testing Basic Patterns:'),
    writeln('======================='),
    
    % Test pattern 1: Basic factoring
    test_pattern((a & b) v (a & c), 'Basic factoring'),
    
    % Test pattern 2: Complementary literals
    test_pattern((a & b) v (a & ~b), 'Complementary literals'),
    
    % Test pattern 3: Logical truth
    test_pattern(a & (b v ~b), 'Logical truth'),
    
    % Test pattern 4: Implication
    test_pattern(a ==> b, 'Implication'),
    
    % Test pattern 5: Unicode operators
    test_pattern((a → b) ↔ (b → a), 'Unicode operators').

% Test patterns known to cause oscillation
test_oscillation_patterns :-
    writeln(''),
    writeln('Testing Oscillation Patterns:'),
    writeln('============================='),
    
    % Clear memory for fresh testing
    clear_global_memory,
    
    % Test pattern 1: Double factoring (known oscillation)
    test_pattern((a & b) v (a & c) v (d & b) v (d & c), 'Double factoring (oscillation)'),
    
    % Test pattern 2: Complex factoring (known oscillation)
    test_pattern(
        (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d), 
        'Complex factoring (oscillation)'),
    
    % Test pattern 3: Repeated application (potential cycle)
    test_pattern(
        (p & q & r & s & t) v 
        (p & q & r & s & ~t) v
        (p & q & r & ~s & t) v
        (p & q & ~r & s & t) v
        (p & ~q & r & s & t) v
        (~p & q & r & s & t),
        'Tautology (complex)').

% Test memory system
test_memory_system :-
    writeln(''),
    writeln('Testing Memory System:'),
    writeln('======================'),
    
    % Clear memory
    clear_global_memory,
    writeln('Memory cleared'),
    
    % Test expression
    Expr = (a & b) v (a & c) v (d & b) v (d & c),
    writeln('Testing memory with expression:'),
    writeln(Expr),
    
    % First simplification attempt
    write('First simplification: '),
    simplify_hybrid(Expr, Result1),
    writeln(Result1),
    
    % Show memory
    writeln('Memory after first simplification:'),
    show_global_memory,
    
    % Second simplification attempt (should use memory)
    write('Second simplification (same expression): '),
    simplify_hybrid(Expr, Result2),
    writeln(Result2),
    
    % Semantically equivalent expression
    write('Simplification with semantically equivalent expression: '),
    EquivExpr = (a & c) v (a & b) v (d & c) v (d & b),  % Reordered but equivalent
    simplify_hybrid(EquivExpr, Result3),
    writeln(Result3),
    
    % Check if equivalent expressions have the same result
    (semantically_equal(Result1, Result2), semantically_equal(Result2, Result3) ->
        writeln('✓ PASSED: All results are semantically equivalent')
    ;
        writeln('✗ FAILED: Results are not semantically equivalent')
    ).

% ----------------------
% Helper Functions
% ----------------------

% Test a pattern and report results
test_pattern(Expr, Description) :-
    format('Test: ~w~n', [Description]),
    format('Expression: ~w~n', [Expr]),
    
    % Time the simplification
    get_time(StartTime),
    simplify_hybrid(Expr, Result),
    get_time(EndTime),
    
    % Calculate duration
    Duration is EndTime - StartTime,
    
    % Display results
    format('Result: ~w~n', [Result]),
    format('Time: ~3f seconds~n', [Duration]),
    
    % Try simplifying the result again to test stability
    write('Stability check (simplifying the result again): '),
    simplify_hybrid(Result, SecondResult),
    
    % Check if second simplification changed anything
    (Result == SecondResult ->
        writeln('✓ STABLE (no change in second simplification)')
    ;
        writeln('✗ UNSTABLE (second simplification changed the result)')
    ),
    
    writeln('').

% ----------------------
% Run Tests
% ----------------------

% Run tests when script is loaded
:- initialization(run_all_tests).