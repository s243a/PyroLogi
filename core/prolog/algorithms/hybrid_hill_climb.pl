% hybrid_hill_climb.pl - Hybrid branching: greedy-first with intelligent backtracking
% Author: John Creighton
% Date: May 26, 2025
% Updated: January 2025 - Added intelligent backtracking and rule manager integration

:- encoding(utf8).

:- module(hybrid_hill_climb, [
    climb_hill_hybrid/6,
    climb_hill_hybrid/7  % New arity that accepts config
]).

% Import required modules with specific predicates to avoid conflicts
:- use_module('rules/simplification_rules', [
    simplify_once/2
    % Don't import expr_size/2 from here
]).
:- use_module('../utils/cycle_detection', [
    check_cycle/3,
    add_visited_expression/2,
    expr_size/2,  % Import expr_size from cycle_detection only
    visited_expr_with_id/2
]).
:- use_module('../utils/expression_conversion').
:- use_module('../boolean_operators').

% Try to load rule_manager if available
:- catch(use_module('rules/rule_manager'), _, true).

% Dynamic predicates for tracking search nodes
:- dynamic search_node/5.  % search_node(NodeID, Expr, Size, Parent, Explored)

% ----------------------
% Hybrid Hill Climbing Implementation
% ----------------------

% Original interface (for backward compatibility)
climb_hill_hybrid(Expr, Result, Iter, MaxIter, BestSoFar, RunID) :-
    % Use default configuration
    DefaultConfig = [
        max_branches(3),
        hybrid_greedy_first(true),
        hybrid_backtrack_threshold(3),
        rule_sets([basic])  % Default to basic rules
    ],
    climb_hill_hybrid(Expr, Result, Iter, MaxIter, BestSoFar, RunID, DefaultConfig).

% New interface that accepts configuration
climb_hill_hybrid(Expr, Result, _Iter, _MaxIter, BestSoFar, RunID, Config) :-
    % Clear any previous search nodes
    retractall(search_node(_, _, _, _, _)),
    
    % Extract configuration values
    (memberchk(hybrid_greedy_first(GreedyFirst), Config) -> true ; GreedyFirst = true),
    
    % First phase: Try greedy approach with tracking if configured
    (GreedyFirst ->
        climb_greedy_with_tracking(Expr, GreedyResult, _Path, Unexplored, RunID, Config),
        
        % Evaluate if greedy result is satisfactory
        (is_satisfactory_result(GreedyResult, BestSoFar, Config) ->
            Result = GreedyResult
        ;
            % Greedy wasn't optimal, try intelligent backtracking
            explore_best_unexplored(Unexplored, GreedyResult, RunID, Config, Result)
        )
    ;
        % Skip greedy, use branching approach
        find_all_branches(Expr, RunID, Config, Branches),
        explore_branches_intelligently(Branches, BestSoFar, RunID, Config, Result)
    ).

% Enhanced greedy climbing that tracks unexplored branches
climb_greedy_with_tracking(Expr, Result, Path, Unexplored, RunID, Config) :-
    cycle_detection:expr_size(Expr, InitSize),
    climb_greedy_with_tracking_impl(Expr, Result, 1, 20, Expr, RunID, Config,
                                    [node(1, Expr, InitSize, none)], Path, [], Unexplored).

climb_greedy_with_tracking_impl(Expr, Result, Iter, MaxIter, BestSoFar, RunID, Config,
                                CurrentPath, FinalPath, UnexploredAcc, UnexploredFinal) :-
    % Check if we've reached max iterations
    (Iter > MaxIter ->
        Result = BestSoFar,
        FinalPath = CurrentPath,
        UnexploredFinal = UnexploredAcc
    ;
        % Get all possible simplifications using configured rules
        get_simplifications_with_config(Expr, RunID, Config, AllSimplifications),
        
        % If no simplifications, we're done
        (AllSimplifications = [] ->
            Result = BestSoFar,
            FinalPath = CurrentPath,
            UnexploredFinal = UnexploredAcc
        ;
            % Sort by size to choose the best (greedy choice)
            maplist(expr_with_size, AllSimplifications, SizedSimplifications),
            keysort(SizedSimplifications, [BestSize-BestSimplified|RestSized]),
            
            % Add unexplored alternatives that meet growth constraints
            cycle_detection:expr_size(BestSoFar, BestSoFarSize),
            findall(node(Iter, AltExpr, AltSize, Expr),
                    (member(AltSize-AltExpr, RestSized),
                     GrowthFactor is AltSize / BestSoFarSize,
                     GrowthFactor =< 1.2),  % Only keep alternatives within 20% growth
                    NewUnexplored),
            append(UnexploredAcc, NewUnexplored, UpdatedUnexplored),
            
            % Continue with the best option
            cycle_detection:add_visited_expression(BestSimplified, RunID),
            (BestSize < BestSoFarSize -> NewBest = BestSimplified ; NewBest = BestSoFar),
            NextIter is Iter + 1,
            append(CurrentPath, [node(NextIter, BestSimplified, BestSize, Expr)], NewPath),
            
            % Check for cycles or termination
            (cycle_detection:check_cycle(BestSimplified, RunID, CycleType),
             CycleType \= no_cycle ->
                Result = NewBest,
                FinalPath = NewPath,
                UnexploredFinal = UpdatedUnexplored
            ;
                % Continue climbing
                climb_greedy_with_tracking_impl(BestSimplified, Result, NextIter, MaxIter,
                                               NewBest, RunID, Config, NewPath, FinalPath,
                                               UpdatedUnexplored, UnexploredFinal)
            )
        )
    ).

% Get simplifications using configured rules
get_simplifications_with_config(Expr, RunID, Config, Simplifications) :-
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
            Simplifications).

