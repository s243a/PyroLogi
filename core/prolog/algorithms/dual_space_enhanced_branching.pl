% dual_space_enhanced_branching.pl - Enhanced branching with dual space exploration
% Author: Assistant  
% Date: January 2025
%
% This extends enhanced_branching_hill_climb.pl to work in dual space:
% 1. Convert SOP to POS by taking complement  
% 2. Apply enhanced branching to minimize in POS space
% 3. Convert back to SOP by taking complement again
%
% This helps with expressions where optimal form is POS rather than SOP.

:- encoding(utf8).

:- module(dual_space_enhanced_branching, [
    climb_hill_dual_space/6,
    climb_hill_dual_space/7,
    test_dual_space_approach/0,
    test_case_6_dual_space/0,
    complement_expression/2,
    expand_to_sop_form/2,
    expansion_config/1,
    disable_dual_space_tracing/0,
    enable_dual_space_tracing/0,
    disable_dual_space_tracing/0,
    dual_trace/1
]).

% Import the new espresso expansion module
:- catch(use_module('rules/espresso_expansion', [
    expand_with_cube_control/2,
    expand_with_cube_control/3,
    expr_to_cubes/2
]), _, true).

% Import required modules
:- use_module('enhanced_branching_hill_climb', [
    climb_hill_branching_enhanced/6,
    climb_hill_branching_enhanced/7
]).
:- use_module('../boolean_operators').
:- use_module('../utils/cycle_detection', [
    init_cycle_detection/1,
    cleanup_run/1,
    expr_size/2
]).

% Import boolean logic for simplification
:- use_module('../boolean_logic', [simplify/2]).

% Import boolean expansion for SOP conversion
:- use_module('rules/boolean_expansion', [
    distribute_and_over_or/3,
    extract_all_or_terms/2
]).

% Import boolean absorption for size control
:- catch(use_module('rules/boolean_absorption', [
    apply_absorption/2,
    extract_or_terms/2,
    rebuild_sop/2
]), _, true).

% Import Espresso for large expression handling
:- catch(use_module('espresso_prolog', [minimize/2]), _, true).

% Configuration for expansion limits
:- dynamic expansion_config/1.
:- assertz(expansion_config([
    max_expansion_size(100),     
    max_expansion_terms(50),     
    enable_absorption_during_expansion(true),
    espresso_fallback_threshold(80),
    trace_expansion_steps(false),
    use_cube_expansion(true),    % NEW: Enable cube-based expansion
    cube_expansion_threshold(30) % NEW: Use cube expansion for expressions > this size
])).

% Configure expansion behavior
configure_expansion(Config) :-
    retractall(expansion_config(_)),
    assertz(expansion_config(Config)).

configure_dual_space_expansion :-
    configure_expansion([
        max_expansion_size(200),
        max_expansion_terms(100),
        enable_absorption_during_expansion(true),
        espresso_fallback_threshold(150),
        trace_expansion_steps(false),
        use_cube_expansion(true),
        cube_expansion_threshold(30)  % Only use cube expansion for larger expressions
    ]).



% Dynamic predicate for tracing
:- dynamic dual_space_tracing/1.
:- assertz(dual_space_tracing(false)).

% Test predicate to check if cube expansion is available
check_cube_expansion_available :-
    (current_predicate(espresso_expansion:expand_with_cube_control/2) ->
        writeln('✓ Cube expansion module is loaded')
    ;
        writeln('✗ Cube expansion module is NOT loaded')
    ).

safe_expand_with_cubes(Expr, Expanded) :-
    % Check if the module is loaded
    (current_predicate(espresso_expansion:expand_with_cube_control/2) ->
        catch(
            espresso_expansion:expand_with_cube_control(Expr, Expanded),
            Error,
            (format('Cube expansion failed: ~w~n', [Error]),
             Expanded = Expr)  % Return original on error
        )
    ;
        % Module not loaded, return original
        dual_trace('Cube expansion module not available'),
        Expanded = Expr
    ).

% Enable/disable tracing
enable_dual_space_tracing :-
    retractall(dual_space_tracing(_)),
    assertz(dual_space_tracing(true)),
    writeln('Dual space tracing enabled').

disable_dual_space_tracing :-
    retractall(dual_space_tracing(_)),
    assertz(dual_space_tracing(false)),
    writeln('Dual space tracing disabled').

% Trace helper
dual_trace(Message) :-
    dual_space_tracing(true),
    format('[DUAL] ~w~n', [Message]).

dual_trace(Format, Args) :-
    dual_space_tracing(true),
    format('[DUAL] ', []),
    format(Format, Args),
    nl.

% ----------------------
% Dual Space Transformation
% ----------------------

% Convert expression to its dual space (complement) using enhanced branching
to_dual_space(Expr, DualExpr) :-
    dual_trace('Converting to dual space: ~w', [Expr]),
    expr_size(Expr, OrigSize),
    dual_trace('Original size: ~w', [OrigSize]),
    
    % Step 1: Take complement
    complement_expression(Expr, Complemented),
    expr_size(Complemented, CompSize),
    dual_trace('After complement: ~w (size: ~w)', [Complemented, CompSize]),
    
    % Step 2: Expand to SOP form using new expand_to_sop_form
    expand_to_sop_form(Complemented, Expanded),
    expr_size(Expanded, ExpSize),
    dual_trace('After SOP expansion: ~w (size: ~w)', [Expanded, ExpSize]),
    
    % Step 3: Simplify using enhanced branching
    simplify_with_enhanced_branching(Expanded, DualExpr),
    expr_size(DualExpr, FinalSize),
    dual_trace('Final dual space result: ~w (size: ~w)', [DualExpr, FinalSize]).

% Convert back from dual space using enhanced branching
from_dual_space(DualExpr, OriginalSpace) :-
    dual_trace('Converting from dual space: ~w', [DualExpr]),
    expr_size(DualExpr, DualSize),
    dual_trace('Dual space size: ~w', [DualSize]),
    
    % Step 1: Take complement to get back to original space
    complement_expression(DualExpr, Complemented),
    expr_size(Complemented, CompSize),
    dual_trace('After complement: ~w (size: ~w)', [Complemented, CompSize]),
    
    % Step 2: The result might be in POS form, which is what we want
    % But we may need to simplify it
    simplify_with_enhanced_branching(Complemented, OriginalSpace),
    expr_size(OriginalSpace, FinalSize),
    dual_trace('Final result: ~w (size: ~w)', [OriginalSpace, FinalSize]).

% Expand expression to Sum-of-Products form with size control and absorption
expand_to_sop_form(Expr, Expanded) :-
    dual_trace('Expanding to SOP form: ~w', [Expr]),
    expr_size(Expr, InitialSize),
    dual_trace('Initial size: ~w', [InitialSize]),
    
    % Analyze expression structure
    analyze_expression_structure(Expr, Structure),
    dual_trace('Expression structure: ~w', [Structure]),
    
    % Get configuration
    expansion_config(Config),
    
    % Choose expansion method based on structure and size
    choose_expansion_method(Structure, InitialSize, Config, Method),
    dual_trace('Chosen method: ~w', [Method]),
    
    % Apply the chosen method
    apply_expansion_method(Method, Expr, Expanded, Config),
    dual_trace('Expanded: ~w', [Expanded]).

% Analyze expression structure to determine best expansion approach
analyze_expression_structure(Expr, Structure) :-
    % Count different types of operations
    count_operations(Expr, AndCount, OrCount, NotCount),
    
    % Check if it's already in CNF (Product of Sums)
    (is_cnf_form(Expr) ->
        CNF = true
    ;
        CNF = false
    ),
    
    % Check if it's already in DNF (Sum of Products)
    (is_dnf_form(Expr) ->
        DNF = true
    ;
        DNF = false
    ),
    
    % Determine structure
    Structure = structure(
        and_count(AndCount),
        or_count(OrCount),
        not_count(NotCount),
        is_cnf(CNF),
        is_dnf(DNF)
    ).
% Count operations in expression
count_operations(Expr, AndCount, OrCount, NotCount) :-
    count_ops_recursive(Expr, 0, 0, 0, AndCount, OrCount, NotCount).

count_ops_recursive(Expr, A, O, N, A, O, N) :-
    atomic(Expr), !.
