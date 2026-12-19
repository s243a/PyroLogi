% DNF_boolean_forms_v2_fixed.pl - Fixed implementation of Disjunctive Normal Form
% Author: Claude
% Date: May 19, 2025
% 
% This module converts boolean expressions to Disjunctive Normal Form (DNF)
% with FIXED complementary literal pattern detection.

% Enable UTF-8 encoding
:- encoding(utf8).

% Load the operator module for operator definitions
:- use_module('../boolean_operators.pl').

% ----------------------
% DNF Implementation
% ----------------------

% Main entry point - check if two expressions are semantically equivalent
dnf_semantically_equal(Expr1, Expr2) :-
    % Try direct term comparison first (fastest)
    Expr1 == Expr2, !.

% Convert to DNF forms and compare
dnf_semantically_equal(Expr1, Expr2) :-
    % Convert both expressions to DNF form
    to_dnf(Expr1, DNF1),
    to_dnf(Expr2, DNF2),
    
    % Compare the DNF representations
    DNF1 == DNF2, !.

% Convert an expression to DNF (normalized Sum-of-Products)
to_dnf(Expr, DNFForm) :-
    % Step 1: Normalize operators (convert Unicode to ASCII, handle implications)
    normalize_operators(Expr, NormExpr),
    
    % Step 2: Push negations inward using De Morgan's laws
    push_negations_inward(NormExpr, NegPushed),
    
    % Step 3: Fully distribute to Sum-of-Products form
    to_full_sop(NegPushed, SopForm),
    
    % Step 4: Normalize each term in the SOP
    normalize_sop_terms(SopForm, NormalizedSop),
    
    % Step 5: Remove redundant terms and sort for standardized representation
    optimize_dnf(NormalizedSop, DNFForm).

% ----------------------
% Step 1: Normalize Operators
% ----------------------

% Convert all operators to standard ASCII form
normalize_operators(Expr, Normalized) :-
    % Handle atomic expressions
    atomic(Expr) ->
        Normalized = Expr, !
    ;
    
    % Handle constants
    Expr = true ->
        Normalized = true, !
    ;
    Expr = false ->
        Normalized = false, !
    ;
    
    % Convert Unicode operators to ASCII
    Expr = ¬X ->
        normalize_operators(~X, Normalized), !
    ;
    Expr = (X ∧ Y) ->
        normalize_operators(X & Y, Normalized), !
    ;
    Expr = (X ∨ Y) ->
        normalize_operators(X v Y, Normalized), !
    ;
    
    % Convert implications and equivalences to basic operations
    Expr = (X ==> Y) ->
        normalize_operators(~X v Y, Normalized), !
    ;
    Expr = (X → Y) ->
        normalize_operators(~X v Y, Normalized), !
    ;
    Expr = (X <=> Y) ->
        normalize_operators((~X v Y) & (~Y v X), Normalized), !
    ;
    Expr = (X ↔ Y) ->
        normalize_operators((~X v Y) & (~Y v X), Normalized), !
    ;
    
    % Recursively normalize operands
    Expr = ~X ->
        normalize_operators(X, NormX),
        Normalized = ~NormX, !
    ;
    Expr = (X & Y) ->
        normalize_operators(X, NormX),
        normalize_operators(Y, NormY),
        Normalized = (NormX & NormY), !
    ;
    Expr = (X v Y) ->
        normalize_operators(X, NormX),
        normalize_operators(Y, NormY),
        Normalized = (NormX v NormY), !
    ;
    
    % Default case
    Normalized = Expr.

% ----------------------
% Step 2: Push Negations Inward
% ----------------------

push_negations_inward(Expr, Pushed) :-
    % Handle atomic expressions
    atomic(Expr) ->
        Pushed = Expr, !
    ;
    
    % Handle constants
    Expr = true ->
        Pushed = true, !
    ;
    Expr = false ->
        Pushed = false, !
    ;
    
    % Double negation elimination
    Expr = ~(~X) ->
        push_negations_inward(X, Pushed), !
    ;
    
    % De Morgan's laws
    Expr = ~(X & Y) ->
        push_negations_inward(~X, PushedX),
        push_negations_inward(~Y, PushedY),
        Pushed = (PushedX v PushedY), !
    ;
    Expr = ~(X v Y) ->
        push_negations_inward(~X, PushedX),
        push_negations_inward(~Y, PushedY),
        Pushed = (PushedX & PushedY), !
    ;
    
    % Simple negation
    Expr = ~X, atomic(X) ->
        Pushed = Expr, !
    ;
    
    % Other negations - recursive
    Expr = ~X ->
        push_negations_inward(X, PushedX),
        Pushed = ~PushedX, !
    ;
    
    % Recursive cases for binary operations
    Expr = (X & Y) ->
        push_negations_inward(X, PushedX),
        push_negations_inward(Y, PushedY),
        Pushed = (PushedX & PushedY), !
    ;
    Expr = (X v Y) ->
        push_negations_inward(X, PushedX),
        push_negations_inward(Y, PushedY),
        Pushed = (PushedX v PushedY), !
    ;
    
    % Default case
    Pushed = Expr.

