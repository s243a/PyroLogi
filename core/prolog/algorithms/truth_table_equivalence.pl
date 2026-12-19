% truth_table_equivalence_fixed.pl - Robust implementation of truth table equivalence
% Author: Claude
% Date: May 21, 2025
%
% This implementation fixes critical issues with how equivalent expressions are determined,
% ensuring that evaluation errors don't mask genuine counterexamples.

:- encoding(utf8).

:- module(truth_table_equivalence_fixed, [
    truth_table_equivalent/2,
    display_truth_table/1,
    compare_truth_tables/2,
    benchmark_truth_table/2,
    extract_all_variables/2,
    enable_tracing/0,
    disable_tracing/0
]).

% Import boolean_operators for operators and variable extraction
:- use_module('../boolean_operators', [
    % Import variable extraction functionality
    extract_variables/2,
    extract_all_variables/2,
    
    % Import operators
    op(300, fy, ~),
    op(400, xfy, &),
    op(500, xfy, 'v'),
    op(600, xfy, ==>),
    op(650, xfy, <=>),
    op(300, fy, '¬'),
    op(400, xfy, '∧'),
    op(500, xfy, '∨'),
    op(600, xfy, '→'),
    op(650, xfy, '↔')
]).

% Tracing control
:- dynamic trace_enabled/1.
:- assertz(trace_enabled(false)).  % Disable tracing by default

% Enable or disable tracing
enable_tracing :-
    retractall(trace_enabled(_)),
    assertz(trace_enabled(true)),
    writeln('Tracing enabled for truth table equivalence').

disable_tracing :-
    retractall(trace_enabled(_)),
    assertz(trace_enabled(false)),
    writeln('Tracing disabled for truth table equivalence').

% Trace function that only outputs if tracing is enabled
trace_tt(Message) :-
    trace_enabled(true),
    format('TRACE: ~w~n', [Message]), !.
trace_tt(_).

% ----------------------
% Truth Table Equivalence Checking - ROBUST IMPLEMENTATION
% ----------------------

% Main entry point - checks if two boolean expressions are equivalent using truth tables
truth_table_equivalent(Expr1, Expr2) :-
    trace_tt(format('Starting equivalence check for: ~w and ~w', [Expr1, Expr2])),
    
    % Special case: direct equality
    (Expr1 == Expr2 -> 
        trace_tt('Expressions are directly equal - returning true'),
        true  % Success if directly equal
    ;
        % Not directly equal, check with truth tables
        trace_tt('Expressions are not directly equal - continuing with truth table check'),
        truth_table_check(Expr1, Expr2)
    ).

% Robust truth table check using forall
truth_table_check(Expr1, Expr2) :-
    % Extract all variables from both expressions
    extract_all_variables([Expr1, Expr2], Variables),
    trace_tt(format('Variables extracted: ~w', [Variables])),
    
    % Check if we have a reasonable number of variables for truth table method
    length(Variables, NumVars),
    trace_tt(format('Number of variables: ~w', [NumVars])),
    
    % Limit to 10 variables (1024 combinations)
    (NumVars > 10 -> 
        trace_tt('Too many variables for truth table method - failing'),
        fail
    ;
        % IMPROVED: Using forall/2 for more deterministic control
        check_all_assignments_forall(Expr1, Expr2, Variables)
    ).

% FIX: Rewritten to fail immediately on first counterexample
% We need to explicitly check each assignment and fail fast
check_all_assignments_forall(Expr1, Expr2, Variables) :-
    trace_tt('Starting to check all possible variable assignments'),
    
    % Generate all possible assignments
    findall(Assignment, generate_assignment(Variables, Assignment), AllAssignments),
    
    % Check each assignment, failing immediately on counterexample
    check_assignments_sequentially(Expr1, Expr2, AllAssignments),
    
    trace_tt('All assignments checked successfully, expressions are equivalent').

% Check assignments one by one, failing immediately on counterexample
check_assignments_sequentially(_, _, []) :- 
    % No more assignments to check - all passed
    true.

