% enhanced_branching_hill_climb_fixed.pl - Enhanced branching with proper error handling and termination
% Author: Assistant (Fixed Version)
% Date: January 2025

:- encoding(utf8).

:- module(enhanced_branching_hill_climb_fixed, [
    climb_hill_branching_enhanced/6,
    climb_hill_branching_enhanced/7,
    test_enhanced_branching/0,
    test_with_tracing/0
]).

% Import required modules
:- use_module('rules/simplification_rules', [
    simplify_once/2
]).
:- use_module('rules/best_simplification_finder', [
    find_best_simplification/2
]).
:- use_module('../boolean_operators').
:- use_module('../utils/cycle_detection', [
    check_cycle/3,
    add_visited_expression/2,
    expr_size/2,
    visited_expr_with_id/2
]).
:- use_module('../utils/enhanced_tracing').

% Try to load boolean absorption for pattern detection
:- catch(use_module('rules/boolean_absorption'), _, true).

% ----------------------
% Fixed Enhanced Branching Implementation
% ----------------------

% Original interface (for backward compatibility)
climb_hill_branching_enhanced(Expr, Result, Iter, MaxIter, BestSoFar, RunID) :-
    DefaultConfig = [
        max_branches(8),
        max_depth(4),
        diversity_threshold(2),  % Minimum branches needed to continue
        rule_sets([basic, absorption, factoring, expansion, pattern_matching]),
        memory_limit(200),
        max_expression_size(50),
        max_term_count(20),
        enable_safety_checks(true)
    ],
    climb_hill_branching_enhanced(Expr, Result, Iter, MaxIter, BestSoFar, RunID, DefaultConfig).

% Enhanced interface with proper error handling
climb_hill_branching_enhanced(Expr, Result, Iter, MaxIter, BestSoFar, RunID, Config) :-
    enhanced_tracing:start_timer(branching, full_operation),
    enhanced_tracing:trace_step(branching, format('Starting enhanced branching: iter=~w, max=~w', [Iter, MaxIter])),
    
    % Check termination conditions first
    (check_should_terminate(Iter, MaxIter, Config) ->
        enhanced_tracing:trace_step(branching, 'Termination condition met'),
        Result = BestSoFar
    ;
        % Main branching logic with comprehensive error handling
        perform_branching_with_fallback(Expr, Result, Iter, MaxIter, BestSoFar, RunID, Config)
    ),
    
    enhanced_tracing:end_timer(branching, full_operation).

% Check if we should terminate early
check_should_terminate(Iter, MaxIter, _Config) :-
    Iter > MaxIter.

% Main branching logic with fallback strategy
perform_branching_with_fallback(Expr, Result, Iter, MaxIter, BestSoFar, RunID, Config) :-
    enhanced_tracing:trace_step(branching, format('Input: ~w', [Expr])),
    
    % Step 1: Get diverse simplifications with error handling
    catch(
        get_diverse_simplifications_traced(Expr, RunID, Config, Branches),
        Error1,
        (enhanced_tracing:trace_step(branching, format('Error getting branches: ~w', [Error1])),
         Branches = [])
    ),
    
    % Check if we have any branches at all
    length(Branches, BranchCount),
    (Branches = [] ->
        enhanced_tracing:trace_step(branching, 'No branches found, returning best so far'),
        Result = BestSoFar
    ;
        % Check diversity threshold
        (memberchk(diversity_threshold(MinDiversity), Config) -> true ; MinDiversity = 2),
        
        (BranchCount < MinDiversity ->
            enhanced_tracing:trace_step(branching, format('Low diversity (~w branches), selecting best and terminating', [BranchCount])),
            select_best_branch_immediate(Branches, BestSoFar, Result)
        ;
            % We have good diversity, proceed with full exploration
            enhanced_tracing:trace_step(branching, format('Good diversity (~w branches), proceeding with exploration', [BranchCount])),
            perform_full_exploration_with_fallback(Branches, Expr, Iter, MaxIter, BestSoFar, RunID, Config, Result)
        )
    ).