% ----------------------
% Step 3: Convert to Full Sum-of-Products
% ----------------------

% Convert an expression to full SOP form
to_full_sop(Expr, Sop) :-
    % Handle base cases
    atomic(Expr) ->
        Sop = Expr, !
    ;
    Expr = ~X, atomic(X) ->
        Sop = Expr, !
    ;
    
    % Handle constants
    Expr = true ->
        Sop = true, !
    ;
    Expr = false ->
        Sop = false, !
    ;
    
    % AND operations - distribute over any ORs
    Expr = (X & Y) ->
        to_full_sop(X, SopX),
        to_full_sop(Y, SopY),
        distribute_and_over_or(SopX, SopY, Sop), !
    ;
    
    % OR operations - convert each operand to SOP and combine
    Expr = (X v Y) ->
        to_full_sop(X, SopX),
        to_full_sop(Y, SopY),
        combine_sops(SopX, SopY, Sop), !
    ;
    
    % Default case
    Sop = Expr.

% Distribute AND over OR to create SOP
distribute_and_over_or(X, Y, Result) :-
    % Handle special cases with constants
    X = false ->
        Result = false, !
    ;
    Y = false ->
        Result = false, !
    ;
    X = true ->
        Result = Y, !
    ;
    Y = true ->
        Result = X, !
    ;
    
    % If Y is an OR, distribute X across both sides
    Y = (Y1 v Y2) ->
        distribute_and_over_or(X, Y1, Result1),
        distribute_and_over_or(X, Y2, Result2),
        combine_sops(Result1, Result2, Result), !
    ;
    
    % If X is an OR, distribute Y across both sides
    X = (X1 v X2) ->
        distribute_and_over_or(X1, Y, Result1),
        distribute_and_over_or(X2, Y, Result2),
        combine_sops(Result1, Result2, Result), !
    ;
    
    % Base case - neither X nor Y is an OR
    Result = (X & Y).

% Combine two SOP expressions with an OR
combine_sops(X, Y, Result) :-
    % Handle constants
    X = false ->
        Result = Y, !
    ;
    Y = false ->
        Result = X, !
    ;
    X = true ->
        Result = true, !
    ;
    Y = true ->
        Result = true, !
    ;
    
    % Simply join with OR
    Result = (X v Y).

% ----------------------
% Step 4: Normalize SOP Terms
% ----------------------

% Normalize an SOP expression
normalize_sop_terms(Expr, Normalized) :-
    % Handle atomic expressions and constants
    (atomic(Expr) ; Expr = ~(_), atomic(_)) ->
        Normalized = Expr, !
    ;
    Expr = true ->
        Normalized = true, !
    ;
    Expr = false ->
        Normalized = false, !
    ;
    
    % Extract all OR terms
    extract_or_terms(Expr, Terms),
    
    % Normalize each term
    maplist(normalize_and_term, Terms, NormalizedTerms),
    
    % Rebuild the SOP
    rebuild_sop(NormalizedTerms, Normalized).

% Extract all OR terms from an expression
extract_or_terms(Expr, Terms) :-
    % Base case for non-OR expressions
    (atomic(Expr) ; Expr = ~(_) ; Expr = (_ & _)) ->
        Terms = [Expr], !
    ;
    
    % Constants
    Expr = true ->
        Terms = [true], !
    ;
    Expr = false ->
        Terms = [false], !
    ;
    
    % OR expression - extract terms from both sides
    Expr = (X v Y) ->
        extract_or_terms(X, XTerms),
        extract_or_terms(Y, YTerms),
        append(XTerms, YTerms, Terms), !
    ;
    
    % Default case
    Terms = [Expr].

