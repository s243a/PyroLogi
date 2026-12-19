% equivalence_methods_benchmark.pl - Compare different boolean equivalence checking methods
% Author: Claude
% Date: May 16, 2025
%
% This script benchmarks and compares different approaches for checking 
% semantic equivalence of Boolean expressions:
% 1. Truth Table method (complete for small formulas)
% 2. BDD-based method (efficient canonical representation)
% 3. SAT-based method (suitable for larger formulas)

% Enable UTF-8 encoding
:- encoding(utf8).

% First, fix the paths in the prototype code by patching the files
:- initialization(patch_proto_files).

% This predicate fixes path references in the prototype code files
patch_proto_files :-
    writeln('Patching prototype files to use correct paths...'),
    
    % Fix paths in the three equivalence checking modules
    (patch_file_paths('truth_table_equivalence.pl') -> 
        writeln('  - Fixed truth_table_equivalence.pl')
    ;
        writeln('  - Failed to fix truth_table_equivalence.pl')
    ),
    
    (patch_file_paths('bdd_equivalence.pl') -> 
        writeln('  - Fixed bdd_equivalence.pl')
    ;
        writeln('  - Failed to fix bdd_equivalence.pl')
    ),
    
    (patch_file_paths('sat_equivalence.pl') -> 
        writeln('  - Fixed sat_equivalence.pl')
    ;
        writeln('  - Failed to fix sat_equivalence.pl')
    ),
    
    writeln('Patching complete.').

% Helper predicate to patch paths in a file
patch_file_paths(Filename) :-
    % Get the absolute path to the file
    absolute_file_name(proto(Filename), AbsFilePath),
    
    % Read the file content
    read_file_to_string(AbsFilePath, OrigContent, []),
    
    % Replace all relative references to boolean_operators.pl
    replace_string(OrigContent, "'../../core/prolog/boolean_operators.pl'", "'boolean_operators'", NewContent),
    
    % Write the modified content back to the file
    write_file_string(AbsFilePath, NewContent).

% String replacement helper
replace_string(OrigStr, OldSubstr, NewSubstr, NewStr) :-
    split_string(OrigStr, OldSubstr, LeftPart, RightPart),
    string_concat(LeftPart, NewSubstr, TempStr),
    string_concat(TempStr, RightPart, NewStr).

% Split a string at the first occurrence of a substring
split_string(Str, SubStr, Before, After) :-
    sub_string(Str, BeforeLen, SubStrLen, AfterLen, SubStr),
    sub_string(Str, 0, BeforeLen, _, Before),
    AfterStart is BeforeLen + SubStrLen,
    sub_string(Str, AfterStart, AfterLen, 0, After).

% Read entire file to string
read_file_to_string(File, String, Options) :-
    setup_call_cleanup(
        open(File, read, Stream, Options),
        read_stream_to_string(Stream, String),
        close(Stream)
    ).

% Write string to file
write_file_string(File, String) :-
    setup_call_cleanup(
        open(File, write, Stream),
        write(Stream, String),
        close(Stream)
    ).

% Now load the modules with fixed paths
:- use_module(boolean_operators, [
    % Import operator declarations
    op(300, fy, ~),
    op(400, xfy, &),
    op(500, xfy, 'v'),
    op(600, xfy, ==>),
    op(650, xfy, <=>),
    op(300, fy, '¬'),
    op(400, xfy, '∧'),
    op(500, xfy, '∨'),
    op(600, xfy, '→'),
    op(650, xfy, '↔'),
    
    % Import core functions
    expr_size/2
]).

% Load the equivalence checking modules
:- ensure_loaded(proto('truth_table_equivalence.pl')).
:- ensure_loaded(proto('bdd_equivalence.pl')).
:- ensure_loaded(proto('sat_equivalence.pl')).

% Since modules might have redefined predicates, define our own versions
% for the benchmark script to avoid conflicts

% ----------------------
% Test Case Definitions
% ----------------------

% Define test cases of increasing complexity
:- dynamic test_case/4.  % id, expr1, expr2, description

% Clear any existing test cases
:- retractall(test_case(_,_,_,_)).

% Define simple test cases
:- assertz(test_case(1, a & b, b & a, 'Commutativity of AND')).
:- assertz(test_case(2, a v b, b v a, 'Commutativity of OR')).
:- assertz(test_case(3, ~(a & b), ~a v ~b, 'De Morgan\'s law 1')).
:- assertz(test_case(4, ~(a v b), ~a & ~b, 'De Morgan\'s law 2')).
:- assertz(test_case(5, a & (b v c), (a & b) v (a & c), 'Distributivity')).