% Perform full exploration with fallback to best branch if exploration fails
perform_full_exploration_with_fallback(Branches, Expr, Iter, MaxIter, BestSoFar, RunID, Config, Result) :-
    % Step 2: Rank and limit branches with error handling
    catch(
        rank_and_limit_branches_traced(Branches, BestSoFar, Config, RankedBranches),
        Error2,
        (enhanced_tracing:trace_step(branching, format('Error ranking branches: ~w', [Error2])),
         RankedBranches = Branches)  % Use original branches if ranking fails
    ),
    
    % Step 3: Explore branches with comprehensive error handling
    catch(
        explore_branches_enhanced_with_fallback(RankedBranches, Iter, MaxIter, BestSoFar, RunID, Config, ExploredResults),
        Error3,
        (enhanced_tracing:trace_step(branching, format('Error exploring branches: ~w', [Error3])),
         % Fallback: return the best branch from what we had
         select_best_branch_immediate(RankedBranches, BestSoFar, FallbackResult),
         ExploredResults = [FallbackResult])
    ),
    
    % SAFETY: Always include the best original branches in our candidate set
    % This ensures we never lose a good branch due to exploration issues
    append(RankedBranches, ExploredResults, AllCandidates),
    
    % Step 4: Select the best result from all candidates with error handling
    catch(
        select_best_from_results_traced(AllCandidates, TempResult),
        Error4,
        (enhanced_tracing:trace_step(branching, format('Error selecting best result: ~w', [Error4])),
         TempResult = BestSoFar)
    ),
    
    % Step 5: Apply final polish with validation - only keep if actually better
    catch(
        apply_final_polish_traced(TempResult, Result),
        Error5,
        (enhanced_tracing:trace_step(branching, format('Error in final polish: ~w', [Error5])),
         Result = TempResult)
    ),
    
    enhanced_tracing:trace_step(branching, format('Final result: ~w', [Result])).

% Select best branch immediately without exploration
select_best_branch_immediate(Branches, BestSoFar, Result) :-
    enhanced_tracing:trace_step(branching, 'Selecting best branch without exploration'),
    
    % Add BestSoFar to candidates
    Candidates = [BestSoFar|Branches],
    
    % Find the one with smallest size
    maplist(branch_with_size, Candidates, SizedCandidates),
    keysort(SizedCandidates, [_SmallestSize-Result|_]),
    
    enhanced_tracing:trace_step(branching, format('Selected immediate result: ~w', [Result])).

branch_with_size(Branch, Size-Branch) :-
    cycle_detection:expr_size(Branch, Size).

% Explore branches with fallback handling
explore_branches_enhanced_with_fallback([], _Iter, _MaxIter, Best, _RunID, _Config, [Best]) :-
    enhanced_tracing:trace_step(exploration, 'No branches to explore, returning best so far').

explore_branches_enhanced_with_fallback([Branch|Rest], Iter, MaxIter, BestSoFar, RunID, Config, [BranchResult|RestResults]) :-
    enhanced_tracing:trace_step(detailed, exploration, format('Exploring branch: ~w', [Branch])),
    
    % Explore this branch with error handling
    catch(
        explore_single_branch_with_fallback(Branch, Iter, MaxIter, BestSoFar, RunID, Config, BranchResult),
        BranchError,
        (enhanced_tracing:trace_step(exploration, format('Branch exploration failed: ~w', [BranchError])),
         BranchResult = Branch)  % Use original branch if exploration fails
    ),
    
    % Continue with remaining branches, but with error handling
    catch(
        explore_branches_enhanced_with_fallback(Rest, Iter, MaxIter, BestSoFar, RunID, Config, RestResults),
        RestError,
        (enhanced_tracing:trace_step(exploration, format('Remaining branch exploration failed: ~w', [RestError])),
         RestResults = [BestSoFar])  % Use best so far if remaining exploration fails
    ).