count_ops_recursive(~X, A, O, N, AFinal, OFinal, NFinal) :- !,
    N1 is N + 1,
    count_ops_recursive(X, A, O, N1, AFinal, OFinal, NFinal).
count_ops_recursive(X & Y, A, O, N, AFinal, OFinal, NFinal) :- !,
    A1 is A + 1,
    count_ops_recursive(X, A1, O, N, A2, O2, N2),
    count_ops_recursive(Y, A2, O2, N2, AFinal, OFinal, NFinal).
count_ops_recursive(X v Y, A, O, N, AFinal, OFinal, NFinal) :- !,
    O1 is O + 1,
    count_ops_recursive(X, A, O1, N, A2, O2, N2),
    count_ops_recursive(Y, A2, O2, N2, AFinal, OFinal, NFinal).
count_ops_recursive(_, A, O, N, A, O, N).    

% Check if expression is in CNF (Product of Sums)
is_cnf_form(Expr) :-
    % CNF: top level is AND, each term is OR or literal
    (Expr = (_ & _) ->
        extract_and_terms(Expr, Terms),
        forall(member(Term, Terms), is_cnf_term(Term))
    ;
        is_cnf_term(Expr)
    ).

is_cnf_term(Term) :-
    % A CNF term is either a literal or an OR of literals
    (atomic(Term) ; Term = ~(_)) -> true ;
    (Term = (_ v _) ->
        extract_or_terms(Term, OrTerms),
        forall(member(OrTerm, OrTerms), (atomic(OrTerm) ; OrTerm = ~(_)))
    ;
        false
    ).

% Check if expression is in DNF (Sum of Products)
is_dnf_form(Expr) :-
    % DNF: top level is OR, each term is AND or literal
    (Expr = (_ v _) ->
        extract_or_terms(Expr, Terms),
        forall(member(Term, Terms), is_dnf_term(Term))
    ;
        is_dnf_term(Expr)
    ).

is_dnf_term(Term) :-
    % A DNF term is either a literal or an AND of literals
    (atomic(Term) ; Term = ~(_)) -> true ;
    (Term = (_ & _) ->
        extract_and_terms(Term, AndTerms),
        forall(member(AndTerm, AndTerms), (atomic(AndTerm) ; AndTerm = ~(_)))
    ;
        false
    ).

% Extract AND terms
extract_and_terms(X & Y, Terms) :- !,
    extract_and_terms(X, XTerms),
    extract_and_terms(Y, YTerms),
    append(XTerms, YTerms, Terms).
extract_and_terms(Term, [Term]).

% Extract OR terms
extract_or_terms(X v Y, Terms) :- !,
    extract_or_terms(X, XTerms),
    extract_or_terms(Y, YTerms),
    append(XTerms, YTerms, Terms).
extract_or_terms(Term, [Term]).

% Choose expansion method based on structure and size
choose_expansion_method(Structure, Size, Config, Method) :-
    Structure = structure(
        and_count(AndCount),
        or_count(OrCount),
        not_count(_NotCount),
        is_cnf(CNF),
        is_dnf(DNF)
    ),
    
    memberchk(espresso_fallback_threshold(EspressoThreshold), Config),
    memberchk(use_cube_expansion(UseCube), Config),
    memberchk(cube_expansion_threshold(CubeThreshold), Config),
    
    % Decision logic
    (Size > EspressoThreshold ->
        Method = espresso
    ; DNF = true ->
        Method = none  % Already in DNF
    ; CNF = true, AndCount > OrCount ->
        % Expression is in CNF with many AND terms
        % Cube expansion might create explosion
        Method = controlled_distribution
    ; UseCube = true, Size > CubeThreshold, OrCount < 10 ->
        Method = cube_expansion
    ;
        Method = controlled_distribution
    ).

% Apply the chosen expansion method
apply_expansion_method(none, Expr, Expr, _) :- !,
    dual_trace('Expression already in SOP form').

apply_expansion_method(espresso, Expr, Expanded, _) :- !,
    dual_trace('Using Espresso for large expression'),
    use_espresso_for_expansion(Expr, Expanded).

apply_expansion_method(cube_expansion, Expr, Expanded, _) :- !,
    dual_trace('Using cube expansion'),
    dual_trace('Expr: ~w', Expr),
    catch(
        espresso_expansion:expand_with_cube_control(Expr, Expanded),
        Error,
        (dual_trace('Cube expansion error: ~w', [Error]),
         expand_with_absorption_control(Expr, Expanded))
    ).

apply_expansion_method(controlled_distribution, Expr, Expanded, _) :- !,
    dual_trace('Using controlled distribution'),
    expand_with_absorption_control(Expr, Expanded).

% Special handling for complement of SOP expressions
expand_complement_of_sop(Expr, Expanded) :-
    % For expressions like (~a v ~b v ~c)&(~a v ~b v ~d)&...
    % which are complements of SOP, we might want to:
    % 1. Recognize the pattern
    % 2. Apply factoring to reduce before expansion
    % 3. Use a more efficient expansion strategy
    
    dual_trace('Detected complement of SOP pattern'),
    
    % Try to factor common terms first
    factor_cnf_expression(Expr, Factored),
    
    % Then expand with size control
    expand_with_strict_size_control(Factored, Expanded).

% Factor CNF expression to reduce size before expansion
factor_cnf_expression(Expr, Factored) :-
    % Extract AND terms
    extract_and_terms(Expr, Terms),
    
    % Find common literals across terms
    find_common_literals_in_terms(Terms, CommonLiterals),
    
    (CommonLiterals \= [] ->
        % Factor out common literals
        factor_out_literals(Terms, CommonLiterals, FactoredTerms),
        rebuild_factored_expression(CommonLiterals, FactoredTerms, Factored)
    ;
        Factored = Expr
    ).

% Find literals that appear in all terms
find_common_literals_in_terms([FirstTerm|RestTerms], CommonLiterals) :-
    extract_or_terms(FirstTerm, FirstLiterals),
    find_intersection_of_all(RestTerms, FirstLiterals, CommonLiterals).

find_intersection_of_all([], Current, Current).
find_intersection_of_all([Term|Rest], Current, Final) :-
    extract_or_terms(Term, TermLiterals),
    intersection(Current, TermLiterals, NewCurrent),
    find_intersection_of_all(Rest, NewCurrent, Final).

% Factor out common literals from terms
factor_out_literals([], _, []).
factor_out_literals([Term|Rest], CommonLits, [Factored|RestFactored]) :-
    extract_or_terms(Term, TermLits),
    subtract(TermLits, CommonLits, RemainingLits),
    (RemainingLits = [] ->
        Factored = true
    ;
        build_or_term(RemainingLits, Factored)
    ),
    factor_out_literals(Rest, CommonLits, RestFactored).

build_or_term([], false) :- !.
build_or_term([Lit], Lit) :- !.
build_or_term([Lit|Rest], Lit v RestTerm) :-
    build_or_term(Rest, RestTerm).

% Rebuild factored expression
rebuild_factored_expression(CommonLiterals, FactoredTerms, Result) :-
    build_or_term(CommonLiterals, CommonOr),
    build_and_term(FactoredTerms, FactoredAnd),
    (CommonOr = false ->
        Result = FactoredAnd
    ; FactoredAnd = true ->
        Result = CommonOr
    ;
        Result = CommonOr v FactoredAnd
    ).

build_and_term([], true) :- !.
build_and_term([Term], Term) :- !.
build_and_term([Term|Rest], Term & RestTerm) :-
    build_and_term(Rest, RestTerm).

% Expand with strict size control
expand_with_strict_size_control(Expr, Expanded) :-
    expr_size(Expr, OrigSize),
    MaxAllowedSize is OrigSize * 3,  % Allow at most 3x growth
    
    catch(
        (expand_with_absorption_control(Expr, TempExpanded),
         expr_size(TempExpanded, TempSize),
         (TempSize =< MaxAllowedSize ->
             Expanded = TempExpanded
         ;
             % Too large, return original
             dual_trace('Expansion too large (~w), keeping original', [TempSize]),
             Expanded = Expr
         )),
        _,
        Expanded = Expr
    ).
    
