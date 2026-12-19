% boolean_absorption.pl - Final working version with no infinite recursion and comprehensive tests
% Author: Claude (Final Debugged Version with Tests)
% Date: May 2025
%
% This version successfully handles the problematic case:
% (p & q & r) v (p & q & ~r) v (p & ~q & r) -> (p & q) v (p & r)
% 
% Key principle: ITERATIVE with safeguards - continues until no more changes occur
% but prevents infinite loops with maximum iteration limits and change detection

:- encoding(utf8).

:- module(boolean_absorption, [
    % Absorption predicates
    subsumes_term_absorption/2,
    is_absorbed_by/2,
    is_absorbed_by_any/2,
    apply_absorption/2,
    
    % Complementary pattern detection
    check_complementary_pattern_fixed/2,
    iterative_complementary_simplification/2,
    find_complementary_factorization/2,
    enhanced_pattern_detection/2,
    
    % Utility predicates
    find_literal_difference/5,
    same_literal_set/2,
    has_complementary_literals/1,
    
    % Rebuilding predicates
    rebuild_and_term/2,
    rebuild_sop/2,
    % REMOVE: extract_or_terms/2,      
    % REMOVE: extract_and_literals/2,  
    
    % Test predicates
    test_iterative_pattern_detection/2,
    test_original_case/0,
    test_multiple_rounds/0,
    test_step_by_step_multiple/0,
    test_simple_complementary/0,
    test_enhanced_vs_step/0,
    test_no_changes/0,
    run_iterative_tests/0,
    run_all_tests/0,
    
    % Debugging functions
    enable_debug/0,
    disable_debug/0,
    debug_print/1,
    debug_print/2,  % Add the second arity
    run_tests_with_debug/0
]).

:- use_module('../../boolean_operators').
:- use_module('boolean_sorting').

% --- Debugging State ---
:- dynamic(debug_enabled/0).

% Enable debugging
enable_debug :-
    (   debug_enabled -> true
    ;   assertz(debug_enabled)
    ).

% Disable debugging
disable_debug :-
    retractall(debug_enabled).

% Debug print predicate
debug_print(format(Format)) :-
    debug_enabled,
    !,
    format(Format).
debug_print(_).

% Debug print with arguments
debug_print(Format, Args) :-
    debug_enabled,
    !,
    format(Format, Args).
debug_print(_, _).


% ----------------------
% Standard Absorption Implementation
% ----------------------

% Check if Term1 subsumes Term2 (Term2 is more specific than Term1)
subsumes_term_absorption(Term1, Term2) :-
    extract_and_literals(Term1, Literals1),
    extract_and_literals(Term2, Literals2),
    subset(Literals1, Literals2),
    \+ same_literal_set(Literals1, Literals2).

% Check if Term1 is absorbed by Term2
is_absorbed_by(AbsorbingTerm, AbsorbedTerm) :-
    subsumes_term_absorption(AbsorbingTerm, AbsorbedTerm).

% Check if a term is absorbed by any term in a list
is_absorbed_by_any(_, []) :- fail.
is_absorbed_by_any(Term, [OtherTerm|Rest]) :-
    (is_absorbed_by(OtherTerm, Term) -> 
        true
    ; 
        is_absorbed_by_any(Term, Rest)
    ).

% Apply absorption law: remove terms that are absorbed by simpler terms
apply_absorption(Terms, Result) :-
    sort_terms_by_size(Terms, SortedTerms),
    apply_absorption_loop(SortedTerms, [], Result).

% Sort terms by the number of literals they contain
sort_terms_by_size(Terms, Sorted) :-
    maplist(term_size_pair, Terms, Pairs),
    keysort(Pairs, SortedPairs),
    pairs_values(SortedPairs, Sorted).

% Create a (Size, Term) pair for sorting
term_size_pair(Term, Size-Term) :-
    extract_and_literals(Term, Literals),
    length(Literals, Size).

% Apply absorption iteratively (this one is safe - no infinite recursion)
apply_absorption_loop([], Kept, Result) :-
    reverse(Kept, Result).
    
apply_absorption_loop([Term|Rest], Kept, Result) :-
    (is_absorbed_by_any(Term, Kept) ->
        apply_absorption_loop(Rest, Kept, Result)
    ;
        partition(is_absorbed_by(Term), Rest, _, NotAbsorbed),
        apply_absorption_loop(NotAbsorbed, [Term|Kept], Result)
    ).

% ----------------------
% ITERATIVE Pattern Detection with Safe Termination (THE FIX)
% ----------------------

% Main enhanced pattern detection - ITERATIVE but with safeguards against infinite loops
enhanced_pattern_detection(Terms, SimplifiedResult) :-
    % Use iterative approach with termination safeguards
    iterative_pattern_detection(Terms, 0, 10, SimplifiedResult).

% Iterative pattern detection with maximum iteration limit and change detection
iterative_pattern_detection(CurrentTerms, Iteration, MaxIterations, FinalResult) :-
    (Iteration >= MaxIterations ->
        % Hit max iterations, return what we have to prevent infinite loops
        rebuild_sop(CurrentTerms, FinalResult)
    ;
        % Try one round of simplification
        (single_round_simplification(CurrentTerms, NewTerms),
         terms_actually_changed(CurrentTerms, NewTerms) ->
            % We made progress, continue iterating
            NextIteration is Iteration + 1,
            iterative_pattern_detection(NewTerms, NextIteration, MaxIterations, FinalResult)
        ;
            % No more changes possible, we're done
            rebuild_sop(CurrentTerms, FinalResult)
        )
    ).