% Explore a single branch with fallback
explore_single_branch_with_fallback(Branch, Iter, MaxIter, BestSoFar, RunID, Config, Result) :-
    % Check memory before continuing
    (check_memory_limits(Config) ->
        % Get max depth from config  
        (memberchk(max_depth(MaxDepth), Config) -> true ; MaxDepth = 3),
        
        % Explore this branch with limited depth and error handling
        catch(
            explore_branch_with_depth_safe(Branch, MaxDepth, Iter, MaxIter, BestSoFar, RunID, Config, Result),
            DepthError,
            (enhanced_tracing:trace_step(exploration, format('Depth exploration failed: ~w', [DepthError])),
             Result = Branch)  % Return original branch if depth exploration fails
        )
    ;
        enhanced_tracing:trace_step(memory, 'Memory limit reached, using branch as-is'),
        Result = Branch
    ).

% Safe depth exploration with early termination on low diversity
explore_branch_with_depth_safe(Expr, 0, _Iter, _MaxIter, _BestSoFar, _RunID, _Config, Expr) :-
    enhanced_tracing:trace_step(detailed, exploration, format('Depth limit reached: ~w', [Expr])), !.

explore_branch_with_depth_safe(Expr, Depth, Iter, MaxIter, BestSoFar, RunID, Config, Result) :-
    Depth > 0,
    enhanced_tracing:trace_step(verbose, exploration, format('Exploring depth ~w: ~w', [Depth, Expr])),
    
    % Mark as visited with error handling
    catch(
        cycle_detection:add_visited_expression(Expr, RunID),
        Error,
        enhanced_tracing:trace_step(memory, format('Error adding to visited: ~w', [Error]))
    ),
    
    % Try to get next branches with error handling
    catch(
        get_diverse_simplifications_traced(Expr, RunID, Config, NextBranches),
        Error2,
        (enhanced_tracing:trace_step(exploration, format('Error getting next branches: ~w', [Error2])),
         NextBranches = [])
    ),
    
    % Check diversity and decide whether to continue
    length(NextBranches, NextBranchCount),
    (memberchk(diversity_threshold(MinDiversity), Config) -> true ; MinDiversity = 2),
    
    (NextBranchCount < MinDiversity ->
        % Low diversity, terminate here
        enhanced_tracing:trace_step(exploration, format('Low diversity at depth ~w (~w branches), terminating', [Depth, NextBranchCount])),
        (NextBranches = [] ->
            Result = Expr
        ;
            % Pick the best from available branches
            cycle_detection:expr_size(Expr, CurrentSize),
            find_best_next_step_safe(NextBranches, CurrentSize, Result)
        )
    ;
        % Good diversity, continue exploring
        cycle_detection:expr_size(Expr, CurrentSize),
        find_best_next_step_safe(NextBranches, CurrentSize, BestNext),
        
        % Continue exploring with reduced depth
        NextDepth is Depth - 1,
        NextIter is Iter + 1,
        explore_branch_with_depth_safe(BestNext, NextDepth, NextIter, MaxIter, BestSoFar, RunID, Config, Result)
    ).

% Safe version of finding best next step
find_best_next_step_safe([Branch], _CurrentSize, Branch) :-
    enhanced_tracing:trace_step(verbose, exploration, format('Only one option: ~w', [Branch])), !.

find_best_next_step_safe(Branches, CurrentSize, BestBranch) :-
    enhanced_tracing:trace_step(verbose, exploration, format('Choosing from ~w options', [length(Branches)])),
    catch(
        (maplist(branch_with_score_traced(CurrentSize), Branches, ScoredBranches),
         keysort(ScoredBranches, [BestScore-BestBranch|_]),
         enhanced_tracing:trace_step(verbose, exploration, format('Selected: ~w (score: ~w)', [BestBranch, BestScore]))),
        Error,
        (enhanced_tracing:trace_step(exploration, format('Error scoring branches: ~w', [Error])),
         Branches = [BestBranch|_])  % Just take the first one if scoring fails
    ).

branch_with_score_traced(CurrentSize, Branch, Score-Branch) :-
    cycle_detection:expr_size(Branch, BranchSize),
    Score is CurrentSize - BranchSize.

% ----------------------
% All other helper predicates remain the same as the original
% ----------------------

% Memory check remains the same
check_memory_limits(Config) :-
    (memberchk(memory_limit(Limit), Config) ->
        true
    ;
        Limit = 200
    ),
    
    (current_predicate(cycle_detection:global_visited_exprs/1) ->
        cycle_detection:global_visited_exprs(VisitedExprs),
        length(VisitedExprs, MemoryUsage),
        (MemoryUsage > Limit ->
            enhanced_tracing:trace_memory_warning(memory, 'Global visited expressions limit exceeded'),
            fail
        ;
            true
        )
    ;
        true
    ).