% Normalize a single AND term
normalize_and_term(Term, Normalized) :-
    % Handle atomic expressions and constants
    (atomic(Term) ; Term = ~(_), atomic(_)) ->
        Normalized = Term, !
    ;
    Term = true ->
        Normalized = true, !
    ;
    Term = false ->
        Normalized = false, !
    ;
    
    % For AND expressions, extract all literals and sort
    Term = (_ & _) ->
        extract_and_literals(Term, Literals),
        
        % Check for complementary literals (x & ~x)
        (has_complementary_literals(Literals) ->
            % If term contains complementary literals, it's false
            Normalized = false
        ;
            % Remove duplicates and sort the literals
            sort(Literals, SortedLiterals),
            
            % Rebuild the AND term
            rebuild_and_term(SortedLiterals, Normalized)
        ), !
    ;
    
    % Default case
    Normalized = Term.

% Extract all literals from an AND expression
extract_and_literals(Expr, Literals) :-
    % Base case for atomic expressions
    (atomic(Expr) ; Expr = ~(_), atomic(_)) ->
        Literals = [Expr], !
    ;
    
    % Constants
    Expr = true ->
        Literals = [], !
    ;
    Expr = false ->
        Literals = [false], !
    ;
    
    % AND expression - extract literals from both sides
    Expr = (X & Y) ->
        extract_and_literals(X, XLiterals),
        extract_and_literals(Y, YLiterals),
        append(XLiterals, YLiterals, Literals), !
    ;
    
    % Default case
    Literals = [Expr].

% Check if a list of literals contains complementary ones (x and ~x)
has_complementary_literals(Literals) :-
    member(Literal, Literals),
    (Literal = ~Var ->
        % If Literal is ~Var, check for Var
        member(Var, Literals)
    ;
        % If Literal is Var, check for ~Var
        member(~Literal, Literals)
    ), !.

% Rebuild an AND term from sorted literals
% custom_insertion_sort_dnf.pl - Custom sorting for logical literals
% This approach gives you full control over the ordering

% Replace the current rebuild_and_term/2 with this version:
rebuild_and_term([], true) :- !.
rebuild_and_term([false|_], false) :- !.
rebuild_and_term([Literal], Literal) :- !.
rebuild_and_term(Literals, Result) :-
    is_list(Literals),
    Literals = [_,_|_],
    insertion_sort_literals(Literals, SortedLiterals),
    build_and_term_from_sorted(SortedLiterals, Result).


% Insertion sort with custom comparison
insertion_sort_literals([], []).
insertion_sort_literals([H|T], Sorted) :-
    insertion_sort_literals(T, SortedT),
    insert_literal_ordered(H, SortedT, Sorted).

% Insert a literal in the correct position
insert_literal_ordered(Lit, [], [Lit]).
insert_literal_ordered(Lit, [H|T], Result) :-
    compare_literals(Order, Lit, H),
    (Order = '<' ->
        Result = [Lit, H|T]
    ;
        Result = [H|Rest],
        insert_literal_ordered(Lit, T, Rest)
    ).

% Custom comparison for literals
% Positive literals come before negated ones
% Within each group, sort alphabetically
compare_literals(Order, Lit1, Lit2) :-
    literal_sort_key(Lit1, Key1),
    literal_sort_key(Lit2, Key2),
    compare(Order, Key1, Key2).

% Generate sort key: (0, var) for positive, (1, var) for negative
literal_sort_key(~Var, key(1, Var)) :- !.
literal_sort_key(Var, key(0, Var)).

% Build AND term from sorted literals
build_and_term_from_sorted([], true) :- !.
build_and_term_from_sorted([Lit], Lit) :- !.
build_and_term_from_sorted([Lit|Rest], Lit & RestTerm) :-
    build_and_term_from_sorted(Rest, RestTerm).

% If you want to leverage existing functions from boolean_operators:
rebuild_and_term_using_operators(Literals, Result) :-
    insertion_sort_literals(Literals, SortedLiterals),
    % Use compose_and from boolean_operators if available
    (current_predicate(boolean_operators:compose_and/2) ->
        boolean_operators:compose_and(SortedLiterals, Result)
    ;
        % Fallback to local implementation
        build_and_term_from_sorted(SortedLiterals, Result)
    ).

