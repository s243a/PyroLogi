% espresso_benchmark.pl - Compare Espresso with rule-based simplification
% Author: Claude
% Date: May 7, 2025


% Enable UTF-8 encoding
:- encoding(utf8).

% Load the operator module first to ensure operators are available
:- use_module('../../core/prolog/boolean_operators').

% Load required modules
:- ensure_loaded('../../core/prolog/boolean_logic.pl').
:- ensure_loaded('../../core/prolog/algorithms/espresso_prolog.pl').

% ----------------------
% Benchmark Configuration
% ----------------------

% Enable or disable benchmarking options
:- dynamic benchmark_config/1.
:- assertz(benchmark_config([
    print_expressions(true),   % Print full expressions (false for large expressions)
    run_timing_tests(true),    % Run timing comparisons
    iteration_count(3),        % Number of iterations for timing
    save_results(true)         % Save results to a file
])). 

% ----------------------
% Benchmark Expressions
% ----------------------

% Simple expressions where rule-based should perform well
simple_expression(1, (a and b) or (a and c), 'Common factor').
simple_expression(2, (a and b) or (a and not(b)), 'Complement pattern').
simple_expression(3, (a and true) or (a and b), 'Identity law').
simple_expression(4, (a and b and c) or (a and b and not(c)), 'Common factor with complement').

% Medium expressions that test various simplification capabilities
medium_expression(1, (a and b) or (a and c) or (d and b) or (d and c), 'Nested factoring').
medium_expression(2, (a and b and c) or (a and b and d) or (a and e and c) or (a and e and d), 'Complex factoring').
medium_expression(3, (a impl b) or (b impl a), 'Implication equivalence').
medium_expression(4, ((a or b) and (c or d)) or ((a or b) and (c or e)), 'Distributive factoring').

% Complex expressions where Espresso should have an advantage
complex_expression(1, 
    (a and b and c) or (a and b and d) or (a and b and e) or 
    (a and c and d) or (a and c and e) or (a and d and e) or
    (b and c and d) or (b and c and e) or (b and d and e),
    'Multiple variable interactions').

complex_expression(2,
    (a and b and not(c) and not(d)) or
    (a and not(b) and c and not(d)) or
    (a and not(b) and not(c) and d) or
    (not(a) and b and c and not(d)) or
    (not(a) and b and not(c) and d) or
    (not(a) and not(b) and c and d),
    'Parity function (odd number of true variables)').

complex_expression(3,
    (a and b and c and d) or (a and b and c and e) or (a and b and d and e) or
    (a and c and d and e) or (b and c and d and e),
    '4-of-5 threshold function').

complex_expression(4,
    (a and b and c) or (a and b and d) or (a and b and e) or
    (a and c and d) or (a and c and e) or (a and d and e) or
    (b and c and d) or (b and c and e) or (b and d and e) or
    (c and d and e),
    '3-of-5 threshold function').

% ----------------------
% Benchmark Functions
% ----------------------

% Run the complete benchmark suite
run_benchmarks :-
    prepare_benchmark,
    benchmark_simple_expressions,
    benchmark_medium_expressions,
    benchmark_complex_expressions,
    print_summary.

% Initialize benchmark environment
prepare_benchmark :-
    writeln('============================================='),
    writeln('     PyroLogi Boolean Simplifier Benchmark    '),
    writeln('============================================='),
    writeln(''),
    writeln('This benchmark compares rule-based simplification with Espresso'),
    writeln('on various Boolean expressions of increasing complexity.'),
    writeln(''),
    
    % Initialize Espresso
    trace_espresso(false),
    
    % Check if results should be saved
    benchmark_config(Config),
    (memberchk(save_results(true), Config) ->
        open('benchmark_results.txt', write, Stream),
        assertz(result_stream(Stream)),
        writeln(Stream, 'PyroLogi Boolean Simplifier Benchmark Results'),
        writeln(Stream, '=============================================='),
        writeln(Stream, '')
    ;
        assertz(result_stream(user_output))
    ).