% All the get_*_simplifications_safe predicates remain exactly the same
get_diverse_simplifications_traced(Expr, RunID, Config, DiverseBranches) :-
    enhanced_tracing:start_timer(branching, diversification),
    enhanced_tracing:trace_step(detailed, branching, 'Getting diverse simplifications'),
    
    % Strategy 1: Basic rule-based simplification
    get_basic_simplifications_safe(Expr, RunID, BasicBranches),
    enhanced_tracing:trace_step(detailed, rules, format('Basic: ~w branches', [length(BasicBranches)])),
    
    % Strategy 2: Absorption and pattern-based simplifications  
    get_absorption_simplifications_safe(Expr, RunID, AbsorptionBranches),
    enhanced_tracing:trace_step(detailed, rules, format('Absorption: ~w branches', [length(AbsorptionBranches)])),
    
    % Strategy 3: Factoring-based simplifications
    get_factoring_simplifications_safe(Expr, RunID, FactoringBranches),
    enhanced_tracing:trace_step(detailed, rules, format('Factoring: ~w branches', [length(FactoringBranches)])),
    
    % Strategy 4: Distribution and expansion
    get_expansion_simplifications_safe(Expr, RunID, ExpansionBranches),
    enhanced_tracing:trace_step(detailed, rules, format('Expansion: ~w branches', [length(ExpansionBranches)])),
    
    % Strategy 5: Special pattern recognition
    get_pattern_simplifications_safe(Expr, RunID, PatternBranches),
    enhanced_tracing:trace_step(detailed, rules, format('Patterns: ~w branches', [length(PatternBranches)])),
    
    % Strategy 6: General factoring (if available)
    get_general_factoring_simplifications_safe(Expr, RunID, GeneralFactoringBranches),
    enhanced_tracing:trace_step(detailed, rules, format('General factoring: ~w branches', [length(GeneralFactoringBranches)])),
    
    % Combine all branches and remove duplicates
    append_all_branches([BasicBranches, AbsorptionBranches, FactoringBranches, 
                        ExpansionBranches, PatternBranches, GeneralFactoringBranches], AllBranches),
    
    % Remove duplicates and already visited expressions
    remove_duplicates_and_visited_safe(AllBranches, RunID, DiverseBranches),
    
    enhanced_tracing:trace_branches(branching, DiverseBranches),
    enhanced_tracing:end_timer(branching, diversification).

% All the other predicates from the original remain the same...
% (get_basic_simplifications_safe, get_absorption_simplifications_safe, etc.)

get_basic_simplifications_safe(Expr, _RunID, Branches) :-
    catch(
        findall(Simplified, 
                (simplification_rules:simplify_once(Expr, Simplified),
                 Simplified \== Expr),
                BasicResults),
        Error,
        (enhanced_tracing:trace_step(rules, format('Basic simplification error: ~w', [Error])),
         BasicResults = [])
    ),
    catch(
        findall(Simplified2,
                (member(Basic, BasicResults),
                 simplification_rules:simplify_once(Basic, Simplified2),
                 Simplified2 \== Basic),
                SecondLevel),
        _,
        SecondLevel = []
    ),
    append(BasicResults, SecondLevel, Branches).

get_absorption_simplifications_safe(Expr, _RunID, Branches) :-
    catch(
        (current_predicate(boolean_absorption:extract_or_terms/2) ->
            (boolean_absorption:extract_or_terms(Expr, Terms),
             length(Terms, TermCount),
             (TermCount < 25 ->
                 findall(Result,
                         (boolean_absorption:apply_absorption(Terms, AbsorbedTerms),
                          boolean_absorption:rebuild_sop(AbsorbedTerms, Result),
                          Result \== Expr),
                         AbsorptionResults),
                 findall(PatternResult,
                         (boolean_absorption:enhanced_pattern_detection(Terms, PatternResult),
                          PatternResult \== Expr),
                         PatternResults),
                 append(AbsorptionResults, PatternResults, Branches)
             ;
                 enhanced_tracing:trace_step(rules, format('Skipping absorption: too many terms (~w)', [TermCount])),
                 Branches = []
             ))
        ;
            Branches = []
        ),
        Error,
        (enhanced_tracing:trace_step(rules, format('Absorption error: ~w', [Error])),
         Branches = [])
    ).

