% enhanced_tracing.pl - Configurable tracing system for enhanced branching
% Author: Assistant  
% Date: January 2025

:- encoding(utf8).

:- module(enhanced_tracing, [
    % Tracing control
    enable_enhanced_tracing/0,
    disable_enhanced_tracing/0,
    set_trace_level/1,        % basic | detailed | verbose
    set_trace_components/1,   % List of components to trace
    
    % Tracing predicates  
    trace_step/2,            % trace_step(Component, Message)
    trace_step/3,            % trace_step(Level, Component, Message)
    trace_branches/2,        % trace_branches(Component, Branches)
    trace_exploration/4,     % trace_exploration(Component, Branch, Depth, Result)
    trace_timing/3,          % trace_timing(Component, Operation, Time)
    trace_sizes/3,           % trace_sizes(Component, Description, SizeInfo)
    
    % Performance monitoring
    start_timer/2,           % start_timer(Component, TimerID)
    end_timer/2,             % end_timer(Component, TimerID)
    
    % Memory monitoring
    trace_memory_usage/1,    % trace_memory_usage(Component)
    
    % Utility
    with_tracing/2          % with_tracing(Components, Goal)
]).

:- use_module('../boolean_operators').

% Dynamic predicates for tracing state
:- dynamic enhanced_tracing_enabled/0.
:- dynamic trace_level/1.          % basic | detailed | verbose
:- dynamic trace_components/1.     % List of components to trace
:- dynamic active_timers/2.        % active_timers(Component-TimerID, StartTime)

% Default configuration
:- assertz(trace_level(basic)).
:- assertz(trace_components([all])).

% ----------------------
% Tracing Control
% ----------------------

% Enable tracing
enable_enhanced_tracing :-
    (enhanced_tracing_enabled -> true ; assertz(enhanced_tracing_enabled)),
    writeln('Enhanced branching tracing enabled').

% Disable tracing  
disable_enhanced_tracing :-
    retractall(enhanced_tracing_enabled),
    writeln('Enhanced branching tracing disabled').

% Set trace level: basic | detailed | verbose
set_trace_level(Level) :-
    retractall(trace_level(_)),
    assertz(trace_level(Level)),
    format('Trace level set to: ~w~n', [Level]).

% Set which components to trace
set_trace_components(Components) :-
    retractall(trace_components(_)),
    assertz(trace_components(Components)),
    format('Tracing components: ~w~n', [Components]).

% ----------------------
% Core Tracing Predicates
% ----------------------

% Basic tracing with component and message
trace_step(Component, Message) :-
    trace_step(basic, Component, Message).

% Tracing with level, component, and message
trace_step(Level, Component, Message) :-
    should_trace(Level, Component),
    !,
    get_time(Now),
    format_time(atom(TimeStr), '%H:%M:%S', Now),
    format('[~w] ~w: ~w~n', [TimeStr, Component, Message]).
trace_step(_, _, _).

% Check if we should trace this level and component
should_trace(Level, Component) :-
    enhanced_tracing_enabled,
    should_trace_level(Level),
    should_trace_component(Component).

% Check trace level
should_trace_level(Level) :-
    trace_level(CurrentLevel),
    level_includes(CurrentLevel, Level).

% Level hierarchy: verbose includes detailed and basic, detailed includes basic
level_includes(verbose, _) :- !.
level_includes(detailed, detailed) :- !.
level_includes(detailed, basic) :- !.
level_includes(basic, basic) :- !.

% Check if component should be traced
should_trace_component(_) :-
    trace_components(Components),
    memberchk(all, Components), !.
should_trace_component(Component) :-
    trace_components(Components),
    memberchk(Component, Components).

% ----------------------
% Specialized Tracing Predicates
% ----------------------

% Trace branch information
trace_branches(Component, Branches) :-
    should_trace(basic, Component),
    !,
    length(Branches, Count),
    trace_step(Component, format('Found ~w branches', [Count])),
    (should_trace(detailed, Component) ->
        forall(nth1(N, Branches, Branch),
               (size_if_available(Branch, Size),
                trace_step(detailed, Component, format('  Branch ~w: ~w (size: ~w)', [N, Branch, Size]))))
    ; true).
trace_branches(_, _).

% Trace exploration details
trace_exploration(Component, Branch, Depth, Result) :-
    should_trace(detailed, Component),
    !,
    size_if_available(Branch, BranchSize),
    size_if_available(Result, ResultSize),
    trace_step(detailed, Component, 
               format('Explored ~w at depth ~w -> ~w (sizes: ~w -> ~w)', 
                      [Branch, Depth, Result, BranchSize, ResultSize])).
trace_exploration(_, _, _, _).

% Trace timing information
trace_timing(Component, Operation, Time) :-
    should_trace(basic, Component),
    !,
    trace_step(Component, format('~w took ~3f ms', [Operation, Time])).
trace_timing(_, _, _).

% Trace size information
trace_sizes(Component, Description, SizeInfo) :-
    should_trace(basic, Component),
    !,
    trace_step(Component, format('~w: ~w', [Description, SizeInfo])).