check_assignments_sequentially(Expr1, Expr2, [Assignment|Rest]) :-
    trace_tt(format('Testing assignment: ~w', [Assignment])),
    
    % FIX: Safely evaluate both expressions
    safe_evaluate(Expr1, Assignment, Value1),
    trace_tt(format('Expression 1 evaluates to: ~w', [Value1])),
    
    safe_evaluate(Expr2, Assignment, Value2),
    trace_tt(format('Expression 2 evaluates to: ~w', [Value2])),
    
    % Verify values match
    (Value1 = error(_) ->
        throw(evaluation_error(expr1, Assignment, Value1))
    ; Value2 = error(_) ->
        throw(evaluation_error(expr2, Assignment, Value2))
    ; Value1 \= Value2 ->
        % Values differ - this is a counterexample
        trace_tt(format('Values differ - found counterexample! ~w ≠ ~w with assignment ~w', 
            [Value1, Value2, Assignment])),
        !, fail  % Cut to prevent backtracking, then fail immediately
    ;
        trace_tt(format('Values match for this assignment: ~w', [Value1])),
        % Values match, continue with remaining assignments
        check_assignments_sequentially(Expr1, Expr2, Rest)
    ).

% FIX: Safe evaluation that doesn't fail but returns error terms
safe_evaluate(Expr, Assignment, Value) :-
    catch(
        evaluate_with_assignment(Expr, Assignment, Value),
        Error,
        Value = error(Error)  % Return error as a value, don't fail
    ).

% Generate all possible variable assignments
generate_assignment(Variables, Assignment) :-
    maplist(assign_truth_value, Variables, Assignment).

% Assign true or false to a variable
assign_truth_value(Var, Var=Value) :-
    member(Value, [true, false]).