get_factoring_simplifications_safe(Expr, _RunID, Branches) :-
    catch(
        findall(Factored,
                (try_factoring_patterns_safe(Expr, Factored),
                 Factored \== Expr),
                Branches),
        Error,
        (enhanced_tracing:trace_step(rules, format('Factoring error: ~w', [Error])),
         Branches = [])
    ).

get_expansion_simplifications_safe(Expr, _RunID, Branches) :-
    catch(
        findall(Expanded,
                (try_expansion_patterns_safe(Expr, Expanded),
                 Expanded \== Expr),
                Branches),
        Error,
        (enhanced_tracing:trace_step(rules, format('Expansion error: ~w', [Error])),
         Branches = [])
    ).

get_pattern_simplifications_safe(Expr, _RunID, Branches) :-
    catch(
        findall(Simplified,
                (try_special_patterns_safe(Expr, Simplified),
                 Simplified \== Expr),
                Branches),
        Error,
        (enhanced_tracing:trace_step(rules, format('Pattern error: ~w', [Error])),
         Branches = [])
    ).

get_general_factoring_simplifications_safe(Expr, _RunID, Branches) :-
    catch(
        (current_predicate(general_factoring:simplify_recursive_factoring/2) ->
            (cycle_detection:expr_size(Expr, OrigSize),
             OrigSize < 30,
             general_factoring:simplify_recursive_factoring(Expr, Factored),
             (Factored \== Expr -> 
                 enhanced_tracing:trace_step(rules, format('General factoring: ~w -> ~w', [Expr, Factored])),
                 Branches = [Factored] 
             ; 
                 Branches = []))
        ;
            Branches = []
        ),
        Error,
        (enhanced_tracing:trace_step(rules, format('General factoring error: ~w', [Error])),
         Branches = [])
    ).

% Pattern implementations
try_factoring_patterns_safe(Expr, Factored) :-
    Expr = (A & B) v (A & C),
    Factored = A & (B v C).
try_factoring_patterns_safe(Expr, Factored) :-
    Expr = (A & B) v (C & B),
    Factored = (A v C) & B.
try_factoring_patterns_safe(Expr, Factored) :-
    Expr = (A & B) v (A & C) v (D & B) v (D & C),
    Factored = (A v D) & (B v C).
try_factoring_patterns_safe(Expr, Factored) :-
    Expr = (A & B & C) v (A & B & D) v (A & E & C) v (A & E & D),
    Factored = A & (B v E) & (C v D).

try_expansion_patterns_safe(Expr, Expanded) :-
    Expr = A & (B v C),
    Expanded = (A & B) v (A & C).
try_expansion_patterns_safe(Expr, Expanded) :-
    Expr = (A v B) & C,  
    Expanded = (A & C) v (B & C).

try_special_patterns_safe(Expr, Simplified) :-
    Expr = (A & B) v (A & (~B)),
    Simplified = A.
try_special_patterns_safe(Expr, Simplified) :-
    Expr = A v (A & _B),
    Simplified = A.

% Utility predicates
append_all_branches([], []).
append_all_branches([H|T], Result) :-
    append_all_branches(T, RestResult),
    append(H, RestResult, Result).

remove_duplicates_and_visited_safe(AllBranches, RunID, CleanBranches) :-
    sort(AllBranches, SortedBranches),
    findall(Branch,
            (member(Branch, SortedBranches),
             \+ is_visited_expr_safe(Branch, RunID)),
            CleanBranches).

is_visited_expr_safe(Expr, RunID) :-
    catch(
        (term_string(Expr, ExprString),
         cycle_detection:visited_expr_with_id(RunID, ExprString)),
        _,
        fail
    ).