% Apply cube expansion method (renamed to avoid confusion)
apply_cube_expansion_method(Expr, Expanded, Config) :-
    dual_trace('Applying cube-based expansion method'),
    
    % Create cube expansion configuration
    CubeConfig = [
        max_cube_count(100),
        max_total_literals(500),
        growth_control_threshold(50),
        expansion_strategy(full),
        trace_operations(false)
    ],
    
    % Try cube expansion with error handling
    catch(
        (espresso_expansion:expand_with_cube_control(Expr, TempExpanded, CubeConfig),
         
         % Check if expansion was successful and reasonable
         expr_size(TempExpanded, ExpandedSize),
         expr_size(Expr, OrigSize),
         GrowthRatio is ExpandedSize / OrigSize,
         
         dual_trace('Cube expansion result: size ~w -> ~w (ratio: ~2f)', 
                    [OrigSize, ExpandedSize, GrowthRatio]),
         
         % Check size limits
         memberchk(max_expansion_size(MaxSize), Config),
         (ExpandedSize =< MaxSize ->
             dual_trace('Cube expansion accepted'),
             Expanded = TempExpanded
         ; GrowthRatio > 10.0 ->
             dual_trace('Cube expansion grew too much, using Espresso fallback'),
             use_espresso_for_expansion(Expr, Expanded)
         ;
             dual_trace('Cube expansion too large, applying absorption'),
             apply_absorption_if_enabled(true, TempExpanded, Expanded)
         )),
        Error,
        (dual_trace('Cube expansion error: ~w, falling back', [Error]),
         % Fall back to original method
         expand_with_absorption_control(Expr, Expanded))
    ).

use_cube_expansion(Expr, Expanded, Config) :-
    dual_trace('Applying cube-based expansion'),
    
    % Create cube expansion configuration
    CubeConfig = [
        max_cube_count(100),
        max_total_literals(500),
        growth_control_threshold(50),
        expansion_strategy(full),
        trace_operations(false)
    ],
    
    % Try cube expansion with error handling
    catch(
        (expand_with_cube_control(Expr, TempExpanded, CubeConfig),
         
         % Check if expansion was successful and reasonable
         expr_size(TempExpanded, ExpandedSize),
         expr_size(Expr, OrigSize),
         GrowthRatio is ExpandedSize / OrigSize,
         
         dual_trace('Cube expansion result: size ~w -> ~w (ratio: ~2f)', [OrigSize, ExpandedSize, GrowthRatio]),
         
         % Accept if growth is reasonable
         memberchk(max_expansion_size(MaxSize), Config),
         (ExpandedSize =< MaxSize ->
             dual_trace('Cube expansion accepted'),
             Expanded = TempExpanded
         ;
             dual_trace('Cube expansion too large, applying absorption'),
             apply_absorption_if_enabled(true, TempExpanded, Expanded)
         )),
        Error,
        (dual_trace('Cube expansion error: ~w, falling back', [Error]),
         expand_with_absorption_control(Expr, Expanded))
    ).

% Use Espresso for large expression handling
use_espresso_for_expansion(Expr, Expanded) :-
    (current_predicate(espresso_prolog:minimize/2) ->
        dual_trace('Applying Espresso to large expression'),
        catch(
            espresso_prolog:minimize(Expr, Expanded),
            Error,
            (dual_trace('Espresso error: ~w, using basic fallback', [Error]),
             Expanded = Expr)
        ),
        expr_size(Expanded, FinalSize),
        dual_trace('Espresso result size: ~w', [FinalSize])
    ;
        dual_trace('Espresso not available, using expression as-is'),
        Expanded = Expr
    ).

% Expand with absorption control to prevent explosion
expand_with_absorption_control(Expr, Expanded) :-
    dual_trace('Starting controlled expansion with absorption'),
    
    % Try expansion with size monitoring
    expansion_config(Config),
    memberchk(max_expansion_size(MaxSize), Config),
    memberchk(max_expansion_terms(MaxTerms), Config),
    memberchk(enable_absorption_during_expansion(EnableAbsorption), Config),
    
    expand_with_limits(Expr, MaxSize, MaxTerms, EnableAbsorption, Expanded).

% Expand with explicit size and term limits
expand_with_limits(Expr, MaxSize, MaxTerms, EnableAbsorption, Expanded) :-
    dual_trace('Expanding with limits: max_size=~w, max_terms=~w, absorption=~w', 
               [MaxSize, MaxTerms, EnableAbsorption]),
    
    % Try basic expansion first
    expand_recursively_controlled(Expr, Intermediate),
    
    expr_size(Intermediate, IntermediateSize),
    dual_trace('After expansion: size ~w', [IntermediateSize]),
    
    % Check if we exceeded limits
    (IntermediateSize > MaxSize ->
        dual_trace('Size limit exceeded (~w > ~w), trying absorption', [IntermediateSize, MaxSize]),
        apply_absorption_if_enabled(EnableAbsorption, Intermediate, PostAbsorption),
        
        expr_size(PostAbsorption, PostAbsorptionSize),
        dual_trace('After absorption: size ~w', [PostAbsorptionSize]),
        
        % If still too large, fall back to Espresso or original
        (PostAbsorptionSize > MaxSize ->
            dual_trace('Still too large after absorption, checking Espresso'),
            (current_predicate(espresso_prolog:minimize/2) ->
                dual_trace('Using Espresso as final fallback'),
                catch(
                    espresso_prolog:minimize(Intermediate, Expanded),
                    _,
                    Expanded = Expr  % Ultimate fallback: original expression
                )
            ;
                dual_trace('No Espresso available, using original expression'),
                Expanded = Expr
            )
        ;
            Expanded = PostAbsorption
        )
    ;
        % Size is acceptable, maybe apply absorption anyway for optimization
        apply_absorption_if_enabled(EnableAbsorption, Intermediate, Expanded)
    ).

% Apply absorption if enabled
apply_absorption_if_enabled(false, Expr, Expr) :-
    dual_trace('Absorption disabled, skipping').

apply_absorption_if_enabled(true, Expr, Absorbed) :-
    dual_trace('Applying absorption to control size'),
    (current_predicate(boolean_absorption:extract_or_terms/2) ->
        catch(
            (boolean_absorption:extract_or_terms(Expr, Terms),
             length(Terms, TermCount),
             dual_trace('Found ~w terms for absorption', [TermCount]),
             boolean_absorption:apply_absorption(Terms, AbsorbedTerms),
             boolean_absorption:rebuild_sop(AbsorbedTerms, Absorbed),
             expr_size(Absorbed, AbsorbedSize),
             dual_trace('After absorption: ~w terms, size ~w', [length(AbsorbedTerms), AbsorbedSize])),
            Error,
            (dual_trace('Absorption error: ~w', [Error]), Absorbed = Expr)
        )
    ;
        dual_trace('Absorption module not available'),
        Absorbed = Expr
    ).

% Controlled recursive expansion that monitors size
expand_recursively_controlled(Expr, Expanded) :-
    expansion_config(Config),
    memberchk(max_expansion_size(MaxSize), Config),
    
    expand_with_size_check(Expr, MaxSize, Expanded).

% Expand while checking size at each step
expand_with_size_check(Expr, MaxSize, Expanded) :-
    % Base cases
    (atomic(Expr) ; Expr = ~(_), atomic(_)) ->
        Expanded = Expr, !
    ;
    Expr = true ->
        Expanded = true, !
    ;
    Expr = false ->
        Expanded = false, !
    ;
    % Check current size before expanding
    expr_size(Expr, CurrentSize),
    (CurrentSize > MaxSize ->
        dual_trace('Size limit reached during expansion (~w > ~w), stopping', [CurrentSize, MaxSize]),
        Expanded = Expr, !
    ;
        % Continue expansion
        expand_step_controlled(Expr, MaxSize, Expanded)
    ).

