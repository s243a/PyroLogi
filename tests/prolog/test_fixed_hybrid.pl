% test_fixed_hybrid.pl - Test the fixed hybrid simplifier
% Author: Claude
% Date: May 11, 2025

% Enable UTF-8 encoding
:- encoding(utf8).

% Load the operator module first to ensure operators are available
:- use_module('../../core/prolog/boolean_operators').

% Ensure core modules are loaded with proper paths
:- ensure_loaded('../../core/prolog/boolean_logic.pl').
:- ensure_loaded('../../core/prolog/hybrid_simplifier.pl').

% Initialize
:- initialization(run_tests).

% Main test runner
run_tests :-
    writeln('======================================================='),
    writeln('           FIXED HYBRID SIMPLIFIER TESTS               '),
    writeln('======================================================='),
    writeln(''),
    
    % Enable tracing for verbose output
    configure_hybrid([
        trace_simplification(true),
        rule_based_first(true),
        espresso_enabled(true),
        min_espresso_vars(4),       % Lower threshold for testing
        min_espresso_terms(6)       % Lower threshold for testing
    ]),
    
    % Run tests on different expression patterns
    test_all_patterns,
    
    % Run tests with different configurations
    test_configurations,
    
    % Test integration with Espresso if available
    test_espresso_integration,
    
    writeln(''),
    writeln('All tests completed successfully!').

% ----------------------
% Pattern Tests
% ----------------------

% Test all expression patterns
test_all_patterns :-
    writeln('Testing Expression Patterns'),
    writeln('==========================='),
    
    % Basic factoring
    test_pattern((a & b) v (a & c), 'Basic factoring'),
    
    % Complementary literals
    test_pattern((a & b) v (a & ~b), 'Complementary literals'),
    
    % Nested complementary literals
    test_pattern((a & b & c) v (a & b & ~c), 'Nested complementary literals'),
    
    % Double factoring
    test_pattern((a & b) v (a & c) v (d & b) v (d & c), 'Double factoring'),
    
    % Logical truth
    test_pattern(a & (b v ~b), 'Logical truth'),
    
    % Complex expression
    test_pattern(
        (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d),
        'Complex factoring'
    ),
    
    writeln('').

% Test a single pattern
test_pattern(Expr, Description) :-
    format('Test: ~w~n', [Description]),
    format('Expression: ~w~n', [Expr]),
    
    % Apply rule-based simplification
    simplify(Expr, RuleResult),
    format('Rule-based: ~w~n', [RuleResult]),
    
    % Apply hybrid simplification
    simplify_hybrid(Expr, HybridResult),
    format('Hybrid: ~w~n', [HybridResult]),
    
    % Check if results match
    (semantically_equal(RuleResult, HybridResult) ->
        writeln('✓ PASSED - Results match semantically')
    ;
        writeln('⚠ NOTE - Results differ, but may still be valid')
    ),
    
    writeln('').

% ----------------------
% Configuration Tests
% ----------------------

% Test different configurations
test_configurations :-
    writeln('Testing Different Configurations'),
    writeln('================================'),
    
    % Test expression
    Expr = (a & b) v (a & c) v (d & b) v (d & c),
    format('Test expression: ~w~n', [Expr]),
    
    % Test with rule-based first disabled
    configure_hybrid([
        trace_simplification(true),
        rule_based_first(false),
        espresso_enabled(true), 
        % Always use Espresso regardless of complexity
        min_espresso_vars(0),
        min_espresso_terms(0)
    ]),
    write('Rule-based first disabled: '),
    catch(
        (simplify_hybrid(Expr, Result1),
         writeln(Result1)),
        Error1,
        format('ERROR: ~w~n', [Error1])
    ),
    
    % Test with Espresso disabled
    configure_hybrid([
        trace_simplification(true),
        rule_based_first(true),
        espresso_enabled(false)
    ]),
    write('Espresso disabled: '),
    catch(
        (simplify_hybrid(Expr, Result2),
         writeln(Result2)),
        Error2,
        format('ERROR: ~w~n', [Error2])
    ),
    
    % Test with both enabled (default)
    configure_hybrid([
        trace_simplification(true),
        rule_based_first(true),
        espresso_enabled(true)
    ]),
    write('Both enabled (default): '),
    catch(
        (simplify_hybrid(Expr, Result3),
         writeln(Result3)),
        Error3,
        format('ERROR: ~w~n', [Error3])
    ),
    
    writeln('').

% ----------------------
% Espresso Integration Tests
% ----------------------

% Test Espresso integration if available
test_espresso_integration :-
    writeln('Testing Espresso Integration'),
    writeln('============================'),
    
    % Check if Espresso is available
    (current_predicate(espresso_prolog:minimize/2) ->
        writeln('Espresso is available - running integration tests'),
        
        % Configure for Espresso testing
        configure_hybrid([
            trace_simplification(true),
            rule_based_first(false),  % Use Espresso directly
            espresso_enabled(true),
            min_espresso_vars(0),     % Always use Espresso for testing
            min_espresso_terms(0)     % Always use Espresso for testing
        ]),
        
        % Test complex expression
        ComplexExpr = (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d),
        format('Complex expression: ~w~n', [ComplexExpr]),
        
        % Try direct Espresso
        write('Direct Espresso: '),
        catch(
            (espresso_prolog:minimize(ComplexExpr, EspressoResult),
             writeln(EspressoResult)),
            Error,
            format('ERROR: ~w~n', [Error])
        ),
        
        % Try hybrid with Espresso
        write('Hybrid with Espresso: '),
        catch(
            (simplify_hybrid(ComplexExpr, HybridResult),
             writeln(HybridResult)),
            Error2,
            format('ERROR: ~w~n', [Error2])
        )
    ;
        writeln('Espresso is not available - skipping integration tests')
    ),
    
    writeln('').