% Helper to pair expression with its size
expr_with_size(Expr, Size-Expr) :-
    cycle_detection:expr_size(Expr, Size).

% Intelligent backtracking from unexplored nodes
explore_best_unexplored([], CurrentBest, _, _, CurrentBest).
explore_best_unexplored(Unexplored, CurrentBest, RunID, Config, FinalResult) :-
    % Sort unexplored nodes by their potential (size)
    sort_by_potential(Unexplored, Sorted),
    
    % Get backtrack limit from config
    (memberchk(max_backtrack_nodes(MaxNodes), Config) -> true ; MaxNodes = 5),
    first_n(Sorted, MaxNodes, Limited),
    
    % Explore each promising node
    explore_nodes_sequentially(Limited, CurrentBest, RunID, Config, FinalResult).

% Explore nodes sequentially, keeping the best result
explore_nodes_sequentially([], Best, _, _, Best).
explore_nodes_sequentially([node(_, Expr, _, _)|Rest], CurrentBest, RunID, Config, FinalResult) :-
    % Explore from this point using greedy
    climb_greedy_to_completion(Expr, ExploreResult, _Path, RunID),
    
    % Compare with current best
    cycle_detection:expr_size(ExploreResult, ExploreSize),
    cycle_detection:expr_size(CurrentBest, CurrentSize),
    
    (ExploreSize < CurrentSize ->
        % Found a better result
        explore_nodes_sequentially(Rest, ExploreResult, RunID, Config, FinalResult)
    ;
        % Not better, continue with current best
        explore_nodes_sequentially(Rest, CurrentBest, RunID, Config, FinalResult)
    ).

% Run greedy algorithm to completion
climb_greedy_to_completion(Expr, Result, Path, RunID) :-
    cycle_detection:expr_size(Expr, InitSize),
    climb_greedy_with_path(Expr, Result, 1, 20, Expr, RunID, [node(1, Expr, InitSize, none)], Path).

% Greedy climbing that tracks the path taken
climb_greedy_with_path(Expr, Result, Iter, MaxIter, BestSoFar, RunID, CurrentPath, FinalPath) :-
    % Try simplification
    (simplification_rules:simplify_once(Expr, Simplified),
     Expr \== Simplified ->
        % Check for cycles
        (cycle_detection:check_cycle(Simplified, RunID, CycleType) ->
            (CycleType = no_cycle ->
                % Continue climbing
                cycle_detection:add_visited_expression(Simplified, RunID),
                cycle_detection:expr_size(Simplified, NewSize),
                cycle_detection:expr_size(BestSoFar, BestSize),
                (NewSize < BestSize -> NewBest = Simplified ; NewBest = BestSoFar),
                NextIter is Iter + 1,
                append(CurrentPath, [node(NextIter, Simplified, NewSize, Expr)], NewPath),
                climb_greedy_with_path(Simplified, Result, NextIter, MaxIter, NewBest, RunID, NewPath, FinalPath)
            ;
                % Cycle detected, return best
                Result = BestSoFar,
                FinalPath = CurrentPath
            )
        ;
            % No cycle check available, just continue
            Result = BestSoFar,
            FinalPath = CurrentPath
        )
    ;
        % Fixed point reached
        Result = BestSoFar,
        FinalPath = CurrentPath
    ).

% Determine if greedy result is satisfactory
is_satisfactory_result(GreedyResult, InitialExpr, Config) :-
    cycle_detection:expr_size(GreedyResult, GreedySize),
    cycle_detection:expr_size(InitialExpr, InitialSize),
    
    % Get threshold from config
    (memberchk(hybrid_backtrack_threshold(Threshold), Config) -> 
        true 
    ; 
        Threshold = 3
    ),
    
    % Result is satisfactory if we achieved significant reduction
    Reduction is InitialSize - GreedySize,
    Reduction >= Threshold.

% Find all possible branches from current expression
find_all_branches(Expr, RunID, Config, Branches) :-
    get_simplifications_with_config(Expr, RunID, Config, Branches).

% Explore branches intelligently (for non-greedy mode)
explore_branches_intelligently([], Best, _, _, Best).
explore_branches_intelligently(Branches, CurrentBest, RunID, Config, Result) :-
    % Sort branches by size
    maplist(expr_with_size, Branches, SizedBranches),
    keysort(SizedBranches, SortedBranches),
    
    % Take top N branches
    (memberchk(max_branches(Max), Config) -> true ; Max = 3),
    first_n(SortedBranches, Max, LimitedBranches),
    
    % Convert sized branches to nodes for exploration
    maplist(sized_to_node, LimitedBranches, TopNodes),
    
    % Explore each branch
    explore_nodes_sequentially(TopNodes, CurrentBest, RunID, Config, Result).

% Helper to convert sized expression to node
sized_to_node(Size-Expr, node(0, Expr, Size, none)).

% Sort nodes by their potential (smaller size is better)
sort_by_potential(Nodes, Sorted) :-
    map_list_to_pairs(node_size, Nodes, Pairs),
    keysort(Pairs, SortedPairs),
    pairs_values(SortedPairs, Sorted).

node_size(node(_, _, Size, _), Size).

% Helper to take first N elements
first_n(_, 0, []) :- !.
first_n([], _, []) :- !.
first_n([H|T], N, [H|Result]) :-
    N > 0,
    N1 is N - 1,
    first_n(T, N1, Result).

% Helper to create pairs for sorting
map_list_to_pairs(_, [], []).
map_list_to_pairs(Pred, [H|T], [K-H|Pairs]) :-
    call(Pred, H, K),
    map_list_to_pairs(Pred, T, Pairs).

% Trace helper (if available)
trace_simplify(Message) :-
    % Try to use boolean_logic's trace facility if available
    catch(boolean_logic:trace_simplify(Message), _, true).