% Single expansion step with size control
expand_step_controlled(Expr, MaxSize, Expanded) :-
    % AND expression - try to distribute
    Expr = (Left & Right) ->
        expand_with_size_check(Left, MaxSize, LeftExp),
        expand_with_size_check(Right, MaxSize, RightExp),
        
        % Check size before distribution
        expr_size((LeftExp & RightExp), PreDistSize),
        (PreDistSize > MaxSize ->
            dual_trace('Pre-distribution size too large (~w), skipping distribution', [PreDistSize]),
            Expanded = (LeftExp & RightExp)
        ;
            % Try distribution
            dual_trace('Attempting distribution: (~w) & (~w)', [LeftExp, RightExp]),
            attempt_safe_distribution(LeftExp, RightExp, MaxSize, Expanded)
        ), !
    ;
    % OR expression - expand each side
    Expr = (Left v Right) ->
        expand_with_size_check(Left, MaxSize, LeftExp),
        expand_with_size_check(Right, MaxSize, RightExp),
        Expanded = (LeftExp v RightExp), !
    ;
    % Negation
    Expr = ~SubExpr ->
        expand_with_size_check(SubExpr, MaxSize, SubExp),
        Expanded = ~SubExp, !
    ;
    % Default case
    Expanded = Expr.

% Attempt distribution but abort if result would be too large
attempt_safe_distribution(Left, Right, MaxSize, Result) :-
    % Estimate the size after distribution
    estimate_distribution_size(Left, Right, EstimatedSize),
    dual_trace('Estimated distribution size: ~w (limit: ~w)', [EstimatedSize, MaxSize]),
    
    (EstimatedSize > MaxSize ->
        dual_trace('Distribution would exceed size limit, keeping as conjunction'),
        Result = (Left & Right)
    ;
        % Try the distribution
        (current_predicate(boolean_expansion:distribute_and_over_or/3) ->
            catch(
                (boolean_expansion:distribute_and_over_or(Left, Right, DistResult),
                 expr_size(DistResult, ActualSize),
                 dual_trace('Actual distribution size: ~w', [ActualSize]),
                 (ActualSize > MaxSize ->
                     dual_trace('Distribution exceeded limit, reverting'),
                     Result = (Left & Right)
                 ;
                     Result = DistResult
                 )),
                Error,
                (dual_trace('Distribution error: ~w', [Error]),
                 Result = (Left & Right))
            )
        ;
            dual_trace('Distribution module not available'),
            Result = (Left & Right)
        )
    ).

% Estimate the size that distribution would produce
estimate_distribution_size(Left, Right, EstimatedSize) :-
    % Count OR terms in each side
    count_or_terms(Left, LeftTerms),
    count_or_terms(Right, RightTerms),
    
    % Distribution creates LeftTerms * RightTerms terms
    EstimatedTerms is LeftTerms * RightTerms,
    
    % Rough size estimate (each term might have multiple literals)
    expr_size(Left, LeftSize),
    expr_size(Right, RightSize),
    AvgTermSize is (LeftSize + RightSize) / 2,
    
    EstimatedSize is EstimatedTerms * AvgTermSize.

% Count OR terms in an expression
count_or_terms(Expr, Count) :-
    (Expr = (_ v _) ->
        (current_predicate(boolean_absorption:extract_or_terms/2) ->
            boolean_absorption:extract_or_terms(Expr, Terms),
            length(Terms, Count)
        ;
            % Fallback counting
            count_or_terms_simple(Expr, Count)
        )
    ;
        Count = 1  % Single term
    ).

% Simple OR term counting fallback
count_or_terms_simple(X v Y, Count) :- !,
    count_or_terms_simple(X, XCount),
    count_or_terms_simple(Y, YCount),
    Count is XCount + YCount.
count_or_terms_simple(_, 1).

% Simplify using enhanced branching if complex enough, otherwise use basic simplify
simplify_with_enhanced_branching(Expr, Simplified) :-
    expr_size(Expr, Size),
    (Size > 15 ->  % Use enhanced branching for complex expressions
        get_time(RunID),
        init_cycle_detection(RunID),
        Config = [
            max_branches(8),
            max_depth(4),
            diversity_threshold(1)
        ],
        catch(
            climb_hill_branching_enhanced(Expr, Simplified, 1, 10, Expr, RunID, Config),
            Error,
            (format('Enhanced branching error in dual space: ~w~n', [Error]), 
             simplify(Expr, Simplified))
        ),
        cleanup_run(RunID)
    ;
        % Use basic simplify for simple expressions
        simplify(Expr, Simplified)
    ).

% Complement an expression using De Morgan's laws
complement_expression(Expr, Complement) :-
    apply_complement(Expr, Complement).

% Apply complement recursively using De Morgan's laws
apply_complement(true, false) :- !.
apply_complement(false, true) :- !.

% Atomic variable: ~A
apply_complement(Var, ~Var) :- 
    atomic(Var), !.

% Double negation: ~~A = A  
apply_complement(~Var, Var) :- 
    atomic(Var), !.

% Complex negation: ~(~Expr) = Expr
apply_complement(~Expr, Complement) :- 
    apply_complement(Expr, Complement), !.

% De Morgan's law: ~(A & B) = ~A v ~B
apply_complement(A & B, ComplA v ComplB) :- !,
    apply_complement(A, ComplA),
    apply_complement(B, ComplB).

% De Morgan's law: ~(A v B) = ~A & ~B  
apply_complement(A v B, ComplA & ComplB) :- !,
    apply_complement(A, ComplA),
    apply_complement(B, ComplB).

% Handle implication: ~(A ==> B) = ~(~A v B) = A & ~B
apply_complement(A ==> B, ComplA & ComplB) :- !,
    apply_complement(~A, ComplA),  % ~(~A) = A
    apply_complement(B, ComplB).

% Handle equivalence: ~(A <=> B) = (A & ~B) v (~A & B)
apply_complement(A <=> B, (A & ComplB) v (ComplA & B)) :- !,
    apply_complement(A, ComplA),
    apply_complement(B, ComplB).

% Unicode operators
apply_complement(A ∧ B, ComplA ∨ ComplB) :- !,
    apply_complement(A, ComplA),
    apply_complement(B, ComplB).

apply_complement(A ∨ B, ComplA ∧ ComplB) :- !,
    apply_complement(A, ComplA),  
    apply_complement(B, ComplB).

apply_complement(¬Expr, Complement) :- !,
    apply_complement(Expr, Complement).

% Default case for complex expressions
apply_complement(Expr, ~Expr).

% ----------------------
% Dual Space Enhanced Branching
% ----------------------

% Original interface (backward compatibility)
climb_hill_dual_space(Expr, Result, Iter, MaxIter, BestSoFar, RunID) :-
    DefaultConfig = [
        try_dual_space(true),
        dual_space_threshold(30),  % Try dual space if expression size > 30
        compare_both_spaces(true), % Compare both SOP and POS results
        max_branches(12),
        max_depth(6),
        diversity_threshold(1)
    ],
    climb_hill_dual_space(Expr, Result, Iter, MaxIter, BestSoFar, RunID, DefaultConfig).

% Enhanced interface with dual space exploration
climb_hill_dual_space(Expr, Result, Iter, MaxIter, BestSoFar, RunID, Config) :-
    format('Starting dual space enhanced branching...~n'),
    expr_size(Expr, OriginalSize),
    format('Original expression size: ~w~n', [OriginalSize]),
    
    % Check if we should try dual space
    (should_try_dual_space(Expr, Config) ->
        format('Trying dual space approach...~n'),
        explore_both_spaces(Expr, Result, Iter, MaxIter, BestSoFar, RunID, Config)
    ;
        format('Using standard enhanced branching...~n'),
        climb_hill_branching_enhanced(Expr, Result, Iter, MaxIter, BestSoFar, RunID, Config)
    ).

% Determine if dual space exploration is warranted
should_try_dual_space(Expr, Config) :-
    % Get threshold from config
    (memberchk(dual_space_threshold(Threshold), Config) -> 
        true 
    ; 
        Threshold = 30
    ),
    
    % Check if dual space exploration is enabled
    memberchk(try_dual_space(true), Config),
    
    % Check if expression is complex enough to benefit
    expr_size(Expr, Size),
    Size > Threshold.

