% boolean_logic.pl - Boolean logic simplification with modular architecture
% Author: John Creighton (updated to use modular components)
% Date: May 26, 2025

:- encoding(utf8).

:- module(boolean_logic, [
    % Main simplification predicates
    simplify/2,
    simplify_with_config/3,
    
    % Hill climbing predicates
    climb_hill/5,
    climb_hill_with_id/6,
    climb_hill_greedy/6,
    configure_hill_climbing/1,
    
    % Configuration and control
    enable_tracing/0,
    disable_tracing/0,
    clear_memory/0,
    
    % Initialization
    init_simplification_run/0,
    
    % Tracing utilities
    trace_simplify/1
]).

% Import required modules
% In boolean_logic.pl, fix the imports:
:- use_module('boolean_operators').
:- use_module('algorithms/rules/simplification_rules', [
    simplify_once/2
    % Don't import expr_size/2 - use from cycle_detection
]).
:- use_module('algorithms/enhanced_branching_hill_climb').
:- use_module('algorithms/branching_hill_climb').
:- use_module('algorithms/hybrid_hill_climb').

:- use_module('utils/cycle_detection', [
    check_cycle/3,
    add_visited_expression/2,
    update_canonical_form/3,
    cleanup_run/1,
    init_cycle_detection/1,
    configure_cycle_detection/1,
    clear_all_memory/0,
    check_termination_conditions/4,
    expr_size/2  % Import from here
]).
:- use_module('utils/expression_conversion').
:- use_module('utils/string_conversion').

% Dynamic predicates for configuration and state
:- dynamic hill_climbing_config/1.
:- dynamic tracing_enabled/0.
:- dynamic current_run_id/1.

% Default configuration
:- assertz(hill_climbing_config([
    search_strategy(hybrid), % hybrid | greedy | branching
    max_iterations(20),
    max_growth_factor(1.5),
    allow_temporary_growth(true),
    max_branches(5),
    hybrid_greedy_first(true),
    hybrid_backtrack_threshold(3) % Number of poor results before backtracking
])).





% ----------------------
% Main Simplification Interface
% ----------------------

% Main simplification entry point
% Fixed simplify predicates for boolean_logic.pl

% Main simplification entry point - now uses configuration for iteration limits
simplify(Expr, Result) :-
    % Initialize a new simplification run
    init_simplification_run,
    current_run_id(RunID),
    
    % Get iteration limits from configuration
    hill_climbing_config(Config),
    get_config_value_safe(max_iterations(MaxIter), Config, max_iterations(20)),
    
    % Use hill climbing with cycle detection and configured limits
    climb_hill_with_id(Expr, Result, 1, MaxIter, Expr, RunID),
    
    % Clean up the run
    cycle_detection:cleanup_run(RunID).

% Simplification with custom configuration - improved version
simplify_with_config(Expr, Config, Result) :-
    % Save current config state more robustly
    save_complete_config_state(SavedState),
    
    % Apply new config with error handling
    catch(
        (configure_hill_climbing(Config),
         simplify(Expr, Result)),
        Error,
        (% Restore config even if error occurs
         restore_complete_config_state(SavedState),
         throw(Error))
    ),
    
    % Restore old config
    restore_complete_config_state(SavedState).

% Alternative simplified version that's more robust for testing
simplify_with_temp_config(Expr, TempConfig, Result) :-
    % This version is specifically designed to work well with test_utils
    % It doesn't interfere with the global configuration management
    
    % Merge temp config with defaults to ensure all required values are present
    get_complete_config_with_defaults(TempConfig, FullConfig),
    
    % Initialize a new simplification run
    init_simplification_run,
    current_run_id(RunID),
    
    % Extract iteration limit from config
    (memberchk(max_iterations(MaxIter), FullConfig) -> true ; MaxIter = 20),
    
    % Extract strategy and handle enhanced_branching specially
    (memberchk(search_strategy(Strategy), FullConfig) -> true ; Strategy = hybrid),
    
    % Call the appropriate strategy directly with full config
    catch(
        call_strategy_with_config(Strategy, Expr, Result, 1, MaxIter, Expr, RunID, FullConfig),
        Error,
        (cycle_detection:cleanup_run(RunID), throw(Error))
    ),
    
    % Clean up the run
    cycle_detection:cleanup_run(RunID).