% Evaluate an expression under a specific assignment
evaluate_with_assignment(Expr, Assignment, Value) :-
    % Handle atomic expressions (variables or constants)
    atomic(Expr) ->
        (Expr = true ->
            Value = true
        ; Expr = false ->
            Value = false
        ;
            % Look up variable assignment
            (memberchk(Expr=Value, Assignment) -> 
                true  % Value is bound by memberchk
            ;
                % If variable not found, default to false
                Value = false
            )
        )
    ;
    
    % Handle negation
    Expr = ~SubExpr ->
        evaluate_with_assignment(SubExpr, Assignment, SubValue),
        truth_negate(SubValue, Value)
    ;
    Expr = ¬SubExpr ->  % Unicode version
        evaluate_with_assignment(SubExpr, Assignment, SubValue),
        truth_negate(SubValue, Value)
    ;
    
    % Handle conjunction (with short-circuit)
    (Expr = (Left & Right) ; Expr = (Left ∧ Right)) ->
        evaluate_with_assignment(Left, Assignment, LeftValue),
        (LeftValue = false -> 
            % Short-circuit evaluation
            Value = false
        ;
            evaluate_with_assignment(Right, Assignment, RightValue),
            truth_and(LeftValue, RightValue, Value)
        )
    ;
    
    % Handle disjunction (with short-circuit)
    (Expr = (Left v Right) ; Expr = (Left ∨ Right)) ->
        evaluate_with_assignment(Left, Assignment, LeftValue),
        (LeftValue = true -> 
            % Short-circuit evaluation
            Value = true
        ;
            evaluate_with_assignment(Right, Assignment, RightValue),
            truth_or(LeftValue, RightValue, Value)
        )
    ;
    
    % Handle implication (with short-circuit)
    (Expr = (Left ==> Right) ; Expr = (Left → Right)) ->
        evaluate_with_assignment(Left, Assignment, LeftValue),
        (LeftValue = false -> 
            % Short-circuit evaluation for implication
            Value = true
        ;
            evaluate_with_assignment(Right, Assignment, RightValue),
            truth_implies(LeftValue, RightValue, Value)
        )
    ;
    
    % Handle equivalence
    (Expr = (Left <=> Right) ; Expr = (Left ↔ Right)) ->
        evaluate_with_assignment(Left, Assignment, LeftValue),
        evaluate_with_assignment(Right, Assignment, RightValue),
        truth_equivalent(LeftValue, RightValue, Value)
    ;
    
    % Default case (shouldn't happen)
    format('ERROR: Unknown expression type: ~w~n', [Expr]),
    Value = false.

% Truth value operations
truth_negate(true, false).
truth_negate(false, true).

truth_and(true, true, true).
truth_and(_, _, false).

truth_or(false, false, false).
truth_or(_, _, true).

truth_implies(true, false, false).
truth_implies(_, _, true).

truth_equivalent(X, X, true).
truth_equivalent(_, _, false).

% ----------------------
% Truth Table Visualization
% ----------------------

% Display a complete truth table for an expression
display_truth_table(Expr) :-
    % Extract variables using boolean_operators module
    extract_variables(Expr, Variables),
    
    % Check if feasible
    length(Variables, NumVars),
    (NumVars > 10 ->
        % Too many variables for nice display
        format('Error: Too many variables (~w) for truth table display (limit: 10)~n', [NumVars]),
        fail
    ;
        % Print header
        format('Truth table for expression: ~w~n', [Expr]),
        format('~n'),
        
        % Print column headers for variables
        maplist(format('~w\t'), Variables),
        format('|\tResult~n'),
        
        % Print separator
        length(Variables, VarCount),
        RepeatCount is VarCount + 1,
        repeat_string('----\t', RepeatCount, Separator),
        format('~w~n', [Separator]),
        
        % Generate and print rows
        findall(Assignment,
                generate_assignment(Variables, Assignment),
                AllAssignments),
        maplist(print_table_row(Expr, Variables), AllAssignments)
    ).

% Print a single row of the truth table
print_table_row(Expr, Variables, Assignment) :-
    % Print variable values
    maplist(print_variable_value(Assignment), Variables),
    
    % Evaluate expression
    safe_evaluate(Expr, Assignment, Result),
    
    % Print result with separator
    format('|\t~w~n', [Result]).

% Print a variable's value for the truth table
print_variable_value(Assignment, Variable) :-
    memberchk(Variable=Value, Assignment),
    format('~w\t', [Value]).

% Helper to repeat a string
repeat_string(_, 0, '') :- !.
repeat_string(String, Count, Result) :-
    Count > 0,
    NewCount is Count - 1,
    repeat_string(String, NewCount, Rest),
    string_concat(String, Rest, Result).

% Display a comparative truth table for two expressions
compare_truth_tables(Expr1, Expr2) :-
    % Extract variables using boolean_operators module
    extract_all_variables([Expr1, Expr2], Variables),
    
    % Check if feasible
    length(Variables, NumVars),
    (NumVars > 8 ->
        % Too many variables for nice display
        format('Error: Too many variables (~w) for comparison (limit: 8)~n', [NumVars]),
        fail
    ;
        % Print header
        format('Comparative truth table for:~n'),
        format('  Expression 1: ~w~n', [Expr1]),
        format('  Expression 2: ~w~n', [Expr2]),
        format('~n'),
        
        % Print column headers for variables
        maplist(format('~w\t'), Variables),
        format('|\tExpr1\tExpr2\tEqual?~n'),
        
        % Print separator
        length(Variables, VarCount),
        RepeatCount is VarCount + 3,
        repeat_string('----\t', RepeatCount, Separator),
        format('~w~n', [Separator]),
        
        % Generate and print rows
        findall(Assignment,
                generate_assignment(Variables, Assignment),
                AllAssignments),
        maplist(print_comparison_row(Expr1, Expr2, Variables), AllAssignments),
        
        % Count number of matching and non-matching rows
        count_matching_rows(Expr1, Expr2, AllAssignments, Matches, Total),
        
        % Check if the expressions are equivalent
        (Matches = Total ->
            format('~nResult: Expressions are equivalent (all ~w outputs match)~n', [Total])
        ;
            format('~nResult: Expressions are NOT equivalent (~w of ~w outputs differ)~n', 
                  [Total - Matches, Total])
        )
    ).

% Print a comparison row for two expressions
print_comparison_row(Expr1, Expr2, Variables, Assignment) :-
    % Print variable values
    maplist(print_variable_value(Assignment), Variables),
    
    % Evaluate both expressions
    safe_evaluate(Expr1, Assignment, Result1),
    safe_evaluate(Expr2, Assignment, Result2),
    
    % Determine if equal
    (Result1 = Result2 ->
        EqualStr = 'Yes'
    ;
        EqualStr = 'No'
    ),
    
    % Print results
    format('|\t~w\t~w\t~w~n', [Result1, Result2, EqualStr]).

% Count matching rows between two expressions
count_matching_rows(Expr1, Expr2, Assignments, Matches, Total) :-
    length(Assignments, Total),
    count_matches(Expr1, Expr2, Assignments, 0, Matches).

count_matches(_, _, [], Matches, Matches).
count_matches(Expr1, Expr2, [Assignment|Rest], Acc, Matches) :-
    safe_evaluate(Expr1, Assignment, Result1),
    safe_evaluate(Expr2, Assignment, Result2),
    (Result1 = Result2 ->
        NewAcc is Acc + 1
    ;
        NewAcc = Acc
    ),
    count_matches(Expr1, Expr2, Rest, NewAcc, Matches).

% ----------------------
% Performance Measurement
% ----------------------

% Measure time to check equivalence
benchmark_truth_table(Expr1, Expr2) :-
    % Extract variables first to check feasibility using boolean_operators module
    extract_all_variables([Expr1, Expr2], Variables),
    length(Variables, NumVars),
    
    % Check if we can reasonably use truth tables
    (NumVars > 15 ->
        format('Error: Too many variables (~w) for truth table method (limit: 15)~n', [NumVars]),
        fail
    ;
        % Print variables
        format('Checking equivalence with ~w variables: ~w~n', [NumVars, Variables]),
        
        % Measure time
        get_time(Start),
        
        % Run the check
        (catch(
            (truth_table_equivalent(Expr1, Expr2) ->
                Result = 'equivalent'
            ;
                Result = 'not equivalent'
            ),
            Error,
            (format('Error during check: ~w~n', [Error]), 
             Result = error(Error),
             fail)
        ) ->
            true
        ;
            Result = 'check failed'
        ),
        
        % Calculate elapsed time
        get_time(End),
        ElapsedMs is (End - Start) * 1000,
        
        % Print results
        format('Benchmark results:~n'),
        format('  Expression 1: ~w~n', [Expr1]),
        format('  Expression 2: ~w~n', [Expr2]),
        format('  Result: ~w~n', [Result]),
        format('  Time: ~3f ms~n', [ElapsedMs])
    ).

% ----------------------
% Test and Debug Functions
% ----------------------

% Debug test for a specific equivalence case
debug_equivalent(Expr1, Expr2) :-
    format('Debug test: Checking if ~w equals ~w~n', [Expr1, Expr2]),
    enable_tracing,
    
    % Run test
    (truth_table_equivalent(Expr1, Expr2) ->
        format('RESULT: Expressions are equivalent~n')
    ;
        format('RESULT: Expressions are NOT equivalent~n')
    ),
    
    disable_tracing.

% Run comprehensive tests to verify the implementation works correctly
run_tests :-
    writeln('=== Testing Truth Table Equivalence Checker (FIXED) ==='),
    
    writeln('Test 1: p&r vs p&s (should NOT be equivalent)'),
    (truth_table_equivalent(p&r, p&s) ->
        writeln('  FAILED: Incorrectly reported as equivalent')
    ;
        writeln('  PASSED: Correctly reported as not equivalent')
    ),
    
    writeln('Test 2: a&b vs b&a (should be equivalent)'),
    (truth_table_equivalent(a&b, b&a) ->
        writeln('  PASSED: Correctly reported as equivalent')
    ;
        writeln('  FAILED: Incorrectly reported as not equivalent')
    ),
    
    writeln('Test 3: a&(b v c) vs (a&b) v (a&c) (should be equivalent)'),
    (truth_table_equivalent(a&(b v c), (a&b) v (a&c)) ->
        writeln('  PASSED: Correctly reported as equivalent')
    ;
        writeln('  FAILED: Incorrectly reported as not equivalent')
    ),
    
    writeln('Test 4: (a & b) v (a & ~b) vs a (should be equivalent)'),
    (truth_table_equivalent((a & b) v (a & ~b), a) ->
        writeln('  PASSED: Correctly reported as equivalent')
    ;
        writeln('  FAILED: Incorrectly reported as not equivalent')
    ),
    
    writeln('Test 5: ~(a & b) vs ~a v ~b (should be equivalent - De Morgan\'s Law)'),
    (truth_table_equivalent(~(a & b), ~a v ~b) ->
        writeln('  PASSED: Correctly reported as equivalent')
    ;
        writeln('  FAILED: Incorrectly reported as not equivalent')
    ),
    
    writeln('Test 6: a v (a & b) vs a (should be equivalent - Absorption)'),
    (truth_table_equivalent(a v (a & b), a) ->
        writeln('  PASSED: Correctly reported as equivalent')
    ;
        writeln('  FAILED: Incorrectly reported as not equivalent')
    ),
    
    writeln('Test 7: (p & q & r) v (p & q & ~r) v (p & ~q & r) vs p & (q v r) (should be equivalent)'),
    (truth_table_equivalent((p & q & r) v (p & q & ~r) v (p & ~q & r), p & (q v r)) ->
        writeln('  PASSED: Correctly reported as equivalent')
    ;
        writeln('  FAILED: Incorrectly reported as not equivalent')
    ),
    
    writeln('All tests completed.').

% Run tests when loaded
:- initialization(run_tests).