single_round_simplification(Terms, ResultTerms) :-
    debug_print(format('single_round_simplification starting with: ~w', [Terms])),
    % First, find ALL complementary simplifications in this round
    find_all_complementary_simplifications(Terms, Step1Terms),
    debug_print(format('After complementary simplifications: ~w', [Step1Terms])),
    
    % Then, find ALL factoring simplifications on the result
    find_all_factoring_simplifications(Step1Terms, ResultTerms),
    debug_print(format('After factoring simplifications: ~w', [ResultTerms])).

exhaust_complementary(Terms, Result) :-
    find_all_complementary_simplifications(Terms, NewTerms),
    (Terms = NewTerms -> Result = Terms ; exhaust_complementary(NewTerms, Result)).


% Find ALL complementary simplifications in one pass
find_all_complementary_simplifications(Terms, SimplifiedTerms) :-
    debug_print(format('find_all_complementary_simplifications called with: ~w', [Terms])),
    % Just use the simple iterative approach
    find_all_complementary_pairs_simple(Terms, SimplifiedTerms).

% Simple iterative approach - keep finding pairs until none exist
find_all_complementary_pairs_simple(Terms, Result) :-
    % Try to find one complementary pair
    (   append(Before, [Term1|After1], Terms),
        append(Middle, [Term2|After2], After1),
        
        % Extract literals to check if they're complementary
        extract_and_literals(Term1, Lits1),
        extract_and_literals(Term2, Lits2),
        
        % Find differences
        subtract(Lits1, Lits2, Only1),
        subtract(Lits2, Lits1, Only2),
        intersection(Lits1, Lits2, Common),
        
        % Check if they differ by exactly one complementary literal
        (   (Only1 = [V], Only2 = [~V], atomic(V))
        ;   (Only1 = [~V], Only2 = [V], atomic(V))
        ),
        !,
        
        % Found a pair! Build the common term
        rebuild_and_term(Common, CommonTerm),
        debug_print(format('Found pair: ~w and ~w -> ~w', [Term1, Term2, CommonTerm])),
        
        % Build new list without the pair but with the common term
        append(Before, Middle, Part1),
        append(Part1, After2, WithoutPair), 
        append(WithoutPair, [CommonTerm], NewTerms),
        
        % Recursively look for more pairs
        find_all_complementary_pairs_simple(NewTerms, Result)
    ;   
        % No more pairs found
        debug_print(format('No more complementary pairs found, returning: ~w', [Terms])),
        Result = Terms
    ).
    
% Iteratively find all complementary pairs
find_all_complementary_iterative(Terms, Result) :-
    % Try to find one complementary pair
    (find_one_complementary_pair_anywhere(Terms, NewTerms) ->
        % Found one, continue looking for more
        debug_print(format('After finding one pair: ~w', [NewTerms])),
        find_all_complementary_iterative(NewTerms, Result)
    ;
        % No more pairs found
        Result = Terms
    ).

% Find exactly one complementary pair anywhere in the list
find_one_complementary_pair_anywhere(Terms, NewTerms) :-
    append(Before, [Term1|After1], Terms),
    append(Middle, [Term2|After2], After1),
    
    % Check if they form a complementary pair
    extract_and_literals(Term1, Literals1),
    extract_and_literals(Term2, Literals2),
    
    subtract(Literals1, Literals2, OnlyIn1),
    subtract(Literals2, Literals1, OnlyIn2),
    intersection(Literals1, Literals2, CommonLiterals),
    
    % Must differ by exactly one complementary pair
    ((OnlyIn1 = [Var], OnlyIn2 = [~Var]) ; (OnlyIn1 = [~Var], OnlyIn2 = [Var])),
    atomic(Var),
    !,
    
    debug_print(format('Found complementary pair: ~w and ~w', [Term1, Term2])),
    
    % Build the common term
    rebuild_and_term(CommonLiterals, CommonTerm),
    debug_print(format(' -> ~w', [CommonTerm])),
    
    % Build new list without the pair but with the common term
    append(Before, Middle, Part1),
    append(Part1, After2, WithoutPair),
    append(WithoutPair, [CommonTerm], NewTerms).

% Helper for finding all complementary pairs
find_all_complementary_simplifications([], Accumulated, Accumulated).

% Override the accumulator version to use the simple version
find_all_complementary_simplifications(Terms, [], SimplifiedTerms) :-
    find_all_complementary_pairs_simple(Terms, SimplifiedTerms).
    
% Helper to check if two terms form a complementary pair
forms_complementary_pair(Term1, Term2, CommonTerm) :-
    extract_and_literals(Term1, Literals1),
    extract_and_literals(Term2, Literals2),
    
    subtract(Literals1, Literals2, OnlyIn1),
    subtract(Literals2, Literals1, OnlyIn2),
    intersection(Literals1, Literals2, CommonLiterals),
    
    % Must differ by exactly one complementary pair
    ((OnlyIn1 = [Var], OnlyIn2 = [~Var]) ; (OnlyIn1 = [~Var], OnlyIn2 = [Var])),
    atomic(Var),
    
    rebuild_and_term(CommonLiterals, CommonTerm).
% Find a complementary pair for a specific term
find_complementary_pair_for_term(Term1, Terms, RemainingTerms, CommonTerm) :-
    debug_print(format('Looking for complementary pair for: ~w in terms: ~w', [Term1, Terms])),
    select(Term2, Terms, RemainingTerms),
    debug_print(format('Checking if ~w and ~w form complementary pair', [Term1, Term2])),
    
    extract_and_literals(Term1, Literals1),
    extract_and_literals(Term2, Literals2),
    debug_print(format('Literals1: ~w, Literals2: ~w', [Literals1, Literals2])),
    
    subtract(Literals1, Literals2, OnlyIn1),
    subtract(Literals2, Literals1, OnlyIn2),
    intersection(Literals1, Literals2, CommonLiterals),
    debug_print(format('OnlyIn1: ~w, OnlyIn2: ~w, Common: ~w', [OnlyIn1, OnlyIn2, CommonLiterals])),
    
    % Must differ by exactly one complementary pair
    ((OnlyIn1 = [Var], OnlyIn2 = [~Var]) ; (OnlyIn1 = [~Var], OnlyIn2 = [Var])),
    atomic(Var),
    !,
    debug_print(format('Found complementary pair! Variable: ~w', [Var])),
    
    rebuild_and_term(CommonLiterals, CommonTerm),
    debug_print(format('Common term: ~w, remaining terms: ~w', [CommonTerm, RemainingTerms])).