% Explore both standard and dual space, return the better result
explore_both_spaces(Expr, BestResult, Iter, MaxIter, BestSoFar, RunID, Config) :-
    % Standard space exploration
    format('  Exploring standard space (SOP)...~n'),
    get_time(StandardRunID),
    init_cycle_detection(StandardRunID),
    catch(
        climb_hill_branching_enhanced(Expr, StandardResult, Iter, MaxIter, BestSoFar, StandardRunID, Config),
        StandardError,
        (format('  Standard space error: ~w~n', [StandardError]), StandardResult = Expr)
    ),
    cleanup_run(StandardRunID),
    
    expr_size(StandardResult, StandardSize),
    format('  Standard result size: ~w~n', [StandardSize]),
    
    % Dual space exploration  
    format('  Exploring dual space (POS)...~n'),
    get_time(DualRunID),
    init_cycle_detection(DualRunID),
    catch(
        explore_dual_space(Expr, DualResult, Iter, MaxIter, BestSoFar, DualRunID, Config),
        DualError,
        (format('  Dual space error: ~w~n', [DualError]), DualResult = Expr)
    ),
    cleanup_run(DualRunID),
    
    expr_size(DualResult, DualSize),
    format('  Dual result size: ~w~n', [DualSize]),
    
    % Choose the better result
    (DualSize < StandardSize ->
        format('  ✓ Dual space approach is better: ~w vs ~w~n', [DualSize, StandardSize]),
        BestResult = DualResult
    ; StandardSize < DualSize ->
        format('  ✓ Standard approach is better: ~w vs ~w~n', [StandardSize, DualSize]),
        BestResult = StandardResult
    ;
        format('  = Both approaches achieved same size: ~w~n', [StandardSize]),
        BestResult = StandardResult  % Prefer standard if equal
    ).

% Explore in dual space
explore_dual_space(Expr, Result, Iter, MaxIter, BestSoFar, RunID, Config) :-
    % Step 1: Convert to dual space
    format('    Converting to dual space...~n'),
    to_dual_space(Expr, DualSpaceExpr),
    expr_size(DualSpaceExpr, DualSpaceSize),
    format('    Dual space expression size: ~w~n', [DualSpaceSize]),
    
    % Step 2: Apply enhanced branching in dual space
    format('    Applying enhanced branching in dual space...~n'),
    to_dual_space(BestSoFar, DualBestSoFar),
    climb_hill_branching_enhanced(DualSpaceExpr, DualResult, Iter, MaxIter, DualBestSoFar, RunID, Config),
    
    expr_size(DualResult, DualResultSize),
    format('    Dual space result size: ~w~n', [DualResultSize]),
    
    % Step 3: Convert back to original space
    format('    Converting back to original space...~n'),
    from_dual_space(DualResult, Result),
    expr_size(Result, FinalSize),
    format('    Final result size: ~w~n', [FinalSize]).

% ----------------------
% Testing Functions
% ----------------------

% Test the dual space approach on Case 6 with full tracing
test_case_6_dual_space :-
    writeln('=== Testing Case 6 with Dual Space Approach (WITH TRACING) ==='),
    writeln(''),
    
    % Enable tracing
    enable_dual_space_tracing,
    
    % Case 6: The challenging expression
    Expr = (a&b&c v a&b&d v a&b&e v a&c&d v a&c&e v a&d&e v b&c&d v b&c&e v b&d&e),
    Expected = (a v b)&(a v c)&(a v d)&(a v e)&(b v c)&(b v d)&(c v d),
    
    format('Original expression: ~w~n', [Expr]),
    format('Expected result: ~w~n', [Expected]),
    
    expr_size(Expr, OrigSize),
    expr_size(Expected, ExpectedSize),
    format('Original size: ~w, Expected size: ~w~n', [OrigSize, ExpectedSize]),
    writeln(''),
    
    writeln('=== STEP-BY-STEP DUAL SPACE TRANSFORMATION ==='),
    
    % Step 1: Test dual space transformation with tracing
    writeln('Step 1: Converting to dual space...'),
    to_dual_space(Expr, DualExpr),
    writeln(''),
    
    writeln('Step 2: Converting back from dual space...'),
    from_dual_space(DualExpr, Reconstructed),
    writeln(''),
    
    % Compare results
    expr_size(Reconstructed, ReconstructedSize),
    format('Reconstructed size: ~w~n', [ReconstructedSize]),
    
    (ReconstructedSize =< ExpectedSize ->
        writeln('✓ SUCCESS: Dual space achieved optimal or better size!')
    ; ReconstructedSize < OrigSize ->
        Improvement is OrigSize - ReconstructedSize,
        format('✓ IMPROVEMENT: Reduced size by ~w~n', [Improvement])
    ;
        writeln('? No improvement with dual space transformation')
    ),
    
    writeln(''),
    writeln('=== TESTING FULL DUAL SPACE ALGORITHM ==='),
    
    % Test full dual space enhanced branching
    get_time(RunID),
    init_cycle_detection(RunID),
    
    Config = [
        try_dual_space(true),
        dual_space_threshold(20),
        compare_both_spaces(true),
        max_branches(12),
        max_depth(6),
        diversity_threshold(1)
    ],
    
    get_time(Start),
    climb_hill_dual_space(Expr, Result, 1, 15, Expr, RunID, Config),
    get_time(End),
    Time is (End - Start) * 1000,
    
    cleanup_run(RunID),
    
    expr_size(Result, ResultSize),
    format('Full algorithm result: ~w~n', [Result]),
    format('Full algorithm size: ~w (target: ~w)~n', [ResultSize, ExpectedSize]),
    format('Time: ~3f ms~n', [Time]),
    
    % Final evaluation
    (ResultSize =< ExpectedSize ->
        writeln('🎯 SUCCESS: Achieved optimal or better size!')
    ; ResultSize < OrigSize ->
        Improvement is OrigSize - ResultSize,
        format('✓ IMPROVEMENT: Reduced size by ~w~n', [Improvement])
    ;
        writeln('? Still challenging - may need more sophisticated approach')
    ),
    
    % Disable tracing
    disable_dual_space_tracing.

% Test expansion with size control
test_controlled_expansion :-
    writeln('=== Testing Controlled Expansion with Absorption ==='),
    enable_dual_space_tracing,
    
    % Configure for demonstration
    configure_expansion([
        max_expansion_size(50),
        max_expansion_terms(20), 
        enable_absorption_during_expansion(true),
        espresso_fallback_threshold(80),
        trace_expansion_steps(true)
    ]),
    
    writeln(''),
    writeln('Test 1: Small expression (should expand normally)'),
    SmallExpr = ~((a & b) v c),
    format('Input: ~w~n', [SmallExpr]),
    expand_to_sop_form(SmallExpr, SmallExpanded),
    format('Result: ~w~n', [SmallExpanded]),
    
    writeln(''),
    writeln('Test 2: Medium expression (should expand with absorption)'),
    MediumExpr = ~((a & b & c) v (d & e & f) v (g & h)),
    format('Input: ~w~n', [MediumExpr]),
    expand_to_sop_form(MediumExpr, MediumExpanded),
    format('Result: ~w~n', [MediumExpanded]),
    
    writeln(''),
    writeln('Test 3: Large expression (should use Espresso fallback)'),
    LargeExpr = ~(a&b&c v a&b&d v a&b&e v a&c&d v a&c&e v a&d&e v b&c&d v b&c&e v b&d&e),
    format('Input: ~w~n', [LargeExpr]),
    expand_to_sop_form(LargeExpr, LargeExpanded),
    format('Result: ~w~n', [LargeExpanded]),
    
    % Reset to default config
    configure_expansion([
        max_expansion_size(100),
        max_expansion_terms(50),
        enable_absorption_during_expansion(true),
        espresso_fallback_threshold(80),
        trace_expansion_steps(false)
    ]),
    
    disable_dual_space_tracing.

