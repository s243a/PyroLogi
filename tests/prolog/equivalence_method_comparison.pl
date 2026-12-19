% updated_equivalence_comparison.pl - Compare semantic equivalence methods
% Author: Claude
% Date: May 17, 2025
%
% This script compares the truth_table_equivalence and bdd_equivalence methods
% for checking semantic equivalence of boolean expressions.

% Enable UTF-8 encoding
:- encoding(utf8).

% Import boolean_operators module for operator definitions
:- use_module('../../core/prolog/boolean_operators').

% Load the module containing the truth table implementation
:- ensure_loaded('../../core/prolog/algorithms/truth_table_equivalence').

% Load the module containing the BDD implementation
:- ensure_loaded('../../core/prolog/algorithms/alternative/bdd_equivalence').

% ----------------------
% Test Case Definitions
% ----------------------

% Define test cases
:- dynamic test_case/4.  % id, expr1, expr2, description

% Clear any existing test cases
:- retractall(test_case(_,_,_,_)).

% Test cases that should be equivalent
:- assertz(test_case(1, a & b, b & a, 'Commutativity of AND')).
:- assertz(test_case(2, a v b, b v a, 'Commutativity of OR')).
:- assertz(test_case(3, ~(a & b), ~a v ~b, 'De Morgan\'s law 1')).
:- assertz(test_case(4, ~(a v b), ~a & ~b, 'De Morgan\'s law 2')).
:- assertz(test_case(5, a & (b v c), (a & b) v (a & c), 'Distributivity')).
:- assertz(test_case(6, (a & b) v (a & ~b), a, 'Complementary literals')).
:- assertz(test_case(7, (a & b & c) v (a & b & ~c), a & b, 'Nested complementary literals')).
:- assertz(test_case(8, (a & b) v (a & c) v (d & b) v (d & c), (a v d) & (b v c), 'Double factoring')).

% Test cases that should NOT be equivalent
:- assertz(test_case(9, a & b, a v b, 'AND vs OR (not equivalent)')).
:- assertz(test_case(10, (a & b) v c, a & (b v c), 'Non-equivalent expressions')).

% ----------------------
% Comparison Utility
% ----------------------

% Run comparison for all test cases
run_comparison :-
    print_header,
    % Run each test case
    forall(test_case(ID, _, _, _), test_case_comparison(ID)),
    print_summary.

% Print header for the benchmark
print_header :-
    format('~n=====================================================~n'),
    format('   COMPARISON OF SEMANTIC EQUIVALENCE METHODS     ~n'),
    format('=====================================================~n'),
    format('Comparing truth_table_equivalence and bdd_equivalence methods~n~n').

% Print summary
print_summary :-
    format('~n=====================================================~n'),
    format('              COMPARISON COMPLETE                    ~n'),
    format('=====================================================~n').

% Test a single case with both methods
test_case_comparison(ID) :-
    test_case(ID, Expr1, Expr2, Description),
    format('~nTest Case ~w: ~w~n', [ID, Description]),
    format('Expression 1: ~w~n', [Expr1]),
    format('Expression 2: ~w~n', [Expr2]),
    
    % Count variables (using our own implementation to avoid conflicts)
    find_all_variables(Expr1, Expr2, AllVars),
    length(AllVars, NumVars),
    format('Variables: ~w (~w variables)~n', [AllVars, NumVars]),
    
    % Test with truth table method
    format('Truth Table method: '),
    test_with_method(truth_table_equivalence:truth_table_equivalent, Expr1, Expr2, TTResult),
    
    % Test with BDD method
    format('BDD method: '),
    test_with_method(bdd_equivalence:bdd_equivalent, Expr1, Expr2, BDDResult),
    
    % Check for consistency
    format('Consistency check: '),
    (TTResult == BDDResult ->
        writeln('CONSISTENT ✓')
    ;
        writeln('INCONSISTENT ✗ - Methods disagree!')
    ).

% Test with a specific method
test_with_method(Method, Expr1, Expr2, Result) :-
    % Measure execution time
    statistics(runtime, [StartTime|_]),
    
    % Call the method with error handling
    catch(
        (call(Method, Expr1, Expr2) -> 
            Result = true
        ; 
            Result = false
        ),
        Error,
        (format('ERROR (~w)~n', [Error]), Result = error)
    ),
    
    % Calculate time
    statistics(runtime, [EndTime|_]),
    Time is (EndTime - StartTime) / 1000,  % Convert to seconds
    
    % Print result and time
    (Result == true ->
        format('EQUIVALENT (~3f seconds)~n', [Time])
    ; Result == false ->
        format('NOT EQUIVALENT (~3f seconds)~n', [Time])
    ; 
        % Error case already printed in catch
        true
    ).

% Our own implementation of variable extraction to avoid conflicts
find_all_variables(Expr1, Expr2, AllVars) :-
    extract_variables(Expr1, [], Vars1),
    extract_variables(Expr2, Vars1, AllVarsWithDuplicates),
    sort(AllVarsWithDuplicates, AllVars). % Remove duplicates and sort

% Extract variables from an expression
extract_variables(Expr, Acc, Vars) :-
    % Handle atomic expressions (variables or constants)
    atomic(Expr) ->
        (memberchk(Expr, [true, false]) ->
            % Constants are not variables
            Vars = Acc
        ;
            % Atomic expression is a variable
            (memberchk(Expr, Acc) ->
                Vars = Acc
            ;
                Vars = [Expr|Acc]
            )
        )
    ;
    
    % Handle negation
    Expr = ~SubExpr ->
        extract_variables(SubExpr, Acc, Vars)
    ;
    
    % Handle binary operators
    Expr =.. [Op, Left, Right],
    memberchk(Op, ['&', 'v', '==>', '<=>', '→', '↔', '∧', '∨']) ->
        extract_variables(Left, Acc, LeftVars),
        extract_variables(Right, LeftVars, Vars)
    ;
    
    % Default case
    Vars = Acc.