% Find ALL factoring simplifications in one pass
find_all_factoring_simplifications(Terms, SimplifiedTerms) :-
    debug_print(format('find_all_factoring_simplifications called with: ~w', [Terms])),
    find_all_factoring_simplifications(Terms, [], SimplifiedTerms).

% Helper for finding all factoring opportunities
find_all_factoring_simplifications([], Accumulated, Accumulated) :-
    debug_print(format('find_all_factoring_simplifications finished with: ~w', [Accumulated])).

find_all_factoring_simplifications([Term|RestTerms], Accumulated, SimplifiedTerms) :-
    debug_print(format('Factoring: processing term: ~w, remaining: ~w', [Term, RestTerms])),
    % Try to find a factoring opportunity for this term in the remaining terms
    (find_factoring_pair_for_term(Term, RestTerms, RemainingAfterPair, FactoredTerms) ->
        debug_print(format('Found factoring pair! Factored terms: ~w, remaining: ~w', [FactoredTerms, RemainingAfterPair])),
        % Found factoring, add the factored terms to accumulated and continue
        append(FactoredTerms, Accumulated, NewAccumulated),
        find_all_factoring_simplifications(RemainingAfterPair, NewAccumulated, SimplifiedTerms)
    ;
        debug_print(format('No factoring found for term: ~w', [Term])),
        % No factoring found, keep this term and continue
        find_all_factoring_simplifications(RestTerms, [Term|Accumulated], SimplifiedTerms)
    ).

% Find a factoring opportunity for a specific term
find_factoring_pair_for_term(Term1, Terms, RemainingTerms, FactoredTerms) :-
    select(Term2, Terms, RemainingTerms),
    
    extract_and_literals(Term1, Literals1),
    extract_and_literals(Term2, Literals2),
    
    intersection(Literals1, Literals2, CommonLits),
    CommonLits \= [],
    
    subtract(Literals1, CommonLits, Diff1),
    subtract(Literals2, CommonLits, Diff2),
    Diff1 \= [], Diff2 \= [],
    !,
    
    rebuild_and_term(CommonLits, CommonTerm),
    rebuild_and_term(Diff1, DiffTerm1),
    rebuild_and_term(Diff2, DiffTerm2),
    
    % Apply absorption rule if possible
    (can_apply_absorption_rule(DiffTerm1, DiffTerm2, SimplifiedOrTerm) ->
        distribute_over_or(CommonTerm, SimplifiedOrTerm, FactoredTerms)
    ;
        OrTerm = (DiffTerm1 v DiffTerm2),
        distribute_over_or(CommonTerm, OrTerm, FactoredTerms)
    ).

% Check if the terms actually changed (to detect when to stop)
terms_actually_changed(Terms1, Terms2) :-
    % Use boolean_sorting to normalize both lists before comparing
    catch(
        (rebuild_sop(Terms1, Expr1),
         rebuild_sop(Terms2, Expr2),
         boolean_sorting:sort_expression(alphanumeric, Expr1, Sorted1),
         boolean_sorting:sort_expression(alphanumeric, Expr2, Sorted2),
         Sorted1 \= Sorted2),
        _,
        % Fallback to simple list sorting if boolean_sorting fails
        (sort(Terms1, SortedTerms1),
         sort(Terms2, SortedTerms2),
         SortedTerms1 \= SortedTerms2)
    ).

% Find and apply EXACTLY ONE complementary simplification
find_single_complementary_simplification(Terms, Result) :-
    % Look for the first complementary pair
    select(Term1, Terms, RestAfterTerm1),
    select(Term2, RestAfterTerm1, RemainingTerms),
    
    % Check if they form a complementary pair
    extract_and_literals(Term1, Literals1),
    extract_and_literals(Term2, Literals2),
    
    % Find what's different between them
    subtract(Literals1, Literals2, OnlyIn1),
    subtract(Literals2, Literals1, OnlyIn2),
    intersection(Literals1, Literals2, CommonLiterals),
    
    % They must differ by exactly one complementary literal pair
    ((OnlyIn1 = [Var], OnlyIn2 = [~Var]) ; (OnlyIn1 = [~Var], OnlyIn2 = [Var])),
    atomic(Var),
    !,
    
    % Build the common part (this is the simplification)
    rebuild_and_term(CommonLiterals, CommonTerm),
    
    % Return the simplified set of terms
    NewTerms = [CommonTerm|RemainingTerms],
    rebuild_sop(NewTerms, Result).

% Find and apply EXACTLY ONE factoring simplification
find_single_factoring_simplification(Terms, NewTerms) :-
    % Look for the first pair that can be factored
    select(Term1, Terms, RestAfterTerm1),
    select(Term2, RestAfterTerm1, RemainingTerms),
    
    % Extract literals from both terms
    extract_and_literals(Term1, Literals1),
    extract_and_literals(Term2, Literals2),
    
    % Find common and different literals
    intersection(Literals1, Literals2, CommonLits),
    CommonLits \= [],  % Must have some common literals to factor
    
    subtract(Literals1, CommonLits, Diff1),
    subtract(Literals2, CommonLits, Diff2),
    Diff1 \= [], Diff2 \= [],  % Both must have some unique literals
    !,
    
    % Build the factored components
    rebuild_and_term(CommonLits, CommonTerm),
    rebuild_and_term(Diff1, DiffTerm1),
    rebuild_and_term(Diff2, DiffTerm2),
    
    % Apply the key absorption rule: A v (~A & B) = A v B
    (can_apply_absorption_rule(DiffTerm1, DiffTerm2, SimplifiedOrTerm) ->
        % Apply absorption and distribute the common term
        distribute_over_or(CommonTerm, SimplifiedOrTerm, DistributedTerms),
        append(DistributedTerms, RemainingTerms, NewTerms)
    ;
        % No absorption possible, use regular factoring: Common & (Diff1 v Diff2)
        OrTerm = (DiffTerm1 v DiffTerm2),
        distribute_over_or(CommonTerm, OrTerm, DistributedTerms),
        append(DistributedTerms, RemainingTerms, NewTerms)
    ).

