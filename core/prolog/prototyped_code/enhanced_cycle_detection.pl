:- module(cycle_detection, [
    % Basic cycle detection
    init_cycle_detector/1,
    check_cycle/3,
    clear_detector/1,
    reset_all_detectors/0,
    
    % Enhanced cycle detection with best result tracking
    init_cycle_detector_with_config/2,
    check_cycle_with_best/4,
    get_best_result/2,
    
    % Configurable strategies
    configure_cycle_strategy/2,
    set_detection_strategy/2,
    
    % High-level interface
    with_cycle_detection/4,
    with_best_result_detection/5,
    
    % Debug and monitoring
    enable_cycle_debug/0,
    disable_cycle_debug/0,
    get_cycle_stats/2
]).

:- use_module('debug_control').
:- use_module('../boolean_operators').

% Dynamic predicates for state management
:- dynamic detector_state/3.           % detector_state(ID, Hash, Iteration)
:- dynamic detector_config/2.          % detector_config(ID, Config)
:- dynamic detector_iteration/2.       % detector_iteration(ID, CurrentIteration)
:- dynamic detector_best_result/3.     % detector_best_result(ID, BestTerm, BestSize)
:- dynamic canonical_form_cache/3.     % canonical_form_cache(ID, CanonicalForm, BestTerm)
:- dynamic cycle_strategy_config/2.    % cycle_strategy_config(ID, StrategyConfig)

% ----------------------
% Configuration System (inspired by boolean_logic.pl)
% ----------------------

% Default configuration
default_cycle_config([
    hash_method(structural_hash),
    max_iterations(50),
    size_growth_limit(2.0),
    enable_best_tracking(false),
    canonical_form_threshold(10),  % Use canonical form for expressions with <= 10 variables
    dnf_form_threshold(20),        % Use DNF form for expressions with <= 20 variables
    basic_hash_only(false),        % For very large expressions
    retrieval_strategy(hash_table), % hash_table, tabling, structural
    semantic_equivalence_check(false)
]).

% Configure cycle detection strategy for a detector
configure_cycle_strategy(DetectorID, Config) :-
    retractall(cycle_strategy_config(DetectorID, _)),
    default_cycle_config(DefaultConfig),
    merge_configs(DefaultConfig, Config, FinalConfig),
    assertz(cycle_strategy_config(DetectorID, FinalConfig)).

% Set detection strategy globally
set_detection_strategy(Strategy, Options) :-
    % Strategy can be: basic, best_result, semantic_aware, adaptive
    StrategyConfig = [detection_strategy(Strategy) | Options],
    retractall(cycle_strategy_config(global, _)),
    assertz(cycle_strategy_config(global, StrategyConfig)).

% Merge configuration lists
merge_configs([], Config, Config).
merge_configs([Default|DefaultRest], Config, FinalConfig) :-
    Default =.. [Key, _],
    (member(UserSetting, Config), UserSetting =.. [Key, _] ->
        % User provided this setting, use theirs
        merge_configs(DefaultRest, Config, RestConfig),
        FinalConfig = RestConfig
    ;
        % User didn't provide this setting, use default
        merge_configs(DefaultRest, Config, RestConfig),
        FinalConfig = [Default|RestConfig]
    ).

% ----------------------
% Enhanced Initialization (inspired by boolean_logic.pl run ID system)
% ----------------------

% Initialize with configuration
init_cycle_detector_with_config(DetectorID, Config) :-
    debug_print('Initializing enhanced cycle detector: ~w with config: ~w', [DetectorID, Config]),
    
    % Clear old state
    retractall(detector_state(DetectorID, _, _)),
    retractall(detector_config(DetectorID, _)),
    retractall(detector_iteration(DetectorID, _)),
    retractall(detector_best_result(DetectorID, _, _)),
    retractall(canonical_form_cache(DetectorID, _, _)),
    
    % Set up configuration
    configure_cycle_strategy(DetectorID, Config),
    cycle_strategy_config(DetectorID, FinalConfig),
    assertz(detector_config(DetectorID, FinalConfig)),
    assertz(detector_iteration(DetectorID, 0)),
    
    % Initialize best result tracking if enabled
    memberchk(enable_best_tracking(BestTracking), FinalConfig),
    (BestTracking ->
        assertz(detector_best_result(DetectorID, none, inf))  % inf: larger than any size
    ; true),
    
    debug_print('Enhanced cycle detector ~w initialized with final config: ~w', [DetectorID, FinalConfig]).