% ----------------------
% Visualization Helpers
% ----------------------

% Visualize a specific test case with both methods
visualize_test_case(ID) :-
    test_case(ID, Expr1, Expr2, Description),
    format('~nVISUALIZATION: Test Case ~w (~w)~n', [ID, Description]),
    format('Expression 1: ~w~n', [Expr1]),
    format('Expression 2: ~w~n', [Expr2]),
    
    % Count variables
    find_all_variables(Expr1, Expr2, Variables),
    length(Variables, VarCount),
    
    % Skip if too many variables
    (VarCount > 6 ->
        format('Too many variables (~w) for visualization - skipping~n', [VarCount])
    ;
        % Show truth table comparison if available
        format('~nTruth Table Comparison:~n'),
        catch(
            truth_table_equivalence:compare_truth_tables(Expr1, Expr2),
            TTError,
            format('Error displaying truth table: ~w~n', [TTError])
        ),
        
        % Show BDD visualization if available
        format('~nBDD Visualization:~n'),
        catch(
            (bdd_equivalence:init_bdd(Variables),
             bdd_equivalence:build_bdd(Expr1, BDD1),
             bdd_equivalence:build_bdd(Expr2, BDD2),
             format('BDD for Expression 1:~n'),
             bdd_equivalence:display_bdd(BDD1),
             format('~nBDD for Expression 2:~n'),
             bdd_equivalence:display_bdd(BDD2),
             format('~nEquivalence result: ~w~n', [BDD1 == BDD2])),
            BDDError,
            format('Error displaying BDDs: ~w~n', [BDDError])
        )
    ).

% ----------------------
% Performance Comparison
% ----------------------

% Compare performance of both methods as expressions grow in complexity
benchmark_performance :-
    format('~n=====================================================~n'),
    format('   PERFORMANCE COMPARISON AS COMPLEXITY INCREASES   ~n'),
    format('=====================================================~n'),
    
    % Test with increasing variables
    benchmark_with_variables(2),
    benchmark_with_variables(3),
    benchmark_with_variables(4),
    benchmark_with_variables(5),
    benchmark_with_variables(6),
    
    format('~nPerformance comparison complete~n').

% Benchmark with a specific number of variables
benchmark_with_variables(NumVars) :-
    format('~n=== Testing with ~w variables ===~n', [NumVars]),
    
    % Generate test expression of appropriate complexity
    generate_test_expr(NumVars, Expr1, Expr2, Description),
    format('Test: ~w~n', [Description]),
    format('Expression 1: ~w~n', [Expr1]),
    format('Expression 2: ~w~n', [Expr2]),
    
    % Test with both methods
    format('Truth Table method: '),
    time_method(truth_table_equivalence:truth_table_equivalent, Expr1, Expr2),
    
    format('BDD method: '),
    time_method(bdd_equivalence:bdd_equivalent, Expr1, Expr2).

% Time a specific method
time_method(Method, Expr1, Expr2) :-
    % Run multiple times to get better average
    Repeats = 5,
    time_method_repeated(Method, Expr1, Expr2, Repeats, 0, TotalTime),
    
    % Calculate average
    AvgTime is TotalTime / Repeats,
    
    % Print result
    (catch(
        (call(Method, Expr1, Expr2) -> 
            Result = 'equivalent'
        ;
            Result = 'not equivalent'
        ),
        Error,
        (format('ERROR (~w)~n', [Error]), Result = 'error')
    )),
    
    format('~w (avg: ~3f seconds)~n', [Result, AvgTime]).

% Run a method multiple times to get average performance
time_method_repeated(_, _, _, 0, TotalTime, TotalTime) :- !.
time_method_repeated(Method, Expr1, Expr2, Repeats, AccTime, TotalTime) :-
    % Measure time
    statistics(runtime, [StartTime|_]),
    catch(call(Method, Expr1, Expr2), _, true),
    statistics(runtime, [EndTime|_]),
    ThisTime is (EndTime - StartTime) / 1000,
    
    % Update accumulated time
    NewAccTime is AccTime + ThisTime,
    NewRepeats is Repeats - 1,
    
    % Continue with remaining repeats
    time_method_repeated(Method, Expr1, Expr2, NewRepeats, NewAccTime, TotalTime).

% Generate test expressions of increasing complexity
generate_test_expr(2, a & b, b & a, 'Commutativity of AND').
generate_test_expr(3, a & (b v c), (a & b) v (a & c), 'Distributivity').
generate_test_expr(4, (a & b) v (a & c) v (d & b) v (d & c), (a v d) & (b v c), 'Double factoring').
generate_test_expr(5, 
    (a & b & c & d) v (a & b & c & ~d) v (a & b & ~c & d),
    a & b & (c v d),
    '5-variable expression').
generate_test_expr(6,
    (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d) v (a & f),
    a & ((b & (c v d)) v (e & (c v d)) v f),
    '6-variable expression').

% ----------------------
% Command Line Interface
% ----------------------

% Main entry point
:- initialization(main).

main :-
    % Run the comparison
    run_comparison.

% Test a specific case
test(ID) :-
    test_case_comparison(ID).

% Visualize a specific case
visualize(ID) :-
    visualize_test_case(ID).

% Run performance comparison
performance :-
    benchmark_performance.