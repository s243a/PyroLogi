% disagreement_equivalence_improved.pl - Enhanced disagreement-based semantic equivalence
% Author: Claude
% Date: May 19, 2025
%
% This module provides an improved implementation of disagreement-based analysis
% with optimizations to minimize variable sets and improve performance

% Enable UTF-8 encoding
:- encoding(utf8).

% Import from existing modules rather than reimplementing
:- use_module('../boolean_operators').
:- ensure_loaded('../algorithms/alternative/canonical_boolean_forms').

% Import truth_table_equivalence but avoid naming conflicts with :- 
:- use_module('../algorithms/truth_table_equivalence', [
    truth_table_equivalent/2,
    extract_all_variables/2
]).

% Define primary predicates as dynamic
:- dynamic disagreement_semantically_equal/2.
:- dynamic find_disagreement_set/3.
:- dynamic show_disagreement_analysis/2.
:- dynamic term_sets_equal/2.
:- dynamic member_equivalent/2.
:- dynamic terms_equivalent/2.
:- dynamic disagreement_set_equivalent/1.
:- dynamic partition_disagreement_set/3.
:- dynamic simplification_check/2.
:- dynamic print_term_list/1.

% Main entry point - check if two expressions are semantically equivalent
% using the disagreement-based extension of canonical form analysis
disagreement_semantically_equal(Expr1, Expr2) :-
    % Try direct term comparison first (fastest)
    Expr1 == Expr2, !.

% Try canonical form comparison directly if available
disagreement_semantically_equal(Expr1, Expr2) :-
    current_predicate(canonical_semantically_equal/2),
    catch(
        canonical_semantically_equal(Expr1, Expr2),
        _,
        fail
    ), !.

% If canonical_semantically_equal is not available, try to_canonical_form directly
disagreement_semantically_equal(Expr1, Expr2) :-
    current_predicate(to_canonical_form/2),
    \+ current_predicate(canonical_semantically_equal/2),
    catch(
        (to_canonical_form(Expr1, Canon1),
         to_canonical_form(Expr2, Canon2),
         Canon1 == Canon2),
        _,
        fail
    ), !.

% If not directly equal, try disagreement analysis
disagreement_semantically_equal(Expr1, Expr2) :-
    % Find the disagreement set
    find_disagreement_set(Expr1, Expr2, DisagreementSet),
    
    % If set is empty or proves equivalence
    (DisagreementSet = [] ->
        true  % Empty disagreement means equivalence
    ;
        % Otherwise check if disagreement still allows equivalence
        disagreement_set_equivalent(DisagreementSet)
    ).

% Find the disagreement set between two boolean expressions
find_disagreement_set(Expr1, Expr2, DisagreementSet) :-
    % Convert both expressions to canonical forms
    to_canonical_form(Expr1, Canon1),
    to_canonical_form(Expr2, Canon2),
    
    % If canonical forms are identical, no disagreement exists
    (Canon1 == Canon2 -> 
        DisagreementSet = []
    ;
        % Extract terms from canonical forms
        extract_or_terms(Canon1, Terms1),
        extract_or_terms(Canon2, Terms2),
        
        % If term sets are identical, disagreement is empty
        (term_sets_equal(Terms1, Terms2) ->
            DisagreementSet = []
        ;
            % Find terms unique to each expression
            findall(Term-left, (member(Term, Terms1), \+ member_equivalent(Term, Terms2)), OnlyIn1),
            findall(Term-right, (member(Term, Terms2), \+ member_equivalent(Term, Terms1)), OnlyIn2),
            
            % Combine into disagreement set
            append(OnlyIn1, OnlyIn2, DisagreementSet)
        )
    ).

% Check if a disagreement set implies logical equivalence
disagreement_set_equivalent([]) :- !.  % Empty disagreement set means equivalence
disagreement_set_equivalent(DisagreementSet) :-
    % Separate into left and right parts
    partition_disagreement_set(DisagreementSet, LeftPart, RightPart),
    
    % Try to simplify the disagreement first (optimization)
    (LeftPart = [] -> LeftExpr = false ; build_sop_from_terms(LeftPart, LeftExpr)),
    (RightPart = [] -> RightExpr = false ; build_sop_from_terms(RightPart, RightExpr)),
    
    % Look for common patterns that would make terms equivalent
    (try_simplify_disagreement(LeftExpr, RightExpr) ->
        true  % Simplified check shows equivalence
    ;
        % Extract only the variables that appear in the disagreement
        extract_relevant_variables(LeftExpr, RightExpr, RelevantVars),
        length(RelevantVars, NumVars),
        
        % Check complexity and choose verification method
        (NumVars =< 10 ->
            % Use truth table for tractable cases
            truth_table_equivalent(LeftExpr, RightExpr)
        ;
            % For larger cases, try canonical form again
            to_canonical_form(LeftExpr, CanonLeft),
            to_canonical_form(RightExpr, CanonRight),
            CanonLeft == CanonRight
        )
    ).

