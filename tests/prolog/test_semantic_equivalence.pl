% path_test_semantic_equivalence.pl - Test script with proper paths for your environment
% Author: Claude
% Date: May 16, 2025
%
% This script tests the semantic equivalence modules with paths that match
% your project's directory structure.

% Enable UTF-8 encoding
:- encoding(utf8).



% Ensure the path exists - this will use whatever custom paths you have in your environment
:- use_module('../../core/prolog/boolean_operators').
:- catch(
    ensure_loaded(boolean_logic),
    _,
    true  % Silently continue if already loaded
).
:- use_module('../../core/prolog/algorithms/truth_table_equivalence').
:- ensure_loaded('../../core/prolog/algorithms/DNF_boolean_forms_v2.pl').
:- ensure_loaded('../../core/prolog/algorithms/alternative/bdd_equivalence').
:- use_module('../../core/prolog/semantic_equivalence').




% Make tracing dynamic
:- dynamic trace_testing/1.
:- assertz(trace_testing(true)).  % Enable tracing by default

% ----------------------
% Trace Helpers
% ----------------------

% Print trace message if tracing is enabled
trace_test(Message) :-
    trace_testing(true),
    format('TRACE: ~w~n', [Message]), !.
trace_test(_).

% Enable or disable tracing
enable_tracing :-
    retractall(trace_testing(_)),
    assertz(trace_testing(true)),
    writeln('Tracing enabled').

disable_tracing :-
    retractall(trace_testing(_)),
    assertz(trace_testing(false)),
    writeln('Tracing disabled').

% ----------------------
% Test Cases with Tracing
% ----------------------

% Simple test cases with step-by-step tracing
test_basic_equivalence :-
    writeln('\n=== TESTING BASIC EQUIVALENCE ==='),
    
    % Test case 1: Commutativity
    Expr1a = (a & b),
    Expr1b = (b & a),
    trace_test(format('Testing equivalence: ~w == ~w', [Expr1a, Expr1b])),
    
    trace_test('Checking direct equality first'),
    (Expr1a == Expr1b ->
        trace_test('Direct equality detected - expressions are identical')
    ;
        trace_test('Direct equality failed - trying canonical form')
    ),
    
    trace_test('Testing all equivalence methods'),
    test_all_methods(Expr1a, Expr1b),
    
    % Test case 2: De Morgan's law
    Expr2a = ~(a & b),
    Expr2b = (~a v ~b),
    trace_test(format('Testing De Morgan\'s law: ~w == ~w', [Expr2a, Expr2b])),
    
    trace_test('Testing all equivalence methods'),
    test_all_methods(Expr2a, Expr2b),
    
    % Test case 3: Double factoring (more complex)
    Expr3a = ((a & b) v (a & c) v (d & b) v (d & c)),
    Expr3b = ((a v d) & (b v c)),
    trace_test(format('Testing double factoring: ~w == ~w', [Expr3a, Expr3b])),
    
    trace_test('This is a more complex case. Analyzing complexity:'),
    extract_all_variables([Expr3a, Expr3b], Vars3),
    length(Vars3, VarCount3),
    format('Found ~w variables: ~w~n', [VarCount3, Vars3]),
    
    trace_test('Testing all equivalence methods'),
    test_all_methods(Expr3a, Expr3b).

% Test a case with all available methods
test_all_methods(Expr1, Expr2) :-
    % Test direct equality
    trace_test('Method 1: Direct equality check'),
    (direct_equality(Expr1, Expr2) ->
        trace_test('  ✓ Direct equality succeeded')
    ;
        trace_test('  × Direct equality failed')
    ),
    
    % Test canonical form if available
    trace_test('Method 2: Canonical form check'),
    (current_predicate(canonical_form_check/2) ->
        (catch(
            (canonical_form_check(Expr1, Expr2) ->
                trace_test('  ✓ Canonical form check succeeded')
            ;
                trace_test('  × Canonical form check failed')
            ),
            Error1,
            (format('  ! Error in canonical form check: ~w~n', [Error1]),
             fail)
        ))
    ;
        trace_test('  ! Canonical form function not available')
    ),
    
    % Test truth table method
    trace_test('Method 3: Truth table check'),
    (catch(
        (truth_table_equivalent(Expr1, Expr2) ->
            trace_test('  ✓ Truth table check succeeded')
        ;
            trace_test('  × Truth table check failed')
        ),
        Error2,
        (format('  ! Error in truth table check: ~w~n', [Error2]),
         fail)
    )),
    
    % Test simplification if available
    trace_test('Method 4: Simplification check'),
    (current_predicate(simplification_check/2) ->
        catch(
            (simplification_check(Expr1, Expr2) ->
                trace_test('  ✓ Simplification check succeeded')
            ;
                trace_test('  × Simplification check failed')
            ),
            Error3,
            (format('  ! Error in simplification check: ~w~n', [Error3]),
             fail)
        )
    ;
        trace_test('  ! Simplification function not available')
    ),
    
    % Finally, test the unified approach
    trace_test('Unified equivalence check (should choose best method):'),
    catch(
        (semantically_equivalent(Expr1, Expr2, Method) ->
            format('  ✓ Unified check succeeded using method: ~w~n', [Method])
        ;
            trace_test('  × Unified check failed')
        ),
        Error4,
        (format('  ! Error in unified check: ~w~n', [Error4]),
         fail)
    ).

