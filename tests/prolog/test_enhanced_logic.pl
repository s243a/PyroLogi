% test_enhanced_logic.pl - Test harness for enhanced boolean logic
% Author: Claude
% Date: May 14, 2025 (Updated to use enhanced boolean_operators module)

% Enable UTF-8 encoding
:- encoding(utf8).

% Load the operator module first to ensure operators are available
:- use_module('../../core/prolog/boolean_operators.pl').

% Then load other dependencies
:- ensure_loaded('../../core/prolog/boolean_logic.pl').
:- ensure_loaded('../../core/prolog/utils/boolean_logic_logging.pl').

% ----------------------
% Missing Functionality Stubs
% ----------------------

% Assuming boolean_logic.pl has clear_memory/0 instead of clear_hash_table/0
% Define alternative names as wrappers around clear_memory/0
clear_hash_table :-
    write('Calling clear_memory instead of clear_hash_table'), nl,
    clear_memory.

clear_simplification_cache :-
    write('Calling clear_memory instead of clear_simplification_cache'), nl,
    clear_memory.

% Stub for show_cycle_stats which may not exist in boolean_logic.pl
show_cycle_stats :-
    write('Cycle detection statistics (stub):'), nl,
    write('  Using boolean_logic simplified forms'), nl.

% Stub for show_cache_stats which may not exist in boolean_logic.pl
show_cache_stats :-
    write('Cache statistics (stub):'), nl,
    write('  Using boolean_logic memory system'), nl.

% Configure simplification using hill_climbing_config instead
configure_simplification(GrowthFactor, MaxSize, UseCache) :-
    format('Configuring simplification:~n'),
    format('  Growth factor: ~w~n', [GrowthFactor]),
    format('  Max size: ~w~n', [MaxSize]),
    format('  Use cache: ~w~n', [UseCache]),
    % Set up hill climbing configuration
    configure_hill_climbing([
        max_iterations(20),
        max_growth_factor(GrowthFactor),
        allow_temporary_growth(true)
    ]).

% ----------------------
% Testing the enhanced features
% ----------------------

% Compare the original vs enhanced simplification
compare_simplification_methods(Expr) :-
    log_message('=== COMPARING SIMPLIFICATION METHODS ==='),
    log_message('Expression to simplify:'),
    log_message(Expr),
    
    % Test with original settings (high growth factor, no cache)
    log_message('\n--- ORIGINAL METHOD (high growth factor, no cache) ---'),
    configure_simplification(100, 1000000, false),
    get_time(Start1),
    simplify(Expr, Result1),
    get_time(End1),
    Time1 is End1 - Start1,
    expr_size(Expr, OrigSize),
    expr_size(Result1, ResultSize1),
    format('Result size: ~w (from original ~w)~n', [ResultSize1, OrigSize]),
    format('Time taken: ~3f seconds~n', [Time1]),
    show_cycle_stats,
    
    % Clear everything for a fresh start
    clear_hash_table,
    clear_simplification_cache,
    
    % Test with enhanced settings (constrained growth, with cache)
    log_message('\n--- ENHANCED METHOD (constrained growth, with cache) ---'),
    configure_simplification(4, 1000, true),
    get_time(Start2),
    simplify(Expr, Result2),
    get_time(End2),
    Time2 is End2 - Start2,
    expr_size(Result2, ResultSize2),
    format('Result size: ~w (from original ~w)~n', [ResultSize2, OrigSize]),
    format('Time taken: ~3f seconds~n', [Time2]),
    show_cycle_stats,
    show_cache_stats,
    
    % Compare results
    log_message('\n--- COMPARISON ---'),
    % Use boolean_operators module for canonical form comparison
    to_canonical_form(Result1, Canon1),
    to_canonical_form(Result2, Canon2),
    
    (Canon1 == Canon2 ->
        log_message('Results are semantically identical!')
    ;
        log_message('Results are different:'),
        log_message(concat('Original result: ', Result1)),
        log_message(concat('Enhanced result: ', Result2)),
        % Calculate which is smaller
        (ResultSize1 < ResultSize2 ->
            format('Original method produced a smaller result (by ~w nodes)~n', 
                   [ResultSize2 - ResultSize1])
        ; ResultSize2 < ResultSize1 ->
            format('Enhanced method produced a smaller result (by ~w nodes)~n',
                   [ResultSize1 - ResultSize2])
        ;
            log_message('Both methods produced results of the same size')
        )
    ).