% Check if we can apply the absorption rule: A v (~A & B) = A v B
% This is the KEY rule that makes (p&q) v (p&~q&r) -> p&(q v r) work
can_apply_absorption_rule(TermA, TermB, TermA v SimplifiedB) :-
    % Check if TermB contains ~TermA as a literal
    extract_and_literals(TermB, LiteralsB),
    member(~TermA, LiteralsB),
    !,
    % Remove ~TermA from TermB to get the simplified term
    subtract(LiteralsB, [~TermA], RemainingLiterals),
    rebuild_and_term(RemainingLiterals, SimplifiedB).

can_apply_absorption_rule(TermA, TermB, SimplifiedA v TermB) :-
    % Check the reverse case: TermA contains ~TermB
    extract_and_literals(TermA, LiteralsA),
    member(~TermB, LiteralsA),
    !,
    % Remove ~TermB from TermA to get the simplified term
    subtract(LiteralsA, [~TermB], RemainingLiterals),
    rebuild_and_term(RemainingLiterals, SimplifiedA).

% Distribute a term over an OR expression: A & (B v C) = (A & B) v (A & C)
distribute_over_or(CommonTerm, (LeftTerm v RightTerm), [CombinedLeft, CombinedRight]) :- !,
    combine_with_and(CommonTerm, LeftTerm, CombinedLeft),
    combine_with_and(CommonTerm, RightTerm, CombinedRight).

distribute_over_or(CommonTerm, SingleTerm, [Combined]) :-
    combine_with_and(CommonTerm, SingleTerm, Combined).

% Combine two terms with AND, handling special cases
combine_with_and(true, Term, Term) :- !.
combine_with_and(Term, true, Term) :- !.
combine_with_and(false, _, false) :- !.
combine_with_and(_, false, false) :- !.
combine_with_and(Term1, Term2, Result) :-
    extract_and_literals(Term1, Literals1),
    extract_and_literals(Term2, Literals2),
    append(Literals1, Literals2, AllLiterals),
    
    % Check for contradictions (like a & ~a)
    (has_complementary_literals(AllLiterals) ->
        Result = false
    ;
        % Remove duplicates and sort
        sort(AllLiterals, SortedLiterals),
        rebuild_and_term(SortedLiterals, Result)
    ).

% ----------------------
% Backward Compatibility Functions
% ----------------------

% All the old function names now use the new iterative approach with safeguards
check_complementary_pattern_fixed(Terms, SimplifiedResult) :-
    enhanced_pattern_detection(Terms, SimplifiedResult).

iterative_complementary_simplification(Terms, FinalResult) :-
    enhanced_pattern_detection(Terms, FinalResult).

find_complementary_factorization(Terms, SimplifiedResult) :-
    enhanced_pattern_detection(Terms, SimplifiedResult).

% ----------------------
% Test Functions (from test_iterative_simplification.pl)
% ----------------------

% Test version of the new iterative approach
test_iterative_pattern_detection(Terms, FinalResult) :-
    test_iterative_pattern_detection_impl(Terms, 0, 10, FinalResult).

test_iterative_pattern_detection_impl(CurrentTerms, Iteration, MaxIterations, FinalResult) :-
    format('  Iteration ~w: Terms = ~w~n', [Iteration, CurrentTerms]),
    (Iteration >= MaxIterations ->
        format('  Max iterations reached, stopping~n'),
        test_rebuild_sop(CurrentTerms, FinalResult)
    ;
        (test_single_round_simplification(CurrentTerms, NewTerms),
         test_terms_actually_changed(CurrentTerms, NewTerms) ->
            format('  -> Changed to: ~w~n', [NewTerms]),
            NextIteration is Iteration + 1,
            test_iterative_pattern_detection_impl(NewTerms, NextIteration, MaxIterations, FinalResult)
        ;
            format('  -> No more changes, stopping~n'),
            test_rebuild_sop(CurrentTerms, FinalResult)
        )
    ).

test_single_round_simplification(Terms, ResultTerms) :-
    format('    Trying complementary simplification...~n'),
    
    % Find ALL complementary pairs, not just one
    test_find_all_complementary_pairs(Terms, AfterAllComplementary),
    
    (Terms \= AfterAllComplementary ->
        format('    Found complementary simplifications: ~w~n', [AfterAllComplementary]),
        
        % Now try factoring
        format('    Trying factoring simplification...~n'),
        (test_find_single_factoring_simplification(AfterAllComplementary, AfterFactoring) ->
            format('    Found factoring: ~w~n', [AfterFactoring]),
            ResultTerms = AfterFactoring
        ;
            format('    No factoring found~n'),
            ResultTerms = AfterAllComplementary
        )
    ;
        format('    No complementary found, trying factoring...~n'),
        (test_find_single_factoring_simplification(Terms, FactoredTerms) ->
            format('    Found factoring: ~w~n', [FactoredTerms]),
            ResultTerms = FactoredTerms
        ;
            format('    No simplification possible this round~n'),
            ResultTerms = Terms
        )
    ).