% Rebuild an SOP from normalized terms
rebuild_sop([], false) :- !.
rebuild_sop([true|_], true) :- !.
rebuild_sop([false], false) :- !.
rebuild_sop([Term], Term) :- !.
rebuild_sop([Term|Rest], Term v RestSop) :-
    rebuild_sop(Rest, RestSop).

% ----------------------
% Step 5: Optimize DNF - FIXED VERSION
% ----------------------

% Create a standardized DNF by removing redundant terms and sorting
% Fixed implementation of absorption for optimize_dnf
% This replaces the current optimize_dnf and related functions in DNF_boolean_forms_v3.pl

% Create a standardized DNF by removing redundant terms and sorting
optimize_dnf(Expr, Optimized) :-
    % Handle base cases
    (atomic(Expr) ; Expr = ~(_), atomic(_)) ->
        Optimized = Expr, !
    ;
    Expr = true ->
        Optimized = true, !
    ;
    Expr = false ->
        Optimized = false, !
    ;
    
    % Extract all terms
    extract_or_terms(Expr, AllTerms),
    
    % Remove false terms
    exclude(==(false), AllTerms, NonFalseTerms),
    
    % Check for true term
    (member(true, NonFalseTerms) ->
        Optimized = true, !
    ;
        % Apply absorption BEFORE other optimizations
        apply_absorption(NonFalseTerms, AbsorbedTerms),
        debug_print(format('DEBUG: After absorption: ~w', [AbsorbedTerms])),
        
        % Then check for complementary patterns on the absorbed terms
        (check_complementary_pattern_fixed(AbsorbedTerms, SimplifiedTerm) ->
            Optimized = SimplifiedTerm, !
        ;
            % Normal processing - sort for canonical representation
            % Convert to comparable format and sort
            term_strings(AbsorbedTerms, TermStrings),
            keysort(TermStrings, SortedTermStrings),
            pairs_values(SortedTermStrings, SortedTerms),
            
            % Rebuild the SOP
            rebuild_sop(SortedTerms, Optimized)
        )
    ).

% Apply absorption law: remove terms that are absorbed by simpler terms
apply_absorption(Terms, Result) :-
    debug_print(format('DEBUG: Applying absorption to terms: ~w', [Terms])),
    
    % Sort terms by size (number of literals) - smaller terms first
    sort_terms_by_size(Terms, SortedTerms),
    debug_print(format('DEBUG: Terms sorted by size: ~w', [SortedTerms])),
    
    % Apply absorption iteratively
    apply_absorption_loop(SortedTerms, [], Result).

% Sort terms by the number of literals they contain
sort_terms_by_size(Terms, Sorted) :-
    % Create pairs of (Size, Term)
    maplist(term_size_pair, Terms, Pairs),
    % Sort by size
    keysort(Pairs, SortedPairs),
    % Extract just the terms
    pairs_values(SortedPairs, Sorted).

% Create a (Size, Term) pair for sorting
term_size_pair(Term, Size-Term) :-
    extract_and_literals(Term, Literals),
    length(Literals, Size).

% Apply absorption iteratively
apply_absorption_loop([], Kept, Result) :-
    reverse(Kept, Result).  % Reverse to maintain some order
    
apply_absorption_loop([Term|Rest], Kept, Result) :-
    % Check if this term is absorbed by any term in Kept
    (is_absorbed_by_any(Term, Kept) ->
        % Term is absorbed, skip it
        debug_print(format('DEBUG: Term ~w is absorbed', [Term])),
        apply_absorption_loop(Rest, Kept, Result)
    ;
        % Check if this term absorbs any terms in Rest
        partition(is_absorbed_by(Term), Rest, _, NotAbsorbed),
        
        % Add Term to kept and continue with non-absorbed terms
        apply_absorption_loop(NotAbsorbed, [Term|Kept], Result)
    ).
    

    

% FIXED: Enhanced check for complementary literals patterns
check_complementary_pattern_fixed(Terms, SimplifiedResult) :-
    debug_print(format('DEBUG: Input terms: ~w', [Terms])),
    
    % Try to find complementary terms and factor them
    find_complementary_factorization(Terms, SimplifiedResult).

