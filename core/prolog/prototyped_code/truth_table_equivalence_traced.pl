% truth_table_equivalence_traced_fixed.pl - Fixed implementation with tracing for debugging
% Author: Claude
% Date: May 16, 2025
%
% This module implements semantic equivalence checking for boolean expressions
% using the truth table method with optimizations for variable handling.
% It includes detailed tracing to help with debugging and understanding the flow.

% Enable UTF-8 encoding
:- encoding(utf8).

% Create a module with exports
:- module(truth_table_equivalence_traced, [
    truth_table_equivalent/2,
    display_truth_table/1,
    compare_truth_tables/2,
    benchmark_truth_table/2,
    extract_all_variables/2,
    extract_variables/2,
    evaluate_with_assignment/3,
    generate_assignment/2,
    enable_tracing/0,
    disable_tracing/0,
    traced_demo/0
]).

% Import boolean_operators module for operator definitions
:- catch(
    use_module('../boolean_operators'),
    _,
    writeln('Warning: could not load boolean_operators module')
).

% Tracing control
:- dynamic trace_enabled/1.
:- assertz(trace_enabled(false)).  % Off until enable_tracing/0 turns it on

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
% Callers pass either text or format(Format, Args).
trace_tt(Message) :-
    trace_enabled(true), !,
    (   Message = format(Format, Args)
    ->  format(atom(Text), Format, Args)
    ;   Text = Message
    ),
    format('TRACE: ~w~n', [Text]).
trace_tt(_).

% ----------------------
% Truth Table Equivalence Checking with Tracing
% ----------------------

% Main entry point - checks if two boolean expressions are equivalent using truth tables
% FIXED: Use proper if-then-else structure that ensures correct flow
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

% Helper predicate to check equivalence using truth tables
% FIXED: Separate predicate with proper failure handling and tracing
truth_table_check(Expr1, Expr2) :-
    trace_tt('Extracting variables from both expressions'),
    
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
        trace_tt('Variable count acceptable for truth table method')
    ),
    
    trace_tt('Starting to check all possible variable assignments'),
    
    % Two expressions are equivalent if no counter-example exists
    \+ find_counterexample(Expr1, Expr2, Variables).

% Helper to find a counterexample (assignment where expressions differ)
find_counterexample(Expr1, Expr2, Variables) :-
    trace_tt('Generating an assignment'),
    generate_assignment(Variables, Assignment),
    
    trace_tt(format('Testing assignment: ~w', [Assignment])),
    
    % Evaluate both expressions with this assignment
    evaluate_with_assignment(Expr1, Assignment, Value1),
    trace_tt(format('Expression 1 evaluates to: ~w', [Value1])),
    
    evaluate_with_assignment(Expr2, Assignment, Value2),
    trace_tt(format('Expression 2 evaluates to: ~w', [Value2])),
    
    % Check if values differ
    Value1 \= Value2,
    trace_tt('Values differ - found counterexample!').

% Extract all variables from a list of expressions
extract_all_variables(Expressions, UniqueVars) :-
    trace_tt('Extracting variables from multiple expressions'),
    extract_all_variables_helper(Expressions, [], AllVars),
    trace_tt(format('Raw variable list: ~w', [AllVars])),
    sort(AllVars, UniqueVars),  % Remove duplicates
    trace_tt(format('Unique sorted variables: ~w', [UniqueVars])).

% Helper to extract variables from multiple expressions
extract_all_variables_helper([], Vars, Vars) :-
    trace_tt('Finished processing all expressions').
extract_all_variables_helper([Expr|Rest], Acc, Vars) :-
    trace_tt(format('Processing expression: ~w', [Expr])),
    extract_variables(Expr, ExprVars),
    trace_tt(format('Variables found: ~w', [ExprVars])),
    append(Acc, ExprVars, NewAcc),
    trace_tt(format('Updated accumulator: ~w', [NewAcc])),
    extract_all_variables_helper(Rest, NewAcc, Vars).