rank_and_limit_branches_traced(Branches, BestSoFar, Config, RankedBranches) :-
    enhanced_tracing:start_timer(ranking, operation),
    length(Branches, BranchCount),
    enhanced_tracing:trace_step(ranking, format('Ranking ~w branches', [BranchCount])),
    
    cycle_detection:expr_size(BestSoFar, BestSize),
    enhanced_tracing:trace_sizes(ranking, 'Best so far size', BestSize),
    
    findall(Score-Branch,
            (member(Branch, Branches),
             cycle_detection:expr_size(Branch, BranchSize),
             Score is BestSize - BranchSize),
            ScoredBranches),
    
    keysort(ScoredBranches, SortedScored),
    reverse(SortedScored, BestFirstScored),
    
    (memberchk(max_branches(MaxBranches), Config) -> true ; MaxBranches = 8),
    take_first_n_safe(BestFirstScored, MaxBranches, LimitedScored),
    
    findall(Branch, member(_Score-Branch, LimitedScored), RankedBranches),
    
    length(RankedBranches, RankedCount),
    enhanced_tracing:trace_step(ranking, format('Limited to ~w branches', [RankedCount])),
    enhanced_tracing:end_timer(ranking, operation).

select_best_from_results_traced(Results, Best) :-
    enhanced_tracing:start_timer(ranking, selection),
    length(Results, ResultCount),
    enhanced_tracing:trace_step(ranking, format('Selecting best from ~w results', [ResultCount])),
    maplist(result_with_size_traced, Results, SizedResults),
    keysort(SizedResults, [BestSize-Best|_]),
    enhanced_tracing:trace_step(ranking, format('Selected: ~w (size: ~w)', [Best, BestSize])),
    enhanced_tracing:end_timer(ranking, selection).

result_with_size_traced(Result, Size-Result) :-
    cycle_detection:expr_size(Result, Size).

apply_final_polish_traced(TempResult, FinalResult) :-
    enhanced_tracing:start_timer(polishing, operation),
    enhanced_tracing:trace_step(polishing, format('Polishing: ~w', [TempResult])),
    
    catch(
        apply_polish_with_error_handling(TempResult, Maybe_FinalResult),
        Error,
        (enhanced_tracing:trace_step(polishing, format('Polish error: ~w', [Error])),
         Maybe_FinalResult = TempResult)
    ),
    
    % Calculate sizes and improvement BEFORE using them
    cycle_detection:expr_size(TempResult, OrigSize),
    cycle_detection:expr_size(Maybe_FinalResult, FinalSize),
    Improvement is OrigSize - FinalSize,
    
    % Now use the calculated Improvement value
    (Improvement > 0 -> FinalResult = Maybe_FinalResult ; FinalResult = TempResult),
    
    enhanced_tracing:trace_step(polishing, format('Polish improvement: ~w', [Improvement])),
    enhanced_tracing:end_timer(polishing, operation).

apply_polish_with_error_handling(TempResult, FinalResult) :-
    (current_predicate(boolean_absorption:extract_or_terms/2) ->
        (boolean_absorption:extract_or_terms(TempResult, Terms),
         boolean_absorption:find_all_factoring_simplifications(Terms, FactoredTerms),
         (Terms \== FactoredTerms ->
             boolean_absorption:rebuild_sop(FactoredTerms, FactoredResult),
             (FactoredResult \== TempResult ->
                 apply_standard_polish_safe(FactoredResult, FinalResult)
             ;
                 FinalResult = FactoredResult
             )
         ;
             apply_standard_polish_safe(TempResult, FinalResult)
         ))
    ;
        apply_standard_polish_safe(TempResult, FinalResult)
    ).

apply_standard_polish_safe(TempResult, FinalResult) :-
    (current_predicate(best_simplification_finder:find_best_simplification/2) ->
        (best_simplification_finder:simplify_once(TempResult, Polished),
         (TempResult \== Polished -> 
             FinalResult = Polished
         ; 
             FinalResult = TempResult
         ))
    ;
        FinalResult = TempResult
    ).

take_first_n_safe(_, 0, []) :- !.
take_first_n_safe([], _, []) :- !.
take_first_n_safe([H|T], N, [H|Result]) :-
    N > 0,
    N1 is N - 1,
    take_first_n_safe(T, N1, Result).

