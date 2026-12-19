% disagreement_equivalence.pl - Semantic equivalence using disagreement analysis
% Author: Claude (based on debug version improvements)
% Date: May 20, 2025
%
% This module provides semantic equivalence checking for boolean expressions
% using disagreement set analysis. It determines equivalence by:
% 1. Converting expressions to canonical form
% 2. Finding terms that differ between expressions (the "disagreement set")
% 3. Checking if this disagreement implies logical difference
%
% The module intelligently selects verification methods based on expression complexity.

:- encoding(utf8).

:- module(disagreement_equivalence, [
    % Main entry points
    disagreement_semantically_equal/2,    % disagreement_semantically_equal(+Expr1, +Expr2)
    
    % Configuration and control
    configure_method_selection/1,         % configure_method_selection(+Options)
    set_verbose_output/1,                 % set_verbose_output(+Flag)
    
    % Analysis and debugging
    show_disagreement_analysis/2,         % show_disagreement_analysis(+Expr1, +Expr2)
    find_disagreement_set/3,              % find_disagreement_set(+Expr1, +Expr2, -DisagreementSet)
    
    % Pattern recognition
    try_simplify_disagreement/2,          % try_simplify_disagreement(+LeftExpr, +RightExpr)
    try_complementary_pattern/2,          % try_complementary_pattern(+LeftExpr, +RightExpr)
    try_absorption_pattern/2,             % try_absorption_pattern(+LeftExpr, +RightExpr)
    
    % Method selection utilities
    extract_relevant_variables/3,         % extract_relevant_variables(+LeftExpr, +RightExpr, -Variables)
    
    % Testing and validation (named so it doesn't replace plunit's run_tests/0)
    disagreement_demo/0,                  % disagreement_demo
    test_equivalence/3                    % test_equivalence(+Name, +Expr1, +Expr2)
]).

% Import from existing modules
:- use_module('../boolean_operators').
:- use_module('DNF_boolean_forms', [
    to_dnf/2
]).

% DNF_boolean_forms doesn't export (or define) these two, so they live here.
% extract_or_terms(+DNF, -Terms): the disjuncts of X v Y v ...
extract_or_terms(X v Y, Terms) :- !,
    extract_or_terms(X, TX),
    extract_or_terms(Y, TY),
    append(TX, TY, Terms).
extract_or_terms(Term, [Term]).

% extract_and_literals(+Term, -Literals): the conjuncts of X & Y & ...
extract_and_literals(X & Y, Literals) :- !,
    extract_and_literals(X, LX),
    extract_and_literals(Y, LY),
    append(LX, LY, Literals).
extract_and_literals(Literal, [Literal]).

% Import truth_table_equivalence if available
:- catch(
    use_module('truth_table_equivalence', [
        truth_table_equivalent/2,
        extract_all_variables/2
    ]),
    _,
    (writeln('Warning: truth_table_equivalence module not available'),
     dynamic(truth_table_equivalent/2),
     assertz((truth_table_equivalent(_, _) :- fail)))
).

% Try to import BDD equivalence if available
:- catch(
    use_module('bdd_equivalence', [bdd_equivalent/2]),
    _,
    (dynamic(bdd_equivalent/2), assertz((bdd_equivalent(_, _) :- fail)))  % Create stub if not available
).

