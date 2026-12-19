% enhanced_branching_limits_test.pl - Test enhanced branching with higher computational limits
% Author: Assistant  
% Date: January 2025

:- encoding(utf8).

% Import the same dependencies as espresso_integration_test.pl
:- use_module('../../core/prolog/boolean_operators').
:- use_module('../../core/prolog/boolean_logic').
:- use_module('../../core/prolog/utils/test_utils').
:- use_module('../../core/prolog/utils/cycle_detection').
:- use_module('../../core/prolog/algorithms/enhanced_branching_hill_climb').

% Test case 6 with various computational limit configurations
test_case_6_with_higher_limits :-
    writeln('=== Testing Case 6 with Higher Computational Limits ==='),
    writeln(''),
    
    Expr = (a&b&c v a&b&d v a&b&e v a&c&d v a&c&e v a&d&e v b&c&d v b&c&e v b&d&e),
    Expected = (a v b)&(a v c)&(a v d)&(a v e)&(b v c)&(b v d)&(c v d),
    
    format('Expression: ~w~n', [Expr]),
    format('Expected: ~w (size 27)~n', [Expected]),
    writeln(''),
    
    % Test with different configurations, progressively increasing limits
    test_with_config_limits('Conservative', Expr, [
        max_iterations(10),
        max_branches(8),
        max_depth(4)
    ]),
    
    test_with_config_limits('Moderate', Expr, [
        max_iterations(15),
        max_branches(12),
        max_depth(6)
    ]),
    
    test_with_config_limits('Aggressive', Expr, [
        max_iterations(20),
        max_branches(16),
        max_depth(8)
    ]),
    
    test_with_config_limits('Very Aggressive', Expr, [
        max_iterations(25),
        max_branches(20),
        max_depth(10)
    ]),
    
    test_with_config_limits('Maximum', Expr, [
        max_iterations(30),
        max_branches(25),
        max_depth(12),
        diversity_threshold(1)  % Continue even with just 1 branch
    ]).

% Test a specific configuration
test_with_config_limits(ConfigName, Expr, SpecificLimits) :-
    format('--- ~w Configuration ---~n', [ConfigName]),
    
    % Build full configuration with the specific limits
    BaseConfig = [
        search_strategy(enhanced_branching),
        rule_sets([basic, absorption, factoring, expansion, pattern_matching]),
        memory_limit(500),  % Higher memory limit
        max_expression_size(100),  % Allow larger intermediate expressions
        max_term_count(50),
        enable_safety_checks(true)
    ],
    append(SpecificLimits, BaseConfig, FullConfig),
    
    format('Config: ~w~n', [SpecificLimits]),
    
    get_time(Start),
    
    % Use enhanced_branching_hill_climb directly with proper error handling
    get_time(RunID),
    cycle_detection:init_cycle_detection(RunID),
    
    catch(
        enhanced_branching_hill_climb:climb_hill_branching_enhanced(
            Expr, Result, 1, 30, Expr, RunID, FullConfig),
        Error,
        (format('Error: ~w~n', [Error]), Result = Expr)
    ),
    
    cycle_detection:cleanup_run(RunID),
    get_time(End),
    Time is (End - Start) * 1000,
    
    cycle_detection:expr_size(Result, ResultSize),
    
    format('Result: ~w~n', [Result]),
    format('Size: ~w (target: 27)~n', [ResultSize]),
    format('Time: ~3f ms~n', [Time]),
    
    % Evaluate result quality
    (ResultSize =:= 27 ->
        writeln('✓ OPTIMAL: Reached target size!')
    ; ResultSize < 35 ->
        SizeImprovement is 49 - ResultSize,
        format('✓ BETTER: Improved by ~w from baseline~n', [SizeImprovement])
    ; ResultSize < 45 ->
        writeln('✓ GOOD: Significant improvement from original')
    ;
        writeln('? BASELINE: Similar to current result')
    ),
    
    % Performance analysis
    (Time < 2.0 ->
        writeln('⚡ Fast execution')
    ; Time < 10.0 ->
        writeln('⏱️ Reasonable execution time')
    ; Time < 30.0 ->
        writeln('⏳ Slow but acceptable')
    ;
        writeln('🐌 Very slow execution')
    ),
    writeln('').