% Helper to call the appropriate strategy with configuration
call_strategy_with_config(Strategy, Expr, Result, Iter, MaxIter, BestSoFar, RunID, Config) :-
    (Strategy = branching ->
        branching_hill_climb:climb_hill_branching(Expr, Result, Iter, MaxIter, BestSoFar, RunID)
    ; Strategy = enhanced_branching ->  
        enhanced_branching_hill_climb:climb_hill_branching_enhanced(Expr, Result, Iter, MaxIter, BestSoFar, RunID, Config)
    ; Strategy = greedy ->
        climb_hill_greedy(Expr, Result, Iter, MaxIter, BestSoFar, RunID)
    ; Strategy = hybrid ->
        hybrid_hill_climb:climb_hill_hybrid(Expr, Result, Iter, MaxIter, BestSoFar, RunID)
    ;
        % Unknown strategy, default to hybrid
        hybrid_hill_climb:climb_hill_hybrid(Expr, Result, Iter, MaxIter, BestSoFar, RunID)
    ).

% Get a complete configuration by merging with defaults
get_complete_config_with_defaults(UserConfig, FullConfig) :-
    default_hill_climbing_config(DefaultConfig),
    merge_configs(UserConfig, DefaultConfig, FullConfig).

% Safe configuration state management
save_complete_config_state(saved_state(HillConfig, CycleConfig, RunID)) :-
    % Save hill climbing config
    (hill_climbing_config(HillConfig) -> true ; HillConfig = []),
    
    % Save cycle detection config  
    (cycle_detection:cycle_detection_config(CycleConfig) -> true ; CycleConfig = []),
    
    % Save current run ID if it exists
    (current_run_id(RunID) -> true ; RunID = none).

restore_complete_config_state(saved_state(HillConfig, CycleConfig, RunID)) :-
    % Restore hill climbing config
    (HillConfig \= [] -> configure_hill_climbing(HillConfig) ; true),
    
    % Restore cycle detection config
    (CycleConfig \= [] -> cycle_detection:configure_cycle_detection(CycleConfig) ; true),
    
    % Restore run ID if it existed
    (RunID \= none -> 
        (retractall(current_run_id(_)), assertz(current_run_id(RunID)))
    ; true).

% Enhanced version of get_config_value that handles missing configurations gracefully
get_config_value_safe(Key, Config, Default) :-
    (memberchk(Key, Config) ->
        true
    ;
        Key = Default
    ).

% Testing-friendly simplification that works with test_utils
% This is what should be called from tests
simplify_for_testing(Expr, Result, Config) :-
    % This version is specifically designed to work with the testing framework
    % It doesn't modify global state and handles configuration properly
    
    % Ensure we have a complete configuration
    ensure_complete_config(Config, CompleteConfig),
    
    % Use the temporary config version
    simplify_with_temp_config(Expr, CompleteConfig, Result).

% Ensure configuration has all required fields
ensure_complete_config(UserConfig, CompleteConfig) :-
    % Required fields with defaults
    RequiredDefaults = [
        search_strategy(enhanced_branching),
        max_iterations(20),
        max_branches(8),
        max_depth(4),
        rule_sets([basic, absorption, factoring, expansion, pattern_matching]),
        max_growth_factor(1.5),
        allow_temporary_growth(true)
    ],
    
    % Merge user config with required defaults
    merge_configs(UserConfig, RequiredDefaults, CompleteConfig).

% Integration with test_utils - alternative approach
% Add this predicate to be called from tests instead of simplify/2
test_simplify(Expr, Result) :-
    % This version works better with test_utils because it reads the current
    % configuration that test_utils:with_config has set
    hill_climbing_config(Config),
    simplify_for_testing(Expr, Result, Config).

% Compatibility wrapper for existing tests
% Replace calls to boolean_logic:simplify(Expr, Result) in tests with this
compatible_simplify(Expr, Result) :-
    % Check if we're in a test context (configuration has been set by test_utils)
    (hill_climbing_config(Config),
     memberchk(search_strategy(_), Config) ->
        % We're in a test context, use the configured approach
        test_simplify(Expr, Result)
    ;
        % Normal context, use standard simplify
        simplify(Expr, Result)
    ).