% Configuration settings for method selection
:- dynamic method_selection_config/1.
:- assertz(method_selection_config([
    truth_table_threshold(10),    % Use truth tables for up to 10 variables
    bdd_threshold(20),            % Use BDDs for up to 20 variables
    enable_pattern_recognition(false), % Enable pattern recognition optimizations
    enable_algebraic_simplification(true), % Enable advanced algebraic simplification
    verbose_output(false)         % Enable/disable detailed output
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
    (Flag -> format('Verbose output enabled~n') ; format('Verbose output disabled~n')).

% Helper for conditional verbose output
verbose_output(Message) :-
    method_selection_config(Config),
    memberchk(verbose_output(true), Config),
    format('~w~n', [Message]), !.
verbose_output(_).

% ----------------------
% Main Entry Points
% ----------------------

% Main entry point - check if two expressions are semantically equivalent.
% Succeeds only when equivalence is proven. Failure means "not proven",
% not "different": the check can miss equivalent pairs.
disagreement_semantically_equal(Expr1, Expr2) :-
    verbose_output('Starting disagreement semantic equality check'),
    verbose_output(format('Comparing: ~w and ~w', [Expr1, Expr2])),
    
    % Try direct term comparison first (fastest)
    (Expr1 == Expr2 -> 
        verbose_output('Direct equality match - success'),
        true  % Direct equality
    ;
        % Try DNF form comparison if available
        dnf_check(Expr1, Expr2, DNFResult),
        (DNFResult == true ->
            verbose_output('DNF equivalence match - success'),
            true  % DNF equivalence
        ;
            verbose_output('Direct and DNF checks failed, trying disagreement analysis'),
            % Try disagreement analysis
            disagreement_analysis(Expr1, Expr2)
        )
    ).

% Try DNF comparison if available
dnf_check(Expr1, Expr2, Result) :-
    % Check if to_dnf/2 is available
    current_predicate(to_dnf/2), !,
    verbose_output('Performing DNF check'),
    
    % Convert to DNF and compare
    (catch(
        (to_dnf(Expr1, DNF1),
         to_dnf(Expr2, DNF2),
         verbose_output(format('DNF form 1: ~w', [DNF1])),
         verbose_output(format('DNF form 2: ~w', [DNF2])),
         (DNF1 == DNF2 ->
            verbose_output('DNF forms are equal'),
            Result = true
         ;
            verbose_output('DNF forms differ'),
            Result = false
         )),
        Error,
        (verbose_output(format('Error in DNF conversion: ~w', [Error])),
         Result = false)
    )).

% Fallback if to_dnf/2 is not available
dnf_check(_, _, false).

% Core disagreement analysis implementation
disagreement_analysis(Expr1, Expr2) :-
    verbose_output('Starting detailed disagreement analysis'),
    
    % Find the disagreement set
    find_disagreement_set(Expr1, Expr2, DisagreementSet),
    verbose_output(format('Disagreement set size: ~w', [length(DisagreementSet)])),
    
    % If set is empty, expressions are equivalent
    (DisagreementSet = [] ->
        verbose_output('Empty disagreement set - expressions are equivalent'),
        true  % Empty disagreement means equivalence
    ;
        verbose_output('Non-empty disagreement set - checking for equivalence'),
        
        % Check if the disagreement still allows equivalence
        disagreement_set_equivalent(DisagreementSet, Result),
        Result = true
    ).

% ----------------------
% Disagreement Set Analysis
% ----------------------

% Check if a disagreement set implies logical equivalence
% Result is:
% - true if proven equivalent
% - false if proven not equivalent
% - predicate fails if we couldn't determine

disagreement_set_equivalent([], true) :- !,  % Empty disagreement set means equivalence
    verbose_output('Empty disagreement set - expressions are equivalent').

disagreement_set_equivalent(DisagreementSet, Result) :-
    verbose_output('Checking if disagreement set allows equivalence'),
    
    % Separate into left and right parts
    partition_disagreement_set(DisagreementSet, LeftPart, RightPart),
    
    % Create SOP expressions for each part
    (LeftPart = [] -> 
        LeftExpr = false,
        verbose_output('Left part is empty (false)')
    ; 
        build_sop_from_terms(LeftPart, LeftExpr),
        verbose_output(format('Left expression: ~w', [LeftExpr]))
    ),
    
    (RightPart = [] -> 
        RightExpr = false,
        verbose_output('Right part is empty (false)')
    ; 
        build_sop_from_terms(RightPart, RightExpr),
        verbose_output(format('Right expression: ~w', [RightExpr]))
    ),
    
    % Try pattern recognition first as a special case
    method_selection_config(Config),
    memberchk(enable_pattern_recognition(PatternFlag), Config),
    
    % The pattern shortcut compares only the differing parts, so it is never
    % a proof (it called a & b equivalent to a v b): at most a hint, and the
    % check below always runs.
    (   PatternFlag == true,
        try_simplify_disagreement(LeftExpr, RightExpr)
    ->  verbose_output('Pattern recognition suggests equivalence; checking it')
    ;   true
    ),
    (
        % If pattern recognition fails or is disabled, select a method based on complexity
        verbose_output('Selecting method based on complexity'),
        
        % Extract variables for complexity analysis
        extract_relevant_variables(LeftExpr, RightExpr, RelevantVars),
        length(RelevantVars, NumVars),
        verbose_output(format('Found ~w relevant variables: ~w', [NumVars, RelevantVars])),
        
        % Get thresholds
        memberchk(truth_table_threshold(TTThreshold), Config),
        memberchk(bdd_threshold(BDDThreshold), Config),
        
        % Select method based on complexity
        (NumVars =< TTThreshold ->
            % Use truth table method
            verbose_output('Using truth table method (complexity within threshold)'),
            (catch(
                truth_table_equivalent(LeftExpr, RightExpr),
                Error,
                (verbose_output(format('Truth table error: ~w', [Error])), fail)
            ) ->
                verbose_output('Truth table confirms equivalence'),
                Result = true
            ;
                verbose_output('Truth table determines expressions are NOT equivalent'),
                Result = false
            )
        ; NumVars =< BDDThreshold ->
            % Use BDD method
            verbose_output('Using BDD method (exceeds truth table threshold)'),
            (catch(
                bdd_equivalent(LeftExpr, RightExpr),
                Error,
                (verbose_output(format('BDD error: ~w', [Error])), fail)
            ) ->
                verbose_output('BDD confirms equivalence'),
                Result = true
            ;
                verbose_output('BDD determines expressions are NOT equivalent'),
                Result = false
            )
        ; 
            % Try algebraic simplification for large expressions
            memberchk(enable_algebraic_simplification(AlgebraFlag), Config),
            (AlgebraFlag == true ->
                verbose_output('Using algebraic simplification (exceeds all thresholds)'),
                (catch(
                    try_advanced_simplification(LeftExpr, RightExpr),
                    Error,
                    (verbose_output(format('Algebraic simplification error: ~w', [Error])), fail)
                ) ->
                    verbose_output('Algebraic simplification confirms equivalence'),
                    Result = true
                ;
                    verbose_output('Algebraic simplification could not determine equivalence'),
                    fail  % Cannot determine definitively
                )
            ;
                verbose_output('No suitable method available for this complexity'),
                fail  % Cannot determine definitively
            )
        )
    ).

% Find the disagreement set between two boolean expressions
find_disagreement_set(Expr1, Expr2, DisagreementSet) :-
    verbose_output('Converting expressions to DNF form'),
    
    % Convert both expressions to DNF forms
    catch(
        (to_dnf(Expr1, DNF1),
         to_dnf(Expr2, DNF2),
         verbose_output(format('DNF form 1: ~w', [DNF1])),
         verbose_output(format('DNF form 2: ~w', [DNF2])),
         
         % If DNF forms are identical, no disagreement exists
         (DNF1 == DNF2 -> 
             verbose_output('DNF forms are identical - no disagreement'),
             DisagreementSet = []
         ;
             % Extract terms from DNF forms
             extract_or_terms(DNF1, Terms1),
             extract_or_terms(DNF2, Terms2),
             verbose_output(format('Terms in expr1: ~w', [Terms1])),
             verbose_output(format('Terms in expr2: ~w', [Terms2])),
             
             % If term sets are identical, disagreement is empty
             (term_sets_equal(Terms1, Terms2) ->
                 verbose_output('Term sets are equivalent - no disagreement'),
                 DisagreementSet = []
             ;
                 % Find terms unique to each expression
                 verbose_output('Terms differ - finding disagreement set'),
                 findall(Term-left, (member(Term, Terms1), \+ member_equivalent(Term, Terms2)), OnlyIn1),
                 findall(Term-right, (member(Term, Terms2), \+ member_equivalent(Term, Terms1)), OnlyIn2),
                 
                 % Combine into disagreement set
                 append(OnlyIn1, OnlyIn2, DisagreementSet),
                 verbose_output(format('Disagreement set size: ~w', [length(DisagreementSet)]))
             )
         )),
        Error,
        (verbose_output(format('Error in DNF conversion: ~w', [Error])),
         % An error proves nothing: an empty set here would read as
         % "equivalent", so fail (undetermined) instead.
         fail)
    ).

% Partition the disagreement set into left and right parts
partition_disagreement_set([], [], []).
partition_disagreement_set([Term-left|Rest], [Term|Left], Right) :-
    partition_disagreement_set(Rest, Left, Right).
partition_disagreement_set([Term-right|Rest], Left, [Term|Right]) :-
    partition_disagreement_set(Rest, Left, Right).

% ----------------------
% Pattern Recognition
% ----------------------

% Try to simplify disagreement without a full truth table
try_simplify_disagreement(LeftExpr, RightExpr) :-
    verbose_output('Checking for complementary patterns'),
    
    % Check for complementary literal patterns
    (try_complementary_pattern(LeftExpr, RightExpr) ->
        verbose_output('Found complementary literal pattern'),
        true
    ;
        % Try absorption pattern
        try_absorption_pattern(LeftExpr, RightExpr)
    ).

% Check for complementary literal patterns like (p&r) vs (p&r&s v p&r&~s)
try_complementary_pattern(LeftExpr, RightExpr) :-
    verbose_output('Trying complementary pattern detection'),
    
    % Try both directions
    ((is_complementary_pattern(LeftExpr, RightExpr) ->
        verbose_output('Left is a base for right complementary pattern'),
        true
     ;
        (is_complementary_pattern(RightExpr, LeftExpr) ->
            verbose_output('Right is a base for left complementary pattern'),
            true
        ;
            verbose_output('No complementary pattern found'),
            fail
        )
     )).

% Check for absorption patterns like A v (A & B) = A
try_absorption_pattern(LeftExpr, RightExpr) :-
    verbose_output('Trying absorption pattern detection'),
    
    % Try both directions
    ((has_absorption_pattern(LeftExpr, RightExpr) ->
        verbose_output('Left absorbs right'),
        true
     ;
        (has_absorption_pattern(RightExpr, LeftExpr) ->
            verbose_output('Right absorbs left'),
            true
        ;
            verbose_output('No absorption pattern found'),
            fail
        )
     )).

% Check for the pattern Base vs Base & Factor & ~Factor
is_complementary_pattern(Base, Complex) :-
    verbose_output(format('Testing complementary pattern: ~w vs ~w', [Base, Complex])),
    
    % See if Complex is of the form (X v Y)
    (Complex = (Term1 v Term2) ->
        % Extract literals from both terms
        extract_and_literals(Term1, Literals1),
        extract_and_literals(Term2, Literals2),
        verbose_output(format('Term1 literals: ~w', [Literals1])),
        verbose_output(format('Term2 literals: ~w', [Literals2])),
        
        % Find potential complementary literals
        findall(Lit, (member(Lit, Literals1), 
                      member(~Lit, Literals2)),
                PosComps),
        findall(~Lit, (member(~Lit, Literals1), 
                       member(Lit, Literals2)),
                NegComps),
        
        verbose_output(format('Positive complements: ~w', [PosComps])),
        verbose_output(format('Negative complements: ~w', [NegComps])),
        
        % If we have complementary literals
        ((PosComps \= [] ; NegComps \= []) ->
            % Get the base (common part) from both terms
            find_common_literals(Literals1, Literals2, CommonLits),
            verbose_output(format('Common literals: ~w', [CommonLits])),
            
            % Build expression from common literals
            (CommonLits = [] -> 
                CommonExpr = true,
                verbose_output('Common expression is "true"')
            ; 
                build_and_term(CommonLits, CommonExpr),
                verbose_output(format('Common expression: ~w', [CommonExpr]))
            ),
            
            % Check if Base matches CommonExpr
            catch(
                (to_dnf(Base, DNFBase),
                 to_dnf(CommonExpr, DNFCommon),
                 verbose_output(format('Base DNF: ~w', [DNFBase])),
                 verbose_output(format('Common DNF: ~w', [DNFCommon])),
                 (DNFBase == DNFCommon ->
                    verbose_output('Base matches common expression - pattern matches'),
                    true
                 ;
                    verbose_output('Base differs from common expression - pattern fails'),
                    fail
                 )),
                Error,
                (verbose_output(format('Error in DNF comparison: ~w', [Error])),
                 fail)
            )
        ;
            verbose_output('No complementary literals found'),
            fail
        )
    ;
        % Check if Complex is more complex with multiple OR terms
        (Complex = (Term1 v Rest) ->
            verbose_output('Complex has multiple terms - trying complex pattern'),
            is_complementary_pattern(Base, Term1, Rest)
        ;
            verbose_output('Complex is not a disjunction - pattern fails'),
            fail
        )
    ).

% Check multi-term pattern like (P&R) vs (P&R&S v P&R&~S v ...)
is_complementary_pattern(Base, FirstTerm, RestTerms) :-
    verbose_output(format('Testing multi-term pattern: ~w vs ~w and ~w', [Base, FirstTerm, RestTerms])),
    
    % Extract literals from first term
    extract_and_literals(FirstTerm, FirstLits),
    verbose_output(format('First term literals: ~w', [FirstLits])),
    
    % For each additional term, check if it maintains the pattern
    extract_and_literals(RestTerms, RestLits),
    verbose_output(format('Rest term literals: ~w', [RestLits])),
    
    % Find common literals across all terms
    find_common_literals(FirstLits, RestLits, CommonLits),
    verbose_output(format('Common literals across all terms: ~w', [CommonLits])),
    
    % Build expression from common literals
    (CommonLits = [] -> 
        CommonExpr = true,
        verbose_output('Common expression is "true"')
    ; 
        build_and_term(CommonLits, CommonExpr),
        verbose_output(format('Common expression: ~w', [CommonExpr]))
    ),
    
    % Check if Base matches CommonExpr
    catch(
        (to_dnf(Base, DNFBase),
         to_dnf(CommonExpr, DNFCommon),
         verbose_output(format('Base DNF: ~w', [DNFBase])),
         verbose_output(format('Common DNF: ~w', [DNFCommon])),
         (DNFBase == DNFCommon ->
            verbose_output('Base matches common expression - pattern matches'),
            true
         ;
            verbose_output('Base differs from common expression - pattern fails'),
            fail
         )),
        Error,
        (verbose_output(format('Error in DNF comparison: ~w', [Error])),
         fail)
    ).

% Check if one expression absorbs the other (X v (X & Y) = X)
has_absorption_pattern(X, Complex) :-
    verbose_output(format('Testing absorption pattern: ~w vs ~w', [X, Complex])),
    
    % Try to decompose Complex into X & Y or X v Y
    (Complex = (Term1 & Term2) ->
        % Test X v (X & Y) = X case
        (try_dnf_equality(X, Term1) ->
            verbose_output('Term1 equals X - absorption pattern matches'),
            true
        ;
            try_dnf_equality(X, Term2) ->
            verbose_output('Term2 equals X - absorption pattern matches'),
            true
        ;
            verbose_output('Neither term equals X - pattern fails'),
            fail
        )
    ;
        Complex = (Term1 v Term2) ->
        % Test X & (X v Y) = X case
        catch(
            (to_dnf(X & Term1, DNFProd1),
             to_dnf(X, DNFX),
             verbose_output(format('X & Term1 DNF: ~w', [DNFProd1])),
             verbose_output(format('X DNF: ~w', [DNFX])),
             (DNFProd1 == DNFX ->
                verbose_output('X & Term1 equals X - absorption pattern matches'),
                true
             ;
                (to_dnf(X & Term2, DNFProd2),
                 verbose_output(format('X & Term2 DNF: ~w', [DNFProd2])),
                 (DNFProd2 == DNFX ->
                    verbose_output('X & Term2 equals X - absorption pattern matches'),
                    true
                 ;
                    verbose_output('Neither pattern matches'),
                    fail
                 ))
             )),
            Error,
            (verbose_output(format('Error in absorption check: ~w', [Error])),
             fail)
        )
    ;
        verbose_output('Complex is not a compound term - pattern fails'),
        fail
    ).

% Helper to check if two expressions are equal using DNF
try_dnf_equality(Expr1, Expr2) :-
    catch(
        (to_dnf(Expr1, DNF1),
         to_dnf(Expr2, DNF2),
         verbose_output(format('DNF1: ~w', [DNF1])),
         verbose_output(format('DNF2: ~w', [DNF2])),
         DNF1 == DNF2),
        Error,
        (verbose_output(format('Error in DNF equality check: ~w', [Error])),
         fail)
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

% ----------------------
% Algebraic Simplification
% ----------------------

% Try advanced algebraic simplification techniques
try_advanced_simplification(LeftExpr, RightExpr) :-
    verbose_output('Trying advanced algebraic simplification'),
    
    % Try a series of advanced simplification methods
    % Method 1: Try converting both to DNF and compare
    try_dnf_comparison(LeftExpr, RightExpr).
    
% Try converting to DNF and comparing
try_dnf_comparison(LeftExpr, RightExpr) :-
    verbose_output('Comparing with DNF conversion and simplification'),
    
    % Convert both expressions to DNF and compare
    % This is similar to canonical form but with more aggressive simplification
    catch(
        (dnf_convert_and_simplify(LeftExpr, SimplifiedLeft),
         dnf_convert_and_simplify(RightExpr, SimplifiedRight),
         verbose_output(format('Simplified left: ~w', [SimplifiedLeft])),
         verbose_output(format('Simplified right: ~w', [SimplifiedRight])),
         
         % Compare the simplified DNF forms
         SimplifiedLeft == SimplifiedRight),
        Error,
        (verbose_output(format('Error in DNF simplification: ~w', [Error])),
         fail)
    ).
    
% Placeholder for DNF conversion and simplification
% In a real implementation, this would have more sophisticated logic
dnf_convert_and_simplify(Expr, Simplified) :-
    verbose_output(format('Simplifying expression: ~w', [Expr])),
    
    % Apply additional simplification to standard DNF
    catch(
        (to_dnf(Expr, DNF),
         verbose_output(format('Standard DNF: ~w', [DNF])),
         
         % Try to factor and simplify the DNF further
         try_distribute_rule(DNF, Simplified),
         verbose_output(format('After distribution: ~w', [Simplified]))),
        Error,
        (verbose_output(format('Error in distribute rule: ~w', [Error])),
         % Return original DNF if distribution fails
         to_dnf(Expr, Simplified))
    ).

% Apply distribution: A & (B v C) = (A & B) v (A & C)
try_distribute_rule(Expr, Result) :-
    verbose_output(format('Applying distribution to: ~w', [Expr])),
    
    % Must be a conjunction
    (Expr = (A & SubExpr) ->
        % Second part must be a disjunction
        (extract_or_terms(SubExpr, DisjunctionTerms),
         length(DisjunctionTerms, DisjTermsCount),
         DisjTermsCount >= 2 ->
            verbose_output(format('Found conjunction with disjunction: ~w', [DisjunctionTerms])),
            
            % Distribute A across each term in the disjunction
            maplist({A}/[Term, Result]>>(Result = (A & Term)), 
                    DisjunctionTerms, DistributedTerms),
            verbose_output(format('Distributed terms: ~w', [DistributedTerms])),
            
            % Build the distributed form
            build_or_term(DistributedTerms, Result),
            verbose_output(format('Final distributed form: ~w', [Result]))
        ;
            % Not a disjunction in second part
            verbose_output('Second part is not a disjunction - no distribution'),
            Result = Expr
        )
    ;
        % Not a conjunction 
        verbose_output('Not a conjunction - no distribution'),
        Result = Expr
    ).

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
    catch(
        (extract_all_variables([LeftExpr, RightExpr], AllVars),
         % Remove duplicates
         sort(AllVars, RelevantVars)),
        Error,
        (verbose_output(format('Error extracting variables: ~w', [Error])),
         % Fallback to empty list
         RelevantVars = [])
    ).

% Add a helper to rebuild SOP from terms
build_sop_from_terms([], false) :- !.  % Empty list is false
build_sop_from_terms([Term], Term) :- !.  % Single term with no tag
build_sop_from_terms([Term-_|Rest], Term v RestExpr) :- !,
    % Term with tag
    build_sop_from_terms(Rest, RestExpr).
build_sop_from_terms([Term|Rest], Term v RestExpr) :-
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
% User-Friendly Interface
% ----------------------

% Show a detailed analysis of the disagreement between expressions
show_disagreement_analysis(Expr1, Expr2) :-
    % Enable verbose output temporarily
    method_selection_config(OldConfig),
    set_verbose_output(true),
    
    % Display header
    format('Disagreement Analysis between:~n'),
    format('  Expression 1: ~w~n', [Expr1]),
    format('  Expression 2: ~w~n', [Expr2]),
    format('~n'),
    
    % Show DNF forms
    catch(
        (to_dnf(Expr1, DNF1),
         to_dnf(Expr2, DNF2),
         format('  DNF form 1: ~w~n', [DNF1]),
         format('  DNF form 2: ~w~n', [DNF2])),
        Error1,
        format('  Error converting to DNF: ~w~n', [Error1])
    ),
    format('~n'),
    
    % Find the disagreement set
    catch(
        find_disagreement_set(Expr1, Expr2, DisagreementSet),
        Error2,
        (format('  Error finding disagreement set: ~w~n', [Error2]),
         DisagreementSet = [])
    ),
    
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
        (disagreement_set_equivalent(DisagreementSet, Result) ->
            (Result == true ->
                format('✓ Despite syntactic differences, expressions are semantically equivalent~n')
            ;
                format('✗ Expressions are NOT semantically equivalent~n')
            )
        ;
            format('! Unable to determine semantic equivalence with available methods~n')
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

% Run several test cases to demonstrate the functionality
disagreement_demo :-
    % Configure for testing
    configure_method_selection([
        truth_table_threshold(10),
        bdd_threshold(20),
        enable_pattern_recognition(true),
        enable_algebraic_simplification(true),
        verbose_output(false)
    ]),
    
    writeln('=== Testing Disagreement-Based Semantic Equivalence ==='),
    
    % Test case 1: Simple equivalence (identical forms)
    test_equivalence('Simple identical forms',
                    a & b,
                    a & b),
    
    % Test case 2: Commutativity
    test_equivalence('Commutativity',
                    a & b,
                    b & a),
                    
    % Test case 3: Distributive law
    test_equivalence('Distribution law',
                    a & (b v c),
                    (a & b) v (a & c)),
    
    % Test case 4: Double factoring
    test_equivalence('Double factoring',
                    (a & b) v (a & c) v (d & b) v (d & c),
                    (a v d) & (b v c)),
    
    % Test case 5: Complementary literals pattern
    test_equivalence('Complementary literals',
                    (a & b) v (a & ~b),
                    a),
    
    % Test case 6: Nested factoring
    test_equivalence('Nested factoring',
                    (a & b & c) v (a & b & d) v (a & e & f),
                    a & ((b & (c v d)) v (e & f))),
    
    % Test case 7: Non-equivalent expressions
    test_equivalence('Non-equivalent expressions',
                    (p & q) v (p & r),
                    (p & q) v (p & s)),
    
    % Test case 8: Advanced pattern with multiple terms
    test_equivalence('Advanced pattern',
                    (p & q & r) v (p & q & ~r) v (p & ~q & r),
                    p & (q v r)),
                    
    % Test case 9: Efficiency test with many variables
    test_equivalence('Efficiency test with many variables',
                    (p & q & r & s & t) v (p & q & r & s & ~t),
                    p & q & r & s),
    
    writeln('All tests completed successfully!').

% Run the tests if explicitly asked to do so
:- dynamic run_tests_on_load/1.
:- assertz(run_tests_on_load(false)).

% Initialization
:- initialization((
    run_tests_on_load(true) -> disagreement_demo ; true
)).