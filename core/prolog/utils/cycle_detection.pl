% cycle_detection.pl - Unified cycle detection for Boolean simplification
% Author: John Creighton (consolidated by Claude)
% Date: May 26, 2025

:- encoding(utf8).

:- module(cycle_detection, [
    % Main cycle detection interface
    init_cycle_detection/1,           % init_cycle_detection(+RunID)
    check_cycle/3,                    % check_cycle(+Expr, +RunID, -CycleType)
    add_visited_expression/2,         % add_visited_expression(+Expr, +RunID)
    
    % Semantic equivalence detection
    check_semantic_equivalent/3,      % check_semantic_equivalent(+Expr, +RunID, -BestForm)
    update_canonical_form/3,          % update_canonical_form(+Expr, +BestForm, +RunID)
    normalize_to_canonical/2,         % normalize_to_canonical(+Expr, -Canonical)
    
    % Termination conditions
    check_termination_conditions/4,   % check_termination_conditions(+Config, +Iter, +Growth, -ShouldStop)
    detect_potential_oscillation/2,   % detect_potential_oscillation(+Expr, +Simplified)
    
    % Memory management
    cleanup_run/1,                    % cleanup_run(+RunID)
    clear_all_memory/0,
    
    % Configuration
    configure_cycle_detection/1,      % configure_cycle_detection(+Options)
    
    % Helper predicates
    visited_expr_with_id/2,          % visited_expr_with_id(+RunID, +ExprString)
    canonical_form/3,                % canonical_form(+RunID, +CanonicalString, +BestExpr)
    expr_size/2                      % expr_size(+Expr, -Size)
]).

% Import required modules
:- use_module('../boolean_operators').
:- use_module('../algorithms/DNF_boolean_forms').

% Dynamic predicates for state management
:- dynamic visited_expr_with_id/2.
:- dynamic canonical_form/3.
:- dynamic global_visited_exprs/1.
:- dynamic cycle_detection_config/1.
:- dynamic run_statistics/2.

% Default configuration
:- assertz(cycle_detection_config([
    max_memory_entries(1000),
    max_iterations(20),
    max_growth_factor(1.5),
    allow_temporary_growth(true),
    enable_semantic_checking(true),
    enable_global_memory(true),
    cleanup_on_exit(true)
])).

% Initialize global memory
:- assertz(global_visited_exprs([])).

% ----------------------
% Configuration Management
% ----------------------

configure_cycle_detection(Options) :-
    retractall(cycle_detection_config(_)),
    assertz(cycle_detection_config(Options)).

% ----------------------
% Main Cycle Detection Interface
% ----------------------

% Initialize cycle detection for a new run
init_cycle_detection(RunID) :-
    % Clean up any existing data for this run
    cleanup_run(RunID),
    % Initialize statistics
    assertz(run_statistics(RunID, started)).

% Main cycle detection entry point
check_cycle(Expr, RunID, CycleType) :-
    term_string(Expr, ExprString),
    
    % Check for exact cycle first (fastest)
    (visited_expr_with_id(RunID, ExprString) ->
        CycleType = exact_cycle
    ;
        % Check for semantic equivalence if enabled
        cycle_detection_config(Config),
        (memberchk(enable_semantic_checking(true), Config) ->
            (check_semantic_equivalent(Expr, RunID, BestForm) ->
                CycleType = semantic_cycle(BestForm)
            ;
                CycleType = no_cycle
            )
        ;
            CycleType = no_cycle
        )
    ).

% Add an expression to the visited set
add_visited_expression(Expr, RunID) :-
    term_string(Expr, ExprString),
    
    % Add to run-specific memory
    (visited_expr_with_id(RunID, ExprString) ->
        true  % Already exists
    ;
        assertz(visited_expr_with_id(RunID, ExprString))
    ),
    
    % Add to global memory if enabled
    cycle_detection_config(Config),
    (memberchk(enable_global_memory(true), Config) ->
        add_to_global_memory(Expr)
    ;
        true
    ),
    
    % Enforce memory limits
    enforce_memory_limits(RunID).

% ----------------------
% Semantic Equivalence Detection
% ----------------------

% Check if an expression has a semantically equivalent form
check_semantic_equivalent(Expr, RunID, BestForm) :-
    normalize_to_canonical(Expr, Canonical),
    term_string(Canonical, CanonicalString),
    canonical_form(RunID, CanonicalString, BestForm).