% FIXED: Find complementary factorization
find_complementary_factorization(Terms, SimplifiedResult) :-
    % Look for pairs of terms that differ only in one literal being complemented
    member(Term1, Terms),
    member(Term2, Terms),
    Term1 \== Term2,
    
    % Extract literals from both terms
    extract_and_literals(Term1, Literals1),
    extract_and_literals(Term2, Literals2),
    
    debug_print(format('DEBUG: Comparing ~w and ~w', [Term1, Term2])),
    debug_print(format('DEBUG: Literals1: ~w', [Literals1])),
    debug_print(format('DEBUG: Literals2: ~w', [Literals2])),
    
    % Find the difference between the two literal sets
    find_literal_difference(Literals1, Literals2, OnlyIn1, OnlyIn2, Common),
    
    debug_print(format('DEBUG: Only in 1: ~w', [OnlyIn1])),
    debug_print(format('DEBUG: Only in 2: ~w', [OnlyIn2])),
    debug_print(format('DEBUG: Common: ~w', [Common])),
    
    % Check if they differ by exactly one complementary pair
    (OnlyIn1 = [Var], OnlyIn2 = [~Var] ; OnlyIn1 = [~Var], OnlyIn2 = [Var]),
    atomic(Var),  % Ensure Var is actually a variable
    
    debug_print(format('DEBUG: Found complementary pair for variable: ~w', [Var])),
    
    % The common literals form the simplified result
    rebuild_and_term(Common, CommonTerm),
    
    % Remove the complementary terms from the original list
    subtract(Terms, [Term1, Term2], RemainingTerms),
    
    % If there are remaining terms, add them to the result
    (RemainingTerms = [] ->
        SimplifiedResult = CommonTerm
    ;
        % Combine common term with remaining terms
        (CommonTerm = true ->
            % If common term is true, return remaining terms as OR
            rebuild_sop(RemainingTerms, SimplifiedResult)
        ;
            % Add common term to the list and rebuild
            append([CommonTerm], RemainingTerms, AllResults),
            rebuild_sop(AllResults, SimplifiedResult)
        )
    ),
    
    debug_print(format('DEBUG: Simplified result: ~w', [SimplifiedResult])).

% Find absorption patterns like: a v (a & b) -> a
find_absorption_pattern(Terms, SimplifiedResult) :-
    % Look for terms where one term subsumes others
    member(Term1, Terms),
    member(Term2, Terms),
    Term1 \== Term2,
    
    debug_print(format('DEBUG: Checking absorption between ~w and ~w', [Term1, Term2])),
    
    % Check if Term1 subsumes Term2 (i.e., Term2 implies Term1)
    (subsumes_term_absorption(Term1, Term2) ->
        % Term1 subsumes Term2, so Term2 is redundant
        debug_print(format('DEBUG: ~w subsumes ~w', [Term1, Term2])),
        
        % Remove the subsumed term and rebuild
        subtract(Terms, [Term2], RemainingTerms),
        
        % Check if there are more subsumptions possible
        (find_absorption_pattern(RemainingTerms, RecursiveResult) ->
            SimplifiedResult = RecursiveResult
        ;
            rebuild_sop(RemainingTerms, SimplifiedResult)
        )
    ;
        % Check if Term2 subsumes Term1
        subsumes_term_absorption(Term2, Term1) ->
        debug_print(format('DEBUG: ~w subsumes ~w', [Term2, Term1])),
        
        % Remove the subsumed term and rebuild
        subtract(Terms, [Term1], RemainingTerms),
        
        % Check if there are more subsumptions possible
        (find_absorption_pattern(RemainingTerms, RecursiveResult) ->
            SimplifiedResult = RecursiveResult
        ;
            rebuild_sop(RemainingTerms, SimplifiedResult)
        )
    ;
        % No subsumption found with this pair, try next
        fail
    ).

% Check if Term1 subsumes Term2 (Term2 is more specific than Term1)
% This means: if Term2 is true, then Term1 must be true
% In DNF: Term1 subsumes Term2 if Term1's literals are a subset of Term2's literals
subsumes_term_absorption(Term1, Term2) :-
    % Extract literals from both terms
    extract_and_literals(Term1, Literals1),
    extract_and_literals(Term2, Literals2),
    
    debug_print(format('DEBUG: Comparing literals ~w ⊆ ~w', [Literals1, Literals2])),
    
    % Check if Literals1 is a subset of Literals2
    % This means Term2 is more specific (has more constraints)
    subset_of_literals(Literals1, Literals2),
    
    % Make sure they're not identical (avoid infinite loops)
    \+ (same_literal_set(Literals1, Literals2)),
    
    debug_print(format('DEBUG: Subsumption confirmed: ~w is subset of ~w', [Literals1, Literals2])).

