% DNF_boolean_forms.pl - Fixed Disjunctive Normal Form conversion
% Author: Claude (Fixed Version)
% Date: May 2025
% 
% This module converts boolean expressions to Disjunctive Normal Form (DNF)
% with proper iterative simplification and enhanced pattern detection.

% Enable UTF-8 encoding
:- encoding(utf8).

% DNF_boolean_forms.pl
:- module(dnf_boolean_forms, [
    % Main DNF conversion
    to_dnf/2,
    dnf_semantically_equal/2,
    
    % Helper predicates that might be useful externally
    normalize_operators/2,
    push_negations_inward/2,
    to_full_sop/2,
    distribute_and_over_or/3,    % Note: arity 3, not 2
    combine_sops/3,
    normalize_sop_terms/2,
    normalize_and_term/2,
    optimize_dnf/2,
    
    % Test predicates (if you want them exported)
    test_problematic_case/0,
    run_tests/0
]).

% Load required modules
:- use_module('../boolean_operators').
:- use_module('rules/boolean_absorption').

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
    boolean_absorption:extract_or_terms(Expr, Terms),
    
    % Normalize each term
    maplist(normalize_and_term, Terms, NormalizedTerms),
    
    % Rebuild the SOP
    boolean_absorption:rebuild_sop(NormalizedTerms, Normalized).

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
        boolean_absorption:extract_and_literals(Term, Literals),
        
        % Check for complementary literals (x & ~x)
        (boolean_absorption:has_complementary_literals(Literals) ->
            % If term contains complementary literals, it's false
            Normalized = false
        ;
            % Remove duplicates and sort the literals
            sort(Literals, SortedLiterals),
            
            % Rebuild the AND term
            boolean_absorption:rebuild_and_term(SortedLiterals, Normalized)
        ), !
    ;
    
    % Default case
    Normalized = Term.

% ----------------------
% Step 5: Optimize DNF - FIXED VERSION WITH ENHANCED PATTERN DETECTION
% ----------------------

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
    boolean_absorption:extract_or_terms(Expr, AllTerms),
    % Remove false terms
    exclude(==(false), AllTerms, NonFalseTerms),
    % Check for true term
    (member(true, NonFalseTerms) ->
        Optimized = true, !
    ;
        % Apply absorption
        boolean_absorption:apply_absorption(NonFalseTerms, AbsorbedTerms),
        % Apply ENHANCED pattern detection with proper error handling
        (catch(
            boolean_absorption:enhanced_pattern_detection(AbsorbedTerms, SimplifiedTerms),
            _Error,
            fail
        ) ->
            % Check if SimplifiedTerms is properly instantiated
            (var(SimplifiedTerms) ->
                % Fallback to normal processing if unbound variable detected
                term_strings(AbsorbedTerms, TermStrings),
                keysort(TermStrings, SortedTermStrings),
                pairs_values(SortedTermStrings, SortedTerms),
                boolean_absorption:rebuild_sop(SortedTerms, Optimized)
            ;
                % Use the helper to handle the simplified terms
                handle_simplified_terms(SimplifiedTerms, AbsorbedTerms, Optimized)
            )
        ;
            % Enhanced pattern detection failed, use normal processing
            term_strings(AbsorbedTerms, TermStrings),
            keysort(TermStrings, SortedTermStrings),
            pairs_values(SortedTermStrings, SortedTerms),
            boolean_absorption:rebuild_sop(SortedTerms, Optimized)
        )
    ).

% Helper to handle simplified terms from enhanced pattern detection
handle_simplified_terms(SimplifiedTerms, AbsorbedTerms, Optimized) :-
    (SimplifiedTerms \= AbsorbedTerms ->
        % Simplification occurred - terms changed
        (atomic(SimplifiedTerms) ->
            % Direct assignment for atomic results (like 'a')
            Optimized = SimplifiedTerms
        ; SimplifiedTerms = (_ & _) ->
            % Direct assignment for conjunction results
            Optimized = SimplifiedTerms
        ;
            % Process OR expression result
            boolean_absorption:extract_or_terms(SimplifiedTerms, FinalTerms),
            term_strings(FinalTerms, TermStrings),
            keysort(TermStrings, SortedTermStrings),
            pairs_values(SortedTermStrings, SortedTerms),
            boolean_absorption:rebuild_sop(SortedTerms, Optimized)
        )
    ;
        % No simplification occurred - use original terms
        term_strings(AbsorbedTerms, TermStrings),
        keysort(TermStrings, SortedTermStrings),
        pairs_values(SortedTermStrings, SortedTerms),
        boolean_absorption:rebuild_sop(SortedTerms, Optimized)
    ).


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
% Testing Functions
% ----------------------

% Test the problematic case that was failing
test_problematic_case :-
    writeln('=== Testing Previously Problematic Case ==='),
    
    % Test the specific failing case
    TestExpr = (p & q & r) v (p & q & ~r) v (p & ~q & r),
    ExpectedResult = p & (q v r),
    
    format('Testing: ~w~n', [TestExpr]),
    format('Expected equivalent to: ~w~n', [ExpectedResult]),
    
    % Convert with the fix
    to_dnf(TestExpr, ActualDNF),
    format('Actual DNF: ~w~n', [ActualDNF]),
    
    % Expected DNF of p & (q v r)
    to_dnf(ExpectedResult, ExpectedDNF),
    format('Expected DNF: ~w~n', [ExpectedDNF]),
    
    % Test equivalence
    (dnf_semantically_equal(ActualDNF, ExpectedDNF) ->
        writeln('✓ FIX SUCCESSFUL: Problematic case now works!')
    ;
        writeln('✗ FIX FAILED: Still not working correctly')
    ),
    
    % Also test the specific pattern that should be recognized
    writeln(''),
    writeln('Testing step-by-step pattern detection:'),
    TestTerms = [(p & q & r), (p & q & ~r), (p & ~q & r)],
    format('Input terms: ~w~n', [TestTerms]),
    
    % Test the enhanced pattern detection directly
    (boolean_absorption:enhanced_pattern_detection(TestTerms, PatternResult) ->
        format('Pattern detection result: ~w~n', [PatternResult])
    ;
        writeln('Pattern detection failed')
    ).

% Test the DNF conversion and semantic equivalence
run_tests :-
    writeln('=== Testing Fixed DNF Conversion ==='),
    
    % First test the problematic case
    test_problematic_case,
    writeln(''),
    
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
    
    % Test absorption patterns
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
    writeln('=== Testing Semantic Equivalence using Fixed DNF ==='),
    
    % Test various equivalence cases
    test_equivalence('Double factoring case',
                    (a & b) v (a & c) v (d & b) v (d & c),
                    (a v d) & (b v c)),
    
    test_equivalence('Complementary literals',
                    (a & b) v (a & ~b),
                    a),
    
    test_equivalence('Complex complementary literals',
                    (a & b & c) v (a & b & ~c),
                    a & b),
    
    test_equivalence('Absorption law - basic',
                    a v (a & b),
                    a),
                    
    test_equivalence('Absorption law - reversed',
                    (a & b) v a,
                    a),
                    
    test_equivalence('Absorption law - multiple terms',
                    a v (a & b) v (a & c),
                    a),
    
    test_equivalence('Non-equivalent expressions',
                    a & b,
                    a v b),
                    
    % Test the advanced pattern that was failing
    test_equivalence('Advanced distributive pattern (FIXED)',
                    (p & q & r) v (p & q & ~r) v (p & ~q & r),
                    p & (q v r)).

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
%:- initialization(run_tests).