test_find_all_complementary_pairs(Terms, Result) :-
    (test_find_single_complementary_simplification(Terms, NewTerms) ->
        % Found a pair, continue looking for more
        test_find_all_complementary_pairs(NewTerms, Result)
    ;
        % No more pairs found
        Result = Terms
    ).
    
test_with_module_implementation :-
    writeln('=== TESTING WITH MODULE IMPLEMENTATION ==='),
    Terms = [(a & b & c), (a & b & ~c), (a & ~b & d), (a & ~b & ~d)],
    format('Input: ~w~n', [Terms]),
    
    % Use the module's fixed implementation
    enhanced_pattern_detection(Terms, Result),
    format('Result: ~w~n', [Result]),
    
    (Result = a ->
        writeln('✓ SUCCESS using module implementation!')
    ;
        writeln('✗ Failed')
    ).

test_terms_actually_changed(Terms1, Terms2) :-
    % Use boolean_sorting for consistency
    catch(
        (test_rebuild_sop(Terms1, Expr1),
         test_rebuild_sop(Terms2, Expr2),
         boolean_sorting:sort_expression(alphanumeric, Expr1, Sorted1),
         boolean_sorting:sort_expression(alphanumeric, Expr2, Sorted2),
         Sorted1 \= Sorted2),
        _,
        % Fallback to simple sorting
        (sort(Terms1, Sorted1),
         sort(Terms2, Sorted2),
         Sorted1 \= Sorted2)
    ).

% Minimal implementations for testing
test_find_single_complementary_simplification(Terms, NewTerms) :-
    select(Term1, Terms, RestAfterTerm1),
    select(Term2, RestAfterTerm1, RemainingTerms),
    
    test_extract_and_literals(Term1, Literals1),
    test_extract_and_literals(Term2, Literals2),
    
    subtract(Literals1, Literals2, OnlyIn1),
    subtract(Literals2, Literals1, OnlyIn2),
    intersection(Literals1, Literals2, CommonLiterals),
    
    ((OnlyIn1 = [Var], OnlyIn2 = [~Var]) ; (OnlyIn1 = [~Var], OnlyIn2 = [Var])),
    atomic(Var),
    !,
    
    test_rebuild_and_term(CommonLiterals, CommonTerm),
    % RETURN A LIST, NOT AN OR EXPRESSION!
    NewTerms = [CommonTerm|RemainingTerms].

test_find_single_factoring_simplification(Terms, NewTerms) :-
    select(Term1, Terms, RestAfterTerm1),
    select(Term2, RestAfterTerm1, RemainingTerms),
    
    test_extract_and_literals(Term1, Literals1),
    test_extract_and_literals(Term2, Literals2),
    
    intersection(Literals1, Literals2, CommonLits),
    CommonLits \= [],
    
    subtract(Literals1, CommonLits, Diff1),
    subtract(Literals2, CommonLits, Diff2),
    Diff1 \= [], Diff2 \= [],
    !,
    
    test_rebuild_and_term(CommonLits, CommonTerm),
    test_rebuild_and_term(Diff1, DiffTerm1),
    test_rebuild_and_term(Diff2, DiffTerm2),
    
    (test_can_apply_absorption_rule(DiffTerm1, DiffTerm2, SimplifiedOrTerm) ->
        test_distribute_over_or(CommonTerm, SimplifiedOrTerm, DistributedTerms),
        append(DistributedTerms, RemainingTerms, NewTerms)
    ;
        OrTerm = (DiffTerm1 v DiffTerm2),
        test_distribute_over_or(CommonTerm, OrTerm, DistributedTerms),
        append(DistributedTerms, RemainingTerms, NewTerms)
    ).

test_can_apply_absorption_rule(TermA, TermB, TermA v SimplifiedB) :-
    test_extract_and_literals(TermB, LiteralsB),
    member(~TermA, LiteralsB),
    !,
    subtract(LiteralsB, [~TermA], RemainingLiterals),
    test_rebuild_and_term(RemainingLiterals, SimplifiedB).

test_can_apply_absorption_rule(TermA, TermB, SimplifiedA v TermB) :-
    test_extract_and_literals(TermA, LiteralsA),
    member(~TermB, LiteralsA),
    !,
    subtract(LiteralsA, [~TermB], RemainingLiterals),
    test_rebuild_and_term(RemainingLiterals, SimplifiedA).

test_distribute_over_or(CommonTerm, (LeftTerm v RightTerm), [CombinedLeft, CombinedRight]) :- !,
    test_combine_with_and(CommonTerm, LeftTerm, CombinedLeft),
    test_combine_with_and(CommonTerm, RightTerm, CombinedRight).

test_distribute_over_or(CommonTerm, SingleTerm, [Combined]) :-
    test_combine_with_and(CommonTerm, SingleTerm, Combined).

test_combine_with_and(true, Term, Term) :- !.
test_combine_with_and(Term, true, Term) :- !.
test_combine_with_and(false, _, false) :- !.
test_combine_with_and(_, false, false) :- !.
test_combine_with_and(Term1, Term2, Result) :-
    test_extract_and_literals(Term1, Literals1),
    test_extract_and_literals(Term2, Literals2),
    append(Literals1, Literals2, AllLiterals),
    sort(AllLiterals, SortedLiterals),
    test_rebuild_and_term(SortedLiterals, Result).

% Basic utility functions for tests
test_extract_and_literals(Expr, Literals) :-
    (atomic(Expr) ; Expr = ~(_), atomic(_)) ->
        Literals = [Expr], !
    ;
    Expr = true -> Literals = [], !
    ;
    Expr = false -> Literals = [false], !
    ;
    Expr = (X & Y) ->
        test_extract_and_literals(X, XLiterals),
        test_extract_and_literals(Y, YLiterals),
        append(XLiterals, YLiterals, Literals), !
    ;
    Literals = [Expr].

