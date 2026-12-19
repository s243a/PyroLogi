% example_usage.pl - Example usage of the hybrid Boolean simplifier
% This shows how to integrate the hybrid simplifier into your Symbolic Logic system

% Load required modules directly - not module syntax
:- ensure_loaded('boolean_logic.pl').
:- ensure_loaded('unified_hybrid_simplifier.pl').
:- ensure_loaded('espresso_prolog.pl').

% ----------------------
% System Initialization
% ----------------------

% Initialize the hybrid Boolean simplification system
initialize_system :-
    % Check available Espresso engines
    list_available_engines,
    
    % Configure hybrid simplifier with optimal settings
    configure_hybrid([
        trace_simplification(false),         % Disable tracing for production use
        rule_based_first(true),              % Try rule-based first (fastest for simple cases)
        espresso_enabled(true),              % Enable Espresso fallback
        max_rule_based_vars(10),             % Max variables for pure rule-based
        max_truth_table_vars(6),             % Max variables for truth table approach
        min_espresso_vars(7),                % Min variables to consider Espresso
        max_rule_based_terms(20),            % Max terms for pure rule-based
        min_espresso_terms(15),              % Min terms to consider Espresso
        preferred_engines([prolog, c_bridge, batch_bridge]) % Engine preference order
    ]),
    
    format('Hybrid Boolean simplification system initialized successfully.~n').

% List available Espresso engines
list_available_engines :-
    writeln('Available Espresso engines:'),
    writeln('- prolog (built-in implementation)'),
    findall(Engine, (espresso_engine_available(Engine(true)), Engine \= prolog), ExternalEngines),
    (ExternalEngines = [] -> 
        writeln('- No external engines available')
    ;
        print_external_engines(ExternalEngines)
    ).

% Print available external engines
print_external_engines([]).
print_external_engines([Engine|Rest]) :-
    format('- ~w (external implementation)~n', [Engine]),
    print_external_engines(Rest).

% Set preferred Espresso engine
set_espresso_engine(Engine) :-
    configure_espresso(Engine),
    format('Espresso engine set to ~w~n', [Engine]).

% ----------------------
% Main API Functions
% ----------------------

% Simplify a Boolean expression using the hybrid approach
simplify_expression(Expr, Result) :-
    simplify_hybrid(Expr, Result).

% Simplify an expression and explain the approach used
simplify_and_explain(Expr, Result) :-
    % Enable tracing to see which approach is used
    configure_hybrid([trace_simplification(true)]),
    
    format('Simplifying expression: ~w~n', [Expr]),
    
    % Count variables and terms for diagnostics
    count_variables(Expr, VarCount),
    count_terms(Expr, TermCount),
    format('Expression stats: ~w variables, ~w terms~n', [VarCount, TermCount]),
    
    % Time the simplification
    get_time(Start),
    simplify_hybrid(Expr, Result),
    get_time(End),
    Time is End - Start,
    
    % Calculate size reduction
    expr_size(Expr, OrigSize),
    expr_size(Result, ResultSize),
    
    % Display results
    format('~nSimplified result: ~w~n', [Result]),
    format('Time taken: ~3f seconds~n', [Time]),
    format('Original size: ~w, Result size: ~w~n', [OrigSize, ResultSize]),
    
    % Calculate improvement percentage
    (OrigSize > ResultSize ->
        Improvement is ((OrigSize - ResultSize) / OrigSize) * 100,
        format('Size reduction: ~2f%~n', [Improvement])
    ;
        format('No size reduction.~n')
    ),
    
    % Restore default configuration
    configure_hybrid([trace_simplification(false)]).

% ----------------------
% Test Function
% ----------------------