% Test Case 6 with controlled dual space approach
test_case_6_controlled :-
    writeln('=== Testing Case 6 with Controlled Dual Space ==='),
    enable_dual_space_tracing,
    
    % Configure for Case 6
    configure_expansion([
        max_expansion_size(80),      % Reasonable limit
        max_expansion_terms(40),     % Term limit
        enable_absorption_during_expansion(true),
        espresso_fallback_threshold(60),  % Lower threshold for Case 6
        trace_expansion_steps(true)
    ]),
    
    Case6 = (a&b&c v a&b&d v a&b&e v a&c&d v a&c&e v a&d&e v b&c&d v b&c&e v b&d&e),
    Expected = (a v b)&(a v c)&(a v d)&(a v e)&(b v c)&(b v d)&(c v d),
    
    format('Case 6 expression: ~w~n', [Case6]),
    format('Expected result: ~w~n', [Expected]),
    
    expr_size(Case6, OrigSize),
    expr_size(Expected, ExpectedSize),
    format('Sizes: ~w → ~w (target)~n', [OrigSize, ExpectedSize]),
    writeln(''),
    
    writeln('=== CONTROLLED DUAL SPACE PROCESS ==='),
    
    % Step 1: Complement
    writeln('Step 1: Taking complement...'),
    complement_expression(Case6, Complement),
    expr_size(Complement, CompSize),
    format('Complement size: ~w~n', [CompSize]),
    
    % Step 2: Controlled expansion
    writeln('Step 2: Controlled expansion to SOP...'),
    expand_to_sop_form(Complement, Expanded),
    expr_size(Expanded, ExpSize),
    format('Expanded size: ~w~n', [ExpSize]),
    
    % Step 3: Enhanced branching or Espresso
    writeln('Step 3: Optimization...'),
    (ExpSize > 60 ->
        writeln('Using Espresso for optimization due to size'),
        (current_predicate(espresso_prolog:minimize/2) ->
            espresso_prolog:minimize(Expanded, Optimized)
        ;
            Optimized = Expanded
        )
    ;
        writeln('Using enhanced branching for optimization'),
        simplify_with_enhanced_branching(Expanded, Optimized)
    ),
    expr_size(Optimized, OptSize),
    format('Optimized size: ~w~n', [OptSize]),
    
    % Step 4: Complement back
    writeln('Step 4: Converting back to original space...'),
    complement_expression(Optimized, BackConverted),
    expr_size(BackConverted, BackSize),
    format('Back-converted size: ~w~n', [BackSize]),
    
    % Step 5: Final simplification
    writeln('Step 5: Final polish...'),
    simplify_with_enhanced_branching(BackConverted, FinalResult),
    expr_size(FinalResult, FinalSize),
    
    format('Final result: ~w~n', [FinalResult]),
    format('Final size: ~w (target: ~w)~n', [FinalSize, ExpectedSize]),
    
    % Evaluation
    (FinalSize =< ExpectedSize ->
        writeln('🎯 SUCCESS: Achieved optimal or better!')
    ; FinalSize < OrigSize ->
        Improvement is OrigSize - FinalSize,
        format('✓ IMPROVEMENT: Reduced by ~w~n', [Improvement])
    ;
        writeln('? No improvement - may need different approach')
    ),
    
    disable_dual_space_tracing.

% Compare different expansion strategies
test_expansion_strategies :-
    writeln('=== Comparing Expansion Strategies ==='),
    
    TestExpr = ~((a & b & c) v (a & b & d) v (d & e & f)),
    format('Test expression: ~w~n', [TestExpr]),
    expr_size(TestExpr, OrigSize),
    format('Original size: ~w~n', [OrigSize]),
    writeln(''),
    
    % Strategy 1: No size control
    writeln('Strategy 1: Uncontrolled expansion'),
    configure_expansion([
        max_expansion_size(1000),
        enable_absorption_during_expansion(false),
        espresso_fallback_threshold(1000)
    ]),
    get_time(Start1),
    expand_to_sop_form(TestExpr, Result1),
    get_time(End1),
    Time1 is (End1 - Start1) * 1000,
    expr_size(Result1, Size1),
    format('  Result size: ~w, Time: ~3f ms~n', [Size1, Time1]),
    
    % Strategy 2: With absorption
    writeln('Strategy 2: Expansion with absorption'),
    configure_expansion([
        max_expansion_size(80),
        enable_absorption_during_expansion(true),
        espresso_fallback_threshold(1000)
    ]),
    get_time(Start2),
    expand_to_sop_form(TestExpr, Result2),
    get_time(End2),
    Time2 is (End2 - Start2) * 1000,
    expr_size(Result2, Size2),
    format('  Result size: ~w, Time: ~3f ms~n', [Size2, Time2]),
    
    % Strategy 3: Espresso fallback
    writeln('Strategy 3: Espresso fallback'),
    configure_expansion([
        max_expansion_size(40),
        enable_absorption_during_expansion(true),
        espresso_fallback_threshold(50)
    ]),
    get_time(Start3),
    expand_to_sop_form(TestExpr, Result3),
    get_time(End3),
    Time3 is (End3 - Start3) * 1000,
    expr_size(Result3, Size3),
    format('  Result size: ~w, Time: ~3f ms~n', [Size3, Time3]),
    
    writeln(''),
    writeln('Summary:'),
    format('  Uncontrolled: size ~w, time ~3f ms~n', [Size1, Time1]),
    format('  With absorption: size ~w, time ~3f ms~n', [Size2, Time2]),
    format('  Espresso fallback: size ~w, time ~3f ms~n', [Size3, Time3]),
    
    % Find best
    BestSize is min(Size1, min(Size2, Size3)),
    (BestSize =:= Size3 ->
        writeln('  ✓ Espresso fallback achieved best size')
    ; BestSize =:= Size2 ->
        writeln('  ✓ Absorption control achieved best size')
    ; BestSize =:= Size1 ->
        writeln('  ? Uncontrolled expansion was best (surprising!)')
    ).

% Comprehensive test of all controlled approaches
test_all_controlled_approaches :-
    writeln('=== Comprehensive Controlled Dual Space Testing ==='),
    writeln(''),
    
    % Test controlled expansion
    test_controlled_expansion,
    writeln(''),
    
    % Compare expansion strategies
    test_expansion_strategies,
    writeln(''),
    
    % Test Case 6 with controlled approach
    test_case_6_controlled,
    writeln(''),
    
    writeln('=== All Controlled Tests Complete ===').

% Test that shows the complete process with detailed tracing
test_complete_dual_process :-
    writeln('=== Complete Dual Space Process Test ==='),
    enable_dual_space_tracing,
    
    % Use a medium complexity case to see the process clearly
    TestExpr = (a&b) v (a&c) v (d&b) v (d&c),  % Case 4
    Expected = (a v d) & (b v c),
    
    format('Test expression: ~w~n', [TestExpr]),
    format('Expected: ~w~n', [Expected]),
    
    expr_size(TestExpr, OrigSize),
    expr_size(Expected, ExpectedSize),
    format('Sizes: ~w → ~w (target)~n', [OrigSize, ExpectedSize]),
    writeln(''),
    
    writeln('=== COMPLETE PROCESS ==='),
    writeln('Step 1: Take complement'),
    complement_expression(TestExpr, Complement),
    expr_size(Complement, CompSize),
    format('Complement: ~w (size: ~w)~n', [Complement, CompSize]),
    
    writeln('Step 2: Expand to SOP'),
    expand_to_sop_form(Complement, Expanded),
    expr_size(Expanded, ExpSize),
    format('Expanded: ~w (size: ~w)~n', [Expanded, ExpSize]),
    
    writeln('Step 3: Apply enhanced branching'),
    simplify_with_enhanced_branching(Expanded, Minimized),
    expr_size(Minimized, MinSize),
    format('Minimized: ~w (size: ~w)~n', [Minimized, MinSize]),
    
    writeln('Step 4: Take complement back'),
    complement_expression(Minimized, FinalResult),
    expr_size(FinalResult, FinalSize),
    format('Final: ~w (size: ~w)~n', [FinalResult, FinalSize]),
    
    writeln('Step 5: Final simplification'),
    simplify_with_enhanced_branching(FinalResult, PolishedResult),
    expr_size(PolishedResult, PolishedSize),
    format('Polished: ~w (size: ~w)~n', [PolishedResult, PolishedSize]),
    
    writeln(''),
    format('Result: ~w → ~w vs target ~w~n', [OrigSize, PolishedSize, ExpectedSize]),
    
    (PolishedSize =< ExpectedSize ->
        writeln('✓ SUCCESS!')
    ; PolishedSize < OrigSize ->
        writeln('✓ IMPROVEMENT!')
    ;
        writeln('? No improvement')
    ),
    
    disable_dual_space_tracing.

