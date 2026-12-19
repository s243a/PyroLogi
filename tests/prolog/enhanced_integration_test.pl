% enhanced_integration_test.pl - Enhanced version with better debugging
% Based on original integration_test.pl with added debug capabilities

% Enable UTF-8 encoding
:- encoding(utf8).

% Load the operator module first to ensure operators are available
:- use_module('../../core/prolog/boolean_operators').

% Load modules using appropriate paths 
:- ensure_loaded('../../core/prolog/boolean_logic.pl').
:- ensure_loaded('../../core/prolog/utils/boolean_logic_logging.pl').
:- ensure_loaded('../../core/prolog/hybrid_simplifier.pl').
:- ensure_loaded('../../core/prolog/algorithms/espresso_prolog.pl').

% Initialize the testing environment with additional debugging
initialize_test :-
    writeln('Starting test initialization...'),
    
    % Initialize log file if available
    (current_predicate(init_log_file/0) ->
        writeln('Initializing log file...'),
        init_log_file,
        enable_file_logging,
        setup_boolean_tracing,
        writeln('Log file initialization complete')
    ;
        writeln('Logging module not fully available - skipping log initialization')
    ),
    
    % Verify that critical predicates are available
    writeln('Checking critical predicates...'),
    (current_predicate(simplify/2) -> 
        writeln('- simplify/2 is available')
    ;
        writeln('ERROR: simplify/2 not available!')
    ),
    
    (current_predicate(simplify_hybrid/2) -> 
        writeln('- simplify_hybrid/2 is available')
    ;
        writeln('ERROR: simplify_hybrid/2 not available!')
    ),
    
    (current_predicate(special_pattern/2) -> 
        writeln('- special_pattern/2 is available')
    ;
        writeln('WARNING: special_pattern/2 not available - may be necessary for complex simplifications')
    ),
    
    % Configure the hybrid simplifier
    writeln('Configuring hybrid simplifier...'),
    catch(
        (configure_hybrid([
            trace_simplification(true),
            rule_based_first(true),          % Try rule-based first
            espresso_enabled(true),          % Enable Espresso
            min_espresso_vars(3),            % Lower threshold for tests
            min_espresso_terms(5)            % Lower threshold for tests
        ]),
        writeln('Hybrid configuration successful')),
        Error,
        format('ERROR configuring hybrid simplifier: ~w~n', [Error])
    ),
    
    % Enable tracing for boolean logic
    writeln('Setting up tracing...'),
    (current_predicate(enable_tracing/0) ->
        enable_tracing,
        writeln('Tracing enabled')
    ;
        writeln('Tracing not available')
    ),
    
    % Set Espresso engine to prolog
    writeln('Configuring Espresso engine...'),
    (current_predicate(espresso_prolog:set_espresso_implementation/1) ->
        espresso_prolog:set_espresso_implementation(prolog),
        writeln('Espresso engine set to prolog')
    ;
        writeln('Espresso module not fully available')
    ),
    
    % Clear any cached results from previous runs
    writeln('Clearing any cached results...'),
    (current_predicate(clear_memory/0) ->
        clear_memory,
        writeln('Memory cleared')
    ;
        (current_predicate(retractall/1) ->
            retractall(visited_expr(_)),
            retractall(visited_expr_with_id(_, _)),
            retractall(canonical_form(_, _, _)),
            retractall(canonical_form(_, _)),
            writeln('Memory cleared manually')
        ;
            writeln('WARNING: Unable to clear memory!')
        )
    ),
    
    writeln('Initialization complete'),
    writeln('').

% ----------------------
% Problem Cases
% ----------------------

% Defines the problem cases that were failing before - UPDATED SYNTAX
problem_case(1, (a & b) v (a & c) v (d & b) v (d & c), (a v d) & (b v c), 'Nested factoring').
problem_case(2, (a & b & c) v (a & b & ~c), a & b, 'Factoring common terms').
problem_case(3, (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d), a & ((b v e) & (c v d)), 'Complex factoring').