% Test specific promising configurations that might work
test_promising_configs :-
    writeln('=== Testing Promising Specific Configurations ==='),
    writeln(''),
    
    Expr = (a&b&c v a&b&d v a&b&e v a&c&d v a&c&e v a&d&e v b&c&d v b&c&e v b&d&e),
    
    % Configuration 1: High breadth, moderate depth
    writeln('--- High Breadth Strategy ---'),
    test_single_config(Expr, [
        max_iterations(20),
        max_branches(30),     % Very high branch count
        max_depth(5),         % Moderate depth
        diversity_threshold(1)
    ]),
    
    % Configuration 2: Moderate breadth, high depth  
    writeln('--- High Depth Strategy ---'),
    test_single_config(Expr, [
        max_iterations(25),
        max_branches(12),     % Moderate branch count
        max_depth(15),        % Very high depth
        diversity_threshold(1)
    ]),
    
    % Configuration 3: Balanced but intensive
    writeln('--- Balanced Intensive Strategy ---'),
    test_single_config(Expr, [
        max_iterations(30),
        max_branches(18),
        max_depth(8),
        diversity_threshold(1),
        memory_limit(1000)    % High memory limit
    ]).

% Test a single configuration
test_single_config(Expr, ConfigLimits) :-
    BaseConfig = [
        search_strategy(enhanced_branching),
        rule_sets([basic, absorption, factoring, expansion, pattern_matching]),
        memory_limit(500),
        max_expression_size(100),
        max_term_count(50),
        enable_safety_checks(true)
    ],
    append(ConfigLimits, BaseConfig, FullConfig),
    
    get_time(Start),
    get_time(RunID),
    cycle_detection:init_cycle_detection(RunID),
    
    catch(
        enhanced_branching_hill_climb:climb_hill_branching_enhanced(
            Expr, Result, 1, 30, Expr, RunID, FullConfig),
        Error,
        (format('Error: ~w~n', [Error]), Result = Expr)
    ),
    
    cycle_detection:cleanup_run(RunID),
    get_time(End),
    Time is (End - Start) * 1000,
    
    cycle_detection:expr_size(Result, ResultSize),
    
    format('Result size: ~w, Time: ~3f ms~n', [ResultSize, Time]),
    (ResultSize =< 27 ->
        format('✓ SUCCESS: ~w~n', [Result])
    ; ResultSize < 40 ->
        format('✓ IMPROVED: ~w~n', [Result])
    ;
        writeln('Same as baseline')
    ),
    writeln('').

% Quick performance test to see computational limits
test_performance_scaling :-
    writeln('=== Performance Scaling Test ==='),
    
    % Test on a simpler case first to see scaling behavior
    SimpleExpr = (a&b) v (a&c) v (d&b) v (d&c),
    ComplexExpr = (a&b&c v a&b&d v a&b&e v a&c&d v a&c&e v a&d&e v b&c&d v b&c&e v b&d&e),
    
    Configs = [
        [max_branches(5), max_depth(3), max_iterations(10)],
        [max_branches(10), max_depth(5), max_iterations(15)],
        [max_branches(20), max_depth(8), max_iterations(25)],
        [max_branches(30), max_depth(10), max_iterations(35)]
    ],
    
    writeln('Simple expression (baseline):'),
    maplist(test_perf_config(SimpleExpr), Configs),
    
    writeln(''),
    writeln('Complex expression (case 6):'),
    maplist(test_perf_config(ComplexExpr), Configs).

test_perf_config(Expr, ConfigLimits) :-
    BaseConfig = [
        search_strategy(enhanced_branching),
        rule_sets([basic, absorption, factoring]),
        memory_limit(500)
    ],
    append(ConfigLimits, BaseConfig, FullConfig),
    
    get_time(Start),
    get_time(RunID),
    cycle_detection:init_cycle_detection(RunID),
    
    catch(
        enhanced_branching_hill_climb:climb_hill_branching_enhanced(
            Expr, Result, 1, 30, Expr, RunID, FullConfig),
        _,
        Result = Expr
    ),
    
    cycle_detection:cleanup_run(RunID),
    get_time(End),
    Time is (End - Start) * 1000,
    
    cycle_detection:expr_size(Result, Size),
    memberchk(max_branches(Branches), ConfigLimits),
    memberchk(max_depth(Depth), ConfigLimits),
    
    format('  Branches: ~w, Depth: ~w → Size: ~w, Time: ~3f ms~n', 
           [Branches, Depth, Size, Time]).