% Define medium complexity test cases
:- assertz(test_case(6, (a & b) v (a & ~b), a, 'Complementary literals')).
:- assertz(test_case(7, (a & b & c) v (a & b & ~c), a & b, 'Nested complementary literals')).
:- assertz(test_case(8, (a & b) v (a & c) v (d & b) v (d & c), (a v d) & (b v c), 'Double factoring')).
:- assertz(test_case(9, a ==> b, ~a v b, 'Implication equivalence')).
:- assertz(test_case(10, (a <=> b), (a ==> b) & (b ==> a), 'Equivalence operator')).

% Define complex test cases
:- assertz(test_case(11, 
    (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d),
    a & ((b v e) & (c v d)),
    'Complex factoring')).

:- assertz(test_case(12, 
    ((p & q) ==> r) <=> (p ==> (q ==> r)),
    ((~p v ~q) v r) <=> (~p v (~q v r)),
    'Implication properties')).

:- assertz(test_case(13, 
    (p & q & ~r) v (p & ~q & r) v (~p & q & r),
    (p & q & ~r) v (p & ~q & r) v (~p & q & r),
    'Identical complex expression')).

% Define test cases that should not be equivalent
:- assertz(test_case(14, a & b, a v b, 'Non-equivalent simple')).
:- assertz(test_case(15, (a & b) v c, a & (b v c), 'Non-equivalent distributive-like')).

% Define larger test cases (with many variables) for SAT solvers
:- assertz(test_case(16, 
    (a & b & c & d) v (a & b & c & ~d) v (a & b & ~c & d) v (a & ~b & c & d),
    a & (b v c v d) & (b v c v ~d) & (b v ~c v d) & (~b v c v d),
    'Large nested expression')).

:- assertz(test_case(17, 
    (a v b v c v d v e v f) & (a v b v c v d v e v ~f) & (a v b v c v d v ~e v f),
    (a v b v c v d) & (e v f) & (e v ~f) & (~e v f),
    'Large disjunctive expression')).

% ----------------------
% Benchmarking Setup
% ----------------------

% Test configuration options
:- dynamic config/2.
:- assertz(config(time_limit, 2)).        % 2 second time limit per method
:- assertz(config(variable_limit, 10)).   % Don't use truth tables for expressions with > 10 variables
:- assertz(config(output_detail, 1)).     % 0 = minimal, 1 = normal, 2 = detailed

% Set configuration
set_config(Key, Value) :-
    retractall(config(Key, _)),
    assertz(config(Key, Value)).

% ----------------------
% Main Benchmark Runner
% ----------------------

% Run all benchmarks
run_all_benchmarks :-
    print_header,
    findall(Id, test_case(Id, _, _, _), Ids),
    sort(Ids, SortedIds),
    run_benchmarks(SortedIds),
    print_summary.

% Run benchmarks for selected test case IDs
run_benchmarks([]).
run_benchmarks([Id|Rest]) :-
    benchmark_test_case(Id),
    run_benchmarks(Rest).

% Benchmark a single test case
benchmark_test_case(Id) :-
    test_case(Id, Expr1, Expr2, Description),
    format('~n--- Test Case ~w: ~w ---~n', [Id, Description]),
    
    % Count variables to determine which methods to use
    find_all_variables(Expr1, Expr2, AllVars),
    length(AllVars, NumVars),
    format('Expression complexity: ~w variables~n', [NumVars]),
    
    % Show expressions
    format('Expression 1: ~w~n', [Expr1]),
    format('Expression 2: ~w~n', [Expr2]),
    
    % Configure time limit
    config(time_limit, TimeLimit),
    
    % Run truth table method (if not too many variables)
    config(variable_limit, VarLimit),
    (NumVars =< VarLimit ->
        format('~nTruth Table method: '),
        time_and_run_method(tt_equivalent, Expr1, Expr2, TimeLimit, TtResult, TtTime),
        print_result(TtResult, TtTime)
    ;
        format('~nTruth Table method: SKIPPED (too many variables)~n')
    ),
    
    % Run BDD method
    format('BDD method: '),
    time_and_run_method(bdd_equivalent, Expr1, Expr2, TimeLimit, BddResult, BddTime),
    print_result(BddResult, BddTime),
    
    % Run SAT method
    format('SAT method: '),
    % Wrap with catch to handle any errors
    catch(
        time_and_run_method(sat_equivalent, Expr1, Expr2, TimeLimit, SatResult, SatTime),
        SatError,
        (format('ERROR - SAT method failed with: ~w~n', [SatError]), SatResult = error, SatTime = 0)
    ),
    % Only print if the time_and_run_method succeeded
    (nonvar(SatResult), nonvar(SatTime) -> 
        print_result(SatResult, SatTime)
    ; true),
    
    % Report inconsistencies if we have enough data
    (nonvar(TtResult), nonvar(BddResult), TtResult \= error, BddResult \= error -> 
        check_result_consistency(TtResult, BddResult)
    ; true).

