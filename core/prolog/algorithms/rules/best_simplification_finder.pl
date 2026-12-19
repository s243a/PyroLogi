% best_simplification_finder.pl - Smart simplification that only returns improvements
% Author: Assistant
% Date: January 2025

:- encoding(utf8).

% Add to simplification_rules.pl or create as separate module
:- module(best_simplification_finder, [
    find_best_simplification/2,
    find_best_simplification_with_criteria/3,
    simplify_intelligently/2,
    test_intelligent_simplification/0
]).

:- use_module('../../boolean_operators').
:- use_module('simplification_rules', [simplify_once/2]).
:- use_module('../../utils/cycle_detection', [expr_size/2]).

% ----------------------
% Smart Simplification Functions
% ----------------------

% Find the best simplification or return original if none are better
find_best_simplification(Expr, BestResult) :-
    % Use size as the default criterion (smaller is better)
    find_best_simplification_with_criteria(Expr, size, BestResult).

% Find best simplification using specific criteria
find_best_simplification_with_criteria(Expr, Criterion, BestResult) :-
    % Get all possible simplifications
    findall(Simplified, 
            (simplify_once(Expr, Simplified), Simplified \== Expr),
            AllSimplifications),
    
    % Include the original expression as a candidate
    Candidates = [Expr|AllSimplifications],
    
    % Evaluate and select the best
    select_best_by_criteria(Candidates, Criterion, BestResult).

% Select the best candidate based on criteria
select_best_by_criteria([Single], _Criterion, Single) :- !.

select_best_by_criteria(Candidates, size, Best) :-
    % Prefer smallest expression
    maplist(candidate_with_size, Candidates, SizedCandidates),
    keysort(SizedCandidates, [_BestSize-Best|_]).

select_best_by_criteria(Candidates, complexity, Best) :-
    % Prefer least complex (could be different from size)
    maplist(candidate_with_complexity, Candidates, ComplexCandidates),
    keysort(ComplexCandidates, [_BestComplexity-Best|_]).

select_best_by_criteria(Candidates, benefit, Best) :-
    % Use a benefit score (combination of size reduction and structural improvement)
    Candidates = [Original|Alternatives],
    expr_size(Original, OriginalSize),
    maplist(candidate_with_benefit(OriginalSize), Candidates, BenefitCandidates),
    keysort(BenefitCandidates, SortedByBenefit),
    reverse(SortedByBenefit, [_BestBenefit-Best|_]).  % Reverse because higher benefit is better

% Helper predicates for candidate evaluation
candidate_with_size(Candidate, Size-Candidate) :-
    expr_size(Candidate, Size).

candidate_with_complexity(Candidate, Complexity-Candidate) :-
    calculate_structural_complexity(Candidate, Complexity).

candidate_with_benefit(OriginalSize, Candidate, Benefit-Candidate) :-
    expr_size(Candidate, CandidateSize),
    SizeReduction is OriginalSize - CandidateSize,
    calculate_structural_benefit(Candidate, StructuralBenefit),
    Benefit is SizeReduction + StructuralBenefit.

% Calculate structural complexity (more sophisticated than just size)
calculate_structural_complexity(Expr, Complexity) :-
    count_operators(Expr, OpCount),
    count_nesting_depth(Expr, Depth),
    count_repeated_subexpressions(Expr, Repetitions),
    Complexity is OpCount + (Depth * 2) + (Repetitions * 3).

% Calculate structural benefit (factored forms are preferred)
calculate_structural_benefit(Expr, Benefit) :-
    count_factored_patterns(Expr, FactorCount),
    count_absorption_opportunities(Expr, AbsorptionCount),
    Benefit is (FactorCount * 2) + AbsorptionCount.

% ----------------------
% Analysis Helpers
% ----------------------

count_operators(Expr, Count) :-
    count_operators(Expr, 0, Count).