% Basic initialization (backward compatibility)
init_cycle_detector(DetectorID) :-
    init_cycle_detector_with_config(DetectorID, []).

% ----------------------
% Multi-Strategy Hash Generation
% ----------------------

% Generate hash based on configured strategy
generate_hash(DetectorID, Term, Hash) :-
    detector_config(DetectorID, Config),
    memberchk(hash_method(Method), Config),
    call_hash_method(Method, DetectorID, Term, Hash).

% Structural hash (basic term structure)
call_hash_method(structural_hash, _DetectorID, Term, Hash) :-
    term_string(Term, TermString),
    atom_string(HashAtom, TermString),
    Hash = structural(HashAtom).

% Size-based hash (for detecting growth patterns)
call_hash_method(size_hash, _DetectorID, Term, Hash) :-
    calculate_term_size(Term, Size),
    Hash = size(Size).

% Canonical form hash (for semantic equivalence)
call_hash_method(canonical_hash, DetectorID, Term, Hash) :-
    detector_config(DetectorID, Config),
    memberchk(canonical_form_threshold(Threshold), Config),
    
    % Check complexity
    catch(
        extract_all_variables([Term], Vars),
        _,
        Vars = []
    ),
    length(Vars, NumVars),
    
    (NumVars =< Threshold ->
        % Use canonical form for small expressions
        normalize_to_canonical_form(Term, Canonical),
        term_string(Canonical, CanonicalString),
        Hash = canonical(CanonicalString)
    ;
        % Fall back to structural hash for larger expressions
        call_hash_method(structural_hash, DetectorID, Term, Hash)
    ).

% DNF form hash (for medium complexity expressions)
call_hash_method(dnf_hash, DetectorID, Term, Hash) :-
    detector_config(DetectorID, Config),
    memberchk(dnf_form_threshold(Threshold), Config),
    
    % Check complexity
    catch(
        extract_all_variables([Term], Vars),
        _,
        Vars = []
    ),
    length(Vars, NumVars),
    
    (NumVars =< Threshold ->
        % Try to convert to DNF
        catch(
            (to_dnf(Term, DNF),
             term_string(DNF, DNFString),
             Hash = dnf(DNFString)),
            _,
            % Fall back to structural hash if DNF conversion fails
            call_hash_method(structural_hash, DetectorID, Term, Hash)
        )
    ;
        % Fall back to structural hash for very large expressions
        call_hash_method(structural_hash, DetectorID, Term, Hash)
    ).

% Adaptive hash (chooses strategy based on term characteristics)
call_hash_method(adaptive_hash, DetectorID, Term, Hash) :-
    % Analyze term to choose best strategy
    analyze_term_characteristics(Term, Characteristics),
    choose_hash_strategy(Characteristics, Strategy),
    call_hash_method(Strategy, DetectorID, Term, Hash).

% ----------------------
% Enhanced Cycle Detection with Best Result Tracking
% ----------------------

% Check cycle with best result tracking
check_cycle_with_best(DetectorID, Term, IsCycle, BestSoFar) :-
    debug_print('Checking cycle with best tracking for detector ~w', [DetectorID]),
    
    % Update iteration counter
    detector_iteration(DetectorID, CurrentIter),
    retract(detector_iteration(DetectorID, CurrentIter)),
    NextIter is CurrentIter + 1,
    assertz(detector_iteration(DetectorID, NextIter)),
    
    % Check iteration limit
    detector_config(DetectorID, Config),
    memberchk(max_iterations(MaxIter), Config),
    
    (NextIter > MaxIter ->
        debug_print('Max iterations (~w) reached', [MaxIter]),
        IsCycle = true,
        get_best_result(DetectorID, BestSoFar)
    ;
        % Generate hash and check for cycles
        generate_hash(DetectorID, Term, Hash),
        debug_print('Generated hash: ~w', [Hash]),
        
        % Check if we've seen this hash before
        (detector_state(DetectorID, Hash, PrevIter) ->
            debug_print('Cycle detected - hash match at iteration ~w (previous: ~w)', [NextIter, PrevIter]),
            IsCycle = true,
            get_best_result(DetectorID, BestSoFar)
        ;
            % New term - record it and update best result
            assertz(detector_state(DetectorID, Hash, NextIter)),
            update_best_result(DetectorID, Term),
            IsCycle = false,
            BestSoFar = Term
        )
    ).

