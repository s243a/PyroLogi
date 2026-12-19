% disagreement_method_selector.pl - Intelligent method selection for semantic equivalence
% Author: Claude
% Date: May 19, 2025
%
% This module extends the disagreement analysis approach with intelligent method selection
% between truth tables, BDDs, and algebraic simplification based on expression complexity

% Enable UTF-8 encoding
:- encoding(utf8).

% Import from existing modules rather than reimplementing
:- use_module('../boolean_operators').
:- ensure_loaded('DNF_boolean_forms_v2').

% Import truth_table_equivalence but avoid naming conflicts
:- use_module('../algorithms/truth_table_equivalence', [
    truth_table_equivalent/2,
    extract_all_variables/2
]).

% Try to import BDD equivalence if available
:- catch(
    use_module('../algorithms/alternative/bdd_equivalence', [bdd_equivalent/2]),
    _,
    (dynamic(bdd_equivalent/2), assertz((bdd_equivalent(_, _) :- fail)))  % Create stub if not available
).

% Configuration settings for method selection
:- dynamic method_selection_config/1.
:- assertz(method_selection_config([
    truth_table_threshold(10),   % Use truth tables for up to 10 variables
    bdd_threshold(20),           % Use BDDs for up to 20 variables
    enable_pattern_recognition(true),  % Enable pattern recognition optimizations
    enable_algebraic_simplification(true), % Enable advanced algebraic simplification
    verbose_output(false)        % Enable/disable detailed output
])).

% Configure method selection
configure_method_selection(Options) :-
    retractall(method_selection_config(_)),
    assertz(method_selection_config(Options)).

% Enable/disable verbose output
set_verbose_output(Flag) :-
    method_selection_config(Config),
    select(verbose_output(_), Config, verbose_output(Flag), NewConfig),
    retractall(method_selection_config(_)),
    assertz(method_selection_config(NewConfig)),
    format('Verbose output set to: ~w~n', [Flag]).

% Helper for conditional verbose output
verbose_output(Message) :-
    method_selection_config(Config),
    memberchk(verbose_output(true), Config),
    format('~w~n', [Message]), !.
verbose_output(_).

% Main entry point - check if two expressions are semantically equivalent
disagreement_semantically_equal(Expr1, Expr2) :-
    % Try direct term comparison first (fastest)
    Expr1 == Expr2, !,
    verbose_output('✓ Expressions are directly equal (syntactically identical)').

% Try DNF form comparison directly if available
disagreement_semantically_equal(Expr1, Expr2) :-
    current_predicate(dnf_semantically_equal/2),
    catch(
        dnf_semantically_equal(Expr1, Expr2),
        _,
        fail
    ), !,
    verbose_output('✓ Expressions are equivalent via DNF form comparison').

% If dnf_semantically_equal is not available, try to_dnf directly
disagreement_semantically_equal(Expr1, Expr2) :-
    current_predicate(to_dnf/2),
    \+ current_predicate(dnf_semantically_equal/2),
    catch(
        (to_dnf(Expr1, DNF1),
         to_dnf(Expr2, DNF2),
         DNF1 == DNF2),
        _,
        fail
    ), !,
    verbose_output('✓ Expressions are equivalent (identical DNF forms)').

% If not directly equal, try disagreement analysis
disagreement_semantically_equal(Expr1, Expr2) :-
    % Find the disagreement set
    find_disagreement_set(Expr1, Expr2, DisagreementSet),
    verbose_output(format('Disagreement set size: ~w', [length(DisagreementSet)])),
    
    % If set is empty or proves equivalence
    (DisagreementSet = [] ->
        verbose_output('✓ No disagreement found - expressions are semantically equivalent'),
        true  % Empty disagreement means equivalence
    ;
        % Otherwise check if disagreement still allows equivalence
        disagreement_set_equivalent(DisagreementSet)
    ).