test_extract_or_terms(Expr, Terms) :-
    (atomic(Expr) ; Expr = ~(_) ; Expr = (_ & _)) ->
        Terms = [Expr], !
    ;
    Expr = true -> Terms = [true], !
    ;
    Expr = false -> Terms = [false], !
    ;
    Expr = (X v Y) ->
        test_extract_or_terms(X, XTerms),
        test_extract_or_terms(Y, YTerms),
        append(XTerms, YTerms, Terms), !
    ;
    Terms = [Expr].

test_rebuild_and_term([], true) :- !.
test_rebuild_and_term([false|_], false) :- !.
test_rebuild_and_term([Literal], Literal) :- !.
test_rebuild_and_term([Literal|Rest], Literal & RestTerm) :-
    test_rebuild_and_term(Rest, RestTerm).

test_rebuild_sop([], false) :- !.
test_rebuild_sop([true|_], true) :- !.
test_rebuild_sop([false], false) :- !.
test_rebuild_sop([Term], Term) :- !.
test_rebuild_sop([Term|Rest], Term v RestSop) :-
    test_rebuild_sop(Rest, RestSop).

find_factoring_pair_for_term(Term1, Terms, RemainingTerms, FactoredTerms) :-
    select(Term2, Terms, RemainingTerms),
    
    extract_and_literals(Term1, Literals1),
    extract_and_literals(Term2, Literals2),
    
    % Find the longest common prefix/suffix
    find_longest_common_subsequence(Literals1, Literals2, CommonLits),
    CommonLits \= [],
    
    subtract(Literals1, CommonLits, Diff1),
    subtract(Literals2, CommonLits, Diff2),
    
    % At least one must have remaining literals
    (Diff1 \= [] ; Diff2 \= []),
    !,
    
    % Build factored form
    rebuild_and_term(CommonLits, CommonTerm),
    
    % Handle the differences
    (Diff1 = [] ->
        % Term1 is subset of Term2: A vs A&B → A&(true v B) → A
        FactoredTerms = [CommonTerm]
    ; Diff2 = [] ->
        % Term2 is subset of Term1: A&B vs A → A&(B v true) → A  
        FactoredTerms = [CommonTerm]
    ;
        % Both have differences: A&B vs A&C → A&(B v C)
        rebuild_and_term(Diff1, DiffTerm1),
        rebuild_and_term(Diff2, DiffTerm2),
        OrTerm = (DiffTerm1 v DiffTerm2),
        FactoredTerms = [CommonTerm & OrTerm]
    ).

% Helper to find longest common subsequence of literals
find_longest_common_subsequence(List1, List2, Common) :-
    intersection(List1, List2, Common).

% ----------------------
% Test Cases
% ----------------------

% Run tests with debugging enabled
run_tests_with_debug :-
    enable_debug,
    writeln('=== RUNNING TESTS WITH DEBUG OUTPUT ==='),
    writeln(''),
    
    % Test just the problematic case
    test_multiple_rounds,
    writeln(''),
    
    % Test the step by step analysis
    test_step_by_step_multiple,
    writeln(''),
    
    disable_debug,
    writeln('=== DEBUG TESTS COMPLETED ===').

test_original_case :-
    writeln('=== TESTING ORIGINAL PROBLEMATIC CASE ==='),
    Terms = [(p & q & r), (p & q & (~r)), (p & (~q) & r)],
    format('Input: ~w~n', [Terms]),
    writeln(''),
    
    test_iterative_pattern_detection(Terms, Result),
    writeln(''),
    format('Final result: ~w~n', [Result]).

test_multiple_rounds :-
    writeln(''),
    writeln('=== TESTING CASE REQUIRING MULTIPLE ROUNDS ==='),
    % This case should require multiple rounds:
    % (a&b&c) v (a&b&~c) v (a&~b&d) v (a&~b&~d)
    % Round 1: (a&b&c) v (a&b&~c) -> (a&b)
    %          (a&~b&d) v (a&~b&~d) -> (a&~b) 
    %          Result: [(a&b), (a&~b)]
    % Round 2: (a&b) v (a&~b) -> a
    %          Result: [a]
    Terms = [(a & b & c), (a & b & (~c)), (a & (~b) & d), (a & (~b) & (~d))],
    format('Input: ~w~n', [Terms]),
    format('Expected final result: a~n'),
    writeln(''),
    
    test_iterative_pattern_detection(Terms, Result),
    writeln(''),
    format('Final result: ~w~n', [Result]),
    
    % Check if we got the expected result
    (Result = a ->
        writeln('✓ Got expected result!')
    ;
        writeln('✗ Did not get expected result (should be just "a")')
    ).

% Add a test that checks step-by-step what should happen
test_step_by_step_multiple :-
    writeln(''),
    writeln('=== STEP-BY-STEP ANALYSIS OF MULTIPLE ROUNDS ==='),
    InitialTerms = [(a & b & c), (a & b & (~c)), (a & (~b) & d), (a & (~b) & (~d))],
    format('Initial: ~w~n', [InitialTerms]),

    writeln('Step 1: Apply one round of simplification using test_single_round_simplification.'),
    writeln('  This helper performs exhaustive complementary simplification followed by factoring.'),
    ExpectedStep1Result = [a], % This is what test_single_round_simplification will produce.
    format('  Expected result after this round (due to exhaustive complementary simplification): ~w~n', [ExpectedStep1Result]),

    % Call the actual simplification predicate used in the iterative tests
    test_single_round_simplification(InitialTerms, ActualStep1Result),
    format('  Actual result from test_single_round_simplification: ~w~n', [ActualStep1Result]),

    % Check if the actual result matches the understood behavior of the helper
    ( semantically_equivalent_results(ActualStep1Result, ExpectedStep1Result) ->
        writeln('  Step 1 (using test_single_round_simplification) produced the expected result: [a].'),
        writeln('  Since the expression is fully simplified to [a] in this one round by the helper, no further distinct simplification steps are demonstrated by re-applying it.')
    ;
        writeln('  Step 1 (using test_single_round_simplification) did NOT produce the expected result.'),
        format('    Expected based on helper behavior: ~w~n', [ExpectedStep1Result]),
        format('    Actual:                         ~w~n', [ActualStep1Result])
    ).