% ----------------------
% Hill Climbing Implementation
% ----------------------

% Main hill climbing entry point
% Use safe config access for hill climbing decisions
% In boolean_logic.pl, update the climb_hill_with_id predicate:

% Fixed climb_hill_with_id predicate for boolean_logic.pl

climb_hill_with_id(Expr, Result, Iter, MaxIter, BestSoFar, RunID) :-
    hill_climbing_config(Config),
    (memberchk(search_strategy(Strategy), Config) ->
        true
    ;
        Strategy = hybrid  % Default fallback
    ),
    
    (Strategy = branching ->
        branching_hill_climb:climb_hill_branching(Expr, Result, Iter, MaxIter, BestSoFar, RunID)
    ; Strategy = enhanced_branching ->  
        % FIX: Pass the full Config to enhanced branching
        enhanced_branching_hill_climb:climb_hill_branching_enhanced(Expr, Result, Iter, MaxIter, BestSoFar, RunID, Config)
    ; Strategy = greedy ->
        climb_hill_greedy(Expr, Result, Iter, MaxIter, BestSoFar, RunID)
    ; Strategy = hybrid ->
        hybrid_hill_climb:climb_hill_hybrid(Expr, Result, Iter, MaxIter, BestSoFar, RunID)
    ;
        % Unknown strategy, default to hybrid
        hybrid_hill_climb:climb_hill_hybrid(Expr, Result, Iter, MaxIter, BestSoFar, RunID)
    ).


% Helper for safe config access
safe_get_config(Key, Config, Default) :-
    (memberchk(Key, Config) ->
        true
    ;
        Key = Default
    ).


% Greedy hill climbing implementation (updated to use cycle_detection)
climb_hill_greedy(Expr, Result, Iter, MaxIter, BestSoFar, RunID) :-
    % Check termination conditions
    hill_climbing_config(Config),
    cycle_detection:check_termination_conditions(Config, Iter, 1.0, TerminationStatus),
    
    (TerminationStatus \= continue ->
        % Termination condition met
        Result = BestSoFar,
        trace_simplify(TerminationStatus)
    ;
        % Try one round of simplification
        trace_simplify(iter_start(Iter, Expr)),
        simplification_rules:simplify_once(Expr, Simplified),
        
        % Get sizes for logging
        simplification_rules:expr_size(Expr, CurrentSize),
        simplification_rules:expr_size(Simplified, NewSize),
        trace_simplify(iter_result(Iter, CurrentSize, NewSize, Simplified)),
        
        % Check if simplification changed the expression
        (Expr == Simplified ->
            % No change, we're done
            Result = BestSoFar,
            trace_simplify('Fixed point reached - stopping')
        ;
            % Expression changed - check for cycles using cycle_detection module
            cycle_detection:check_cycle(Simplified, RunID, CycleType),
            
            (CycleType = exact_cycle ->
                % Exact cycle detected
                Result = BestSoFar,
                trace_simplify('Cycle detected via exact match - stopping')
            ; CycleType = semantic_cycle(BestForm) ->
                % Semantic cycle with better form
                simplification_rules:expr_size(Simplified, SimplifiedSize),
                simplification_rules:expr_size(BestForm, BestSize),
                (SimplifiedSize < BestSize ->
                    % Current form is better, update and continue
                    cycle_detection:update_canonical_form(Simplified, Simplified, RunID),
                    cycle_detection:add_visited_expression(Simplified, RunID),
                    NewBest = Simplified,
                    check_growth_and_continue(Simplified, NewBest, Iter, MaxIter, RunID, CurrentSize, NewSize, Result)
                ; SimplifiedSize = BestSize ->
                    % Same size - cycle detected
                    Result = BestForm,
                    trace_simplify('Found equivalent form of same size - cycle detected')
                ; 
                    % Known form is smaller
                    Result = BestForm,
                    trace_simplify('Found equivalent form, using known smaller result')
                )
            ; CycleType = no_cycle ->
                % No cycle, continue processing
                cycle_detection:add_visited_expression(Simplified, RunID),
                
                % Update best so far
                (NewSize < CurrentSize ->
                    NewBest = Simplified
                ;
                    NewBest = BestSoFar
                ),
                
                % Update canonical form
                cycle_detection:update_canonical_form(Simplified, NewBest, RunID),
                
                % Check growth constraints and continue
                check_growth_and_continue(Simplified, NewBest, Iter, MaxIter, RunID, CurrentSize, NewSize, Result)
            )
        )
    ).