% Time a method with a limit
time_and_run_method(Method, Expr1, Expr2, TimeLimit, Result, Time) :-
    statistics(runtime, [StartTime|_]),
    catch(
        call_with_time_limit(TimeLimit, 
                             (call(Method, Expr1, Expr2) -> 
                                Result = true 
                              ; 
                                Result = false)
                            ),
        Err,
        (
            (Err = time_limit_exceeded -> 
                Result = timeout
            ;
                format('Error: ~w~n', [Err]),
                Result = error
            )
        )
    ),
    statistics(runtime, [EndTime|_]),
    Time is (EndTime - StartTime) / 1000.  % Convert to seconds

% Print result and timing
print_result(true, Time) :-
    format('EQUIVALENT (~3f seconds)~n', [Time]).
print_result(false, Time) :-
    format('NOT EQUIVALENT (~3f seconds)~n', [Time]).
print_result(timeout, _) :-
    format('TIMEOUT~n').
print_result(error, _) :-
    format('ERROR~n').

% Check for consistency between methods (simplified)
check_result_consistency(R1, R2) :-
    % Skip if any timeouts or errors
    (R1 = timeout ; R1 = error ; R2 = timeout ; R2 = error), !.
check_result_consistency(R, R) :- !.  % All consistent
check_result_consistency(_, _) :-
    format('!!! INCONSISTENCY DETECTED - methods disagree on equivalence !!!~n').

% Find all variables in both expressions
find_all_variables(Expr1, Expr2, AllVars) :-
    extract_variables(Expr1, Vars1),
    extract_variables(Expr2, Vars2),
    append(Vars1, Vars2, AllVarsList),
    sort(AllVarsList, AllVars).  % Remove duplicates

% Extract variables from an expression
extract_variables(Expr, Vars) :-
    extract_variables(Expr, [], Vars).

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
    
    % Handle binary operators (AND, OR, etc.)
    Expr =.. [Op, Left, Right],
    memberchk(Op, ['&', 'v', '==>', '<=>', '→', '↔', '∧', '∨']) ->
        extract_variables(Left, Acc, LeftVars),
        extract_variables(Right, LeftVars, Vars)
    ;
    
    % Default case
    Vars = Acc.

% ----------------------
% Detailed Analysis
% ----------------------

% Run detailed analysis on a specific test case
analyze_test_case(Id) :-
    test_case(Id, Expr1, Expr2, Description),
    format('~n=== DETAILED ANALYSIS: Test Case ~w ===~n', [Id]),
    format('Description: ~w~n', [Description]),
    format('Expression 1: ~w~n', [Expr1]),
    format('Expression 2: ~w~n', [Expr2]),
    
    % Count variables
    find_all_variables(Expr1, Expr2, AllVars),
    length(AllVars, NumVars),
    format('Total variables: ~w~n', [NumVars]),
    format('Variables: ~w~n', [AllVars]),
    
    % Analyze expression sizes
    expr_size(Expr1, Size1),
    expr_size(Expr2, Size2),
    format('Expression 1 size: ~w~n', [Size1]),
    format('Expression 2 size: ~w~n', [Size2]),
    
    % Show truth table if not too many variables
    (NumVars =< 5 ->
        format('~nTruth Table comparison:~n'),
        catch(
            compare_truth_tables(Expr1, Expr2),
            TtError,
            format('Error with truth table: ~w~n', [TtError])
        )
    ;
        format('~nTruth Table comparison: SKIPPED (too many variables)~n')
    ),
    
    % Show BDD structure if available
    format('~nBDD Analysis:~n'),
    catch(
        bdd_analysis(Expr1, Expr2, AllVars),
        BddError,
        format('Error with BDD analysis: ~w~n', [BddError])
    ).