test_no_changes :-
    writeln(''),
    writeln('=== TESTING CASE WITH NO POSSIBLE SIMPLIFICATIONS ==='),
    Terms = [(a & b), (c & d), (e & f)],
    format('Input: ~w~n', [Terms]),
    writeln(''),
    
    test_iterative_pattern_detection(Terms, Result),
    writeln(''),
    format('Final result: ~w~n', [Result]).

% Add a simple test that should definitely work
test_simple_complementary :-
    writeln(''),
    writeln('=== TESTING SIMPLE COMPLEMENTARY CASE ==='),
    % Simple case: (a&b) v (a&~b) should become a
    Terms = [(a & b), (a & (~b))],
    format('Input: ~w~n', [Terms]),
    format('Expected: a~n'),
    writeln(''),
    
    test_iterative_pattern_detection(Terms, Result),
    writeln(''),
    format('Final result: ~w~n', [Result]),
    
    (Result = a ->
        writeln('✓ Simple case works correctly!')
    ;
        writeln('✗ Simple case failed - this is a basic issue')
    ).

% Test what the enhanced algorithm does vs the step-by-step test
test_enhanced_vs_step :-
    writeln(''),
    writeln('=== TESTING ENHANCED ALGORITHM ON MULTIPLE ROUNDS ==='),
    Terms = [(a & b & c), (a & b & (~c)), (a & (~b) & d), (a & (~b) & (~d))],
    format('Input: ~w~n', [Terms]),
    writeln(''),
    
    writeln('Using enhanced_pattern_detection:'),
    enhanced_pattern_detection(Terms, EnhancedResult),
    format('Enhanced result: ~w~n', [EnhancedResult]),
    
    writeln(''),
    writeln('Expected result: a'),
    (EnhancedResult = a ->
        writeln('✓ Enhanced algorithm got expected result!')
    ;
        writeln('✗ Enhanced algorithm did not get expected result')
    ).

run_iterative_tests :-
    test_simple_complementary,
    test_original_case,
    test_multiple_rounds,
    test_step_by_step_multiple,
    test_enhanced_vs_step,
    test_no_changes,
    writeln(''),
    writeln('=== ALL ITERATIVE TESTS COMPLETED ===').

% Test the enhanced pattern detection vs the test version
test_comparison :-
    writeln(''),
    writeln('=== COMPARING ENHANCED VS TEST IMPLEMENTATION ==='),
    Terms = [(p & q & r), (p & q & (~r)), (p & (~q) & r)],
    format('Input: ~w~n', [Terms]),
    writeln(''),
    
    writeln('Enhanced pattern detection:'),
    enhanced_pattern_detection(Terms, EnhancedResult),
    format('Enhanced result: ~w~n', [EnhancedResult]),
    
    writeln(''),
    writeln('Test pattern detection:'),
    test_iterative_pattern_detection(Terms, TestResult),
    format('Test result: ~w~n', [TestResult]),
    
    writeln(''),
    % Check semantic equivalence by comparing normalized forms
    (semantically_equivalent_results(EnhancedResult, TestResult) ->
        writeln('✓ Results are semantically equivalent!')
    ;
        writeln('✗ Results are semantically different!')
    ).

% Test just the complementary simplification
test_just_complementary :-
    writeln('=== Testing Just Complementary Simplification ==='),
    Terms = [(a & b & c), (a & b & ~c), (a & ~b & d), (a & ~b & ~d)],
    format('Input: ~w~n', [Terms]),
    
    writeln('Round 1:'),
    find_all_complementary_pairs_simple(Terms, Round1),
    format('After round 1: ~w~n', [Round1]),
    
    writeln('Round 2:'),
    find_all_complementary_pairs_simple(Round1, Round2),
    format('After round 2: ~w~n', [Round2]),
    
    (Round2 = [a] ->
        writeln('✓ SUCCESS!')
    ;
        writeln('✗ Failed')
    ).

% Check if two results are semantically equivalent
semantically_equivalent_results(Result1, Result2) :-
    % Direct equality check first
    Result1 = Result2, !.

semantically_equivalent_results(Result1, Result2) :-
    % Use boolean_sorting to normalize both expressions, then compare
    catch(
        (boolean_sorting:sort_expression(alphanumeric, Result1, Sorted1),
         boolean_sorting:sort_expression(alphanumeric, Result2, Sorted2),
         Sorted1 = Sorted2),
        _,
        % Fallback: For OR expressions, extract terms, sort, and compare
        (test_extract_or_terms(Result1, Terms1),
         test_extract_or_terms(Result2, Terms2),
         sort(Terms1, SortedTerms1),
         sort(Terms2, SortedTerms2),
         SortedTerms1 = SortedTerms2)
    ).

% Final verification test using the fixed module implementation