% Test dual space approach on all challenging cases
test_dual_space_approach :-
    writeln('=== Testing Dual Space Enhanced Branching ==='),
    writeln(''),
    
    % Test Case 4 (should work well with standard approach)
    writeln('Testing Case 4 (should prefer standard):'),
    test_dual_space_case(4, (a & b) v (a & c) v (d & b) v (d & c), (a v d) & (b v c)),
    
    writeln(''),
    writeln('Testing Case 5 (should prefer standard):'),  
    test_dual_space_case(5, (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d), 
                         a & ((b v e) & (c v d))),
    
    writeln(''),
    writeln('Testing Case 6 (should benefit from dual space):'),
    test_case_6_dual_space(),
    
    writeln(''),
    writeln('=== Dual Space Testing Complete ===').

% Test dual space on a specific case
test_dual_space_case(CaseNum, Expr, Expected) :-
    format('Case ~w:~n', [CaseNum]),
    format('  Expression: ~w~n', [Expr]),
    format('  Expected: ~w~n', [Expected]),
    
    expr_size(Expr, OrigSize),
    expr_size(Expected, ExpectedSize),
    
    get_time(RunID),
    init_cycle_detection(RunID),
    
    Config = [
        try_dual_space(true),
        dual_space_threshold(15),  % Lower threshold for testing
        max_branches(10),
        max_depth(5)
    ],
    
    get_time(Start),
    climb_hill_dual_space(Expr, Result, 1, 10, Expr, RunID, Config),
    get_time(End),
    Time is (End - Start) * 1000,
    
    cleanup_run(RunID),
    
    expr_size(Result, ResultSize),
    format('  Result: ~w~n', [Result]),
    format('  Size: ~w → ~w (target: ~w)~n', [OrigSize, ResultSize, ExpectedSize]),
    format('  Time: ~3f ms~n', [Time]),
    
    (ResultSize =< ExpectedSize ->
        writeln('  ✓ Optimal')
    ; ResultSize < OrigSize ->
        writeln('  ✓ Improved')
    ;
        writeln('  ? Baseline')
    ).

% Test the complement transformation specifically
test_complement_transformation :-
    writeln('=== Testing Complement Transformation ==='),
    writeln(''),
    
    % Test basic complements
    TestCases = [
        a,
        ~a,
        a & b,
        a v b,
        (a & b) v c,
        (a v b) & c,
        (a & b) v (c & d)
    ],
    
    maplist(test_single_complement, TestCases).

test_single_complement(Expr) :-
    format('Testing: ~w~n', [Expr]),
    
    % Take complement
    apply_complement(Expr, Complement),
    format('  Complement: ~w~n', [Complement]),
    
    % Simplify complement using enhanced branching
    simplify_with_enhanced_branching(Complement, Simplified1),
    format('  Simplified complement: ~w~n', [Simplified1]),
    
    % Take complement of complement (should get back original)
    apply_complement(Simplified1, DoubleComplement),
    format('  Double complement: ~w~n', [DoubleComplement]),
    
    % Simplify double complement using enhanced branching
    simplify_with_enhanced_branching(DoubleComplement, Simplified),
    format('  Simplified double complement: ~w~n', [Simplified]),
    
    % Compare sizes
    expr_size(Expr, OrigSize),
    expr_size(Simplified, FinalSize),
    format('  Size: ~w → ~w~n', [OrigSize, FinalSize]),
    
    writeln('').

% Quick test to verify the dual space concept
verify_dual_space_concept :-
    writeln('=== Verifying Dual Space Concept ==='),
    
    % Simple test: (a & b) v c
    % Complement: ~((a & b) v c) = ~(a & b) & ~c = (~a v ~b) & ~c
    % This should be easier to minimize in POS form
    
    TestExpr = (a & b) v c,
    format('Original: ~w~n', [TestExpr]),
    
    to_dual_space(TestExpr, Dual),
    format('Dual space: ~w~n', [Dual]),
    
    from_dual_space(Dual, Reconstructed),
    format('Reconstructed: ~w~n', [Reconstructed]),
    
    % Test on Case 6 structure  
    writeln(''),
    writeln('Case 6 dual space analysis:'),
    Case6 = (a&b&c v a&b&d v a&b&e v a&c&d v a&c&e v a&d&e v b&c&d v b&c&e v b&d&e),
    format('Case 6 original: size ~w~n', [_]),
    expr_size(Case6, Case6Size),
    format('Case 6 original size: ~w~n', [Case6Size]),
    
    to_dual_space(Case6, Case6Dual),
    expr_size(Case6Dual, Case6DualSize),
    format('Case 6 dual size: ~w~n', [Case6DualSize]),
    
    % Check if dual space is more amenable to SOP minimization
    (Case6DualSize < Case6Size ->
        writeln('✓ Dual space is smaller - should be easier to minimize!')
    ; Case6DualSize > Case6Size ->
        writeln('? Dual space is larger - may not help')
    ;
        writeln('= Dual space same size')
    ).

% Quick test to verify enhanced branching is working in dual space
test_enhanced_vs_basic :-
    writeln('=== Quick Test: Enhanced vs Basic Simplification ==='),
    writeln(''),
    
    enable_dual_space_tracing,
    
    % Test on a medium complexity expression
    TestExpr = (a & b) v (a & c) v (d & b) v (d & c),
    Expected = (a v d) & (b v c),
    
    format('Test expression: ~w~n', [TestExpr]),
    format('Expected result: ~w~n', [Expected]),
    
    expr_size(TestExpr, OrigSize),
    expr_size(Expected, ExpectedSize),
    format('Sizes: ~w → ~w (target)~n', [OrigSize, ExpectedSize]),
    writeln(''),
    
    % Basic simplify
    writeln('Using basic simplify:'),
    get_time(Start1),
    simplify(TestExpr, BasicResult),
    get_time(End1),
    Time1 is (End1 - Start1) * 1000,
    
    expr_size(BasicResult, BasicSize),
    format('  Result: ~w~n', [BasicResult]),
    format('  Size: ~w, Time: ~3f ms~n', [BasicSize, Time1]),
    
    % Enhanced branching simplify
    writeln('Using enhanced branching simplify:'),
    get_time(Start2),
    simplify_with_enhanced_branching(TestExpr, EnhancedResult),
    get_time(End2),
    Time2 is (End2 - Start2) * 1000,
    
    expr_size(EnhancedResult, EnhancedSize),
    format('  Result: ~w~n', [EnhancedResult]),
    format('  Size: ~w, Time: ~3f ms~n', [EnhancedSize, Time2]),
    
    % Compare
    writeln(''),
    (EnhancedSize < BasicSize ->
        format('✓ Enhanced branching is better: ~w vs ~w~n', [EnhancedSize, BasicSize])
    ; EnhancedSize =:= BasicSize ->
        format('= Both methods achieved same size: ~w~n', [EnhancedSize])
    ;
        format('? Basic was better: ~w vs ~w~n', [BasicSize, EnhancedSize])
    ),
    
    (EnhancedSize =:= ExpectedSize ->
        writeln('✓ Enhanced branching achieved optimal size!')
    ; BasicSize =:= ExpectedSize ->
        writeln('✓ Basic simplify achieved optimal size!')
    ;
        writeln('? Neither achieved optimal size')
    ),
    
    disable_dual_space_tracing.

% Comprehensive test of all approaches with detailed tracing
test_all_dual_space_approaches :-
    writeln('=== Comprehensive Dual Space Testing with Tracing ==='),
    writeln(''),
    
    % Test the expansion process first
    % test_expansion_process,
    writeln(''),
    
    % Test complete dual process on a simpler case
    test_complete_dual_process,
    writeln(''),
    
    % Quick verification that enhanced branching works
    test_enhanced_vs_basic,
    writeln(''),
    
    % Test Case 6 with full tracing
    test_case_6_dual_space,
    writeln(''),
    
    % Compare different simplification methods
    compare_simplification_methods,
    writeln(''),
    
    writeln('=== All Dual Space Tests Complete ===').

% Initialize testing - run the comprehensive test
:- initialization(test_all_dual_space_approaches).