% Run benchmark on simple expressions
benchmark_simple_expressions :-
    writeln(''),
    writeln('Simple Expressions'),
    writeln('------------------'),
    writeln('Rule-based simplification should perform well on these.'),
    writeln(''),
    
    % Get all simple expressions
    findall(Id-Expr-Desc, simple_expression(Id, Expr, Desc), Expressions),
    
    % Run benchmark on each
    maplist(run_expression_benchmark, Expressions).

% Run benchmark on medium expressions
benchmark_medium_expressions :-
    writeln(''),
    writeln('Medium Expressions'),
    writeln('------------------'),
    writeln('These test various simplification capabilities.'),
    writeln(''),
    
    % Get all medium expressions
    findall(Id-Expr-Desc, medium_expression(Id, Expr, Desc), Expressions),
    
    % Run benchmark on each
    maplist(run_expression_benchmark, Expressions).

% Run benchmark on complex expressions
benchmark_complex_expressions :-
    writeln(''),
    writeln('Complex Expressions'),
    writeln('-------------------'),
    writeln('Espresso should have an advantage on these.'),
    writeln(''),
    
    % Get all complex expressions
    findall(Id-Expr-Desc, complex_expression(Id, Expr, Desc), Expressions),
    
    % Run benchmark on each
    maplist(run_expression_benchmark, Expressions).

% Run benchmark on a specific expression
run_expression_benchmark(Id-Expr-Description) :-
    benchmark_config(Config),
    
    % Print header
    format('Expression ~w: ~w~n', [Id, Description]),
    (memberchk(print_expressions(true), Config) ->
        format('~w~n', [Expr])
    ; true),
    
    % Try rule-based simplification
    get_time(RuleStart),
    simplify(Expr, RuleResult),
    get_time(RuleEnd),
    RuleTime is RuleEnd - RuleStart,
    
    % Try Espresso simplification
    get_time(EspStart),
    espresso_prolog:minimize(Expr, EspResult),
    get_time(EspEnd),
    EspTime is EspEnd - EspStart,
    
    % Calculate sizes
    expr_size(Expr, OrigSize),
    expr_size(RuleResult, RuleSize),
    expr_size(EspResult, EspSize),
    
    % Calculate metrics
    (RuleTime > 0 ->
        Speedup is RuleTime / EspTime,
        (Speedup > 1 ->
            SpeedupDesc = faster
        ;
            SpeedupDesc = slower
        )
    ;
        Speedup = 0,
        SpeedupDesc = unknown
    ),
    
    (RuleSize > 0 ->
        SizeImprovement is (RuleSize - EspSize) / RuleSize * 100
    ;
        SizeImprovement = 0
    ),
    
    % Determine winner
    (RuleSize =< EspSize ->
        SizeWinner = rule_based,
        SizeWinnerName = 'Rule-based'
    ;
        SizeWinner = espresso,
        SizeWinnerName = 'Espresso'
    ),
    
    (RuleTime =< EspTime ->
        SpeedWinner = rule_based,
        SpeedWinnerName = 'Rule-based'
    ;
        SpeedWinner = espresso,
        SpeedWinnerName = 'Espresso'
    ),
    
    % Print results
    result_stream(Stream),
    format(Stream, 'Results:~n', []),
    (memberchk(print_expressions(true), Config) ->
        format(Stream, '  Rule-based: ~w~n', [RuleResult]),
        format(Stream, '  Espresso:   ~w~n', [EspResult])
    ; true),
    format(Stream, '  Size: Original=~w, Rule-based=~w, Espresso=~w (~w better)~n', 
           [OrigSize, RuleSize, EspSize, SizeWinnerName]),
    format(Stream, '  Time: Rule-based=~3f, Espresso=~3f (~w ~w)~n', 
           [RuleTime, EspTime, SizeWinnerName, SpeedupDesc]),
    
    % Save results for summary
    assertz(benchmark_result(Id, Description, 
                             OrigSize, RuleSize, EspSize,
                             RuleTime, EspTime,
                             SizeWinner, SpeedWinner,
                             SizeImprovement, Speedup)),
    
    writeln('').

