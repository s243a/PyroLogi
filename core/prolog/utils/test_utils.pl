% test_utils.pl - Test utilities for configuration management
:- module(test_utils, [
    % Configuration management
    with_config/2,
    save_config/1,
    restore_config/1,
    test_with_config/2,
    test_with_config/3,
    
    % Test case management
    get_test_case/3,
    get_test_case_from_module/4,
    get_case_name/2
]).

:- use_module('../boolean_logic').
:- use_module('../boolean_operators').
:- use_module('cycle_detection').

% Execute a goal with temporary configuration
with_config(TempConfig, Goal) :-
    % Save current configuration
    save_config(SavedState),
    
    % Set temporary configuration
    boolean_logic:configure_hill_climbing(TempConfig),
    
    % Optional debug output (remove if not needed):
    % format('test_utils: Executing ~w with config ~w~n', [Goal, TempConfig]),
    
    % Execute goal with error handling
    catch(
        Goal,
        Error,
        (restore_config(SavedState), throw(Error))
    ),
    
    % Restore original configuration
    restore_config(SavedState).

% Save current configuration state
save_config(saved_state(HillConfig, CycleConfig)) :-
    % Save hill climbing config
    (boolean_logic:hill_climbing_config(HillConfig) ->
        true
    ;
        boolean_logic:default_hill_climbing_config(HillConfig)
    ),
    
    % Save cycle detection config
    (cycle_detection:cycle_detection_config(CycleConfig) ->
        true
    ;
        CycleConfig = []
    ).

% Restore configuration state
restore_config(saved_state(HillConfig, CycleConfig)) :-
    % Restore hill climbing config
    boolean_logic:configure_hill_climbing(HillConfig),
    
    % Restore cycle detection config
    (CycleConfig \= [] ->
        cycle_detection:configure_cycle_detection(CycleConfig)
    ;
        true
    ).
test_with_config(Config, TestGoal) :-
    with_config(Config, TestGoal).
% Test a specific case with temporary configuration
test_with_config(TestName, Config, TestGoal) :-
    format('Running ~w with config ~w~n', [TestName, Config]),
    with_config(Config, TestGoal).

% Get test case from calling module
get_test_case(ID, Expr, Expected) :-
    context_module(CallingModule),
    get_test_case_from_module(CallingModule, ID, Expr, Expected).

% Get test case from specific module
get_test_case_from_module(Module, ID, Expr, Expected) :-
    Module:test_case(ID, Expr, Expected, _Description).
% Add this to test_utils.pl
get_case_name(CaseNum, Description) :-
    context_module(CallingModule),
    CallingModule:test_case(CaseNum, _, _, Description).