% Check if one set of literals is a subset of another
subset_of_literals([], _) :- !.  % Empty set is subset of anything
subset_of_literals([Lit|Rest], Literals2) :-
    member(Lit, Literals2),
    subset_of_literals(Rest, Literals2).

% Check if two literal sets are the same (ignoring order)
same_literal_set(Literals1, Literals2) :-
    sort(Literals1, Sorted1),
    sort(Literals2, Sorted2),
    Sorted1 == Sorted2.

% Careful absorption pattern detection - only handles clear cases
find_absorption_pattern_careful(Terms, SimplifiedResult) :-
    debug_print(format('DEBUG: Checking absorption in terms: ~w', [Terms])),
    
    % Look for a term that subsumes other terms
    member(SubsumingTerm, Terms),
    
    % Find all terms that are subsumed by this term
    findall(SubsumedTerm, 
            (member(SubsumedTerm, Terms),
             SubsumedTerm \== SubsumingTerm,
             is_absorbed_by(SubsumedTerm, SubsumingTerm)), 
            SubsumedTerms),
    
    % Only proceed if we found some subsumed terms
    SubsumedTerms \= [],
    
    debug_print(format('DEBUG: ~w absorbs ~w', [SubsumingTerm, SubsumedTerms])),
    
    % Remove all subsumed terms
    subtract(Terms, SubsumedTerms, RemainingTerms),
    
    debug_print(format('DEBUG: After absorption removal: ~w', [RemainingTerms])),
    
    % Rebuild the result
    rebuild_sop(RemainingTerms, SimplifiedResult).

% Check if Term1 is absorbed by Term2
% Term1 is absorbed by Term2 if all literals in Term2 appear in Term1
% E.g., a&b is absorbed by a (because a is a subset of {a,b})
is_absorbed_by(AbsorbingTerm, AbsorbedTerm) :-
    % Extract literals from both terms
    extract_and_literals(AbsorbingTerm, AbsorbingLiterals),
    extract_and_literals(AbsorbedTerm, AbsorbedLiterals),
    
    % The absorbing term must have all literals of the absorbed term
    subset(AbsorbingLiterals, AbsorbedLiterals),
    
    % And they must not be identical (avoid self-absorption)
    \+ same_term_literals(AbsorbingLiterals, AbsorbedLiterals),
    
    debug_print(format('DEBUG: ~w absorbs ~w', [AbsorbingTerm, AbsorbedTerm])).

% Check if a term is absorbed by any term in a list
is_absorbed_by_any(Term, []) :- fail.
is_absorbed_by_any(Term, [OtherTerm|Rest]) :-
    is_absorbed_by(OtherTerm, Term) -> true
    ; is_absorbed_by_any(Term, Rest).
    
% Check if two literal sets represent the same term
same_term_literals(Literals1, Literals2) :-
    sort(Literals1, Sorted1),
    sort(Literals2, Sorted2),
    Sorted1 == Sorted2.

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

% Debug print helper (TEMPORARILY ENABLED FOR DEBUGGING)
debug_print(Message) :-
    % Debug output is ENABLED for debugging
    format('~w~n', [Message]).
    % Uncomment the next line to disable debug output when needed
    % true.

% Helper to find literal differences between two sets
find_literal_difference(Set1, Set2, OnlyIn1, OnlyIn2, Common) :-
    % Find literals only in Set1
    subtract(Set1, Set2, OnlyIn1),
    % Find literals only in Set2  
    subtract(Set2, Set1, OnlyIn2),
    % Find common literals
    intersection(Set1, Set2, Common).

% Old Implementation
%% Enhanced remove_redundant_terms that also handles absorption - TEMPORARILY DISABLED
%%remove_redundant_terms(Terms, Essential) :-
%    debug_print(format('DEBUG: Removing redundant terms from ~w', [Terms])),
%    
%    % Use the original simple implementation for now
%    findall(Term, 
%            (member(Term, Terms),
%             \+ (member(OtherTerm, Terms),
%                 Term \== OtherTerm,
%                 subsumes_term(OtherTerm, Term))),
%            Essential),
%    
%    debug_print(format('DEBUG: Final essential terms: ~w', [Essential])).
%
%    % Temporarily disabled absorption removal
%    % % First pass: remove terms that are subsumed by others (absorption)
%    % remove_subsumed_terms(Terms, NonSubsumed),
%    % 
%    % debug_print(format('DEBUG: After removing subsumed terms: ~w', [NonSubsumed])),
%    % 
%    % % Second pass: remove other types of redundancy  
%    % findall(Term, 
%    %         (member(Term, NonSubsumed),
%    %          \+ (member(OtherTerm, NonSubsumed),
%    %              Term \== OtherTerm,
%    %              subsumes_term(OtherTerm, Term))),
%    %         Essential),