% Update canonical form with potentially better expression
update_canonical_form(Expr, BestForm, RunID) :-
    normalize_to_canonical(Expr, Canonical),
    term_string(Canonical, CanonicalString),
    
    % Check if this canonical form already exists
    (canonical_form(RunID, CanonicalString, CurrentBest) ->
        % Compare sizes and update if better
        expr_size(CurrentBest, CurrentSize),
        expr_size(BestForm, BestSize),
        (BestSize < CurrentSize ->
            retractall(canonical_form(RunID, CanonicalString, _)),
            assertz(canonical_form(RunID, CanonicalString, BestForm))
        ;
            true  % Keep existing best
        )
    ;
        % New canonical form
        assertz(canonical_form(RunID, CanonicalString, BestForm))
    ).

% Normalize expression to canonical form
normalize_to_canonical(Expr, Canonical) :-
    % Try DNF conversion as canonical form
    catch(
        to_dnf(Expr, Canonical),
        Error,
        (% Fallback to simple normalization if DNF fails
         simple_normalize(Expr, Canonical),
         format('Warning: DNF conversion failed (~w), using simple normalization~n', [Error])
        )
    ).

% Simple fallback normalization
simple_normalize(Expr, Canonical) :-
    (atomic(Expr) ->
        Canonical = Expr
    ; Expr = ~X ->
        simple_normalize(X, XNorm),
        Canonical = ~XNorm
    ; Expr = (X & Y) ->
        simple_normalize(X, XNorm),
        simple_normalize(Y, YNorm),
        % Sort operands for consistency
        (term_string(XNorm, XStr), term_string(YNorm, YStr),
         XStr @=< YStr ->
            Canonical = (XNorm & YNorm)
        ;
            Canonical = (YNorm & XNorm)
        )
    ; Expr = (X v Y) ->
        simple_normalize(X, XNorm),
        simple_normalize(Y, YNorm),
        % Sort operands for consistency
        (term_string(XNorm, XStr), term_string(YNorm, YStr),
         XStr @=< YStr ->
            Canonical = (XNorm v YNorm)
        ;
            Canonical = (YNorm v XNorm)
        )
    ; Expr = (X ==> Y) ->
        simple_normalize(~X v Y, Canonical)
    ; Expr = (X <=> Y) ->
        simple_normalize((X ==> Y) & (Y ==> X), Canonical)
    ; Expr = (X → Y) ->
        simple_normalize(~X v Y, Canonical)
    ; Expr = (X ↔ Y) ->
        simple_normalize((X → Y) & (Y → X), Canonical)
    ;
        % For other expressions, use as-is
        Canonical = Expr
    ).

% ----------------------
% Termination Conditions
% ----------------------

% Check various termination conditions
% The cycle_detection module should have its own configuration management
check_termination_conditions(Config, Iter, GrowthFactor, ShouldStop) :-
    % Use safe config access with fallbacks
    safe_get_cycle_config(max_iterations(MaxIter), Config, max_iterations(20)),
    safe_get_cycle_config(max_growth_factor(MaxGrowth), Config, max_growth_factor(1.5)),
    safe_get_cycle_config(allow_temporary_growth(AllowGrowth), Config, allow_temporary_growth(true)),
    
    % Check termination conditions
    (Iter >= MaxIter ->
        ShouldStop = max_iterations_reached
    ; GrowthFactor > MaxGrowth, \+ AllowGrowth ->
        ShouldStop = growth_limit_exceeded
    ;
        ShouldStop = continue
    ).

% Safe config getter for cycle detection
safe_get_cycle_config(Key, Config, Default) :-
    (memberchk(Key, Config) ->
        true
    ;
        Key = Default
    ).


% Detect potential oscillation patterns
detect_potential_oscillation(Expr, Simplified) :-
    % If the size increases or stays the same, there's potential for oscillation
    expr_size(Expr, ExprSize),
    expr_size(Simplified, SimplifiedSize),
    SimplifiedSize >= ExprSize.

detect_potential_oscillation(Expr, Simplified) :-
    % Check if both expressions have the same top-level operator
    (compound(Expr), compound(Simplified),
     functor(Expr, Functor1, _),
     functor(Simplified, Functor2, _),
     Functor1 == Functor2), !.

% ----------------------
% Global Memory Management
% ----------------------

% Add expression to global memory
add_to_global_memory(Expr) :-
    global_visited_exprs(OldVisitedExprs),
    term_string(Expr, ExprString),
    
    % Generate canonical form
    normalize_to_canonical(Expr, Canonical),
    term_string(Canonical, CanonicalString),
    
    % Add both forms to memory (exact and canonical)
    NewVisitedExprs = [ExprString, canonical(CanonicalString) | OldVisitedExprs],
    
    % Enforce memory limit
    cycle_detection_config(Config),
    memberchk(max_memory_entries(MaxEntries), Config),
    (length(NewVisitedExprs, Len), Len > MaxEntries ->
        take_first_n(NewVisitedExprs, MaxEntries, KeepEntries),
        retractall(global_visited_exprs(_)),
        assertz(global_visited_exprs(KeepEntries))
    ;
        retractall(global_visited_exprs(_)),
        assertz(global_visited_exprs(NewVisitedExprs))
    ).