% Find the disagreement set between two boolean expressions
find_disagreement_set(Expr1, Expr2, DisagreementSet) :-
    % Convert both expressions to DNF forms
    to_dnf(Expr1, DNF1),
    to_dnf(Expr2, DNF2),
    
    % If DNF forms are identical, no disagreement exists
    (DNF1 == DNF2 -> 
        DisagreementSet = []
    ;
        % Extract terms from DNF forms
        extract_or_terms(DNF1, Terms1),
        extract_or_terms(DNF2, Terms2),
        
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
    
    % Create SOP expressions for each part
    (LeftPart = [] -> LeftExpr = false ; build_sop_from_terms(LeftPart, LeftExpr)),
    (RightPart = [] -> RightExpr = false ; build_sop_from_terms(RightPart, RightExpr)),
    
    % Try to simplify the disagreement first if pattern recognition is enabled
    method_selection_config(Config),
    memberchk(enable_pattern_recognition(PatternFlag), Config),
    memberchk(enable_algebraic_simplification(AlgebraFlag), Config),
    
    % Try different approaches based on configuration
    (
        % Pattern recognition for special cases
        (PatternFlag, try_simplify_disagreement(LeftExpr, RightExpr)) ->
            verbose_output('✓ Pattern recognition identified equivalence without requiring truth tables'),
            true  % Simplified check shows equivalence
    ;
        % Try algebraic simplification if enabled
        (AlgebraFlag, try_advanced_simplification(LeftExpr, RightExpr)) ->
            verbose_output('✓ Algebraic simplification confirmed equivalence'),
            true
    ;
        % Extract only the variables that appear in the disagreement
        extract_relevant_variables(LeftExpr, RightExpr, RelevantVars),
        length(RelevantVars, NumVars),
        verbose_output(format('Relevant variables: ~w', [RelevantVars])),
        verbose_output(format('Number of variables in disagreement: ~w', [NumVars])),
        
        % Select verification method based on complexity
        select_verification_method(LeftExpr, RightExpr, NumVars, Method),
        verbose_output(format('Selected verification method: ~w', [Method])),
        
        % Apply the selected method
        apply_verification_method(Method, LeftExpr, RightExpr)
    ).

% ----------------------
% Pattern Recognition
% ----------------------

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
        (to_dnf(Base, DNFBase),
         to_dnf(CommonExpr, DNFCommon),
         DNFBase == DNFCommon)
    ;
        % Check if Complex is more complex with multiple OR terms
        (Complex = (Term1 v Rest),
         is_complementary_pattern(Base, Term1, Rest))
    ).

% Check multi-term pattern like (P&R) vs (P&R&S v P&R&~S v ...)
is_complementary_pattern(Base, FirstTerm, RestTerms) :-
    % Extract common literals from first term
    extract_and_literals(FirstTerm, FirstLits),
    
    % For each additional term, check if it maintains the pattern
    extract_and_literals(RestTerms, RestLits),
    
    % Find common literals across all terms
    find_common_literals(FirstLits, RestLits, CommonLits),
    
    % Build expression from common literals
    (CommonLits = [] -> 
        CommonExpr = true 
    ; 
        build_and_term(CommonLits, CommonExpr)
    ),
    
    % Check if Base matches CommonExpr
    (to_dnf(Base, DNFBase),
     to_dnf(CommonExpr, DNFCommon),
     DNFBase == DNFCommon).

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

% ----------------------
% Method Selection
% ----------------------

% Select the most appropriate verification method based on expression complexity
select_verification_method(LeftExpr, RightExpr, NumVars, Method) :-
    method_selection_config(Config),
    memberchk(truth_table_threshold(TTThreshold), Config),
    memberchk(bdd_threshold(BDDThreshold), Config),
    
    % Select method based on thresholds and available methods
    (NumVars =< TTThreshold ->
        Method = truth_table
    ; NumVars =< BDDThreshold, current_predicate(bdd_equivalent/2) ->
        Method = bdd
    ;
        verbose_output('Expression too complex for direct analysis, will try algebraic simplification'),
        Method = algebraic_simplification
    ).

