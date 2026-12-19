:- module(cycle_detection, [
    init_cycle_detector/1,
    check_cycle/3,
    clear_detector/1,
    with_cycle_detection/4,
    reset_all_detectors/0,
    enable_cycle_debug/0,
    disable_cycle_debug/0
]).

:- use_module('debug_control').

% Hash-based cycle detection with configurable strategies
:- dynamic detector_state/3.     % detector_state(ID, TermHash, Iteration)
:- dynamic detector_config/2.    % detector_config(ID, Options)
:- dynamic detector_iteration/2. % detector_iteration(ID, CurrentIteration)

% Cycle detection debug control
enable_cycle_debug :-
    enable_debug,
    format('Cycle detection debugging enabled~n').

disable_cycle_debug :-
    disable_debug,
    format('Cycle detection debugging disabled~n').

% Initialize a new cycle detector
init_cycle_detector(DetectorID) :-
    debug_print('Initializing cycle detector: ~w', [DetectorID]),
    retractall(detector_state(DetectorID, _, _)),
    retractall(detector_config(DetectorID, _)),
    retractall(detector_iteration(DetectorID, _)),
    assertz(detector_config(DetectorID, [
        hash_method(term_hash),
        max_iterations(50),
        semantic_check_threshold(10),
        size_growth_limit(2.0)
    ])),
    assertz(detector_iteration(DetectorID, 0)),
    debug_print('Cycle detector ~w initialized', [DetectorID]).

% Check if a term creates a cycle
check_cycle(DetectorID, Term, IsCycle) :-
    debug_print('Checking cycle for detector ~w with term: ~w', [DetectorID, Term]),
    detector_config(DetectorID, Config),
    memberchk(hash_method(HashMethod), Config),
    memberchk(max_iterations(MaxIter), Config),
    
    % Get current iteration
    detector_iteration(DetectorID, CurrentIter),
    debug_print('Current iteration: ~w, max: ~w', [CurrentIter, MaxIter]),
    
    % Check iteration limit first
    (CurrentIter >= MaxIter ->
        IsCycle = true,
        debug_print('Cycle detected - max iterations (~w) reached', [MaxIter])
    ;
        % Generate hash for the term
        call(HashMethod, Term, Hash),
        debug_print('Generated hash: ~w', [Hash]),
        
        % Check if we've seen this hash before
        (detector_state(DetectorID, Hash, PrevIter) ->
            % Found exact hash match - likely cycle
            IsCycle = true,
            debug_print('Cycle detected - hash match at iteration ~w (previous: ~w)', [CurrentIter, PrevIter])
        ;
            % New term, record it and continue
            assertz(detector_state(DetectorID, Hash, CurrentIter)),
            % Increment iteration counter
            retract(detector_iteration(DetectorID, CurrentIter)),
            NextIter is CurrentIter + 1,
            assertz(detector_iteration(DetectorID, NextIter)),
            debug_print('New term recorded, next iteration: ~w', [NextIter]),
            IsCycle = false
        )
    ).

% Execute a goal with cycle detection
with_cycle_detection(DetectorID, Goal, MaxIter, Result) :-
    debug_print('Starting cycle detection for goal with max iterations: ~w', [MaxIter]),
    % Initialize detector with custom max iterations
    retractall(detector_config(DetectorID, _)),
    assertz(detector_config(DetectorID, [
        hash_method(term_hash),
        max_iterations(MaxIter),
        semantic_check_threshold(10),
        size_growth_limit(2.0)
    ])),
    retractall(detector_iteration(DetectorID, _)),
    assertz(detector_iteration(DetectorID, 0)),
    
    % Execute the goal
    debug_print('Executing goal with cycle detection'),
    call(Goal, Result),
    debug_print('Goal completed successfully').

% Clear a specific detector
clear_detector(DetectorID) :-
    debug_print('Clearing detector: ~w', [DetectorID]),
    retractall(detector_state(DetectorID, _, _)),
    retractall(detector_config(DetectorID, _)),
    retractall(detector_iteration(DetectorID, _)).

% Reset all detectors
reset_all_detectors :-
    debug_print('Resetting all cycle detectors'),
    retractall(detector_state(_, _, _)),
    retractall(detector_config(_, _)),
    retractall(detector_iteration(_, _)).

% Hash methods
term_hash(Term, Hash) :-
    term_string(Term, TermString),
    atom_string(HashAtom, TermString),
    Hash = HashAtom.

% Size-based hash (for detecting size growth)
size_hash(Term, Hash) :-
    term_size(Term, Size),
    Hash = size(Size).

% Calculate term size
term_size(Term, Size) :-
    (atomic(Term) ->
        Size = 1
    ; compound(Term) ->
        Term =.. [_|Args],
        maplist(term_size, Args, ArgSizes),
        sumlist(ArgSizes, ArgsSum),
        Size is ArgsSum + 1
    ;
        Size = 1
    ).