% Helper to check growth constraints and continue climbing
check_growth_and_continue(Simplified, NewBest, Iter, MaxIter, RunID, CurrentSize, NewSize, Result) :-
    hill_climbing_config(Config),
    GrowthFactor is NewSize / CurrentSize,
    cycle_detection:check_termination_conditions(Config, Iter, GrowthFactor, TerminationStatus),
    
    (TerminationStatus = continue ->
        NextIter is Iter + 1,
        climb_hill_greedy(Simplified, Result, NextIter, MaxIter, NewBest, RunID)
    ;
        Result = NewBest,
        trace_simplify(TerminationStatus)
    ).

% Legacy hill climbing interface (for backward compatibility)
climb_hill(Expr, Result, Iter, MaxIter, BestSoFar) :-
    init_simplification_run,
    current_run_id(RunID),
    climb_hill_with_id(Expr, Result, Iter, MaxIter, BestSoFar, RunID),
    cycle_detection:cleanup_run(RunID).

% ----------------------
% Configuration Management
% ----------------------

% In boolean_logic.pl, add default configuration handling:

% Default configuration (fallback values)
default_hill_climbing_config([
    search_strategy(greedy),
    max_iterations(20),
    max_growth_factor(1.5),
    allow_temporary_growth(true),
    max_branches(5),
    max_memory_entries(1000),
    enable_semantic_checking(true),
    enable_global_memory(true),
    cleanup_on_exit(true)
]).

% Get configuration value with fallback to default
get_config_value(Key, Value) :-
    hill_climbing_config(Config),
    (memberchk(Key, Config) ->
        Value = Key
    ;
        % Fallback to default
        default_hill_climbing_config(DefaultConfig),
        memberchk(Key, DefaultConfig),
        Value = Key
    ).

% Safe configuration getter that always returns a value
safe_get_config(Key, Value) :-
    (get_config_value(Key, Value) ->
        true
    ;
        % Ultimate fallback for unknown keys
        default_config_value(Key, Value)
    ).

% Define ultimate fallbacks for critical values
default_config_value(search_strategy(greedy), search_strategy(greedy)).
default_config_value(max_iterations(20), max_iterations(20)).
default_config_value(max_growth_factor(1.5), max_growth_factor(1.5)).
default_config_value(allow_temporary_growth(true), allow_temporary_growth(true)).
default_config_value(max_branches(5), max_branches(5)).

% Update configure_hill_climbing to merge with defaults
configure_hill_climbing(Options) :-
    % Get current defaults
    default_hill_climbing_config(Defaults),
    
    % Merge user options with defaults (user options take precedence)
    merge_configs(Options, Defaults, MergedConfig),
    
    % Set the merged configuration
    retractall(hill_climbing_config(_)),
    assertz(hill_climbing_config(MergedConfig)),
    
    % Configure cycle detection with relevant options
    extract_cycle_detection_options(MergedConfig, CycleOptions),
    (CycleOptions \= [] ->
        cycle_detection:configure_cycle_detection(CycleOptions)
    ;
        true
    ).

% Merge user configuration with defaults
merge_configs(UserOptions, Defaults, Merged) :-
    % Start with defaults
    % For each user option, replace the corresponding default
    foldl(update_config_option, UserOptions, Defaults, Merged).

% Update a single configuration option
update_config_option(UserOption, ConfigList, UpdatedList) :-
    UserOption =.. [Key|_],
    % Remove any existing option with the same key
    exclude(has_same_key(Key), ConfigList, WithoutKey),
    % Add the user option
    UpdatedList = [UserOption|WithoutKey].

% Check if a config option has the same key
has_same_key(Key, Option) :-
    Option =.. [Key|_].

% Extract cycle detection relevant options
extract_cycle_detection_options(Options, CycleOptions) :-
    findall(Option, 
            (member(Option, Options),
             cycle_detection_option(Option)),
            CycleOptions).

% Define which options are relevant to cycle detection
cycle_detection_option(max_memory_entries(_)).
cycle_detection_option(enable_semantic_checking(_)).
cycle_detection_option(enable_global_memory(_)).
cycle_detection_option(cleanup_on_exit(_)).