% Update best result tracking
update_best_result(DetectorID, Term) :-
    detector_config(DetectorID, Config),
    memberchk(enable_best_tracking(true), Config),
    !,
    
    calculate_term_size(Term, TermSize),
    
    (detector_best_result(DetectorID, CurrentBest, CurrentBestSize) ->
        (TermSize < CurrentBestSize ->
            debug_print('New best result found: ~w (size ~w, was ~w)', [Term, TermSize, CurrentBestSize]),
            retract(detector_best_result(DetectorID, CurrentBest, CurrentBestSize)),
            assertz(detector_best_result(DetectorID, Term, TermSize))
        ; true)
    ;
        debug_print('First result recorded: ~w (size ~w)', [Term, TermSize]),
        assertz(detector_best_result(DetectorID, Term, TermSize))
    ).

update_best_result(_DetectorID, _Term).

% Get the best result found so far
get_best_result(DetectorID, BestResult) :-
    (detector_best_result(DetectorID, Best, _) ->
        BestResult = Best
    ;
        BestResult = none
    ).

% ----------------------
% Semantic Equivalence Integration (inspired by boolean_logic.pl canonical forms)
% ----------------------

% Check for semantic equivalence using canonical forms
has_semantic_equivalent(DetectorID, Term, BestEquivalent) :-
    detector_config(DetectorID, Config),
    memberchk(semantic_equivalence_check(true), Config),
    !,
    
    normalize_to_canonical_form(Term, Canonical),
    term_string(Canonical, CanonicalString),
    
    (canonical_form_cache(DetectorID, CanonicalString, CachedBest) ->
        debug_print('Found semantically equivalent form: ~w', [CachedBest]),
        BestEquivalent = CachedBest
    ;
        fail
    ).

has_semantic_equivalent(_DetectorID, _Term, _BestEquivalent) :- fail.

% Record canonical form with best result
record_canonical_form(DetectorID, Term, BestForm) :-
    detector_config(DetectorID, Config),
    memberchk(semantic_equivalence_check(true), Config),
    !,
    
    normalize_to_canonical_form(Term, Canonical),
    term_string(Canonical, CanonicalString),
    
    (canonical_form_cache(DetectorID, CanonicalString, CurrentBest) ->
        % Update if new form is better
        calculate_term_size(BestForm, BestSize),
        calculate_term_size(CurrentBest, CurrentSize),
        (BestSize < CurrentSize ->
            retract(canonical_form_cache(DetectorID, CanonicalString, CurrentBest)),
            assertz(canonical_form_cache(DetectorID, CanonicalString, BestForm))
        ; true)
    ;
        % New canonical form
        assertz(canonical_form_cache(DetectorID, CanonicalString, BestForm))
    ).

record_canonical_form(_DetectorID, _Term, _BestForm).

% ----------------------
% High-Level Interface
% ----------------------

% Execute goal with enhanced cycle detection and best result tracking
with_best_result_detection(DetectorID, Goal, MaxIter, Config, Result) :-
    % Initialize with configuration
    FinalConfig = [max_iterations(MaxIter), enable_best_tracking(true) | Config],
    init_cycle_detector_with_config(DetectorID, FinalConfig),
    
    % Execute the goal
    call(Goal, Result).

% Backward compatibility
with_cycle_detection(DetectorID, Goal, MaxIter, Result) :-
    with_best_result_detection(DetectorID, Goal, MaxIter, [], Result).

% ----------------------
% Utility Functions
% ----------------------