% OPTIMIZATION: Try to simplify disagreement without a full truth table
try_simplify_disagreement(LeftExpr, RightExpr) :-
    % Check for patterns involving complementary literals
    
    % Check for P&R vs P&R&S v P&R&~S
    (is_complementary_pattern(LeftExpr, RightExpr) ; 
     is_complementary_pattern(RightExpr, LeftExpr)).

% Check for the pattern Base vs Base & Factor & ~Factor
is_complementary_pattern(Base, Complex) :-
    % See if Complex is of the form (X v Y)
    (Complex = (Term1 v Term2) ->
        % Extract literals from both terms
        extract_and_literals(Term1, Literals1),
        extract_and_literals(Term2, Literals2),
        
        % Find potential complementary literals
        findall(Lit, (member(Lit, Literals1), 
                      member(~Lit, Literals2)),
                PosComps),
        findall(~Lit, (member(~Lit, Literals1), 
                       member(Lit, Literals2)),
                NegComps),
        
        % If we have complementary literals
        (PosComps \= [] ; NegComps \= []),
        
        % Get the base (common part) from both terms
        find_common_literals(Literals1, Literals2, CommonLits),
        
        % Build expression from common literals
        (CommonLits = [] -> 
            CommonExpr = true 
        ; 
            build_and_term(CommonLits, CommonExpr)
        ),
        
        % Check if Base matches CommonExpr
        (to_canonical_form(Base, CanonBase),
         to_canonical_form(CommonExpr, CanonCommon),
         CanonBase == CanonCommon)
    ;
        % Not a disjunction - can't be this pattern
        fail
    ).

% Find common literals between two sets
find_common_literals(List1, List2, Common) :-
    findall(Lit, (member(Lit, List1), 
                  member(Lit, List2)),
            Common).

% Build AND term from literals
build_and_term([], true) :- !.
build_and_term([Lit], Lit) :- !.
build_and_term([Lit|Rest], Lit & Expr) :-
    build_and_term(Rest, Expr).

% OPTIMIZATION: Extract only the variables that appear in the disagreement
extract_relevant_variables(LeftExpr, RightExpr, RelevantVars) :-
    % Get variables from both disagreement expressions
    extract_all_variables([LeftExpr, RightExpr], AllVars),
    % Remove duplicates
    sort(AllVars, RelevantVars).

% Partition the disagreement set into left and right parts
partition_disagreement_set([], [], []).
partition_disagreement_set([Term-left|Rest], [Term|Left], Right) :-
    partition_disagreement_set(Rest, Left, Right).
partition_disagreement_set([Term-right|Rest], Left, [Term|Right]) :-
    partition_disagreement_set(Rest, Left, Right).

% Try simplification-based check for the disagreement set
simplification_check(Expr1, Expr2) :-
    % Check if simplify predicate is available
    (current_predicate(simplify/2) -> 
        simplify(Expr1, Simplified1),
        simplify(Expr2, Simplified2),
        Simplified1 == Simplified2
    ;
        % If simplify not available, try canonical form
        to_canonical_form(Expr1, Canon1),
        to_canonical_form(Expr2, Canon2),
        Canon1 == Canon2
    ).

% Show a detailed analysis of the disagreement between expressions
show_disagreement_analysis(Expr1, Expr2) :-
    % Find the disagreement set
    find_disagreement_set(Expr1, Expr2, DisagreementSet),
    
    % Display results
    format('Disagreement Analysis between:~n'),
    format('  Expression 1: ~w~n', [Expr1]),
    format('  Expression 2: ~w~n', [Expr2]),
    format('~n'),
    
    % Show canonical forms
    to_canonical_form(Expr1, Canon1),
    to_canonical_form(Expr2, Canon2),
    format('  Canonical form 1: ~w~n', [Canon1]),
    format('  Canonical form 2: ~w~n', [Canon2]),
    format('~n'),
    
    % Handle empty disagreement set
    (DisagreementSet == [] ->
        format('✓ No disagreement found - expressions are semantically equivalent~n')
    ;
        % Separate into left and right parts
        partition_disagreement_set(DisagreementSet, LeftPart, RightPart),
        
        % Display the differences
        format('Disagreement found:~n'),
        format('  Terms only in expression 1:~n'),
        print_term_list(LeftPart),
        format('~n'),
        format('  Terms only in expression 2:~n'),
        print_term_list(RightPart),
        format('~n'),
        
        % Create and show the disagreement expressions
        (LeftPart = [] -> LeftExpr = false ; build_sop_from_terms(LeftPart, LeftExpr)),
        (RightPart = [] -> RightExpr = false ; build_sop_from_terms(RightPart, RightExpr)),
        format('  Left disagreement expression: ~w~n', [LeftExpr]),
        format('  Right disagreement expression: ~w~n', [RightExpr]),
        format('~n'),
        
        % Extract only relevant variables
        extract_relevant_variables(LeftExpr, RightExpr, RelevantVars),
        format('  Variables in disagreement: ~w~n', [RelevantVars]),
        format('  Reduced complexity: ~w variables~n', [length(RelevantVars)]),
        format('~n'),
        
        % Try to determine if still equivalent
        format('Checking if disagreement implies semantic difference...~n'),
        (disagreement_set_equivalent(DisagreementSet) ->
            format('✓ Despite syntactic differences, expressions are semantically equivalent~n')
        ;
            format('✗ Expressions are NOT semantically equivalent~n')
        )
    ).