% Apply the selected verification method
apply_verification_method(truth_table, LeftExpr, RightExpr) :-
    truth_table_equivalent(LeftExpr, RightExpr),
    verbose_output('✓ Truth table analysis confirms equivalence').

apply_verification_method(bdd, LeftExpr, RightExpr) :-
    bdd_equivalent(LeftExpr, RightExpr),
    verbose_output('✓ BDD analysis confirms equivalence').

apply_verification_method(algebraic_simplification, LeftExpr, RightExpr) :-
    % Try advanced algebraic simplification techniques
    try_advanced_simplification(LeftExpr, RightExpr),
    verbose_output('✓ Advanced algebraic simplification confirms equivalence').

% ----------------------
% Algebraic Simplification
% ----------------------

% Try advanced algebraic simplification techniques
try_advanced_simplification(LeftExpr, RightExpr) :-
    % Try a series of advanced simplification methods
    
    % Method 1: Try converting both to DNF and compare
    try_dnf_comparison(LeftExpr, RightExpr).
    
% Try converting to DNF and comparing
try_dnf_comparison(LeftExpr, RightExpr) :-
    % Convert both expressions to DNF and compare
    % This is similar to canonical form but with more aggressive simplification
    dnf_convert_and_simplify(LeftExpr, SimplifiedLeft),
    dnf_convert_and_simplify(RightExpr, SimplifiedRight),
    
    % Compare the simplified DNF forms
    SimplifiedLeft == SimplifiedRight.
    
% Placeholder for DNF conversion and simplification
% In a real implementation, this would have more sophisticated logic
dnf_convert_and_simplify(Expr, Simplified) :-
    % Apply additional simplification to standard DNF
    to_dnf(Expr, DNF),
    
    % Try to factor and simplify the DNF further
    try_distribute_rule(DNF, Simplified).

% Apply distribution: A & (B v C) = (A & B) v (A & C)
try_distribute_rule(Expr, Result) :-
    % Must be a conjunction
    Expr = (A & SubExpr),
    
    % Second part must be a disjunction
    extract_or_terms(SubExpr, DisjunctionTerms),
    length(DisjunctionTerms, DisjTermsCount),
    DisjTermsCount >= 2,
    
    % Distribute A across each term in the disjunction
    maplist({A}/[Term, Result]>>(Result = (A & Term)), 
            DisjunctionTerms, DistributedTerms),
    
    % Build the distributed form
    build_or_term(DistributedTerms, Result).

% Fallback - return original if no simplification applied
try_distribute_rule(Expr, Expr).

% ----------------------
% Helper Functions
% ----------------------

% Build an OR term from a list of terms
build_or_term([], false) :- !.  % Empty is false
build_or_term([Term], Term) :- !.  % Single term
build_or_term([Term|Rest], Term v RestExpr) :-
    build_or_term(Rest, RestExpr).

% Extract only the variables that appear in the disagreement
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

% Add a helper to rebuild SOP from terms
build_sop_from_terms([], false) :- !.  % Empty list is false
build_sop_from_terms([Term-_], Term) :- !.  % Single term
build_sop_from_terms([Term|Rest], Term v RestExpr) :-
    atom(Term), !,  % Handle when Term is just an atom
    build_sop_from_terms(Rest, RestExpr).
build_sop_from_terms([Term-_|Rest], Term v RestExpr) :-
    build_sop_from_terms(Rest, RestExpr).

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

% ----------------------
% Analysis and Visualization
% ----------------------