% ----------------------
% Run Management
% ----------------------

% Initialize a new simplification run
init_simplification_run :-
    % Generate a unique run ID
    get_time(Time),
    RunID is floor(Time * 1000000),
    
    % Clean up any existing run ID
    retractall(current_run_id(_)),
    assertz(current_run_id(RunID)),
    
    % Initialize cycle detection for this run
    cycle_detection:init_cycle_detection(RunID).

% ----------------------
% Tracing and Debugging
% ----------------------

% Enable tracing
enable_tracing :-
    (tracing_enabled ->
        true
    ;
        assertz(tracing_enabled)
    ).

% Disable tracing
disable_tracing :-
    retractall(tracing_enabled).

% Trace simplification steps
trace_simplify(Message) :-
    (tracing_enabled ->
        format('SIMPLIFY: ~w~n', [Message])
    ;
        true
    ).

% ----------------------
% Memory Management
% ----------------------

% Clear all memory (both local and cycle detection)
clear_memory :-
    % Clear local state
    retractall(current_run_id(_)),
    
    % Clear cycle detection memory
    cycle_detection:clear_all_memory.

% ----------------------
% Utility Predicates (Delegated to Modules)
% ----------------------

% Check if expression has semantic equivalent (delegated to cycle_detection)
has_semantic_equivalent(Expr, RunID, BestForm) :-
    cycle_detection:check_semantic_equivalent(Expr, RunID, BestForm).

% Record canonical form (delegated to cycle_detection)
record_canonical_form(Expr, RunID, BestExpr) :-
    cycle_detection:update_canonical_form(Expr, BestExpr, RunID).

% ----------------------
% Branching Tests
% ----------------------

% Add to your existing test file to compare enhanced branching:
test_enhanced_branching_on_failing_cases :-
    writeln('=== Testing Enhanced Branching on Previously Failing Cases ==='),
    
    % Configure for enhanced branching
    boolean_logic:configure_hill_climbing([
        search_strategy(enhanced_branching),
        max_iterations(15),
        max_branches(8),
        max_depth(4),
        rule_sets([basic, absorption, factoring, expansion, pattern_matching])
    ]),
    
    % Test the cases that were failing
    test_case_with_enhanced(4, 'Nested factoring', 
                          (a&b v a&c v d&b v d&c), 
                          (a v d)&(b v c)),
    
    test_case_with_enhanced(5, 'Complex factoring',
                          (a&b&c v a&b&d v a&e&c v a&e&d),
                          a&(b v e)&(c v d)),
    
    test_case_with_enhanced(6, 'Very complex expression',
                          (a&b&c v a&b&d v a&b&e v a&c&d v a&c&e v a&d&e v b&c&d v b&c&e v b&d&e),
                          (a v b)&(a v c)&(a v d)&(a v e)&(b v c)&(b v d)&(c v d)).

test_case_with_enhanced(CaseNum, Description, Input, Expected) :-
    format('=== Test Case ~w: ~w ===~n', [CaseNum, Description]),
    format('Input: ~w~n', [Input]),
    format('Expected: ~w~n', [Expected]),
    
    get_time(Start),
    boolean_logic:simplify(Input, Result),
    get_time(End),
    Time is (End - Start) * 1000,
    
    format('Enhanced branching result: ~w~n', [Result]),
    format('Time: ~3f ms~n', [Time]),
    
    % Calculate sizes
    expr_size(Result, ResultSize),
    expr_size(Expected, ExpectedSize),
    format('Result size: ~w, Expected size: ~w~n', [ResultSize, ExpectedSize]),
    
    % Check if result is optimal
    (Result == Expected ->
        writeln('✓ Perfect match with expected result!')
    ; ResultSize =:= ExpectedSize ->
        writeln('✓ Achieved optimal size')
    ; ResultSize < ExpectedSize ->
        writeln('✓ Found even better result than expected!')
    ; 
        format('? Result differs from expected (size difference: ~w)~n', [ResultSize - ExpectedSize])
    ),
    writeln('').

% ----------------------
% Comparison Test
% ----------------------

