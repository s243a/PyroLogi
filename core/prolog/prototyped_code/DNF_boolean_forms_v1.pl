% DNF_boolean_forms.pl - Implementation of Disjunctive Normal Form for boolean expressions
% Author: Claude
% Date: May 19, 2025
% 
% This module converts boolean expressions to Disjunctive Normal Form (DNF)
% and provides utilities for comparing expressions in this form.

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
    
    % Step 5: Remove redundant terms and sort for canonical representation
    canonical_sop(NormalizedSop, DNFForm).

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

% ----------------------
% Step 5: Canonicalize SOP
% ----------------------

% Create a canonical SOP by removing redundant terms and sorting
canonical_sop(Expr, Canonical) :-
    % Handle base cases
    (atomic(Expr) ; Expr = ~(_), atomic(_)) ->
        Canonical = Expr, !
    ;
    Expr = true ->
        Canonical = true, !
    ;
    Expr = false ->
        Canonical = false, !
    ;
    
    % Extract all terms
    extract_or_terms(Expr, AllTerms),
    
    % Remove false terms
    exclude(==(false), AllTerms, NonFalseTerms),
    
    % Check for true term
    (member(true, NonFalseTerms) ->
        Canonical = true, !
    ;
        % Check for complementary literals pattern: (X & Y) v (X & ~Y) -> X
        (check_complementary_pattern(NonFalseTerms, SimplifiedTerm) ->
            Canonical = SimplifiedTerm, !
        ;
            % Normal processing - remove redundant terms and sort
            remove_redundant_terms(NonFalseTerms, EssentialTerms),
            
            % Convert to comparable format and sort
            term_strings(EssentialTerms, TermStrings),
            keysort(TermStrings, SortedTermStrings),
            pairs_values(SortedTermStrings, SortedTerms),
            
            % Rebuild the SOP
            rebuild_sop(SortedTerms, Canonical)
        )
    ).

% Check for the complementary literals pattern: (X & Y) v (X & ~Y) -> X
check_complementary_pattern(Terms, SimplifiedTerm) :-
    % Find potential factoring variables
    find_potential_factors(Terms, PotentialFactors),
    
    % Check each potential factor
    member(Factor, PotentialFactors),
    
    % Group terms by whether they contain this factor
    findall(Term, (member(Term, Terms), contains_factor(Term, Factor)), TermsWithFactor),
    
    % All terms must contain the factor
    length(Terms, TotalTerms),
    length(TermsWithFactor, TermsWithFactorLen),
    TotalTerms = TermsWithFactorLen,
    
    % Extract remaining literals from each term
    maplist(extract_remaining_literals(Factor), Terms, RemainingLiteralSets),
    
    % Check if the remaining literals form complementary pairs
    forms_complementary_coverage(RemainingLiteralSets),
    
    % If we get here, we've found a complementary pattern
    SimplifiedTerm = Factor.

% Find all potential factoring variables
find_potential_factors(Terms, Factors) :-
    % Extract all literals from all terms
    findall(Literal, 
            (member(Term, Terms), 
             extract_and_literals(Term, TermLiterals),
             member(Literal, TermLiterals),
             atomic(Literal)), % Only consider positive literals for factoring
            AllLiterals),
    
    % Count frequency of each literal
    msort(AllLiterals, SortedLiterals),
    findall(Literal-Count,
            (member(Literal, SortedLiterals),
             aggregate_all(count, member(Literal, AllLiterals), Count)),
            LiteralCounts),
    
    % Keep only literals that appear in all terms
    length(Terms, TermCount),
    findall(Literal,
            (member(Literal-Count, LiteralCounts),
             Count >= TermCount),
            Factors).

% Check if a term contains a specific factor
contains_factor(Term, Factor) :-
    extract_and_literals(Term, Literals),
    member(Factor, Literals).

% Extract remaining literals after removing the factor
extract_remaining_literals(Factor, Term, Remaining) :-
    extract_and_literals(Term, AllLiterals),
    delete(AllLiterals, Factor, Remaining).

% Check if literal sets form complementary coverage
forms_complementary_coverage(LiteralSets) :-
    % Simple case: exactly two sets with complementary literals
    (LiteralSets = [[Y], [~Y]] ; LiteralSets = [[~Y], [Y]]), !.

% More general version that checks for complex complementary coverage
forms_complementary_coverage(LiteralSets) :-
    % Extract all unique variables (ignoring negation)
    findall(Var,
            (member(LiteralSet, LiteralSets),
             member(Literal, LiteralSet),
             (Literal = ~Var -> true ; Var = Literal)),
            AllVars),
    
    % Get unique variables
    sort(AllVars, UniqueVars),
    
    % For each variable, check if both positive and negative forms appear
    findall(Var,
            (member(Var, UniqueVars),
             has_complementary_forms(Var, LiteralSets)),
            VarsWithComplements),
    
    % All variables must have complementary forms
    length(UniqueVars, VarCount),
    length(VarsWithComplements, VarCount).

% Check if a variable has both positive and negative forms across literal sets
has_complementary_forms(Var, LiteralSets) :-
    % Check for positive form
    member(LiteralSet1, LiteralSets),
    member(Var, LiteralSet1),
    
    % Check for negative form
    member(LiteralSet2, LiteralSets),
    LiteralSet1 \== LiteralSet2,
    member(~Var, LiteralSet2).

% Remove redundant terms from an SOP
remove_redundant_terms(Terms, Essential) :-
    % Remove terms that are subsumed by others
    findall(Term, 
            (member(Term, Terms),
             \+ (member(OtherTerm, Terms),
                 Term \== OtherTerm,
                 subsumes_term(OtherTerm, Term))),
            Essential).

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

% Test the DNF conversion and semantic equivalence
run_tests :-
    writeln('=== Testing DNF Conversion ==='),
    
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
    
    % Test case 2: Complex factoring
    test_equivalence('Complex factoring case',
                    (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d),
                    a & ((b v e) & (c v d))),
    
    % Test case 3: Simple factoring
    test_equivalence('Simple factoring',
                    (a & b) v (a & c),
                    a & (b v c)),
    
    % Test case 4: Complementary literals
    test_equivalence('Complementary literals',
                    (a & b) v (a & ~b),
                    a),
    
    % Test De Morgan's laws
    test_equivalence('De Morgan 1',
                    ~(a & b),
                    ~a v ~b),
    
    test_equivalence('De Morgan 2',
                    ~(a v b),
                    ~a & ~b),
    
    % Test with Unicode operators
    test_equivalence('Unicode operators',
                    (a ∧ b) ∨ (a ∧ c),
                    a ∧ (b ∨ c)),
    
    % Test additional complex cases
    test_equivalence('Nested factoring',
                    (a & b & c) v (a & b & d) v (a & e & f),
                    a & ((b & (c v d)) v (e & f))),
    
    % Test non-equivalent expressions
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
:- initialization(run_tests).