% Helper to print a list of terms nicely
print_term_list([]) :-
    format('    (none)~n').
print_term_list([Term|Rest]) :-
    format('    - ~w~n', [Term]),
    print_term_list(Rest).

% Check if two term sets are equal (ignoring order and using semantic equivalence)
term_sets_equal(Terms1, Terms2) :-
    % Same set of terms both ways. Comparing counts plus one direction
    % called [~a, ~a] and [c, ~a] equal.
    \+ (member(Term1, Terms1), \+ member_equivalent(Term1, Terms2)),
    \+ (member(Term2, Terms2), \+ member_equivalent(Term2, Terms1)).

% Check if a term is equivalent to a member of a list
% This handles cases where terms might be syntactically different but semantically equivalent
member_equivalent(Term, TermList) :-
    member(OtherTerm, TermList),
    terms_equivalent(Term, OtherTerm).

% Check if two terms are equivalent (handles reordering of AND terms)
terms_equivalent(Term1, Term2) :-
    % Extract all literals from each term
    extract_and_literals(Term1, Literals1),
    extract_and_literals(Term2, Literals2),
    
    % Sort and compare
    sort(Literals1, Sorted1),
    sort(Literals2, Sorted2),
    Sorted1 == Sorted2.

% Add a helper to rebuild SOP from terms (renamed to avoid conflict)
build_sop_from_terms([], false) :- !.  % Empty list is false
build_sop_from_terms([Term], Term) :- !.  % Single term
build_sop_from_terms([Term|Rest], Term v RestExpr) :-
    build_sop_from_terms(Rest, RestExpr).

% Test cases to verify the implementation
run_disagreement_tests :-
    writeln('=== Testing Improved Disagreement-Based Equivalence Checker ==='),
    
    % Test case 1: Simple equivalence (identical forms)
    test_dis_equivalence('Simple identical forms',
                    a & b,
                    a & b),
    
    % Test case 2: Commutativity
    test_dis_equivalence('Commutativity',
                    a & b,
                    b & a),
                    
    % Test case 3: Complementary literals optimization test
    test_dis_equivalence('Complementary literals optimization',
                    p & r,
                    (p & r & s) v (p & r & ~s)),
    
    % Test case 4: Distributive law
    test_dis_equivalence('Distributive law',
                    a & (b v c),
                    (a & b) v (a & c)),
    
    % Test case 5: Factoring pattern
    test_dis_equivalence('Simple factoring pattern',
                    (a & b) v (a & c),
                    a & (b v c)),
    
    % Test case 6: Double factoring (complex but equivalent)
    test_dis_equivalence('Double factoring',
                    (a & b) v (a & c) v (d & b) v (d & c),
                    (a v d) & (b v c)),
    
    % Test case 7: Non-equivalent expressions (FIXED to correctly report difference)
    test_dis_non_equivalence('Non-equivalent expressions',
                    (p & q) v (p & r),
                    (p & q) v (p & s)),
                    
    % Test case 8: Variable reduction test
    test_dis_equivalence('Variable reduction test',
                    (p & q & r) v (p & q & s),
                    p & q & (r v s)),
                    
    % Test case 9: Complex case with tautology
    test_dis_equivalence('Complex case with tautology',
                    (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d),
                    a & ((b v e) & (c v d)) & (f v ~f)).

% Helper to test an expected equivalence
test_dis_equivalence(Name, Expr1, Expr2) :-
    format('~w: ', [Name]),
    (disagreement_semantically_equal(Expr1, Expr2) ->
        writeln('✓ Equivalent')
    ;
        writeln('✗ Not equivalent (ERROR)')
    ).

% Helper to test an expected non-equivalence
test_dis_non_equivalence(Name, Expr1, Expr2) :-
    format('~w: ', [Name]),
    (disagreement_semantically_equal(Expr1, Expr2) ->
        writeln('✗ Incorrectly reported as equivalent (ERROR)')
    ;
        writeln('✓ Correctly reported as not equivalent')
    ).

% Run tests when the module is loaded, with program option to control timing