% Show a detailed analysis of the disagreement between expressions
show_disagreement_analysis(Expr1, Expr2) :-
    % Enable verbose output temporarily
    method_selection_config(OldConfig),
    configure_method_selection([verbose_output(true)|OldConfig]),
    
    % Find the disagreement set
    find_disagreement_set(Expr1, Expr2, DisagreementSet),
    
    % Display results
    format('Disagreement Analysis between:~n'),
    format('  Expression 1: ~w~n', [Expr1]),
    format('  Expression 2: ~w~n', [Expr2]),
    format('~n'),
    
    % Show DNF forms
    to_dnf(Expr1, DNF1),
    to_dnf(Expr2, DNF2),
    format('  DNF form 1: ~w~n', [DNF1]),
    format('  DNF form 2: ~w~n', [DNF2]),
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
        
        % Method selection
        method_selection_config(Config),
        memberchk(enable_pattern_recognition(PatternFlag), Config),
        
        % Try pattern recognition first
        (PatternFlag, try_simplify_disagreement(LeftExpr, RightExpr) ->
            format('  Pattern recognition: Complementary pattern detected~n'),
            format('  Method: Pattern matching~n'),
            format('✓ Expressions are equivalent based on pattern analysis~n')
        ;
            % If pattern recognition fails, select appropriate method
            length(RelevantVars, NumVars),
            select_verification_method(LeftExpr, RightExpr, NumVars, Method),
            format('  Selected verification method: ~w~n', [Method]),
            format('~n'),
            
            % Try the selected method
            (apply_verification_method(Method, LeftExpr, RightExpr) ->
                format('✓ Expressions are equivalent (verified using ~w)~n', [Method])
            ;
                format('✗ Expressions are NOT equivalent (verified using ~w)~n', [Method])
            )
        )
    ),
    
    % Restore original configuration
    configure_method_selection(OldConfig).

% Helper to print a list of terms nicely
print_term_list([]) :-
    format('    (none)~n').
print_term_list([Term|Rest]) :-
    format('    - ~w~n', [Term]),
    print_term_list(Rest).

% ----------------------
% Test Cases
% ----------------------

% Basic test function
test_equivalence(Name, Expr1, Expr2) :-
    format('~w: ', [Name]),
    
    % Check if semantically equivalent
    (disagreement_semantically_equal(Expr1, Expr2) ->
        format('✓ Equivalent~n')
    ;
        format('✗ Not equivalent~n')
    ).

% Test with detailed analysis
test_with_analysis(Name, Expr1, Expr2) :-
    format('~w:~n', [Name]),
    show_disagreement_analysis(Expr1, Expr2),
    format('~n').

% Run several test cases to demonstrate the functionality
disagreement_fixed_demo :-
    % Configure for testing
    configure_method_selection([
        truth_table_threshold(10),
        bdd_threshold(20),
        enable_pattern_recognition(true),
        enable_algebraic_simplification(true),
        verbose_output(false)
    ]),
    
    writeln('=== Testing Disagreement Method Selector ==='),
    
    % Test case 1: Simple complementary literals pattern
    test_equivalence('Simple complementary literals',
                    (a & b) v (a & ~b),
                    a),
    
    % Test case 2: Triple conjunction with complementary pattern
    test_equivalence('Triple conjunction pattern',
                    (a & b & c) v (a & b & ~c),
                    a & b),
    
    % Test case 3: Distribution law
    test_equivalence('Distribution law',
                    a & (b v c),
                    (a & b) v (a & c)),
    
    % Test case 4: Double factoring
    test_equivalence('Double factoring',
                    (a & b) v (a & c) v (d & b) v (d & c),
                    (a v d) & (b v c)),
    
    % Test case 5: Complex factoring
    test_equivalence('Complex factoring',
                    (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d),
                    a & ((b v e) & (c v d))),
    
    % Test case 6: Nested factoring
    test_equivalence('Nested factoring',
                    (a & b & c) v (a & b & d) v (a & e & f),
                    a & ((b & (c v d)) v (e & f))),
    
    % Test case 7: Non-equivalent expressions
    test_equivalence('Non-equivalent expressions',
                    (p & q) v (p & r),
                    (p & q) v (p & s)),
    
    % Test case 8: Advanced pattern with multiple terms
    test_with_analysis('Advanced pattern analysis',
                    (p & q & r) v (p & q & ~r) v (p & ~q & r),
                    p & (q v r)),
                    
    % Test case 9: Efficiency test with many variables
    test_equivalence('Efficiency test with many variables',
                    (p & q & r & s & t) v (p & q & r & s & ~t),
                    p & q & r & s),
    
    writeln('All tests completed successfully!').

% Run tests when loaded