% Updated remove_redundant_terms to use absorption
remove_redundant_terms(Terms, Essential) :-
    debug_print(format('DEBUG: Removing redundant terms from ~w', [Terms])),
    % Simply apply absorption - this handles all redundancy we need
    apply_absorption(Terms, Essential),
    debug_print(format('DEBUG: Final essential terms: ~w', [Essential])).

% Remove terms that are subsumed by other terms - FIXED SYNTAX
remove_subsumed_terms([], []).
remove_subsumed_terms([Term|Rest], Result) :-
    % Check if Term is subsumed by any term in Rest
    (is_subsumed_by_any(Term, Rest) ->
        % Term is subsumed, remove it
        debug_print(format('DEBUG: Removing subsumed term ~w', [Term])),
        remove_subsumed_terms(Rest, Result)
    ;
        % Check if Term subsumes any term in Rest
        (find_subsumed_term(Term, Rest, SubsumedTerm) ->
            % Remove the subsumed term from Rest
            debug_print(format('DEBUG: ~w subsumes ~w', [Term, SubsumedTerm])),
            subtract(Rest, [SubsumedTerm], NewRest),
            remove_subsumed_terms([Term|NewRest], Result)
        ;
            % No subsumption, keep Term and continue
            remove_subsumed_terms(Rest, RestResult),
            Result = [Term|RestResult]
        )
    ).

% Check if a term is subsumed by any term in a list - FIXED
is_subsumed_by_any(Term, [OtherTerm|Rest]) :-
    (subsumes_term_absorption(OtherTerm, Term) ->
        true
    ;
        is_subsumed_by_any(Term, Rest)
    ).
is_subsumed_by_any(_, []) :- fail.  % Not subsumed by empty list

% Find a term that is subsumed by the given term
find_subsumed_term(Term, [OtherTerm|_], OtherTerm) :-
    subsumes_term_absorption(Term, OtherTerm), !.
find_subsumed_term(Term, [_|Rest], SubsumedTerm) :-
    find_subsumed_term(Term, Rest, SubsumedTerm).

% Convert terms to strings for consistent sorting
term_strings(Terms, StringPairs) :-
    maplist({}/[T, S-T]>>(
        (compound(T) ->
            term_to_atom(T, A),
            atom_string(A, S)
        ;
            atom_string(T, S)
        )), 
        Terms, StringPairs).

% ----------------------
% Additional Helper Predicates
% ----------------------

% Convert all constants to true/false
normalize_constants(Expr, Norm) :-
    % Replace 1/0 with true/false
    (Expr == 1 ->
        Norm = true
    ; Expr == 0 ->
        Norm = false
    ; Expr == '1' ->
        Norm = true
    ; Expr == '0' ->
        Norm = false
    ;
        Norm = Expr
    ).

% ----------------------
% Testing Functions
% ----------------------

