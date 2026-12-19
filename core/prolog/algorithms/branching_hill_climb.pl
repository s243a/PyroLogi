% branching_hill_climb.pl - Branching hill climbing implementation
% Author: John Creighton
% Date: May 26, 2025
% Updated: January 2025 - Added rule manager integration and configuration support

:- encoding(utf8).

:- module(branching_hill_climb, [
    climb_hill_branching/6,
    climb_hill_branching/7  % New arity that accepts config
]).

% Import required modules
:- use_module('rules/simplification_rules', [
    simplify_once/2
]).
:- use_module('../boolean_operators').
:- use_module('../utils/cycle_detection', [
    check_cycle/3,
    add_visited_expression/2,
    expr_size/2,
    visited_expr_with_id/2
]).

% Try to load rule_manager if available
:- catch(use_module('rules/rule_manager'), _, true).

% ----------------------
% Branching Hill Climbing Implementation
% ----------------------

% Original interface (for backward compatibility)
climb_hill_branching(Expr, Result, Iter, MaxIter, BestSoFar, RunID) :-
    % Use default configuration
    DefaultConfig = [
        max_branches(5),
        rule_sets([basic])  % Default to basic rules only
    ],
    climb_hill_branching(Expr, Result, Iter, MaxIter, BestSoFar, RunID, DefaultConfig).

% New interface that accepts configuration
climb_hill_branching(Expr, Result, Iter, MaxIter, BestSoFar, RunID, Config) :-
    (Iter > MaxIter ->
        Result = BestSoFar,
        trace_simplify('Max iterations reached - branching')
    ;
        % Find all possible simplifications using configured rules
        get_configured_simplifications(Expr, RunID, Config, Branches),
        
        % Limit the number of branches to explore
        limit_branches(Branches, Config, FilteredBranches),
        
        % Process all branches and collect results
        process_branches(FilteredBranches, Iter, MaxIter, BestSoFar, RunID, Config, Results),
        
        % Select the best result from all branches
        select_best_result(Results, FinalResult),
        Result = FinalResult
    ).

% Get simplifications based on configuration
get_configured_simplifications(Expr, RunID, Config, Branches) :-
    % Check if rule_manager is available and rule sets are configured
    (current_predicate(rule_manager:configure_rules/1),
     memberchk(rule_sets(RuleSets), Config) ->
        % Use rule manager with configured rule sets
        rule_manager:configure_rules(RuleSets),
        rule_manager:get_all_simplifications(Expr, AllSimplifications)
    ;
        % Fallback to basic simplification rules
        findall(Simplified, 
                simplification_rules:simplify_once(Expr, Simplified),
                AllSimplifications)
    ),
    
    % Filter out already visited expressions
    findall(S, 
            (member(S, AllSimplifications),
             \+ cycle_detection:visited_expr_with_id(RunID, S)),
            Branches).

% Limit the number of branches using configuration
limit_branches(Branches, Config, Filtered) :-
    (memberchk(max_branches(Max), Config) ->
        true
    ;
        Max = 5  % Default limit
    ),
    first_n(Branches, Max, Filtered).

% Helper to take first N elements
first_n(_, 0, []) :- !.
first_n([], _, []) :- !.
first_n([H|T], N, [H|Result]) :-
    N > 0,
    N1 is N - 1,
    first_n(T, N1, Result).

% Process all branches recursively with config
process_branches([], _, _, Best, _, _, [Best]).
process_branches([Branch|Rest], Iter, MaxIter, BestSoFar, RunID, Config, [Result|Results]) :-
    % Mark this branch as visited
    cycle_detection:add_visited_expression(Branch, RunID),
    
    % Update best so far if this branch is better
    cycle_detection:expr_size(Branch, BranchSize),
    cycle_detection:expr_size(BestSoFar, BestSize),
    (BranchSize < BestSize ->
        NewBest = Branch
    ;
        NewBest = BestSoFar
    ),
    
    % Recursively climb from this branch
    NextIter is Iter + 1,
    climb_hill_branching(Branch, Result, NextIter, MaxIter, NewBest, RunID, Config),
    
    % Process remaining branches
    process_branches(Rest, Iter, MaxIter, BestSoFar, RunID, Config, Results).

% Select the best result from all branch results
select_best_result(Results, Best) :-
    maplist(expr_size_pair, Results, Pairs),
    keysort(Pairs, [_Size-Best|_]).

% Create (Size, Expr) pairs for sorting
expr_size_pair(Expr, Size-Expr) :-
    cycle_detection:expr_size(Expr, Size).

% Trace helper (if available)
trace_simplify(Message) :-
    % Try to use boolean_logic's trace facility if available
    catch(boolean_logic:trace_simplify(Message), _, true).