% Test the hybrid simplifier on a specific expression
test_expression(Expr) :-
    format('~n===== TESTING EXPRESSION =====~n'),
    format('Expression: ~w~n', [Expr]),
    
    % Compare different approaches
    
    % 1. Rule-based simplification
    get_time(RuleStart),
    simplify(Expr, RuleResult),
    get_time(RuleEnd),
    RuleTime is RuleEnd - RuleStart,
    expr_size(RuleResult, RuleSize),
    
    % 2. Truth table simplification (if applicable)
    (count_variables(Expr, VarCount), VarCount =< 6 ->
        get_time(TTStart),
        truth_table_simplify(Expr, TTResult),
        get_time(TTEnd),
        TTTime is TTEnd - TTStart,
        expr_size(TTResult, TTSize)
    ;
        TTResult = 'skipped (too many variables)',
        TTTime = 0,
        TTSize = 999999
    ),
    
    % 3. Espresso simplification
    get_time(EspStart),
    espresso_prolog:minimize(Expr, EspResult),
    get_time(EspEnd),
    EspTime is EspEnd - EspStart,
    expr_size(EspResult, EspSize),
    
    % 4. Hybrid simplification
    get_time(HybridStart),
    simplify_hybrid(Expr, HybridResult),
    get_time(HybridEnd),
    HybridTime is HybridEnd - HybridStart,
    expr_size(HybridResult, HybridSize),
    
    % Display results in a table format
    format('~n-------------------------------------------------~n'),
    format('| Method      | Result             | Size | Time (s) |~n'),
    format('|-------------|--------------------| ---- |----------|~n'),
    format('| Rule-based  | ~w | ~4d | ~8f |~n', [RuleResult, RuleSize, RuleTime]),
    format('| Truth table | ~w | ~4d | ~8f |~n', [TTResult, TTSize, TTTime]),
    format('| Espresso    | ~w | ~4d | ~8f |~n', [EspResult, EspSize, EspTime]),
    format('| Hybrid      | ~w | ~4d | ~8f |~n', [HybridResult, HybridSize, HybridTime]),
    format('-------------------------------------------------~n'),
    
    % Determine best method (smallest size, then fastest time)
    find_best_method(
        [rule_based-RuleResult-RuleTime-RuleSize,
         truth_table-TTResult-TTTime-TTSize,
         espresso-EspResult-EspTime-EspSize,
         hybrid-HybridResult-HybridTime-HybridSize],
        BestMethod-BestResult-_-_),
    
    format('~nBest method: ~w produced ~w~n', [BestMethod, BestResult]),
    format('===== END OF TEST =====~n~n').

% Find the best method based on size and time
find_best_method(Methods, BestMethod) :-
    % Filter out skipped methods
    include(is_valid_method, Methods, ValidMethods),
    
    % Sort by size, then by time
    maplist(method_to_score, ValidMethods, ScoredMethods),
    keysort(ScoredMethods, [_-BestMethod|_]).

% Check if a method was successfully executed
is_valid_method(_-Result-_-_) :-
    \+ Result = 'skipped (too many variables)'.

% Convert method result to sortable score
method_to_score(Method-Result-Time-Size, Size-Time-Method-Result).

% ----------------------
% Test Specific Patterns
% ----------------------

% Test all the special pattern handling
test_special_patterns :-
    writeln('Testing special pattern simplification:'),
    writeln('======================================'),
    
    test_pattern('(a and b) or (a and c) -> a and (b or c)', 
                ((a and b) or (a and c)), (a and (b or c))),
    
    test_pattern('(a and b) or (a and not(b)) -> a',
                ((a and b) or (a and not(b))), a),
    
    test_pattern('(a and not(b)) or (a and b) -> a',
                ((a and not(b)) or (a and b)), a),
    
    test_pattern('(a and b and c) or (a and b and not(c)) -> a and b',
                ((a and b and c) or (a and b and not(c))), (a and b)),
    
    test_pattern('(a and b) or (a and c) or (d and b) or (d and c) -> (a or d) and (b or c)',
                ((a and b) or (a and c) or (d and b) or (d and c)), ((a or d) and (b or c))),
    
    test_pattern('Complex factoring',
                ((a and b and c) or (a and b and d) or (a and e and c) or (a and e and d)),
                (a and ((b or e) and (c or d)))).