% Extract variables from a single expression
extract_variables(Expr, Variables) :-
    trace_tt(format('Extracting variables from: ~w', [Expr])),
    extract_variables(Expr, [], Variables).

extract_variables(Expr, Acc, Variables) :-
    % Handle atomic expressions (variables or constants)
    atomic(Expr) ->
        trace_tt(format('Processing atomic expression: ~w', [Expr])),
        (memberchk(Expr, [true, false]) ->
            % Constants are not variables
            trace_tt('Detected constant - not adding to variables'),
            Variables = Acc
        ;
            % Atomic expression is a variable
            trace_tt(format('Detected variable: ~w', [Expr])),
            (memberchk(Expr, Acc) ->
                trace_tt('Variable already in accumulator - skipping'),
                Variables = Acc
            ;
                trace_tt('Adding variable to accumulator'),
                Variables = [Expr|Acc]
            )
        )
    ;
    
    % Handle negation
    Expr = ~SubExpr ->
        trace_tt(format('Detected negation: ~w', [Expr])),
        extract_variables(SubExpr, Acc, Variables)
    ;
    Expr = ¬SubExpr ->  % Unicode version
        trace_tt(format('Detected Unicode negation: ~w', [Expr])),
        extract_variables(SubExpr, Acc, Variables)
    ;
    
    % Handle binary operators (AND, OR, etc.)
    Expr =.. [Op, Left, Right],
    memberchk(Op, ['&', 'v', '∧', '∨', '==>', '<=>', '→', '↔']) ->
        trace_tt(format('Detected binary operator: ~w', [Op])),
        trace_tt(format('Processing left operand: ~w', [Left])),
        extract_variables(Left, Acc, LeftVars),
        trace_tt(format('Variables after left operand: ~w', [LeftVars])),
        trace_tt(format('Processing right operand: ~w', [Right])),
        extract_variables(Right, LeftVars, Variables),
        trace_tt(format('Variables after right operand: ~w', [Variables]))
    ;
    
    % Default case
    trace_tt(format('Unrecognized expression type: ~w', [Expr])),
    Variables = Acc.

% Generate all possible variable assignments
generate_assignment(Variables, Assignment) :-
    trace_tt('Generating variable assignment'),
    maplist(assign_truth_value, Variables, Assignment),
    trace_tt(format('Generated assignment: ~w', [Assignment])).

% Assign true or false to a variable
assign_truth_value(Var, Var=Value) :-
    trace_tt(format('Assigning value to: ~w', [Var])),
    member(Value, [true, false]),
    trace_tt(format('Assigned: ~w=~w', [Var, Value])).