% Quick test to see current baseline vs one higher config
quick_limit_test :-
    writeln('=== Quick Limit Test ==='),
    
    Expr = (a&b&c v a&b&d v a&b&e v a&c&d v a&c&e v a&d&e v b&c&d v b&c&e v b&d&e),
    
    % Current config (baseline)
    writeln('Current config:'),
    get_time(RunID1),
    cycle_detection:init_cycle_detection(RunID1),
    get_time(Start1),
    catch(
        enhanced_branching_hill_climb:climb_hill_branching_enhanced(
            Expr, Result1, 1, 10, Expr, RunID1),
        _,
        Result1 = Expr
    ),
    get_time(End1),
    Time1 is (End1 - Start1) * 1000,
    cycle_detection:cleanup_run(RunID1),
    cycle_detection:expr_size(Result1, Size1),
    format('  Result size: ~w, Time: ~3f ms~n', [Size1, Time1]),
    
    % Higher limits config
    writeln('Higher limits config:'),
    HigherConfig = [
        max_iterations(25),
        max_branches(20),
        max_depth(10),
        diversity_threshold(1)
    ],
    get_time(RunID2),
    cycle_detection:init_cycle_detection(RunID2),
    get_time(Start2),
    catch(
        enhanced_branching_hill_climb:climb_hill_branching_enhanced(
            Expr, Result2, 1, 25, Expr, RunID2, HigherConfig),
        _,
        Result2 = Expr
    ),
    get_time(End2),
    Time2 is (End2 - Start2) * 1000,
    cycle_detection:cleanup_run(RunID2),
    cycle_detection:expr_size(Result2, Size2),
    format('  Result size: ~w, Time: ~3f ms~n', [Size2, Time2]),
    
    % Compare
    (Size2 < Size1 ->
        format('✓ IMPROVEMENT: ~w → ~w (in ~3f ms)~n', [Size1, Size2, Time2])
    ; Size2 =:= Size1 ->
        writeln('= SAME: No change with higher limits')
    ;
        writeln('? WORSE: Higher limits performed worse')
    ).

% Run all the higher limit tests
run_all_limit_tests :-
    test_case_6_with_higher_limits,
    writeln(''),
    test_promising_configs,
    writeln(''),
    test_performance_scaling.

% Test that compares against known Espresso result for validation
validate_against_espresso :-
    writeln('=== Validation Against Espresso ==='),
    
    Expr = (a&b&c v a&b&d v a&b&e v a&c&d v a&c&e v a&d&e v b&c&d v b&c&e v b&d&e),
    
    % Test our best enhanced branching result
    writeln('Testing enhanced branching with maximum settings:'),
    MaxConfig = [
        max_iterations(30),
        max_branches(25),
        max_depth(12),
        diversity_threshold(1),
        memory_limit(1000)
    ],
    
    get_time(RunID),
    cycle_detection:init_cycle_detection(RunID),
    get_time(Start),
    
    catch(
        enhanced_branching_hill_climb:climb_hill_branching_enhanced(
            Expr, EnhancedResult, 1, 30, Expr, RunID, MaxConfig),
        Error,
        (format('Enhanced branching error: ~w~n', [Error]), EnhancedResult = Expr)
    ),
    
    get_time(End),
    EnhancedTime is (End - Start) * 1000,
    cycle_detection:cleanup_run(RunID),
    cycle_detection:expr_size(EnhancedResult, EnhancedSize),
    
    format('Enhanced result: ~w~n', [EnhancedResult]),
    format('Enhanced size: ~w, Time: ~3f ms~n', [EnhancedSize, EnhancedTime]),
    
    % Compare with Espresso if available
    (current_predicate(espresso_prolog:minimize/2) ->
        writeln(''),
        writeln('Comparing with Espresso:'),
        get_time(EspressoStart),
        espresso_prolog:minimize(Expr, EspressoResult),
        get_time(EspressoEnd),
        EspressoTime is (EspressoEnd - EspressoStart) * 1000,
        
        cycle_detection:expr_size(EspressoResult, EspressoSize),
        format('Espresso result: ~w~n', [EspressoResult]),
        format('Espresso size: ~w, Time: ~3f ms~n', [EspressoSize, EspressoTime]),
        
        writeln(''),
        writeln('Comparison:'),
        (EnhancedSize =< EspressoSize ->
            format('✓ Enhanced branching achieved equal or better size: ~w vs ~w~n', 
                   [EnhancedSize, EspressoSize])
        ;
            format('Espresso is better: ~w vs ~w (difference: ~w)~n', 
                   [EspressoSize, EnhancedSize, EnhancedSize - EspressoSize])
        ),
        
        (EnhancedTime =< EspressoTime ->
            format('✓ Enhanced branching is faster: ~3f ms vs ~3f ms~n', 
                   [EnhancedTime, EspressoTime])
        ;
            format('Espresso is faster: ~3f ms vs ~3f ms~n', 
                   [EspressoTime, EnhancedTime])
        )
    ;
        writeln('Espresso not available for comparison')
    ).

% Main entry point for testing
test_enhanced_limits :-
    writeln('=== Enhanced Branching Computational Limits Testing ==='),
    writeln(''),
    quick_limit_test,
    writeln(''),
    test_case_6_with_higher_limits.