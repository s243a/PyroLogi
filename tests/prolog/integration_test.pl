% integration_test.pl - Demonstrate integration of hybrid boolean simplifier
% This script shows how the hybrid simplifier solves the previously problematic cases
% Updated to use new operator syntax and fixed hybrid simplifier

% Enable UTF-8 encoding
:- encoding(utf8).

% Load the operator module first to ensure operators are available
:- use_module('../../core/prolog/boolean_operators').

% Load modules using appropriate paths 
:- ensure_loaded('../../core/prolog/boolean_logic.pl').
:- ensure_loaded('../../core/prolog/utils/boolean_logic_logging.pl').
:- ensure_loaded('../../core/prolog/hybrid_simplifier.pl').
:- ensure_loaded('../../core/prolog/algorithms/espresso_prolog.pl').

% Initialize the testing environment
initialize_test :-
    % Initialize log file if available
    (current_predicate(init_log_file/0) ->
        init_log_file,
        enable_file_logging,
        setup_boolean_tracing
    ;
        writeln('Logging module not fully available - skipping log initialization')
    ),
    
    % Configure the hybrid simplifier
    configure_hybrid([
        trace_simplification(true),
        rule_based_first(true),          % Try rule-based first
        espresso_enabled(true),          % Enable Espresso
        min_espresso_vars(3),            % Lower threshold for tests
        min_espresso_terms(5)            % Lower threshold for tests
    ]),
    
    % Enable tracing for boolean logic
    (current_predicate(enable_tracing/0) ->
        enable_tracing
    ;
        writeln('Tracing not available')
    ),
    
    % Set Espresso engine to prolog
    (current_predicate(espresso_prolog:set_espresso_implementation/1) ->
        espresso_prolog:set_espresso_implementation(prolog),
        writeln('Espresso engine set to prolog')
    ;
        writeln('Espresso module not fully available')
    ).

% ----------------------
% Problem Cases
% ----------------------

% Defines the problem cases that were failing before - UPDATED SYNTAX
problem_case(1, (a & b) v (a & c) v (d & b) v (d & c), (a v d) & (b v c), 'Nested factoring').
problem_case(2, (a & b & c) v (a & b & ~c), a & b, 'Factoring common terms').
problem_case(3, (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d), a & ((b v e) & (c v d)), 'Complex factoring').

% Test a single problem case
test_problem_case(CaseNum) :-
    problem_case(CaseNum, Expr, Expected, Name),
    
    format('~n===== Testing Problem Case ~w: ~w =====~n', [CaseNum, Name]),
    format('Expression: ~w~n', [Expr]),
    format('Expected result: ~w~n~n', [Expected]),
    
    % Try with original rule-based simplification
    writeln('Using rule-based simplification:'),
    get_time(RuleStart),
    simplify(Expr, RuleResult),
    get_time(RuleEnd),
    RuleTime is RuleEnd - RuleStart,
    format('Result: ~w~n', [RuleResult]),
    format('Time: ~3f seconds~n', [RuleTime]),
    
    % Check if result matches expected
    (semantically_equal(RuleResult, Expected) -> 
        writeln('✓ Matches expected result (semantically equal)')
    ; RuleResult = Expected ->
        writeln('✓ Matches expected result (exact match)')
    ; 
        writeln('✗ Does not match expected result')
    ),
    
    % Try with hybrid simplification
    writeln('Using hybrid simplification:'),
    get_time(HybridStart),
    simplify_hybrid(Expr, HybridResult),
    get_time(HybridEnd),
    HybridTime is HybridEnd - HybridStart,
    format('Result: ~w~n', [HybridResult]),
    format('Time: ~3f seconds~n', [HybridTime]),
    
    % Check if result matches expected
    (semantically_equal(HybridResult, Expected) -> 
        writeln('✓ Matches expected result (semantically equal)')
    ; HybridResult = Expected ->
        writeln('✓ Matches expected result (exact match)')
    ; 
        writeln('✗ Does not match expected result')
    ),
    
    % Calculate speedup
    (RuleTime > 0, HybridTime > 0 ->
        Speedup is RuleTime / HybridTime,
        format('Speedup: ~3f times faster~n', [Speedup])
    ;
        writeln('Speedup: N/A (time too small or zero)')
    ).

% Test all problem cases
test_all_problem_cases :-
    forall(
        problem_case(CaseNum, _, _, _),
        test_problem_case(CaseNum)
    ).

% ----------------------
% Real-World Example
% ----------------------

% Test a practical example (4-bit magnitude comparator) - UPDATED SYNTAX
test_practical_example :-
    format('~n===== Testing Practical Example: 4-bit Magnitude Comparator =====~n'),
    
    % Define the expression for A > B
    Expr = (
        (a3 & ~b3) v
        (a3 & b3 & a2 & ~b2) v
        (a3 & b3 & a2 & b2 & a1 & ~b1) v
        (a3 & b3 & a2 & b2 & a1 & b1 & a0 & ~b0)
    ),
    
    format('Original expression:~n~w~n~n', [Expr]),
    
    % Try with original rule-based simplification
    writeln('Using rule-based simplification:'),
    get_time(RuleStart),
    simplify(Expr, RuleResult),
    get_time(RuleEnd),
    RuleTime is RuleEnd - RuleStart,
    format('Result: ~w~n', [RuleResult]),
    format('Time: ~3f seconds~n', [RuleTime]),
    
    % Try with hybrid simplification
    writeln('Using hybrid simplification:'),
    get_time(HybridStart),
    simplify_hybrid(Expr, HybridResult),
    get_time(HybridEnd),
    HybridTime is HybridEnd - HybridStart,
    format('Result: ~w~n', [HybridResult]),
    format('Time: ~3f seconds~n', [HybridTime]),
    
    % Calculate expression sizes
    expr_size(Expr, OrigSize),
    expr_size(RuleResult, RuleSize),
    expr_size(HybridResult, HybridSize),
    
    format('Original size: ~w~n', [OrigSize]),
    format('Rule-based result size: ~w~n', [RuleSize]),
    format('Hybrid result size: ~w~n', [HybridSize]),
    
    % Calculate size reduction percentage
    (OrigSize > 0 ->
        RuleReduction is ((OrigSize - RuleSize) / OrigSize) * 100,
        HybridReduction is ((OrigSize - HybridSize) / OrigSize) * 100,
        format('Rule-based size reduction: ~2f%~n', [RuleReduction]),
        format('Hybrid size reduction: ~2f%~n', [HybridReduction])
    ;
        writeln('Size reduction: N/A (original size is 0)')
    ).