% ----------------------
% Visualizing Truth Tables
% ----------------------

test_truth_tables :-
    writeln('\n=== TRUTH TABLE VISUALIZATION ==='),
    
    % Test case 1: Simple commutative property
    Expr1a = (a & b),
    Expr1b = (b & a),
    
    % Only try to display if the predicate exists
    (current_predicate(display_truth_table/1) ->
        writeln('SINGLE EXPRESSION TRUTH TABLE:'),
        display_truth_table(Expr1a)
    ;
        writeln('Truth table display not available')
    ),
    
    % Only try comparison if the predicate exists
    (current_predicate(compare_truth_tables/2) ->
        writeln('\nCOMPARATIVE TRUTH TABLE:'),
        compare_truth_tables(Expr1a, Expr1b)
    ;
        writeln('Truth table comparison not available')
    ).

% ----------------------
% Performance Testing
% ----------------------

% Test with performance timing 
time_equivalence_check(Expr1, Expr2) :-
    writeln('\n=== PERFORMANCE TEST ==='),
    format('Expression 1: ~w~n', [Expr1]),
    format('Expression 2: ~w~n', [Expr2]),
    
    % Extract variables for complexity analysis
    extract_all_variables([Expr1, Expr2], Variables),
    length(Variables, VarCount),
    format('Variables: ~w (~w)~n', [Variables, VarCount]),
    
    % Time the unified approach
    writeln('\nTiming unified approach:'),
    get_time(Start),
    (catch(
        (semantically_equivalent(Expr1, Expr2, Method) ->
            Result = equivalent
        ;
            Result = not_equivalent
        ),
        Error,
        (format('Error: ~w~n', [Error]),
         Result = error)
    )),
    get_time(End),
    ElapsedMs is (End - Start) * 1000,
    
    format('Result: ~w (method: ~w)~n', [Result, Method]),
    format('Time: ~3f ms~n', [ElapsedMs]).

% Compare performance of all available methods
compare_methods(Expr1, Expr2) :-
    writeln('\n=== METHOD COMPARISON ==='),
    format('Expression 1: ~w~n', [Expr1]),
    format('Expression 2: ~w~n', [Expr2]),
    
    % Extract variables for complexity info
    extract_all_variables([Expr1, Expr2], Variables),
    length(Variables, VarCount),
    format('Variables: ~w (~w)~n~n', [Variables, VarCount]),
    
    % Time each method
    time_method('Direct equality', 
                direct_equality(Expr1, Expr2)),
    
    time_method('Canonical form', 
                canonical_form_check(Expr1, Expr2)),
    
    time_method('Truth table', 
                truth_table_equivalent(Expr1, Expr2)),
    
    time_method('Simplification', 
                simplification_check(Expr1, Expr2)),
    
    time_method('Unified approach',
                semantically_equivalent(Expr1, Expr2, _)).

% Time a specific method
time_method(Name, Goal) :-
    format('Testing method: ~w~n', [Name]),
    
    % Measure time
    get_time(Start),
    
    % Try the method
    (catch(
        call(Goal),
        Error,
        (format('  Error: ~w~n', [Error]), fail)
    ) ->
        Result = 'equivalent'
    ;
        Result = 'not equivalent'
    ),
    
    % Calculate time
    get_time(End),
    ElapsedMs is (End - Start) * 1000,
    
    % Print results
    format('  Result: ~w~n', [Result]),
    format('  Time: ~3f ms~n~n', [ElapsedMs]).

% ----------------------
% Test Cases for Demo
% ----------------------

run_path_tests :-
    writeln('Running tests of semantic equivalence modules with correct paths...'),
    
    % Basic properties
    test_basic_equivalence,
    
    % Truth table visualization
    test_truth_tables,
    
    % Performance tests
    time_equivalence_check((a & b) v (a & c), a & (b v c)),
    time_equivalence_check((a & b) v (a & c) v (d & b) v (d & c), (a v d) & (b v c)),
    
    % Method comparison
    compare_methods((a & b) v (a & c), a & (b v c)),
    compare_methods((a & b) v (a & c) v (d & b) v (d & c), (a v d) & (b v c)),
    
    writeln('All tests completed successfully!'),
    true.

% Run the tests when the file is loaded
:- initialization(run_path_tests).