% Test a specific pattern
test_pattern(Description, Input, Expected) :-
    format('~nTesting: ~w~n', [Description]),
    format('Input: ~w~n', [Input]),
    
    % Try rule-based simplification
    simplify(Input, RuleResult),
    format('Rule-based result: ~w~n', [RuleResult]),
    
    % Try special pattern matching
    (try_special_patterns(Input, PatternResult) ->
        format('Pattern matching result: ~w~n', [PatternResult])
    ;
        format('Pattern matching: No pattern matched~n')
    ),
    
    % Try hybrid simplification
    simplify_hybrid(Input, HybridResult),
    format('Hybrid result: ~w~n', [HybridResult]),
    
    % Check against expected result
    format('Expected result: ~w~n', [Expected]),
    (terms_equal(HybridResult, Expected) ->
        format('Verdict: ✓ (Matched expected result)~n')
    ;
        format('Verdict: ✗ (Did not match expected result)~n')
    ).

% ----------------------
% Usage Examples
% ----------------------

% Example expression (4-bit magnitude comparator)
example_expr((
    (a3 and not(b3)) or
    (a3 and b3 and a2 and not(b2)) or
    (a3 and b3 and a2 and b2 and a1 and not(b1)) or
    (a3 and b3 and a2 and b2 and a1 and b1 and a0 and not(b0))
)).

% Run a demo when loaded
demo :-
    initialize_system,
    example_expr(Expr),
    simplify_and_explain(Expr, Result),
    format('~nDemo completed. Expression simplified to: ~w~n', [Result]).

% Benchmark several test cases
benchmark :-
    writeln('Running benchmark suite:'),
    writeln('========================'),
    
    % Simple complementation case
    benchmark_case((a and b) or (a and not(b))),
    
    % Nested factoring
    benchmark_case((a and b) or (a and c) or (d and b) or (d and c)),
    
    % Complex factoring
    benchmark_case((a and b and c) or (a and b and d) or (a and e and c) or (a and e and d)),
    
    % 4-bit magnitude comparator
    example_expr(MagComp),
    benchmark_case(MagComp).

% Benchmark a single case
benchmark_case(Expr) :-
    format('~nBenchmarking: ~w~n', [Expr]),
    
    % Rule-based simplification
    get_time(RuleStart),
    simplify(Expr, RuleResult),
    get_time(RuleEnd),
    RuleTime is RuleEnd - RuleStart,
    expr_size(RuleResult, RuleSize),
    
    % Hybrid simplification
    get_time(HybridStart),
    simplify_hybrid(Expr, HybridResult),
    get_time(HybridEnd),
    HybridTime is HybridEnd - HybridStart,
    expr_size(HybridResult, HybridSize),
    
    % Output results
    format('Rule-based: ~w (~d nodes, ~3f s)~n', [RuleResult, RuleSize, RuleTime]),
    format('Hybrid: ~w (~d nodes, ~3f s)~n', [HybridResult, HybridSize, HybridTime]),
    
    % Compare results
    (HybridSize < RuleSize ->
        SizeImprovement is ((RuleSize - HybridSize) / RuleSize) * 100,
        format('Hybrid is ~2f% smaller~n', [SizeImprovement])
    ; HybridSize > RuleSize ->
        format('Rule-based is better (hybrid is larger)~n')
    ;
        format('Same size~n')
    ),
    
    (HybridTime < RuleTime ->
        SpeedupFactor is RuleTime / HybridTime,
        format('Hybrid is ~2f times faster~n', [SpeedupFactor])
    ; HybridTime > RuleTime ->
        SlowdownFactor is HybridTime / RuleTime,
        format('Hybrid is ~2f times slower~n', [SlowdownFactor])
    ;
        format('Same speed~n')
    ).

% Test the system with the integration test cases
run_integration_tests :-
    writeln('Running integration tests:'),
    writeln('========================='),
    
    test_expression((a and b) or (a and c)),
    test_expression((a and b) or (a and not(b))),
    test_expression((a and b and c) or (a and b and not(c))),
    test_expression((a and b) or (a and c) or (d and b) or (d and c)),
    test_expression((a and b and c) or (a and b and d) or (a and e and c) or (a and e and d)),
    test_expression((a and b and c) or (a and b and d) or (a and b and e) or
                   (a and c and d) or (a and c and e) or (a and d and e) or
                   (b and c and d) or (b and c and e) or (b and d and e)),
    
    writeln('Integration tests completed.').

% Uncomment to run demo or benchmark when module is loaded
% :- initialization(demo).
% :- initialization(benchmark).
% :- initialization(run_integration_tests).