% Evaluate an expression under a specific assignment
evaluate_with_assignment(Expr, Assignment, Value) :-
    trace_tt(format('Evaluating expression: ~w', [Expr])),
    trace_tt(format('With assignment: ~w', [Assignment])),
    
    % Handle atomic expressions (variables or constants)
    atomic(Expr) ->
        (Expr = true ->
            trace_tt('Expression is the constant true'),
            Value = true
        ; Expr = false ->
            trace_tt('Expression is the constant false'),
            Value = false
        ;
            % Look up variable assignment
            trace_tt(format('Looking up variable ~w in assignment', [Expr])),
            (memberchk(Expr=Value, Assignment) ->
                trace_tt(format('Found variable value: ~w=~w', [Expr, Value]))
            ;
                trace_tt(format('Variable ~w not found in assignment - using default false', [Expr])),
                Value = false
            )
        )
    ;
    
    % Handle negation
    Expr = ~SubExpr ->
        trace_tt(format('Processing negation: ~w', [Expr])),
        evaluate_with_assignment(SubExpr, Assignment, SubValue),
        trace_tt(format('Subexpression evaluates to: ~w', [SubValue])),
        truth_negate(SubValue, Value),
        trace_tt(format('Negated result: ~w', [Value]))
    ;
    Expr = ¬SubExpr ->  % Unicode version
        trace_tt(format('Processing Unicode negation: ~w', [Expr])),
        evaluate_with_assignment(SubExpr, Assignment, SubValue),
        trace_tt(format('Subexpression evaluates to: ~w', [SubValue])),
        truth_negate(SubValue, Value),
        trace_tt(format('Negated result: ~w', [Value]))
    ;
    
    % Handle conjunction
    (Expr = (Left & Right) ; Expr = (Left ∧ Right)) ->
        trace_tt('Processing conjunction'),
        evaluate_with_assignment(Left, Assignment, LeftValue),
        trace_tt(format('Left operand evaluates to: ~w', [LeftValue])),
        (LeftValue = false -> 
            % Short-circuit evaluation
            trace_tt('Short-circuit evaluation: AND with false left operand'),
            Value = false
        ;
            trace_tt('Evaluating right operand of AND'),
            evaluate_with_assignment(Right, Assignment, RightValue),
            trace_tt(format('Right operand evaluates to: ~w', [RightValue])),
            truth_and(LeftValue, RightValue, Value),
            trace_tt(format('Conjunction result: ~w', [Value]))
        )
    ;
    
    % Handle disjunction
    (Expr = (Left v Right) ; Expr = (Left ∨ Right)) ->
        trace_tt('Processing disjunction'),
        evaluate_with_assignment(Left, Assignment, LeftValue),
        trace_tt(format('Left operand evaluates to: ~w', [LeftValue])),
        (LeftValue = true -> 
            % Short-circuit evaluation
            trace_tt('Short-circuit evaluation: OR with true left operand'),
            Value = true
        ;
            trace_tt('Evaluating right operand of OR'),
            evaluate_with_assignment(Right, Assignment, RightValue),
            trace_tt(format('Right operand evaluates to: ~w', [RightValue])),
            truth_or(LeftValue, RightValue, Value),
            trace_tt(format('Disjunction result: ~w', [Value]))
        )
    ;
    
    % Handle implication
    (Expr = (Left ==> Right) ; Expr = (Left → Right)) ->
        trace_tt('Processing implication'),
        evaluate_with_assignment(Left, Assignment, LeftValue),
        trace_tt(format('Left operand evaluates to: ~w', [LeftValue])),
        (LeftValue = false -> 
            % Short-circuit evaluation for implication
            trace_tt('Short-circuit evaluation: false implies anything is true'),
            Value = true
        ;
            trace_tt('Evaluating right operand of implication'),
            evaluate_with_assignment(Right, Assignment, RightValue),
            trace_tt(format('Right operand evaluates to: ~w', [RightValue])),
            truth_implies(LeftValue, RightValue, Value),
            trace_tt(format('Implication result: ~w', [Value]))
        )
    ;
    
    % Handle equivalence
    (Expr = (Left <=> Right) ; Expr = (Left ↔ Right)) ->
        trace_tt('Processing equivalence'),
        evaluate_with_assignment(Left, Assignment, LeftValue),
        trace_tt(format('Left operand evaluates to: ~w', [LeftValue])),
        evaluate_with_assignment(Right, Assignment, RightValue),
        trace_tt(format('Right operand evaluates to: ~w', [RightValue])),
        truth_equivalent(LeftValue, RightValue, Value),
        trace_tt(format('Equivalence result: ~w', [Value]))
    ;
    
    % Default case (shouldn't happen)
    format('ERROR: Unknown expression type: ~w~n', [Expr]),
    trace_tt(format('ERROR: Unknown expression type: ~w', [Expr])),
    Value = false.

% Truth value operations
truth_negate(true, false) :- trace_tt('Negating true -> false').
truth_negate(false, true) :- trace_tt('Negating false -> true').

truth_and(true, true, true) :- trace_tt('AND: true & true -> true').
truth_and(true, false, false) :- trace_tt('AND: true & false -> false').
truth_and(false, true, false) :- trace_tt('AND: false & true -> false').
truth_and(false, false, false) :- trace_tt('AND: false & false -> false').

truth_or(true, true, true) :- trace_tt('OR: true v true -> true').
truth_or(true, false, true) :- trace_tt('OR: true v false -> true').
truth_or(false, true, true) :- trace_tt('OR: false v true -> true').
truth_or(false, false, false) :- trace_tt('OR: false v false -> false').

truth_implies(true, true, true) :- trace_tt('IMPLIES: true => true -> true').
truth_implies(true, false, false) :- trace_tt('IMPLIES: true => false -> false').
truth_implies(false, true, true) :- trace_tt('IMPLIES: false => true -> true').
truth_implies(false, false, true) :- trace_tt('IMPLIES: false => false -> true').

truth_equivalent(true, true, true) :- trace_tt('EQUIV: true <=> true -> true').
truth_equivalent(true, false, false) :- trace_tt('EQUIV: true <=> false -> false').
truth_equivalent(false, true, false) :- trace_tt('EQUIV: false <=> true -> false').
truth_equivalent(false, false, true) :- trace_tt('EQUIV: false <=> false -> true').

% ----------------------
% Truth Table Visualization
% ----------------------

% Display a complete truth table for an expression
display_truth_table(Expr) :-
    trace_tt(format('Generating truth table for: ~w', [Expr])),
    
    % Extract variables
    extract_variables(Expr, Variables),
    trace_tt(format('Variables found: ~w', [Variables])),
    
    % Check if feasible
    length(Variables, NumVars),
    trace_tt(format('Number of variables: ~w', [NumVars])),
    (NumVars > 10 ->
        % Too many variables for nice display
        trace_tt('Too many variables for display - aborting'),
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
        trace_tt('Generating all possible assignments'),
        findall(Assignment,
                generate_assignment(Variables, Assignment),
                AllAssignments),
        trace_tt(format('Generated ~w assignments', [length(AllAssignments)])),
        maplist(print_table_row(Expr, Variables), AllAssignments)
    ).

% Print a single row of the truth table
print_table_row(Expr, Variables, Assignment) :-
    trace_tt(format('Printing row for assignment: ~w', [Assignment])),
    
    % Print variable values
    maplist(print_variable_value(Assignment), Variables),
    
    % Evaluate expression
    evaluate_with_assignment(Expr, Assignment, Result),
    trace_tt(format('Expression evaluates to: ~w', [Result])),
    
    % Print result with separator
    format('|\t~w~n', [Result]).

% Print a variable's value for the truth table
print_variable_value(Assignment, Variable) :-
    trace_tt(format('Printing value for variable: ~w', [Variable])),
    (memberchk(Variable=Value, Assignment) ->
        trace_tt(format('Value found: ~w', [Value])),
        format('~w\t', [Value])
    ;
        trace_tt('Value not found - using ?'),
        format('?\t')
    ).

% Helper to repeat a string
repeat_string(_, 0, '') :- !.
repeat_string(String, Count, Result) :-
    Count > 0,
    NewCount is Count - 1,
    repeat_string(String, NewCount, Rest),
    string_concat(String, Rest, Result).

% Display a comparative truth table for two expressions
compare_truth_tables(Expr1, Expr2) :-
    trace_tt(format('Comparing expressions: ~w and ~w', [Expr1, Expr2])),
    
    % Extract variables
    extract_all_variables([Expr1, Expr2], Variables),
    trace_tt(format('Variables found: ~w', [Variables])),
    
    % Check if feasible
    length(Variables, NumVars),
    trace_tt(format('Number of variables: ~w', [NumVars])),
    (NumVars > 8 ->
        % Too many variables for nice display
        trace_tt('Too many variables for comparison - aborting'),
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
        trace_tt('Generating all possible assignments'),
        findall(Assignment,
                generate_assignment(Variables, Assignment),
                AllAssignments),
        trace_tt(format('Generated ~w assignments', [length(AllAssignments)])),
        
        maplist(print_comparison_row(Expr1, Expr2, Variables), AllAssignments),
        
        % Count number of matching and non-matching rows
        trace_tt('Counting matching/non-matching rows'),
        count_matching_rows(Expr1, Expr2, AllAssignments, Matches, Total),
        trace_tt(format('Matches: ~w, Total: ~w', [Matches, Total])),
        
        % Check if the expressions are equivalent
        (Matches = Total ->
            trace_tt('All rows match - expressions are equivalent'),
            format('~nResult: Expressions are equivalent (all ~w outputs match)~n', [Total])
        ;
            trace_tt('Some rows do not match - expressions are not equivalent'),
            format('~nResult: Expressions are NOT equivalent (~w of ~w outputs differ)~n', 
                  [Total - Matches, Total])
        )
    ).

% Print a comparison row for two expressions
print_comparison_row(Expr1, Expr2, Variables, Assignment) :-
    trace_tt(format('Printing comparison row for assignment: ~w', [Assignment])),
    
    % Print variable values
    maplist(print_variable_value(Assignment), Variables),
    
    % Evaluate both expressions
    evaluate_with_assignment(Expr1, Assignment, Result1),
    trace_tt(format('Expression 1 evaluates to: ~w', [Result1])),
    
    evaluate_with_assignment(Expr2, Assignment, Result2),
    trace_tt(format('Expression 2 evaluates to: ~w', [Result2])),
    
    % Determine if equal
    (Result1 = Result2 ->
        trace_tt('Results match'),
        EqualStr = 'Yes'
    ;
        trace_tt('Results differ'),
        EqualStr = 'No'
    ),
    
    % Print results
    format('|\t~w\t~w\t~w~n', [Result1, Result2, EqualStr]).

% Count matching rows between two expressions
count_matching_rows(Expr1, Expr2, Assignments, Matches, Total) :-
    trace_tt('Counting matching rows'),
    length(Assignments, Total),
    trace_tt(format('Total assignments: ~w', [Total])),
    count_matches(Expr1, Expr2, Assignments, 0, Matches).

count_matches(_, _, [], Matches, Matches) :-
    trace_tt(format('Final match count: ~w', [Matches])).
count_matches(Expr1, Expr2, [Assignment|Rest], Acc, Matches) :-
    trace_tt(format('Checking assignment: ~w', [Assignment])),
    evaluate_with_assignment(Expr1, Assignment, Result1),
    trace_tt(format('Expression 1 result: ~w', [Result1])),
    evaluate_with_assignment(Expr2, Assignment, Result2),
    trace_tt(format('Expression 2 result: ~w', [Result2])),
    (Result1 = Result2 ->
        trace_tt('Results match - incrementing counter'),
        NewAcc is Acc + 1
    ;
        trace_tt('Results differ - counter unchanged'),
        NewAcc = Acc
    ),
    trace_tt(format('Current match count: ~w', [NewAcc])),
    count_matches(Expr1, Expr2, Rest, NewAcc, Matches).

% ----------------------
% Performance Measurement
% ----------------------

% Measure time to check equivalence
benchmark_truth_table(Expr1, Expr2) :-
    trace_tt(format('Benchmarking equivalence of: ~w and ~w', [Expr1, Expr2])),
    
    % Extract variables first to check feasibility
    extract_all_variables([Expr1, Expr2], Variables),
    length(Variables, NumVars),
    trace_tt(format('Number of variables: ~w', [NumVars])),
    
    % Check if we can reasonably use truth tables
    (NumVars > 15 ->
        trace_tt('Too many variables for benchmark - aborting'),
        format('Error: Too many variables (~w) for truth table method (limit: 15)~n', [NumVars]),
        fail
    ;
        % Print variables
        format('Checking equivalence with ~w variables: ~w~n', [NumVars, Variables]),
        
        % Measure time
        trace_tt('Starting benchmark timing'),
        get_time(Start),
        
        % Run the check
        trace_tt('Running equivalence check'),
        (catch(
            (truth_table_equivalent(Expr1, Expr2) ->
                trace_tt('Expressions are equivalent'),
                Result = 'equivalent'
            ;
                trace_tt('Expressions are not equivalent'),
                Result = 'not equivalent'
            ),
            Error,
            (trace_tt(format('Error during check: ~w', [Error])),
             format('Error during check: ~w~n', [Error]), 
             Result = 'error',
             fail)
        ) ->
            true
        ;
            trace_tt('Check failed'),
            Result = 'check failed'
        ),
        
        % Calculate elapsed time
        get_time(End),
        ElapsedMs is (End - Start) * 1000,
        trace_tt(format('Benchmark complete, time: ~w ms', [ElapsedMs])),
        
        % Print results
        format('Benchmark results:~n'),
        format('  Expression 1: ~w~n', [Expr1]),
        format('  Expression 2: ~w~n', [Expr2]),
        format('  Result: ~w~n', [Result]),
        format('  Time: ~3f ms~n', [ElapsedMs])
    ).

% ----------------------
% Test Cases
% ----------------------

% Demo with tracing on (it's off otherwise):
%   ?- truth_table_equivalence_traced:traced_demo.
traced_demo :-
    setup_call_cleanup(enable_tracing, run_tests, disable_tracing).

% Test the truth table equivalence checker
run_tests :-
    writeln('=== Testing Truth Table Equivalence Checker (Traced Version) ==='),
    
    % Test case 1: Simple equivalence
    test_tt_equivalence('Simple test',
                    a & b,
                    b & a),
    
    % Test case 2: De Morgan's law
    test_tt_equivalence('De Morgan\'s law',
                    ~(a & b),
                    ~a v ~b),
    
    % Test case 3: Distributive property
    test_tt_equivalence('Distributive property',
                    a & (b v c),
                    (a & b) v (a & c)),
    
    % Test case 4: Double factoring
    test_tt_equivalence('Double factoring',
                    (a & b) v (a & c) v (d & b) v (d & c),
                    (a v d) & (b v c)),
    
    % Test case 5: Non-equivalent expressions
    test_tt_non_equivalent('Non-equivalent expressions',
                    a & b,
                    a v b),
    
    % Test case 6: Complementary literals
    test_tt_equivalence('Complementary literals',
                    (a & b) v (a & ~b),
                    a),
    
    % Test case 7: Complex factoring
    test_tt_equivalence('Complex factoring',
                    (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d),
                    a & ((b v e) & (c v d))),
    
    writeln('All tests completed.').

% Helper to test a specific equivalence case
test_tt_equivalence(Name, Expr1, Expr2) :-
    format('~w: ', [Name]),
    trace_tt(format('Testing equivalence case: ~w', [Name])),
    
    % Check equivalence properly with explicit if-then-else
    (truth_table_equivalent(Expr1, Expr2) ->
        trace_tt('Test passed - expressions are equivalent'),
        writeln('✓ Equivalent')
    ;
        trace_tt('Test failed - expressions are not equivalent'),
        writeln('✗ Not equivalent')
    ).

% Helper for testing non-equivalent expressions
test_tt_non_equivalent(Name, Expr1, Expr2) :-
    format('~w: ', [Name]),
    trace_tt(format('Testing non-equivalence case: ~w', [Name])),
    
    % Check equivalence (expecting failure)
    (truth_table_equivalent(Expr1, Expr2) ->
        trace_tt('Test failed - expressions incorrectly reported as equivalent'),
        writeln('✗ Incorrectly reported as equivalent')
    ;
        trace_tt('Test passed - expressions correctly reported as not equivalent'),
        writeln('✓ Correctly reported as not equivalent')
    ).

% Run tests when loaded