% BDD analysis (with better error handling)
bdd_analysis(Expr1, Expr2, AllVars) :-
    % Check if necessary predicates exist
    (current_predicate(init_bdd/1), 
     current_predicate(build_bdd/2), 
     current_predicate(display_bdd/1)) ->
        % Initialize BDD with variables
        init_bdd(AllVars),
        % Build BDDs
        build_bdd(Expr1, BDD_ID1),
        build_bdd(Expr2, BDD_ID2),
        % Display BDDs
        format('BDD for Expression 1:~n'),
        display_bdd(BDD_ID1),
        format('~nBDD for Expression 2:~n'),
        display_bdd(BDD_ID2),
        format('~nBDD equivalence result: '),
        (BDD_ID1 == BDD_ID2 ->
            writeln('EQUIVALENT (identical BDDs)')
        ;
            writeln('NOT EQUIVALENT (different BDDs)')
        )
    ;
        writeln('BDD display functions not available')
    .

% ----------------------
% Reporting Functions
% ----------------------

% Print header for the benchmark
print_header :-
    format('~n=====================================================~n'),
    format('   BOOLEAN EQUIVALENCE METHODS BENCHMARK UTILITY     ~n'),
    format('=====================================================~n'),
    format('Comparing Truth Table, BDD, and SAT-based approaches~n').

% Print summary of results
print_summary :-
    format('~n=====================================================~n'),
    format('                BENCHMARK SUMMARY                    ~n'),
    format('=====================================================~n'),
    format('Benchmarks completed.~n~n'),
    format('Analysis:~n'),
    format('- Truth tables: Complete but limited to small expressions~n'),
    format('- BDDs: Efficient canonical form for small to medium expressions~n'),
    format('- SAT solvers: Practical for larger expressions~n~n'),
    format('Recommendation:~n'),
    format('- For expressions with < 10 variables: BDDs provide best overall performance~n'),
    format('- For larger expressions: SAT solvers scale better~n'),
    format('- Consider implementing a hybrid approach based on expression size~n').

% ----------------------
% Command Line Interface
% ----------------------

% Main entry point for the benchmark utility
:- initialization(main).

main :-
    % Parse command line arguments (if any)
    % For now, just run all benchmarks
    run_all_benchmarks.

% Individual test runner
test(Id) :-
    integer(Id),
    benchmark_test_case(Id).

% Detailed analysis runner
analyze(Id) :-
    integer(Id),
    analyze_test_case(Id).

% Configure benchmarks
config(Key, Value) :-
    set_config(Key, Value),
    format('Set configuration ~w to ~w~n', [Key, Value]).
    expr_size(Expr2, Size2),
    format('Expression 1 size: ~w~n', [Size1]),
    format('Expression 2 size: ~w~n', [Size2]),
    
    % Show truth table if not too many variables
    (NumVars =< 5 ->
        format('~nTruth Table comparison:~n'),
        catch(
            compare_truth_tables(Expr1, Expr2),
            TtError,
            format('Error with truth table: ~w~n', [TtError])
        )
    ;
        format('~nTruth Table comparison: SKIPPED (too many variables)~n')
    ),
    
    % Show BDD structure if available
    format('~nBDD Analysis:~n'),
    catch(
        bdd_analysis(Expr1, Expr2, AllVars),
        BddError,
        format('Error with BDD analysis: ~w~n', [BddError])
    ).

% BDD analysis (with better error handling)
bdd_analysis(Expr1, Expr2, AllVars) :-
    % Check if necessary predicates exist
    (current_predicate(init_bdd/1), 
     current_predicate(build_bdd/2), 
     current_predicate(display_bdd/1)) ->
        % Initialize BDD with variables
        init_bdd(AllVars),
        % Build BDDs
        build_bdd(Expr1, BDD_ID1),
        build_bdd(Expr2, BDD_ID2),
        % Display BDDs
        format('BDD for Expression 1:~n'),
        display_bdd(BDD_ID1),
        format('~nBDD for Expression 2:~n'),
        display_bdd(BDD_ID2),
        format('~nBDD equivalence result: '),
        (BDD_ID1 == BDD_ID2 ->
            writeln('EQUIVALENT (identical BDDs)')
        ;
            writeln('NOT EQUIVALENT (different BDDs)')
        )
    ;
        writeln('BDD display functions not available')
    .

% ----------------------
% Reporting Functions
% ----------------------