% ----------------------
% Integration Example
% ----------------------

% Show how to integrate with your existing system - UPDATED SYNTAX
demonstrate_integration :-
    format('~n===== Demonstrating Integration with Existing System =====~n'),
    
    % Define a complex expression
    Expr = (
        (p & q & r) v
        (p & q & ~r) v
        (p & ~q & r) v
        (p & ~q & ~r)
    ),
    
    format('Expression to simplify:~n~w~n~n', [Expr]),
    
    % Method 1: Direct replacement of simplify/2
    writeln('Method 1: Direct replacement of simplify/2'),
    writeln('simplify_expression(Expr, Result) :- simplify_hybrid(Expr, Result).'),
    
    % Demonstrate
    simplify_hybrid(Expr, Result1),
    format('Result: ~w~n~n', [Result1]),
    
    % Method 2: Selective usage based on complexity
    writeln('Method 2: Selective usage based on complexity'),
    writeln('simplify_expression(Expr, Result) :-'),
    writeln('    % Count variables and terms'),
    writeln('    safely_analyze_complexity(Expr, VarCount, TermCount),'),
    writeln('    (VarCount > 5 ; TermCount > 10 ->'),
    writeln('        % Use hybrid for complex expressions'),
    writeln('        simplify_hybrid(Expr, Result)'),
    writeln('    ;'),
    writeln('        % Use rule-based for simple expressions'),
    writeln('        simplify(Expr, Result)'),
    writeln('    ).'),
    
    % Demonstrate (using a simpler approach for the example)
    count_vars_safely(Expr, VarCount),
    count_terms_safely(Expr, TermCount),
    format('Expression has ~w variables and ~w terms~n', [VarCount, TermCount]),
    
    (VarCount > 5 ; TermCount > 10 ->
        % Use hybrid for complex expressions
        simplify_hybrid(Expr, Result2)
    ;
        % Use rule-based for simple expressions
        simplify(Expr, Result2)
    ),
    format('Result: ~w~n~n', [Result2]),
    
    % Method
    
    % Method 3: Cascade approach
    writeln('Method 3: Cascade approach (try rule-based first, then hybrid)'),
    writeln('simplify_expression(Expr, Result) :-'),
    writeln('    % Try rule-based first'),
    writeln('    simplify(Expr, RuleResult),'),
    writeln('    expr_size(Expr, OrigSize),'),
    writeln('    expr_size(RuleResult, RuleSize),'),
    writeln('    (RuleSize < OrigSize ->'),
    writeln('        % Rule-based made progress, use it'),
    writeln('        Result = RuleResult'),
    writeln('    ;'),
    writeln('        % Rule-based didn\'t help, try hybrid'),
    writeln('        simplify_hybrid(Expr, Result)'),
    writeln('    ).'),
    
    % Demonstrate
    simplify(Expr, RuleResult),
    expr_size(Expr, OrigSize),
    expr_size(RuleResult, RuleSize),
    (RuleSize < OrigSize ->
        % Rule-based made progress, use it
        Result3 = RuleResult
    ;
        % Rule-based didn't help, try hybrid
        simplify_hybrid(Expr, Result3)
    ),
    format('Result: ~w~n', [Result3]).

% ----------------------
% Run All Tests
% ----------------------

run_tests :-
    format('~n==============================================~n'),
    format('HYBRID BOOLEAN SIMPLIFIER INTEGRATION TEST~n'),
    format('==============================================~n'),
    
    % Initialize
    initialize_test,
    
    % Run tests
    test_all_problem_cases,
    test_practical_example,
    demonstrate_integration,
    
    format('~n==============================================~n'),
    format('TESTS COMPLETE~n'),
    format('==============================================~n').

% Helper predicates for convenience
% Simple variable counting for Method 2 example
count_vars_safely(Expr, Count) :-
    % Check if the predicate exists
    (current_predicate(safely_analyze_complexity/3) ->
        safely_analyze_complexity(Expr, Count, _)
    ;
        % Otherwise do a simple count for the example
        (atomic(Expr) -> 
            (Expr = true ; Expr = false -> Count = 0 ; Count = 1)
        ; 
            Count = 3  % Just a placeholder for the example
        )
    ).

% Simple term counting for Method 2 example
count_terms_safely(Expr, Count) :-
    % Check if the predicate exists
    (current_predicate(safely_analyze_complexity/3) ->
        safely_analyze_complexity(Expr, _, Count)
    ;
        % Otherwise do a simple count for the example
        (atomic(Expr) -> 
            Count = 1
        ; 
            Count = 5  % Just a placeholder for the example
        )
    ).

% Run tests when script is loaded
:- initialization(run_tests).