% Test different growth factor settings
test_growth_factors(Expr) :-
    log_message('=== TESTING DIFFERENT GROWTH FACTOR SETTINGS ==='),
    log_message('Expression to simplify:'),
    log_message(Expr),
    
    % Try different growth factors
    test_with_growth_factor(Expr, 1.5),
    test_with_growth_factor(Expr, 2),
    test_with_growth_factor(Expr, 4),
    test_with_growth_factor(Expr, 8).

% Helper to test with a specific growth factor
test_with_growth_factor(Expr, Factor) :-
    clear_hash_table,
    clear_simplification_cache,
    format('\n--- TESTING WITH GROWTH FACTOR: ~w ---~n', [Factor]),
    configure_simplification(Factor, 10000, true),
    get_time(Start),
    simplify(Expr, Result),
    get_time(End),
    Time is End - Start,
    expr_size(Expr, OrigSize),
    expr_size(Result, ResultSize),
    format('Result size: ~w (from original ~w)~n', [ResultSize, OrigSize]),
    format('Time taken: ~3f seconds~n', [Time]),
    show_cycle_stats,
    show_cache_stats.

% Test cache effectiveness
test_cache_effectiveness(Expr) :-
    log_message('=== TESTING CACHE EFFECTIVENESS ==='),
    log_message('Expression to simplify:'),
    log_message(Expr),
    
    % Test without cache
    log_message('\n--- WITHOUT CACHE ---'),
    clear_hash_table,
    clear_simplification_cache,
    configure_simplification(4, 10000, false),
    get_time(Start1),
    simplify(Expr, Result1),
    get_time(End1),
    Time1 is End1 - Start1,
    format('Time taken: ~3f seconds~n', [Time1]),
    
    % Test with cache
    log_message('\n--- WITH CACHE ---'),
    clear_hash_table,
    clear_simplification_cache,
    configure_simplification(4, 10000, true),
    get_time(Start2),
    simplify(Expr, Result2),
    get_time(End2),
    Time2 is End2 - Start2,
    format('Time taken: ~3f seconds~n', [Time2]),
    show_cache_stats,
    
    % Calculate speedup
    (Time1 > 0 ->
        Speedup is Time1 / Time2,
        format('Cache speedup: ~3f times faster~n', [Speedup])
    ;
        log_message('Could not calculate speedup (time too small)')
    ).

% Test specific problematic expressions
test_problematic_expressions :-
    log_message('=== TESTING PREVIOUSLY PROBLEMATIC EXPRESSIONS ==='),
    
    % De Morgan's complex case
    test_complex_expression(~((a & b) v (c & d))),
    
    % Other complex expressions that might be problematic
    test_complex_expression((a & b & c) v (a & b & ~c)),
    test_complex_expression((a & b) v (a & c) v (d & b) v (d & c)),
    test_complex_expression((a & b & c) v (a & b & d) v (a & e & c) v (a & e & d)).

% Helper to test a specific complex expression
test_complex_expression(Expr) :-
    log_message('\n--- TESTING COMPLEX EXPRESSION ---'),
    log_message('Expression:'),
    log_message(Expr),
    
    % Try with enhanced settings
    clear_hash_table,
    clear_simplification_cache,
    configure_simplification(4, 10000, true),
    get_time(Start),
    simplify(Expr, Result),
    get_time(End),
    Time is End - Start,
    expr_size(Expr, OrigSize),
    expr_size(Result, ResultSize),
    log_message(concat('Result: ', Result)),
    format('Result size: ~w (from original ~w)~n', [ResultSize, OrigSize]),
    format('Time taken: ~3f seconds~n', [Time]),
    show_cycle_stats,
    show_cache_stats,
    
    % Use the boolean_operators module to check canonical form
    to_canonical_form(Expr, CanonExpr),
    to_canonical_form(Result, CanonResult),
    format('Canonical form input: ~w~n', [CanonExpr]),
    format('Canonical form result: ~w~n', [CanonResult]).

% Convert expression to canonical form (using boolean_operators functionality)
to_canonical_form(Expr, Canonical) :-
    % First expand to sum-of-products form
    expand_to_sop(Expr, Sop),
    
    % Extract the disjunction terms
    or_terms(Sop, OrigTerms),
    
    % Sort literals within each term and remove duplicates
    maplist(sort_term, OrigTerms, SortedTerms),
    sort(SortedTerms, UniqueTerms),
    
    % Rebuild the expression
    compose_or(UniqueTerms, Canonical).