% Calculate term size (similar to boolean_logic.pl expr_size)
calculate_term_size(Term, Size) :-
    (atomic(Term) ->
        Size = 1
    ; compound(Term) ->
        Term =.. [_Functor|Args],
        maplist(calculate_term_size, Args, ArgSizes),
        sumlist(ArgSizes, ArgsSum),
        Size is ArgsSum + 1
    ;
        Size = 1
    ).

% Normalize to canonical form (simplified version)
normalize_to_canonical_form(Term, Canonical) :-
    % This is a simplified version - in practice, you'd want more sophisticated normalization
    (atomic(Term) ->
        Canonical = Term
    ; Term = ~X ->
        normalize_to_canonical_form(X, XCanon),
        Canonical = ~XCanon
    ; Term = (X & Y) ->
        normalize_to_canonical_form(X, XCanon),
        normalize_to_canonical_form(Y, YCanon),
        (term_string(XCanon, XStr), term_string(YCanon, YStr),
         XStr @=< YStr ->
            Canonical = (XCanon & YCanon)
        ;
            Canonical = (YCanon & XCanon)
        )
    ; Term = (X v Y) ->
        normalize_to_canonical_form(X, XCanon),
        normalize_to_canonical_form(Y, YCanon),
        (term_string(XCanon, XStr), term_string(YCanon, YStr),
         XStr @=< YStr ->
            Canonical = (XCanon v YCanon)
        ;
            Canonical = (YCanon v XCanon)
        )
    ;
        Canonical = Term
    ).

% Analyze term characteristics for adaptive hashing
analyze_term_characteristics(Term, Characteristics) :-
    % Analyze complexity, structure, etc.
    catch(
        extract_all_variables([Term], Vars),
        _,
        Vars = []
    ),
    length(Vars, NumVars),
    calculate_term_size(Term, Size),
    
    Characteristics = [
        num_variables(NumVars),
        term_size(Size),
        is_atomic(atomic(Term)),
        is_compound(compound(Term))
    ].

% Choose hash strategy based on characteristics
choose_hash_strategy(Characteristics, Strategy) :-
    memberchk(num_variables(NumVars), Characteristics),
    memberchk(term_size(Size), Characteristics),
    
    (NumVars =< 5, Size =< 10 ->
        Strategy = canonical_hash
    ; NumVars =< 15, Size =< 50 ->
        Strategy = dnf_hash
    ;
        Strategy = structural_hash
    ).

% Get cycle detection statistics
get_cycle_stats(DetectorID, Stats) :-
    (detector_iteration(DetectorID, Iterations) -> true ; Iterations = 0),
    findall(Hash, detector_state(DetectorID, Hash, _), Hashes),
    length(Hashes, NumStates),
    (detector_best_result(DetectorID, Best, BestSize) ->
        BestInfo = [best_result(Best), best_size(BestSize)]
    ;
        BestInfo = [best_result(none)]
    ),
    
    Stats = [
        iterations(Iterations),
        states_recorded(NumStates)
        | BestInfo
    ].

% ----------------------
% Cleanup and Debug
% ----------------------

% Clear specific detector
clear_detector(DetectorID) :-
    retractall(detector_state(DetectorID, _, _)),
    retractall(detector_config(DetectorID, _)),
    retractall(detector_iteration(DetectorID, _)),
    retractall(detector_best_result(DetectorID, _, _)),
    retractall(canonical_form_cache(DetectorID, _, _)),
    retractall(cycle_strategy_config(DetectorID, _)).

% Reset all detectors
reset_all_detectors :-
    retractall(detector_state(_, _, _)),
    retractall(detector_config(_, _)),
    retractall(detector_iteration(_, _)),
    retractall(detector_best_result(_, _, _)),
    retractall(canonical_form_cache(_, _, _)),
    retractall(cycle_strategy_config(_, _)).

% Debug control
enable_cycle_debug :-
    enable_debug.

disable_cycle_debug :-
    disable_debug.

% Backward compatibility for basic cycle detection
check_cycle(DetectorID, Term, IsCycle) :-
    check_cycle_with_best(DetectorID, Term, IsCycle, _).