% Test a single problem case with enhanced error handling
test_problem_case(CaseNum) :-
    problem_case(CaseNum, Expr, Expected, Name),
    
    format('~n===== Testing Problem Case ~w: ~w =====~n', [CaseNum, Name]),
    format('Expression: ~w~n', [Expr]),
    format('Expected result: ~w~n~n', [Expected]),
    
    % --- RULE-BASED SIMPLIFICATION ---
    writeln('Using rule-based simplification:'),
    catch(
        (get_time(RuleStart),
         simplify(Expr, RuleResult),
         get_time(RuleEnd),
         RuleTime is RuleEnd - RuleStart,
         format('Result: ~w~n', [RuleResult]),
         format('Time: ~3f seconds~n', [RuleTime])),
        RuleError,
        (format('ERROR during rule-based simplification: ~w~n', [RuleError]),
         RuleResult = undefined,
         RuleTime = 0)
    ),
    
    % Check result only if no error occurred
    (RuleResult == undefined ->
        writeln('× Could not evaluate rule-based result due to error')
    ;
        % Check if result matches expected
        (semantically_equal(RuleResult, Expected) -> 
            writeln('✓ Matches expected result (semantically equal)')
        ; RuleResult = Expected ->
            writeln('✓ Matches expected result (exact match)')
        ; 
            writeln('× Does not match expected result'),
            % Add explanation of the differences
            format('  Expected: ~w~n', [Expected]),
            format('  Got:      ~w~n', [RuleResult]),
            (current_predicate(expr_size/2) ->
                expr_size(Expected, ExpectedSize),
                expr_size(RuleResult, ResultSize),
                format('  Size comparison - Expected: ~w, Result: ~w~n', [ExpectedSize, ResultSize])
            ; true)
        )
    ),
    
    % Clear any cached results before hybrid test
    writeln('\nClearing memory before hybrid test...'),
    (current_predicate(clear_memory/0) ->
        clear_memory,
        writeln('Memory cleared')
    ;
        (current_predicate(retractall/1) ->
            retractall(visited_expr(_)),
            retractall(visited_expr_with_id(_, _)),
            retractall(canonical_form(_, _, _)),
            retractall(canonical_form(_, _)),
            writeln('Memory cleared manually')
        ;
            writeln('WARNING: Unable to clear memory!')
        )
    ),
    
    % --- HYBRID SIMPLIFICATION ---
    writeln('\nUsing hybrid simplification:'),
    catch(
        (writeln('About to call simplify_hybrid with expression:'),
         writeln(Expr),
         get_time(HybridStart),
         simplify_hybrid(Expr, HybridResult),
         get_time(HybridEnd),
         HybridTime is HybridEnd - HybridStart,
         format('Result: ~w~n', [HybridResult]),
         format('Time: ~3f seconds~n', [HybridTime])),
        HybridError,
        (format('ERROR during hybrid simplification: ~w~n', [HybridError]),
         HybridResult = undefined,
         HybridTime = 0)
    ),
    
    % Check result only if no error occurred
    (HybridResult == undefined ->
        writeln('× Could not evaluate hybrid result due to error')
    ;
        % Check if result matches expected
        (semantically_equal(HybridResult, Expected) -> 
            writeln('✓ Matches expected result (semantically equal)')
        ; HybridResult = Expected ->
            writeln('✓ Matches expected result (exact match)')
        ; 
            writeln('× Does not match expected result'),
            % Add explanation of the differences
            format('  Expected: ~w~n', [Expected]),
            format('  Got:      ~w~n', [HybridResult]),
            (current_predicate(expr_size/2) ->
                expr_size(Expected, ExpectedSize),
                expr_size(HybridResult, ResultSize),
                format('  Size comparison - Expected: ~w, Result: ~w~n', [ExpectedSize, ResultSize])
            ; true)
        )
    ),
    
    % Calculate speedup only if both tests completed successfully
    (RuleResult \== undefined, HybridResult \== undefined, RuleTime > 0, HybridTime > 0 ->
        Speedup is RuleTime / HybridTime,
        format('Speedup: ~3f times faster~n', [Speedup])
    ;
        writeln('Speedup: N/A (error in one or both tests)')
    ).

% Test all problem cases
test_all_problem_cases :-
    % Initialize counters for tracking success/failure
    nb_setval(success_count, 0),
    nb_setval(total_count, 0),

    % Test each problem case
    forall(
        problem_case(CaseNum, _, _, _),
        (
            % Update test counter
            nb_getval(total_count, Total),
            NewTotal is Total + 1,
            nb_setval(total_count, NewTotal),
            
            % Run the test with error trapping
            catch(
                (test_problem_case(CaseNum),
                 % If we get here, increment success counter
                 nb_getval(success_count, Success),
                 NewSuccess is Success + 1,
                 nb_setval(success_count, NewSuccess)),
                TestError,
                format('ERROR in test case ~w: ~w~n', [CaseNum, TestError])
            )
        )
    ),
    
    % Report overall results
    nb_getval(success_count, FinalSuccess),
    nb_getval(total_count, FinalTotal),
    format('~nTest summary: ~w/~w test cases completed successfully~n', [FinalSuccess, FinalTotal]).

% ----------------------
% Run Tests
% ----------------------

run_tests :-
    format('~n==============================================~n'),
    format('ENHANCED BOOLEAN SIMPLIFIER INTEGRATION TEST~n'),
    format('==============================================~n'),
    
    % Initialize
    catch(
        (initialize_test,
         writeln('Initialization successful')),
        InitError,
        format('ERROR during initialization: ~w~n', [InitError])
    ),
    
    % Run tests
    writeln('\n*** STARTING PROBLEM CASE TESTS ***'),
    catch(
        test_all_problem_cases,
        TestsError,
        format('ERROR during tests: ~w~n', [TestsError])
    ),
    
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