% Compare basic simplify vs enhanced branching in dual space
compare_simplification_methods :-
    writeln('=== Comparing Basic Simplify vs Enhanced Branching in Dual Space ==='),
    writeln(''),
    
    % Test on Case 6
    Case6 = (a&b&c v a&b&d v a&b&e v a&c&d v a&c&e v a&d&e v b&c&d v b&c&e v b&d&e),
    format('Testing Case 6: ~w~n', [Case6]),
    
    expr_size(Case6, OrigSize),
    format('Original size: ~w~n', [OrigSize]),
    writeln(''),
    
    % Method 1: Basic dual space (using basic simplify)
    writeln('Method 1: Dual space with basic simplify'),
    complement_expression(Case6, Case6Complement),
    get_time(Start1),
    simplify(Case6Complement, BasicDualResult),
    get_time(End1),
    Time1 is (End1 - Start1) * 1000,
    
    complement_expression(BasicDualResult, BasicFinalResult),
    simplify(BasicFinalResult, BasicResult),
    
    expr_size(BasicResult, BasicSize),
    format('  Result: ~w~n', [BasicResult]),
    format('  Size: ~w, Time: ~3f ms~n', [BasicSize, Time1]),
    writeln(''),
    
    % Method 2: Enhanced dual space (using enhanced branching)
    writeln('Method 2: Dual space with enhanced branching'),
    get_time(Start2),
    to_dual_space(Case6, EnhancedDualResult),
    from_dual_space(EnhancedDualResult, EnhancedResult),
    get_time(End2),
    Time2 is (End2 - Start2) * 1000,
    
    expr_size(EnhancedResult, EnhancedSize),
    format('  Result: ~w~n', [EnhancedResult]),
    format('  Size: ~w, Time: ~3f ms~n', [EnhancedSize, Time2]),
    writeln(''),
    
    % Method 3: Full dual space algorithm (both spaces)
    writeln('Method 3: Full dual space algorithm (comparing both spaces)'),
    get_time(RunID),
    init_cycle_detection(RunID),
    
    Config = [
        try_dual_space(true),
        dual_space_threshold(20),
        max_branches(12),
        max_depth(6)
    ],
    
    get_time(Start3),
    climb_hill_dual_space(Case6, FullResult, 1, 15, Case6, RunID, Config),
    get_time(End3),
    Time3 is (End3 - Start3) * 1000,
    
    cleanup_run(RunID),
    
    expr_size(FullResult, FullSize),
    format('  Result: ~w~n', [FullResult]),
    format('  Size: ~w, Time: ~3f ms~n', [FullSize, Time3]),
    writeln(''),
    
    % Summary
    writeln('Summary:'),
    format('  Basic dual space:     size ~w~n', [BasicSize]),
    format('  Enhanced dual space:  size ~w~n', [EnhancedSize]),
    format('  Full dual algorithm:  size ~w~n', [FullSize]),
    format('  Target (optimal):     size 27~n'),
    
    % Determine best method
    BestSize is min(BasicSize, min(EnhancedSize, FullSize)),
    (BestSize =:= FullSize ->
        writeln('  ✓ Full dual algorithm achieved best result!')
    ; BestSize =:= EnhancedSize ->
        writeln('  ✓ Enhanced dual space achieved best result!')
    ; BestSize =:= BasicSize ->
        writeln('  ? Basic dual space achieved best result')
    ),
    
    (BestSize =< 27 ->
        writeln('  🎯 Achieved optimal or better!')
    ; BestSize < 35 ->
        writeln('  ✓ Significant improvement!')
    ;
        writeln('  ? Still challenging')
    ),
    writeln('=== Comparing Basic Simplify vs Enhanced Branching in Dual Space ==='),
    writeln(''),
    
    % Test on Case 6
    Case6 = (a&b&c v a&b&d v a&b&e v a&c&d v a&c&e v a&d&e v b&c&d v b&c&e v b&d&e),
    format('Testing Case 6: ~w~n', [Case6]),
    
    expr_size(Case6, OrigSize),
    format('Original size: ~w~n', [OrigSize]),
    writeln(''),
    
    % Method 1: Basic dual space (using basic simplify)
    writeln('Method 1: Dual space with basic simplify'),
    complement_expression(Case6, Case6Complement),
    get_time(Start1),
    simplify(Case6Complement, BasicDualResult),
    get_time(End1),
    Time1 is (End1 - Start1) * 1000,
    
    complement_expression(BasicDualResult, BasicFinalResult),
    simplify(BasicFinalResult, BasicResult),
    
    expr_size(BasicResult, BasicSize),
    format('  Result: ~w~n', [BasicResult]),
    format('  Size: ~w, Time: ~3f ms~n', [BasicSize, Time1]),
    writeln(''),
    
    % Method 2: Enhanced dual space (using enhanced branching)
    writeln('Method 2: Dual space with enhanced branching'),
    get_time(Start2),
    to_dual_space(Case6, EnhancedDualResult),
    from_dual_space(EnhancedDualResult, EnhancedResult),
    get_time(End2),
    Time2 is (End2 - Start2) * 1000,
    
    expr_size(EnhancedResult, EnhancedSize),
    format('  Result: ~w~n', [EnhancedResult]),
    format('  Size: ~w, Time: ~3f ms~n', [EnhancedSize, Time2]),
    writeln(''),
    
    % Method 3: Full dual space algorithm (both spaces)
    writeln('Method 3: Full dual space algorithm (comparing both spaces)'),
    get_time(RunID),
    init_cycle_detection(RunID),
    
    Config = [
        try_dual_space(true),
        dual_space_threshold(20),
        max_branches(12),
        max_depth(6)
    ],
    
    get_time(Start3),
    climb_hill_dual_space(Case6, FullResult, 1, 15, Case6, RunID, Config),
    get_time(End3),
    Time3 is (End3 - Start3) * 1000,
    
    cleanup_run(RunID),
    
    expr_size(FullResult, FullSize),
    format('  Result: ~w~n', [FullResult]),
    format('  Size: ~w, Time: ~3f ms~n', [FullSize, Time3]),
    writeln(''),
    
    % Summary
    writeln('Summary:'),
    format('  Basic dual space:     size ~w~n', [BasicSize]),
    format('  Enhanced dual space:  size ~w~n', [EnhancedSize]),
    format('  Full dual algorithm:  size ~w~n', [FullSize]),
    format('  Target (optimal):     size 27~n'),
    
    % Determine best method
    BestSize is min(BasicSize, min(EnhancedSize, FullSize)),
    (BestSize =:= FullSize ->
        writeln('  ✓ Full dual algorithm achieved best result!')
    ; BestSize =:= EnhancedSize ->
        writeln('  ✓ Enhanced dual space achieved best result!')
    ; BestSize =:= BasicSize ->
        writeln('  ? Basic dual space achieved best result')
    ),
    
    (BestSize =< 27 ->
        writeln('  🎯 Achieved optimal or better!')
    ; BestSize < 35 ->
        writeln('  ✓ Significant improvement!')
    ;
        writeln('  ? Still challenging')
    ).
test_expansion_methods :-
    writeln('=== Comparing Expansion Methods ==='),
    
    TestExpr = (a & b) & (c v d) & (e v f),
    format('Test expression: ~w~n', [TestExpr]),
    
    % Test original method
    writeln('1. Original controlled expansion:'),
    get_time(Start1),
    expand_with_absorption_control(TestExpr, Result1),
    get_time(End1),
    Time1 is (End1 - Start1) * 1000,
    expr_size(Result1, Size1),
    format('   Result size: ~w, Time: ~3f ms~n', [Size1, Time1]),
    
    % Test cube-based method
    writeln('2. Cube-based expansion:'),
    get_time(Start2),
    expand_with_cube_control(TestExpr, Result2),
    get_time(End2),
    Time2 is (End2 - Start2) * 1000,
    expr_size(Result2, Size2),
    format('   Result size: ~w, Time: ~3f ms~n', [Size2, Time2]),
    format('   Result: ~w~n', [Result2]),
    
    % Test with larger expression
    writeln(''),
    LargerExpr = (a & b & c) & (d v e v f) & (g v h v i),
    format('Larger expression: ~w~n', [LargerExpr]),
    
    writeln('3. Cube expansion on larger expression:'),
    get_time(Start3),
    catch(
        expand_with_cube_control(LargerExpr, Result3),
        Error,
        (format('   Error: ~w~n', [Error]), Result3 = LargerExpr)
    ),
    get_time(End3),
    Time3 is (End3 - Start3) * 1000,
    expr_size(Result3, Size3),
    format('   Result size: ~w, Time: ~3f ms~n', [Size3, Time3]).