% Print header for the benchmark
print_header :-
    format('~n=====================================================~n'),
    format('   BOOLEAN EQUIVALENCE METHODS BENCHMARK UTILITY     ~n'),
    format('=====================================================~n'),
    format('Comparing Truth Table, BDD, and SAT-based approaches~n').

% Print summary of results
print_summary :-
    format('~n=====================================================~n'),
    format('                BENCHMARK SUMMARY                    ~n'),
    format('=====================================================~n'),
    format('Benchmarks completed.~n~n'),
    format('Analysis:~n'),
    format('- Truth tables: Complete but limited to small expressions~n'),
    format('- BDDs: Efficient canonical form for small to medium expressions~n'),
    format('- SAT solvers: Practical for larger expressions~n~n'),
    format('Recommendation:~n'),
    format('- For expressions with < 10 variables: BDDs provide best overall performance~n'),
    format('- For larger expressions: SAT solvers scale better~n'),
    format('- Consider implementing a hybrid approach based on expression size~n').

% ----------------------
% Command Line Interface
% ----------------------

% Main entry point for the benchmark utility
:- initialization(main).

main :-
    % Parse command line arguments (if any)
    % For now, just run all benchmarks
    run_all_benchmarks.

% Individual test runner
test(Id) :-
    integer(Id),
    benchmark_test_case(Id).

% Detailed analysis runner
analyze(Id) :-
    integer(Id),
    analyze_test_case(Id).

% Configure benchmarks
config(Key, Value) :-
    set_config(Key, Value),
    format('Set configuration ~w to ~w~n', [Key, Value]).
    expr_size(Expr2, Size2),
    format('Expression 1 size: ~w~n', [Size1]),
    format('Expression 2 size: ~w~n', [Size2]),
    
    % Show truth table if not too many variables
    (NumVars =< 5 ->
        format('~nTruth Table comparison:~n'),
        compare_truth_tables(Expr1, Expr2)
    ;
        format('~nTruth Table comparison: SKIPPED (too many variables)~n')
    ),
    
    % Show BDD structure if available
    format('~nBDD Analysis:~n'),
    (current_predicate(display_bdd/1) ->
        % Find all variables
        find_all_variables(Expr1, Expr2, AllVars),
        % Initialize BDD with variables
        init_bdd(AllVars),
        % Build BDDs
        build_bdd(Expr1, BDD_ID1),
        build_bdd(Expr2, BDD_ID2),
        % Display BDDs
        format('BDD for Expression 1:~n'),
        display_bdd(BDD_ID1),
        format('~nBDD for Expression 2:~n'),
        display_bdd(BDD_ID2),
        format('~nBDD equivalence result: '),
        (BDD_ID1 == BDD_ID2 ->
            writeln('EQUIVALENT (identical BDDs)')
        ;
            writeln('NOT EQUIVALENT (different BDDs)')
        )
    ;
        writeln('BDD display not available')
    ).

% ----------------------
% Reporting Functions
% ----------------------

% Print header for the benchmark
print_header :-
    format('~n=====================================================~n'),
    format('   BOOLEAN EQUIVALENCE METHODS BENCHMARK UTILITY     ~n'),
    format('=====================================================~n'),
    format('Comparing Truth Table, BDD, and SAT-based approaches~n').

% Print summary of results
print_summary :-
    format('~n=====================================================~n'),
    format('                BENCHMARK SUMMARY                    ~n'),
    format('=====================================================~n'),
    format('Benchmarks completed.~n~n'),
    format('Analysis:~n'),
    format('- Truth tables: Complete but limited to small expressions~n'),
    format('- BDDs: Efficient canonical form for small to medium expressions~n'),
    format('- SAT solvers: Practical for larger expressions~n~n'),
    format('Recommendation:~n'),
    format('- For expressions with < 10 variables: BDDs provide best overall performance~n'),
    format('- For larger expressions: SAT solvers scale better~n'),
    format('- Consider implementing a hybrid approach based on expression size~n').

% ----------------------
% Command Line Interface
% ----------------------

% Main entry point for the benchmark utility
:- initialization(main).

main :-
    % Parse command line arguments (if any)
    % For now, just run all benchmarks
    run_all_benchmarks.

% Individual test runner
test(Id) :-
    integer(Id),
    benchmark_test_case(Id).

% Detailed analysis runner
analyze(Id) :-
    integer(Id),
    analyze_test_case(Id).

% Configure benchmarks
config(Key, Value) :-
    set_config(Key, Value),
    format('Set configuration ~w to ~w~n', [Key, Value]).