% Check if expression is in global memory
expr_in_global_memory(Expr) :-
    global_visited_exprs(VisitedExprs),
    term_string(Expr, ExprString),
    
    % Check for exact match
    (memberchk(ExprString, VisitedExprs) ->
        true
    ;
        % Try normalizing for semantic equivalence
        normalize_to_canonical(Expr, Canonical),
        term_string(Canonical, CanonicalString),
        memberchk(canonical(CanonicalString), VisitedExprs)
    ).

% ----------------------
% Memory Management
% ----------------------

% Enforce memory limits for a specific run
enforce_memory_limits(RunID) :-
    cycle_detection_config(Config),
    memberchk(max_memory_entries(MaxEntries), Config),
    
    % Count visited expressions for this run
    findall(ExprString, visited_expr_with_id(RunID, ExprString), VisitedList),
    length(VisitedList, Count),
    
    % If over limit, remove oldest entries
    (Count > MaxEntries ->
        ExcessCount is Count - MaxEntries,
        remove_oldest_entries(RunID, ExcessCount)
    ;
        true
    ).

% Remove oldest entries (simple FIFO approach)
remove_oldest_entries(RunID, Count) :-
    findall(ExprString, visited_expr_with_id(RunID, ExprString), AllEntries),
    take_first_n(AllEntries, Count, ToRemove),
    forall(member(Entry, ToRemove), 
           retract(visited_expr_with_id(RunID, Entry))).

% Clean up data for a specific run
cleanup_run(RunID) :-
    retractall(visited_expr_with_id(RunID, _)),
    retractall(canonical_form(RunID, _, _)),
    retractall(run_statistics(RunID, _)).

% Clear all memory
clear_all_memory :-
    retractall(visited_expr_with_id(_, _)),
    retractall(canonical_form(_, _, _)),
    retractall(global_visited_exprs(_)),
    retractall(run_statistics(_, _)),
    assertz(global_visited_exprs([])).

% ----------------------
% Expression Size Calculation
% ----------------------

% Calculate the size of an expression
expr_size(X, 1) :- atomic(X), !.
expr_size(~X, Size) :- !,
    expr_size(X, XSize),
    Size is XSize + 1.
expr_size(X & Y, Size) :- !,
    expr_size(X, XSize),
    expr_size(Y, YSize),
    Size is XSize + YSize + 1.
expr_size(X v Y, Size) :- !,
    expr_size(X, XSize),
    expr_size(Y, YSize),
    Size is XSize + YSize + 1.
expr_size(X ==> Y, Size) :- !,
    expr_size(X, XSize),
    expr_size(Y, YSize),
    Size is XSize + YSize + 1.
expr_size(X <=> Y, Size) :- !,
    expr_size(X, XSize),
    expr_size(Y, YSize),
    Size is XSize + YSize + 1.
expr_size(X → Y, Size) :- !,
    expr_size(X, XSize),
    expr_size(Y, YSize),
    Size is XSize + YSize + 1.
expr_size(X ↔ Y, Size) :- !,
    expr_size(X, XSize),
    expr_size(Y, YSize),
    Size is XSize + YSize + 1.

% ----------------------
% Utility Predicates
% ----------------------

% Take first N elements from a list
take_first_n(_, 0, []) :- !.
take_first_n([], _, []) :- !.
take_first_n([H|T], N, [H|Result]) :-
    N > 0,
    N1 is N - 1,
    take_first_n(T, N1, Result).

% ----------------------
% Integration Helpers
% ----------------------

% Helper for boolean_logic.pl integration
has_semantic_equivalent(Expr, RunID, BestForm) :-
    check_semantic_equivalent(Expr, RunID, BestForm).

% Helper for hybrid_simplifier.pl integration
record_canonical_form(Expr, RunID, BestExpr) :-
    update_canonical_form(Expr, BestExpr, RunID).

% ----------------------
% Cleanup on Module Unload
% ----------------------

% Clean up when module is unloaded
:- at_halt(cleanup_all_runs).

cleanup_all_runs :-
    cycle_detection_config(Config),
    (memberchk(cleanup_on_exit(true), Config) ->
        clear_all_memory
    ;
        true
    ).