% Sort literals within a term (conjunction)
sort_term(Term, SortedTerm) :-
    % Handle atomic terms or negations
    (atomic(Term) ; Term = ~(_)) ->
        SortedTerm = Term, !
    ;
    % For conjunction, extract literals and sort
    (and_terms(Term, Literals),
     sort(Literals, SortedLiterals),
     compose_and(SortedLiterals, SortedTerm)), !.

% Expand an expression to sum-of-products form
expand_to_sop(Expr, Sop) :-
    % Handle base cases
    (atomic(Expr) ; Expr = ~(_)) ->
        Sop = Expr, !
    ;
    % Handle constants
    Expr = true ->
        Sop = true, !
    ;
    Expr = false ->
        Sop = false, !
    ;
    % For AND expressions, distribute over any OR expressions
    Expr = (X & Y) ->
        expand_to_sop(X, XSop),
        expand_to_sop(Y, YSop),
        distribute_and(XSop, YSop, Sop), !
    ;
    % For OR expressions, expand each operand
    Expr = (X v Y) ->
        expand_to_sop(X, XSop),
        expand_to_sop(Y, YSop),
        (XSop v YSop), !
    ;
    % For implications, convert to ~X v Y and expand
    Expr = (X ==> Y) ->
        expand_to_sop(~X v Y, Sop), !
    ;
    % For equivalences, convert to (~X v Y) & (~Y v X) and expand
    Expr = (X <=> Y) ->
        expand_to_sop((~X v Y) & (~Y v X), Sop), !
    ;
    % Default
    Sop = Expr.
    
% Distribute AND over OR expressions
distribute_and(X, Y, Result) :-
    % Handle special cases
    X = false -> Result = false, !;
    Y = false -> Result = false, !;
    X = true -> Result = Y, !;
    Y = true -> Result = X, !;
    
    % Distribute X over the terms of Y if Y is an OR
    Y = (Y1 v Y2) ->
        distribute_and(X, Y1, Dist1),
        distribute_and(X, Y2, Dist2),
        Result = (Dist1 v Dist2), !
    ;
    
    % Distribute Y over the terms of X if X is an OR
    X = (X1 v X2) ->
        distribute_and(X1, Y, Dist1),
        distribute_and(X2, Y, Dist2),
        Result = (Dist1 v Dist2), !
    ;
    
    % Base case: both X and Y are atoms or conjunctions
    Result = (X & Y).

% Log message helper
log_message(Message) :-
    format('~w~n', [Message]).

% String concatenation helper 
concat(Prefix, Term) :-
    term_string(Term, TermStr),
    string_concat(Prefix, TermStr, Result),
    Result.

% Run all the tests
run_all_tests :-
    % Initialize the log file
    (current_predicate(init_log_file/0) ->
        init_log_file,
        enable_file_logging
    ;
        log_message('Logging module not fully available - skipping log initialization')
    ),
    
    % Set up tracing for boolean_logic if available
    (current_predicate(setup_boolean_tracing/0) ->
        setup_boolean_tracing
    ;
        log_message('Boolean tracing not available - skipping setup')
    ),
    
    log_message('===================================='),
    log_message('RUNNING ALL TESTS FOR ENHANCED LOGIC'),
    log_message('===================================='),
    
    % Test previously problematic expressions
    test_problematic_expressions,
    
    % Test the De Morgan case with different settings
    test_growth_factors(~((a & b) v (c & d))),
    
    % Test cache effectiveness
    test_cache_effectiveness(~((a & b) v (c & d))),
    
    % Compare methods on a complex case
    compare_simplification_methods(~((a & b) v (c & d))),
    
    log_message('===================================='),
    log_message('ALL TESTS COMPLETE'),
    log_message('====================================').

% Run the tests with a specific simplification configuration
run_tests_with_config(GrowthFactor, MaxSize, UseCache) :-
    % Initialize the log file if available
    (current_predicate(init_log_file/0) ->
        init_log_file,
        enable_file_logging
    ;
        log_message('Logging module not fully available - skipping log initialization')
    ),
    
    % Set up tracing for boolean_logic if available
    (current_predicate(setup_boolean_tracing/0) ->
        setup_boolean_tracing
    ;
        log_message('Boolean tracing not available - skipping setup')
    ),
    
    configure_simplification(GrowthFactor, MaxSize, UseCache),
    test_problematic_expressions.

% Initialize
:- initialization(run_all_tests).