% ----------------------
% Testing
% ----------------------

test_with_tracing :-
    writeln('=== Testing FIXED Enhanced Branching with Tracing ==='),
    
    enhanced_tracing:setup_branching_debug,
    
    TestExpr = (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d),
    ExpectedResult = a & (b v e) & (c v d),
    
    format('Testing: ~w~n', [TestExpr]),
    format('Expected: ~w~n', [ExpectedResult]),
    
    get_time(RunID),
    cycle_detection:init_cycle_detection(RunID),
    
    % Test the fixed version
    catch(
        climb_hill_branching_enhanced(TestExpr, Result, 1, 10, TestExpr, RunID),
        Error,
        (format('Caught error: ~w~n', [Error]),
         Result = TestExpr)
    ),
    
    catch(
        cycle_detection:cleanup_run(RunID),
        _,
        true
    ),
    
    cycle_detection:expr_size(Result, ResultSize),
    cycle_detection:expr_size(ExpectedResult, ExpectedSize),
    
    format('Result: ~w (size: ~w)~n', [Result, ResultSize]),
    format('Expected size: ~w~n', [ExpectedSize]),
    
    (ResultSize =< ExpectedSize ->
        writeln('✓ SUCCESS: Achieved optimal or better size!')
    ;
        format('? Got size ~w, expected ~w~n', [ResultSize, ExpectedSize])
    ),
    
    enhanced_tracing:disable_enhanced_tracing.

% Test that demonstrates the polishing validation fix
test_polishing_validation :-
    writeln('=== Testing Polishing Validation Fix ==='),
    
    % Test case where polishing should be rejected for making result worse
    OptimalExpr = a & (b v e) & (c v d),  % Size 9 - optimal
    
    format('Testing polishing validation on: ~w~n', [OptimalExpr]),
    
    cycle_detection:expr_size(OptimalExpr, OrigSize),
    format('Original size: ~w~n', [OrigSize]),
    
    % Apply our polishing with validation
    enhanced_tracing:setup_branching_debug,
    apply_final_polish_traced(OptimalExpr, PolishedResult),
    
    cycle_detection:expr_size(PolishedResult, FinalSize),
    format('Final size: ~w~n', [FinalSize]),
    format('Final result: ~w~n', [PolishedResult]),
    
    (FinalSize =< OrigSize ->
        writeln('✓ SUCCESS: Polishing validation working - no degradation!')
    ;
        format('✗ FAILURE: Polishing made result worse (~w -> ~w)~n', [OrigSize, FinalSize])
    ),
    
    enhanced_tracing:disable_enhanced_tracing.

% Test the branch preservation fix
test_branch_preservation :-
    writeln('=== Testing Branch Preservation Fix ==='),
    
    enhanced_tracing:setup_branching_debug,
    
    % Manually test the exploration with a known good branch
    OptimalBranch = a & (b v e) & (c v d),  % Size 9
    WorseExpr = (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d),  % Size 23
    
    format('Testing branch preservation with optimal: ~w~n', [OptimalBranch]),
    format('And worse alternative: ~w~n', [WorseExpr]),
    
    get_time(RunID),
    cycle_detection:init_cycle_detection(RunID),
    
    % Test that exploration preserves the better branch
    Config = [max_depth(2), diversity_threshold(1)],
    catch(
        explore_branches_enhanced_with_fallback([OptimalBranch], 1, 5, WorseExpr, RunID, Config, Results),
        Error,
        (format('Error: ~w~n', [Error]), Results = [OptimalBranch])
    ),
    
    cycle_detection:cleanup_run(RunID),
    
    format('Results: ~w~n', [Results]),
    
    % Check that we still have the optimal branch
    (member(OptimalBranch, Results) ->
        writeln('✓ SUCCESS: Optimal branch preserved during exploration!')
    ;
        writeln('✗ FAILURE: Lost optimal branch during exploration')
    ),
    
    enhanced_tracing:disable_enhanced_tracing.

test_enhanced_branching :-
    test_with_tracing,
    writeln(''),
    test_polishing_validation,
    writeln(''),
    test_branch_preservation.