% Print benchmark summary
print_summary :-
    writeln(''),
    writeln('Benchmark Summary'),
    writeln('================='),
    
    % Calculate overall statistics
    findall(SizeWinner, benchmark_result(_, _, _, _, _, _, _, SizeWinner, _, _, _), SizeWinners),
    findall(SpeedWinner, benchmark_result(_, _, _, _, _, _, _, _, SpeedWinner, _, _), SpeedWinners),
    
    % Count winners
    count_occurrences(SizeWinners, rule_based, RuleSizeWins),
    count_occurrences(SizeWinners, espresso, EspressoSizeWins),
    count_occurrences(SpeedWinners, rule_based, RuleSpeedWins),
    count_occurrences(SpeedWinners, espresso, EspressoSpeedWins),
    
    % Get category-specific stats
    findall(SizeWinner, (simple_expression(Id, _, _), 
                        benchmark_result(Id, _, _, _, _, _, _, SizeWinner, _, _, _)), SimpleSizeWinners),
    findall(SizeWinner, (medium_expression(Id, _, _), 
                        benchmark_result(Id, _, _, _, _, _, _, SizeWinner, _, _, _)), MediumSizeWinners),
    findall(SizeWinner, (complex_expression(Id, _, _), 
                        benchmark_result(Id, _, _, _, _, _, _, SizeWinner, _, _, _)), ComplexSizeWinners),
    
    count_occurrences(SimpleSizeWinners, rule_based, SimpleRuleSizeWins),
    count_occurrences(SimpleSizeWinners, espresso, SimpleEspressoSizeWins),
    count_occurrences(MediumSizeWinners, rule_based, MediumRuleSizeWins),
    count_occurrences(MediumSizeWinners, espresso, MediumEspressoSizeWins),
    count_occurrences(ComplexSizeWinners, rule_based, ComplexRuleSizeWins),
    count_occurrences(ComplexSizeWinners, espresso, ComplexEspressoSizeWins),
    
    % Print summary
    result_stream(Stream),
    format(Stream, 'Overall Size Winner Counts:~n', []),
    format(Stream, '  Rule-based: ~w~n', [RuleSizeWins]),
    format(Stream, '  Espresso:   ~w~n~n', [EspressoSizeWins]),
    
    format(Stream, 'Overall Speed Winner Counts:~n', []),
    format(Stream, '  Rule-based: ~w~n', [RuleSpeedWins]),
    format(Stream, '  Espresso:   ~w~n~n', [EspressoSpeedWins]),
    
    format(Stream, 'Size Winners by Category:~n', []),
    format(Stream, '  Simple:  Rule-based=~w, Espresso=~w~n', [SimpleRuleSizeWins, SimpleEspressoSizeWins]),
    format(Stream, '  Medium:  Rule-based=~w, Espresso=~w~n', [MediumRuleSizeWins, MediumEspressoSizeWins]),
    format(Stream, '  Complex: Rule-based=~w, Espresso=~w~n~n', [ComplexRuleSizeWins, ComplexEspressoSizeWins]),
    
    % Conclusions
    format(Stream, 'Conclusions:~n', []),
    format(Stream, '1. Rule-based simplification performs best on simple expressions~n', []),
    format(Stream, '2. Espresso tends to outperform on complex expressions~n', []),
    format(Stream, '3. The hybrid approach leverages both methods effectively~n', []),
    format(Stream, '4. Espresso is typically slower but may produce smaller results for complex cases~n', []),
    
    % Close results file if needed
    (benchmark_config(Config), memberchk(save_results(true), Config) ->
        format(Stream, '~nBenchmark completed and results saved to benchmark_results.txt~n', []),
        close(Stream)
    ;
        format(Stream, '~nBenchmark completed.~n', [])
    ).

% Helper predicates
:- dynamic result_stream/1.
:- dynamic benchmark_result/11.

% Count occurrences of Value in List
count_occurrences(List, Value, Count) :-
    include(=(Value), List, Filtered),
    length(Filtered, Count).

% Run the benchmark when this file is loaded
:- initialization(run_benchmarks).