test_all_strategies_comparison :-
    writeln('=== Comprehensive Strategy Comparison ==='),
    
    TestCases = [
        case(4, (a&b v a&c v d&b v d&c), (a v d)&(b v c), 'Nested factoring'),
        case(5, (a&b&c v a&b&d v a&e&c v a&e&d), a&(b v e)&(c v d), 'Complex factoring')
    ],
    
    Strategies = [
        strategy(greedy, 'Greedy'),
        strategy(branching, 'Standard Branching'), 
        strategy(enhanced_branching, 'Enhanced Branching'),
        strategy(hybrid, 'Hybrid')
    ],
    
    forall(member(case(CaseNum, Input, Expected, Description), TestCases),
           test_case_all_strategies(CaseNum, Input, Expected, Description, Strategies)).

test_case_all_strategies(CaseNum, Input, Expected, Description, Strategies) :-
    format('~n=== Test Case ~w: ~w ===~n', [CaseNum, Description]),
    format('Expression: ~w~n', [Input]),
    format('Expected: ~w~n', [Expected]),
    
    expr_size(Expected, ExpectedSize),
    format('Expected size: ~w~n', [ExpectedSize]),
    writeln(''),
    
    % Test each strategy
    forall(member(strategy(StrategyName, StrategyLabel), Strategies),
           test_single_strategy(StrategyName, StrategyLabel, Input, ExpectedSize)).

test_single_strategy(StrategyName, StrategyLabel, Input, ExpectedSize) :-
    % Configure for this strategy
    boolean_logic:configure_hill_climbing([
        search_strategy(StrategyName),
        max_iterations(20),
        max_branches(8),
        max_depth(4)
    ]),
    
    % Time the simplification
    get_time(Start),
    catch(
        boolean_logic:simplify(Input, Result),
        Error,
        (format('~w: Error - ~w~n', [StrategyLabel, Error]),
         Result = Input)
    ),
    get_time(End),
    Time is (End - Start) * 1000,
    
    % Calculate size and evaluate
    expr_size(Result, ResultSize),
    Efficiency is ExpectedSize / ResultSize,
    
    format('~w: ~w (size: ~w, time: ~3f ms, efficiency: ~2f)~n', 
           [StrategyLabel, Result, ResultSize, Time, Efficiency]),
    
    % Mark if optimal
    (ResultSize =:= ExpectedSize ->
        format('  ✓ Optimal size achieved~n')
    ; ResultSize < ExpectedSize ->
        format('  ✓ Better than expected!~n')
    ;
        format('  ? Could be improved (target: ~w)~n', [ExpectedSize])
    ).

% ----------------------
% Easy Integration Test
% ----------------------

% Just run this to see enhanced branching in action:
quick_enhanced_test :-
    writeln('=== Quick Enhanced Branching Demo ==='),
    
    % Test on the main failing case
    Input = (a & b) v (a & c) v (d & b) v (d & c),
    Expected = (a v d) & (b v c),
    
    format('Input: ~w~n', [Input]),
    format('Expected: ~w~n', [Expected]),
    
    % Configure for enhanced branching
    boolean_logic:configure_hill_climbing([
        search_strategy(enhanced_branching),
        max_iterations(15),
        max_branches(8),
        max_depth(4)
    ]),
    
    % Try enhanced branching
    boolean_logic:simplify(Input, Result),
    format('Enhanced branching result: ~w~n', [Result]),
    
    % Check result
    expr_size(Result, ResultSize),
    expr_size(Expected, ExpectedSize),
    
    (Result == Expected ->
        writeln('✓ Perfect! Enhanced branching found the optimal result.')
    ; ResultSize =:= ExpectedSize ->
        writeln('✓ Good! Enhanced branching achieved optimal size.')
    ;
        format('Result size ~w vs expected ~w~n', [ResultSize, ExpectedSize])
    ).

% ----------------------
% Initialization
% ----------------------

% Initialize the module
%:- initialization(init_boolean_logic).

init_boolean_logic :-
    % Set up default tracing state
    disable_tracing,
    
    % Configure cycle detection with sensible defaults
    cycle_detection:configure_cycle_detection([
        max_memory_entries(1000),
        max_iterations(20),
        max_growth_factor(1.5),
        allow_temporary_growth(true),
        enable_semantic_checking(true),
        enable_global_memory(true),
        cleanup_on_exit(true)
    ]).
