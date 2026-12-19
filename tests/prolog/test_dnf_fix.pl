% test_dnf_fix.pl - Verification test for the DNF fixes
% Author: Claude
% Date: May 2025

% Enable UTF-8 encoding
:- encoding(utf8).

% Load the fixed modules
:- use_module('../../core/prolog/boolean_operators').
:- ensure_loaded('../../core/prolog/algorithms/rules/boolean_absorption').
:- ensure_loaded('../../core/prolog/algorithms/DNF_boolean_forms').

% Also load truth table equivalence for verification
:- catch(
    ensure_loaded('truth_table_equivalence'),
    _,
    writeln('Warning: truth_table_equivalence not available for verification')
).

% ----------------------
% Main Test Function
% ----------------------

% Run comprehensive tests to verify the fix works
verify_dnf_fix :-
    writeln('=== VERIFYING DNF FIX ==='),
    writeln(''),
    
    % Test 1: The original problematic case
    test_original_problem,
    writeln(''),
    
    % Test 2: Related patterns
    test_related_patterns,
    writeln(''),
    
    % Test 3: Verify no regressions
    test_regression_check,
    writeln(''),
    
    % Test 4: Performance on complex expressions
    test_complex_expressions,
    writeln(''),
    
    writeln('=== FIX VERIFICATION COMPLETE ===').

% ----------------------
% Test 1: Original Problematic Case
% ----------------------

test_original_problem :-
    writeln('TEST 1: Original Problematic Case'),
    writeln('-----------------------------------'),
    
    % The expression that was failing
    Expr = (p & q & r) v (p & q & ~r) v (p & ~q & r),
    Expected = p & (q v r),
    
    format('Problem expression: ~w~n', [Expr]),
    format('Should be equivalent to: ~w~n', [Expected]),
    
    % Convert to DNF
    catch(
        (to_dnf(Expr, DNF),
         format('DNF result: ~w~n', [DNF])),
        Error1,
        (format('ERROR in DNF conversion: ~w~n', [Error1]),
         fail)
    ),
    
    % Test equivalence
    (catch(
        dnf_semantically_equal(Expr, Expected),
        Error2,
        (format('ERROR in equivalence check: ~w~n', [Error2]), fail)
    ) ->
        writeln('✓ SUCCESS: Original problem is FIXED!')
    ;
        writeln('✗ FAILURE: Original problem still exists')
    ),
    
    % Additional verification with truth table if available
    (current_predicate(truth_table_equivalent/2) ->
        (catch(
            truth_table_equivalent(Expr, Expected),
            _,
            fail
        ) ->
            writeln('✓ Truth table verification: PASSED')
        ;
            writeln('✗ Truth table verification: FAILED')
        )
    ;
        writeln('! Truth table verification: Not available')
    ).

% ----------------------
% Test 2: Related Patterns
% ----------------------

test_related_patterns :-
    writeln('TEST 2: Related Patterns'),
    writeln('------------------------'),
    
    % Test variations of the pattern
    test_pattern_case('Two-term complementary',
                     (p & q) v (p & ~q),
                     p),
                     
    test_pattern_case('Three-term with different variable',
                     (a & b & c) v (a & b & ~c) v (a & ~b & c),
                     a & (b v c)),
                     
    test_pattern_case('Four-term pattern',
                     (x & y & z) v (x & y & ~z) v (x & ~y & z) v (x & ~y & ~z),
                     x),
                     
    test_pattern_case('Mixed pattern with absorption',
                     (p & q) v (p & q & r) v (p & ~q & r),
                     p & (q v r)),
                     
    test_pattern_case('Complex distributive pattern',
                     (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d),
                     a & ((b v e) & (c v d))).

test_pattern_case(Name, Expr, Expected) :-
    format('  Testing ~w:~n', [Name]),
    format('    Input: ~w~n', [Expr]),
    format('    Expected: ~w~n', [Expected]),
    
    % Test the conversion
    (catch(
        (to_dnf(Expr, DNF),
         format('    DNF: ~w~n', [DNF]),
         dnf_semantically_equal(Expr, Expected)),
        Error,
        (format('    ERROR: ~w~n', [Error]), fail)
    ) ->
        writeln('    ✓ PASSED')
    ;
        writeln('    ✗ FAILED')
    ).

% ----------------------
% Test 3: Regression Check
% ----------------------