test_final_verification :-
    writeln('=== FINAL VERIFICATION TEST ==='),
    writeln(''),
    
    % Test 1: The multiple rounds case
    writeln('Test 1: Multiple rounds case'),
    Terms1 = [(a & b & c), (a & b & ~c), (a & ~b & d), (a & ~b & ~d)],
    format('Input: ~w~n', [Terms1]),
    format('Expected: a~n'),
    
    % Test with find_all_complementary_pairs_simple directly
    writeln('Step 1: Find all complementary pairs'),
    find_all_complementary_pairs_simple(Terms1, After1),
    format('After finding all pairs: ~w~n', [After1]),
    
    % Test with enhanced_pattern_detection
    writeln('Step 2: Use enhanced_pattern_detection'),
    enhanced_pattern_detection(Terms1, Result1),
    format('Final result: ~w~n', [Result1]),
    
    (Result1 = a -> 
        writeln('✓ SUCCESS!')
    ; 
        writeln('✗ FAILED')
    ),
    writeln(''),
    
    % Test 2: Simple case
    writeln('Test 2: Simple complementary case'),
    Terms2 = [(a & b), (a & ~b)],
    format('Input: ~w~n', [Terms2]),
    format('Expected: a~n'),
    
    enhanced_pattern_detection(Terms2, Result2),
    format('Result: ~w~n', [Result2]),
    
    (Result2 = a -> 
        writeln('✓ SUCCESS!')
    ; 
        writeln('✗ FAILED')
    ),
    writeln(''),
    
    % Test 3: Triple complementary
    writeln('Test 3: Triple complementary'),
    Terms3 = [(a & b & c), (a & b & ~c)],
    format('Input: ~w~n', [Terms3]),
    format('Expected: a & b~n'),
    
    enhanced_pattern_detection(Terms3, Result3),
    format('Result: ~w~n', [Result3]),
    
    (Result3 = (a & b) -> 
        writeln('✓ SUCCESS!')
    ; 
        writeln('✗ FAILED')
    ),
    writeln(''),
    
    % Test 4: Complex nested case
    writeln('Test 4: Complex nested case'),
    Terms4 = [(a & b & c & d), (a & b & c & ~d), (a & b & ~c & e), (a & b & ~c & ~e)],
    format('Input: ~w~n', [Terms4]),
    format('Expected: a & b~n'),
    
    enhanced_pattern_detection(Terms4, Result4),
    format('Result: ~w~n', [Result4]),
    
    (Result4 = (a & b) -> 
        writeln('✓ SUCCESS!')
    ; 
        writeln('✗ FAILED')
    ),
    
    writeln(''),
    writeln('=== ALL TESTS COMPLETED ===').

% Debug helper to trace the simplification process
debug_trace_simplification :-
    enable_debug,
    writeln('=== TRACING SIMPLIFICATION PROCESS ==='),
    
    Terms = [(a & b & c), (a & b & ~c), (a & ~b & d), (a & ~b & ~d)],
    format('Input: ~w~n', [Terms]),
    
    writeln(''),
    writeln('Calling find_all_complementary_pairs_simple:'),
    find_all_complementary_pairs_simple(Terms, Result),
    
    writeln(''),
    format('Final result: ~w~n', [Result]),
    
    disable_debug.

% Run all tests including comparisons
run_all_tests :-
    writeln('=== RUNNING ALL BOOLEAN ABSORPTION TESTS ==='),
    run_iterative_tests,
    test_comparison,
    writeln(''),
    writeln('=== ALL TESTS COMPLETED ===').

% ----------------------
% Utility Predicates
% ----------------------

% Helper to find literal differences between two sets
find_literal_difference(Set1, Set2, OnlyIn1, OnlyIn2, Common) :-
    subtract(Set1, Set2, OnlyIn1),
    subtract(Set2, Set1, OnlyIn2),
    intersection(Set1, Set2, Common).

% Check if two literal sets are the same (ignoring order)
same_literal_set(Literals1, Literals2) :-
    sort(Literals1, Sorted1),
    sort(Literals2, Sorted2),
    Sorted1 == Sorted2.

% Check if a list of literals contains complementary ones (x and ~x)
has_complementary_literals(Literals) :-
    member(Literal, Literals),
    (Literal = ~Var ->
        member(Var, Literals)
    ;
        member(~Literal, Literals)
    ), !.

% Extract all literals from an AND expression
extract_and_literals(Expr, Literals) :-
    (atomic(Expr) ; Expr = ~(_), atomic(_)) ->
        Literals = [Expr], !
    ;
    Expr = true ->
        Literals = [], !
    ;
    Expr = false ->
        Literals = [false], !
    ;
    Expr = (X & Y) ->
        extract_and_literals(X, XLiterals),
        extract_and_literals(Y, YLiterals),
        append(XLiterals, YLiterals, Literals), !
    ;
    Literals = [Expr].

% Extract all OR terms from an expression
extract_or_terms(Expr, Terms) :-
    (atomic(Expr) ; Expr = ~(_) ; Expr = (_ & _)) ->
        Terms = [Expr], !
    ;
    Expr = true ->
        Terms = [true], !
    ;
    Expr = false ->
        Terms = [false], !
    ;
    Expr = (X v Y) ->
        extract_or_terms(X, XTerms),
        extract_or_terms(Y, YTerms),
        append(XTerms, YTerms, Terms), !
    ;
    Terms = [Expr].

% Rebuild an AND term from sorted literals
rebuild_and_term([], true) :- !.
rebuild_and_term([false|_], false) :- !.
rebuild_and_term([Literal], Literal) :- !.
rebuild_and_term([Literal|Rest], Literal & RestTerm) :-
    rebuild_and_term(Rest, RestTerm).

% Rebuild an SOP from normalized terms
rebuild_sop([], false) :- !.
rebuild_sop([true|_], true) :- !.
rebuild_sop([false], false) :- !.
rebuild_sop([Term], Term) :- !.
rebuild_sop([Term|Rest], Term v RestSop) :-
    rebuild_sop(Rest, RestSop).

% Helper to partition a list based on a predicate
partition(_, [], [], []).
partition(Pred, [H|T], True, False) :-
    partition(Pred, T, TrueRest, FalseRest),
    (call(Pred, H) ->
        True = [H|TrueRest],
        False = FalseRest
    ;
        True = TrueRest,
        False = [H|FalseRest]
    ).