count_operators(Expr, Acc, Count) :-
    atomic(Expr) -> Count = Acc ;
    Expr = ~SubExpr -> 
        Acc1 is Acc + 1, count_operators(SubExpr, Acc1, Count) ;
    compound(Expr) ->
        Expr =.. [_Op, Left, Right],
        Acc1 is Acc + 1,
        count_operators(Left, Acc1, Acc2),
        count_operators(Right, Acc2, Count) ;
    Count = Acc.

count_nesting_depth(Expr, Depth) :-
    count_nesting_depth(Expr, 0, Depth).

count_nesting_depth(Expr, CurrentDepth, Depth) :-
    atomic(Expr) -> Depth = CurrentDepth ;
    Expr = ~SubExpr ->
        NextDepth is CurrentDepth + 1,
        count_nesting_depth(SubExpr, NextDepth, Depth) ;
    compound(Expr) ->
        Expr =.. [_Op, Left, Right],
        NextDepth is CurrentDepth + 1,
        count_nesting_depth(Left, NextDepth, LeftDepth),
        count_nesting_depth(Right, NextDepth, RightDepth),
        Depth is max(LeftDepth, RightDepth) ;
    Depth = CurrentDepth.

count_repeated_subexpressions(Expr, Count) :-
    collect_all_subexpressions(Expr, AllSubExprs),
    find_duplicates(AllSubExprs, Duplicates),
    length(Duplicates, Count).

count_factored_patterns(Expr, Count) :-
    % Count patterns like A&(B v C) which are nicely factored
    count_factored_patterns(Expr, 0, Count).

count_factored_patterns(Expr, Acc, Count) :-
    atomic(Expr) -> Count = Acc ;
    Expr = (_A & (_ v _)) -> 
        Acc1 is Acc + 1, Count = Acc1 ;  % Found factored pattern
    Expr = ((_ v _) & _A) ->
        Acc1 is Acc + 1, Count = Acc1 ;  % Found factored pattern  
    compound(Expr) ->
        Expr =.. [_Op, Left, Right],
        count_factored_patterns(Left, Acc, Acc1),
        count_factored_patterns(Right, Acc1, Count) ;
    Count = Acc.

count_absorption_opportunities(Expr, Count) :-
    % Count opportunities for absorption like A v (A & B) = A
    % For now, simple implementation
    Count = 0.  % Could be enhanced

% ----------------------
% Utility Functions
% ----------------------

collect_all_subexpressions(Expr, SubExprs) :-
    collect_all_subexpressions(Expr, [], SubExprs).

collect_all_subexpressions(Expr, Acc, SubExprs) :-
    atomic(Expr) -> SubExprs = [Expr|Acc] ;
    compound(Expr) ->
        NewAcc = [Expr|Acc],
        Expr =.. [_Op|Args],
        collect_from_args(Args, NewAcc, SubExprs) ;
    SubExprs = [Expr|Acc].

collect_from_args([], Acc, Acc).
collect_from_args([Arg|Rest], Acc, SubExprs) :-
    collect_all_subexpressions(Arg, Acc, Acc1),
    collect_from_args(Rest, Acc1, SubExprs).

find_duplicates(List, Duplicates) :-
    find_duplicates(List, [], Duplicates).

find_duplicates([], _Seen, []).
find_duplicates([H|T], Seen, Duplicates) :-
    (member(H, Seen) ->
        Duplicates = [H|RestDuplicates]
    ;
        Duplicates = RestDuplicates
    ),
    find_duplicates(T, [H|Seen], RestDuplicates).

% ----------------------
% Main Interface Function
% ----------------------

% Intelligent simplification that only returns improvements
simplify_intelligently(Expr, Result) :-
    find_best_simplification_with_criteria(Expr, benefit, Result).

% ----------------------
% Testing
% ----------------------