trace_sizes(_, _, _).

% ----------------------
% Performance Monitoring
% ----------------------

% Start timing an operation
start_timer(Component, TimerID) :-
    should_trace(basic, Component),
    !,
    get_time(StartTime),
    assertz(active_timers(Component-TimerID, StartTime)).
start_timer(_, _).

% End timing and report
end_timer(Component, TimerID) :-
    should_trace(basic, Component),
    retract(active_timers(Component-TimerID, StartTime)),
    !,
    get_time(EndTime),
    Duration is (EndTime - StartTime) * 1000,
    trace_timing(Component, TimerID, Duration).
end_timer(_, _).

% ----------------------
% Memory Monitoring
% ----------------------

% Trace memory usage (basic implementation)
trace_memory_usage(Component) :-
    should_trace(verbose, Component),
    !,
    catch(
        (statistics(global_used, GlobalUsed),
         statistics(local_used, LocalUsed),
         TotalKB is (GlobalUsed + LocalUsed) / 1024,
         trace_step(verbose, Component, format('Memory usage: ~2f KB', [TotalKB]))),
        _,
        trace_step(verbose, Component, 'Memory usage: unavailable')
    ).
trace_memory_usage(_).

% ----------------------
% Utility Predicates
% ----------------------

% Execute goal with specific tracing configuration
with_tracing(Components, Goal) :-
    trace_components(OldComponents),
    set_trace_components(Components),
    catch(
        Goal,
        Error,
        (set_trace_components(OldComponents), throw(Error))
    ),
    set_trace_components(OldComponents).

% Safe size calculation
size_if_available(Expr, Size) :-
    catch(
        (current_predicate(cycle_detection:expr_size/2) ->
            cycle_detection:expr_size(Expr, Size)
        ; current_predicate(boolean_operators:expr_size/2) ->
            boolean_operators:expr_size(Expr, Size)
        ;
            Size = unknown
        ),
        _,
        Size = error
    ).

% ----------------------
% Integration Helpers
% ----------------------

% Trace a complete branching operation
trace_branching_operation(Component, Input, Branches, RankedBranches, Results, FinalResult) :-
    trace_step(Component, format('Starting branching operation on: ~w', [Input])),
    trace_branches(Component, Branches),
    
    (should_trace(detailed, Component) ->
        length(RankedBranches, RankedCount),
        trace_step(detailed, Component, format('Ranked to ~w branches', [RankedCount])),
        
        length(Results, ResultCount),
        trace_step(detailed, Component, format('Generated ~w results', [ResultCount]))
    ; true),
    
    size_if_available(Input, InputSize),
    size_if_available(FinalResult, FinalSize),
    Improvement is InputSize - FinalSize,
    trace_step(Component, format('Final result: ~w (improvement: ~w)', [FinalResult, Improvement])).

% Trace memory issues
trace_memory_warning(Component, Context) :-
    trace_step(basic, Component, format('Memory warning in ~w', [Context])),
    trace_memory_usage(Component).

% ----------------------
% Predefined Component Constants
% ----------------------

% Common component names for consistency
component_branching(branching).
component_exploration(exploration).
component_ranking(ranking).
component_polishing(polishing).
component_memory(memory).
component_performance(performance).
component_rules(rules).
component_cycle_detection(cycle_detection).

% ----------------------
% Testing and Examples
% ----------------------

% Test the tracing system
test_tracing_system :-
    writeln('=== Testing Enhanced Tracing System ==='),
    
    % Test with different levels
    enable_enhanced_tracing,
    set_trace_level(verbose),
    set_trace_components([test, performance]),
    
    trace_step(test, 'Testing basic tracing'),
    trace_step(detailed, test, 'Testing detailed tracing'),
    trace_step(verbose, test, 'Testing verbose tracing'),
    
    % Test timing
    start_timer(performance, test_operation),
    sleep(0.1),
    end_timer(performance, test_operation),
    
    % Test memory
    trace_memory_usage(test),
    
    % Test branches
    TestBranches = [a&b, a&c, b&c],
    trace_branches(test, TestBranches),
    
    disable_enhanced_tracing,
    writeln('Tracing test completed').

% ----------------------
% Quick Setup Configurations
% ----------------------

% Setup for debugging enhanced branching
setup_branching_debug :-
    enable_enhanced_tracing,
    set_trace_level(detailed),
    set_trace_components([branching, exploration, ranking, polishing]).

% Setup for performance analysis
setup_performance_analysis :-
    enable_enhanced_tracing,
    set_trace_level(basic),
    set_trace_components([performance, memory]).

% Setup for memory debugging
setup_memory_debug :-
    enable_enhanced_tracing,
    set_trace_level(verbose),
    set_trace_components([memory, cycle_detection]).

% Setup for minimal tracing
setup_minimal_trace :-
    enable_enhanced_tracing,
    set_trace_level(basic),
    set_trace_components([branching]).