test_regression_check :-
    writeln('TEST 3: Regression Check'),
    writeln('-------------------------'),
    
    % Make sure basic functionality still works
    basic_tests([
        test_case(a, a, 'Single variable'),
        test_case(a & b, a & b, 'Simple conjunction'),
        test_case(a v b, a v b, 'Simple disjunction'),
        test_case(~(a & b), ~a v ~b, 'De Morgan AND'),
        test_case(~(a v b), ~a & ~b, 'De Morgan OR'),
        test_case(a & (b v c), (a & b) v (a & c), 'Distribution'),
        test_case((a & b) v (a & c), a & (b v c), 'Factoring'),
        test_case(a v (a & b), a, 'Absorption'),
        test_case((a & b) v (a & ~b), a, 'Complementary literals')
    ]).

basic_tests([]).
basic_tests([test_case(Input, Expected, Name)|Rest]) :-
    format('  ~w: ', [Name]),
    (catch(
        (to_dnf(Input, DNF),
         dnf_semantically_equal(DNF, Expected)),
        _,
        fail
    ) ->
        writeln('✓')
    ;
        writeln('✗')
    ),
    basic_tests(Rest).

% ----------------------
% Test 4: Complex Expressions
% ----------------------

test_complex_expressions :-
    writeln('TEST 4: Complex Expressions'),
    writeln('----------------------------'),
    
    % Test with larger expressions to ensure performance
    ComplexExpr1 = ((a & b & c) v (a & b & ~c) v (a & ~b & c) v (a & ~b & ~c)) &
                   ((d & e) v (d & ~e) v (~d & e)),
    
    ComplexExpr2 = (p & q & r & s) v (p & q & r & ~s) v (p & q & ~r & s) v (p & ~q & r & s),
    
    test_complex_case('Large conjunction-disjunction', ComplexExpr1),
    test_complex_case('Four-variable partial pattern', ComplexExpr2).

test_complex_case(Name, Expr) :-
    format('  Testing ~w:~n', [Name]),
    format('    Input size: ~w terms~n', [term_count(Expr)]),
    
    % Time the conversion
    get_time(Start),
    (catch(
        to_dnf(Expr, DNF),
        Error,
        (format('    ERROR: ~w~n', [Error]), fail)
    ) ->
        get_time(End),
        Time is (End - Start) * 1000,
        format('    Conversion successful in ~2f ms~n', [Time]),
        format('    Result size: ~w terms~n', [term_count(DNF)]),
        writeln('    ✓ PASSED')
    ;
        writeln('    ✗ FAILED')
    ).

% Helper to count terms in an expression (rough estimate)
term_count(Expr) :-
    term_count(Expr, 0, Count),
    Count.

term_count(Expr, Acc, Count) :-
    atomic(Expr) -> Count is Acc + 1
    ; Expr = ~_ -> Count is Acc + 1
    ; Expr = (_ & _) -> Count is Acc + 1
    ; Expr = (_ v _) -> Count is Acc + 1
    ; Count = Acc.

% ----------------------
% Performance Test
% ----------------------

performance_test :-
    writeln('=== PERFORMANCE TEST ==='),
    
    % Test the specific problematic pattern with timing
    Expr = (p & q & r) v (p & q & ~r) v (p & ~q & r),
    
    format('Testing performance on: ~w~n', [Expr]),
    
    % Run multiple times and average
    Times = [],
    run_performance_trials(Expr, 10, Times),
    
    % Calculate average
    sum_list(Times, Total),
    length(Times, Count),
    Average is Total / Count,
    
    format('Average time over ~w trials: ~2f ms~n', [Count, Average]),
    (Average < 100 ->
        writeln('✓ Performance acceptable (< 100ms)')
    ;
        writeln('! Performance warning (> 100ms)')
    ).

run_performance_trials(_, 0, []).
run_performance_trials(Expr, N, [Time|Rest]) :-
    N > 0,
    get_time(Start),
    to_dnf(Expr, _),
    get_time(End),
    Time is (End - Start) * 1000,
    N1 is N - 1,
    run_performance_trials(Expr, N1, Rest).

% ----------------------
% Main Entry Point
% ----------------------

% Run all tests
run_all_tests :-
    verify_dnf_fix,
    performance_test.

% Quick test for the specific problem
quick_test :-
    writeln('=== QUICK TEST ==='),
    Expr = (p & q & r) v (p & q & ~r) v (p & ~q & r),
    Expected = p & (q v r),
    
    format('Testing: ~w~n', [Expr]),
    to_dnf(Expr, DNF),
    format('Got: ~w~n', [DNF]),
    
    (dnf_semantically_equal(Expr, Expected) ->
        writeln('✓ QUICK TEST PASSED')
    ;
        writeln('✗ QUICK TEST FAILED')
    ).

% Run quick test when loaded
:- initialization(quick_test).