test_intelligent_simplification :-
    writeln('=== Testing Intelligent Simplification ==='),
    
    % Test case 1: The problematic optimal expression
    writeln('Test 1: Optimal expression that should NOT be changed'),
    OptimalExpr = a&(b v e)&(c v d),
    format('Input: ~w~n', [OptimalExpr]),
    
    find_best_simplification(OptimalExpr, Result1),
    format('Best simplification: ~w~n', [Result1]),
    
    expr_size(OptimalExpr, OrigSize1),
    expr_size(Result1, ResultSize1),
    format('Size: ~w -> ~w (change: ~w)~n', [OrigSize1, ResultSize1, ResultSize1 - OrigSize1]),
    
    (Result1 == OptimalExpr ->
        writeln('✓ SUCCESS: Correctly kept optimal expression unchanged!')
    ; ResultSize1 =< OrigSize1 ->
        writeln('✓ IMPROVEMENT: Found even better result!')
    ;
        writeln('✗ FAILURE: Made expression worse')
    ),
    writeln(''),
    
    % Test case 2: Expression that should be simplified
    writeln('Test 2: Expression that should be simplified'),
    ImprovableExpr = (a & b) v (a & c),
    format('Input: ~w~n', [ImprovableExpr]),
    
    find_best_simplification(ImprovableExpr, Result2),
    format('Best simplification: ~w~n', [Result2]),
    
    expr_size(ImprovableExpr, OrigSize2),
    expr_size(Result2, ResultSize2),
    format('Size: ~w -> ~w (change: ~w)~n', [OrigSize2, ResultSize2, ResultSize2 - OrigSize2]),
    
    (ResultSize2 < OrigSize2 ->
        writeln('✓ SUCCESS: Improved the expression!')
    ; Result2 == ImprovableExpr ->
        writeln('? No improvement found (may be already optimal)')
    ;
        writeln('✗ FAILURE: Made expression worse')
    ),
    writeln(''),
    
    % Test case 3: Using different criteria
    writeln('Test 3: Comparing different criteria'),
    TestExpr = a & (b v c) & d,
    format('Input: ~w~n', [TestExpr]),
    
    find_best_simplification_with_criteria(TestExpr, size, SizeResult),
    find_best_simplification_with_criteria(TestExpr, benefit, BenefitResult),
    
    format('Size-optimized: ~w~n', [SizeResult]),
    format('Benefit-optimized: ~w~n', [BenefitResult]),
    
    (SizeResult == BenefitResult ->
        writeln('✓ Both criteria agree')
    ;
        writeln('? Different criteria give different results')
    ).

% ----------------------
% Integration with Enhanced Branching
% ----------------------

% Replace the problematic simplify_once calls in polishing with this:
apply_intelligent_polish(TempResult, FinalResult) :-
    find_best_simplification_with_criteria(TempResult, benefit, FinalResult).

% Test specifically for the polishing bug fix
test_polishing_fix :-
    writeln('=== Testing Polishing Fix ==='),
    
    % Test the exact case that was causing problems
    OptimalExpr = a&(b v e)&(c v d),
    format('Testing intelligent polish on: ~w~n', [OptimalExpr]),
    
    apply_intelligent_polish(OptimalExpr, PolishedResult),
    format('Intelligent polish result: ~w~n', [PolishedResult]),
    
    expr_size(OptimalExpr, OrigSize),
    expr_size(PolishedResult, PolishedSize),
    format('Size change: ~w -> ~w (difference: ~w)~n', [OrigSize, PolishedSize, PolishedSize - OrigSize]),
    
    (PolishedResult == OptimalExpr ->
        writeln('✓ SUCCESS: Optimal expression correctly left unchanged!')
    ; PolishedSize =< OrigSize ->
        writeln('✓ IMPROVEMENT: Found even better result!')
    ;
        format('✗ FAILURE: Made result worse by ~w~n', [PolishedSize - OrigSize])
    ).

% Run all tests
test_all_intelligent_simplification :-
    test_intelligent_simplification,
    writeln(''),
    test_polishing_fix.