% Test the DNF conversion and semantic equivalence - UPDATED WITH ABSORPTION TESTS
run_tests :-
    writeln('=== Testing DNF Conversion (v2 FIXED with Absorption) ==='),
    
    % Test simple expressions
    test_dnf_form(a, 'Single variable'),
    test_dnf_form(~a, 'Negated variable'),
    test_dnf_form(true, 'Constant true'),
    test_dnf_form(false, 'Constant false'),
    
    % Test basic operations
    test_dnf_form(a & b, 'Conjunction'),
    test_dnf_form(a v b, 'Disjunction'),
    test_dnf_form(~(a & b), 'Negated conjunction'),
    test_dnf_form(~(a v b), 'Negated disjunction'),
    
    % Test with distribution
    test_dnf_form(a & (b v c), 'Conjunction with disjunction'),
    test_dnf_form((a v b) & c, 'Disjunction with conjunction'),
    
    % Test special patterns
    test_dnf_form((a & b) v (a & ~b), 'Complementary literals pattern'),
    test_dnf_form((a & b & c) v (a & b & ~c), 'Triple complementary pattern'),
    
    % Test absorption patterns - NEW TESTS
    test_dnf_form(a v (a & b), 'Absorption pattern - basic'),
    test_dnf_form((a & b) v a, 'Absorption pattern - reversed'),
    test_dnf_form(a v (a & b) v (a & c), 'Absorption pattern - multiple'),
    
    % Test factoring patterns
    test_dnf_form((a & b) v (a & c), 'Simple factoring pattern'),
    test_dnf_form((a & b) v (a & c) v (d & b) v (d & c), 'Double factoring pattern'),
    
    % Test implication and equivalence
    test_dnf_form(a ==> b, 'Implication'),
    test_dnf_form(a <=> b, 'Equivalence'),
    
    % Test equivalence checking
    writeln(''),
    writeln('=== Testing Semantic Equivalence using DNF ==='),
    
    % Test case 1: Double factoring
    test_equivalence('Double factoring case',
                    (a & b) v (a & c) v (d & b) v (d & c),
                    (a v d) & (b v c)),
    
    % Test case 2: Complementary literals
    test_equivalence('Complementary literals',
                    (a & b) v (a & ~b),
                    a),
    
    % Test case 3: More complex complementary pattern
    test_equivalence('Complex complementary literals',
                    (a & b & c) v (a & b & ~c),
                    a & b),
    
    % Test case 4: Absorption law - THE KEY TEST
    test_equivalence('Absorption law - basic',
                    a v (a & b),
                    a),
                    
    % Test case 5: Absorption law - reversed
    test_equivalence('Absorption law - reversed',
                    (a & b) v a,
                    a),
                    
    % Test case 6: Multiple absorption
    test_equivalence('Absorption law - multiple terms',
                    a v (a & b) v (a & c),
                    a),
    
    % Test case 7: Non-equivalent expressions
    test_equivalence('Non-equivalent expressions',
                    a & b,
                    a v b).

% Test an individual expression's DNF form
test_dnf_form(Expr, Description) :-
    format('Testing ~w: ~w~n', [Description, Expr]),
    
    % Convert to DNF form
    catch(
        (to_dnf(Expr, DNF),
         format('  DNF form: ~w~n', [DNF])),
        Error,
        format('  ERROR: ~w~n', [Error])
    ).

% Test equivalence between two expressions
test_equivalence(Name, Expr1, Expr2) :-
    writeln(''),
    format('Testing: ~w~n', [Name]),
    format('  Expression 1: ~w~n', [Expr1]),
    format('  Expression 2: ~w~n', [Expr2]),
    
    % Show DNF forms
    catch(
        (to_dnf(Expr1, DNF1),
         format('  DNF form 1: ~w~n', [DNF1])),
        Error1,
        format('  ERROR in DNF form 1: ~w~n', [Error1])
    ),
    
    catch(
        (to_dnf(Expr2, DNF2),
         format('  DNF form 2: ~w~n', [DNF2])),
        Error2,
        format('  ERROR in DNF form 2: ~w~n', [Error2])
    ),
    
    % Check semantic equivalence
    (dnf_semantically_equal(Expr1, Expr2) ->
        writeln('  ✓ Semantically equivalent')
    ;
        writeln('  ✗ Not semantically equivalent')
    ).

% Run tests when loaded

% ----------------------
% Test the sorting
% ----------------------

test_literal_sorting :-
    writeln('=== Testing Custom Literal Sorting ==='),
    
    % Test cases
    TestCases = [
        [p, r, ~q]        - [p, r, ~q],      % Expected order
        [~q, p, r]        - [p, r, ~q],      % Reordering needed
        [r, ~q, p]        - [p, r, ~q],      % Full reordering
        [~a, ~b, c, d]    - [c, d, ~a, ~b],  % Multiple of each type
        [~z, a, ~b, y]    - [a, y, ~b, ~z]   % Mixed case
    ],
    
    forall(member(Input-Expected, TestCases),
           test_one_sort(Input, Expected)).

test_one_sort(Input, Expected) :-
    insertion_sort_literals(Input, Sorted),
    format('~w -> ~w ', [Input, Sorted]),
    (Sorted = Expected ->
        writeln('✓')
    ;
        format('✗ (expected ~w)~n', [Expected])
    ).

:- initialization(run_tests).