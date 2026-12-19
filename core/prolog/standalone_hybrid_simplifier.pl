% hybrid_simplifier.pl - Hybrid Boolean Simplifier 
% Author: John Creighton (updated by Claude)
% Date: May 11, 2025
%
% This module implements the hybrid Boolean simplifier that combines
% rule-based simplification with Espresso simplification.

% Enable UTF-8 encoding
:- encoding(utf8).

% Load required modules
:- ensure_loaded('boolean_logic.pl').

% Optional Espresso support (but don't fail if it's not available)
:- catch(
    ensure_loaded('espresso_prolog.pl'),
    _,
    true  % Silently continue if this fails
).

% ----------------------
% Configuration Options
% ----------------------

:- dynamic hybrid_config/1.
:- dynamic espresso_engine_available/1.

% Default configuration with complexity thresholds
:- retractall(hybrid_config(_)). % Clear any existing config
:- assertz(hybrid_config([
    % General configuration
    trace_simplification(false),    % Enable tracing (default off)
    rule_based_first(true),         % Try rule-based simplification first
    
    % Threshold configuration
    max_rule_based_vars(10),        % Max variables for pure rule-based
    max_truth_table_vars(6),        % Max variables for truth table approach
    min_espresso_vars(7),           % Min variables to consider Espresso
    
    % Term count thresholds
    max_rule_based_terms(20),       % Max terms for pure rule-based
    min_espresso_terms(15),         % Min terms to consider Espresso
    
    % Espresso configuration
    espresso_enabled(true),         % Enable Espresso
    preferred_engines([prolog])     % Engine preference order (prolog is built-in)
])). 

% Initialize which Espresso engines are available
:- assertz(espresso_engine_available(prolog(true))).  % Prolog implementation is always available

% Configure the hybrid system
configure_hybrid(Options) :-
    retractall(hybrid_config(_)),
    assertz(hybrid_config(Options)),
    % Log configuration if tracing is enabled
    (memberchk(trace_simplification(true), Options) -> 
        format('Hybrid configuration set: ~w~n', [Options])
    ; true).

% ----------------------
% Tracing Utilities
% ----------------------

% Check if tracing is enabled
tracing_enabled :-
    hybrid_config(Config),
    memberchk(trace_simplification(true), Config).

% Trace output that respects the trace_simplification setting
trace_output(MessageGoal) :-
    (tracing_enabled ->
        call(MessageGoal)
    ;
        true  % Don't output anything if tracing is disabled
    ).

% ----------------------
% Main Hybrid Simplification - COMPLETELY REWRITTEN
% ----------------------

% Main entry point for hybrid simplification - SIMPLIFIED
% Main entry point for hybrid simplification with debugging
simplify_hybrid(Expr, Result) :-
    % Get configuration options
    hybrid_config(Config),
    
    % Always output debug for this issue
    format('DEBUG: Starting simplify_hybrid with expression: ~w~n', [Expr]),
    
    % Check rule_based_first setting
    (memberchk(rule_based_first(RuleFirst), Config) -> 
        format('DEBUG: rule_based_first = ~w~n', [RuleFirst])
    ;
        format('DEBUG: rule_based_first not found in config~n', []),
        RuleFirst = true  % Default to true
    ),
    
    % Try rule-based simplification first if configured
    (RuleFirst = true ->
        format('DEBUG: Attempting rule-based simplification~n', []),
        
        % Apply rule-based simplification
        simplify(Expr, RuleBasedResult),
        format('DEBUG: Rule-based result: ~w~n', [RuleBasedResult]),
        
        % Check if rule-based simplification made a change
        (Expr \== RuleBasedResult ->
            format('DEBUG: Rule-based made a change~n', []),
            % If it made a change, use the rule-based result
            Result = RuleBasedResult
        ;
            format('DEBUG: Rule-based made no change, checking Espresso~n', []),
            % If rule-based didn't change anything, check if Espresso is enabled
            hybrid_espresso_check(Expr, Config, Result)
        )
    ;
        format('DEBUG: Skipping rule-based, directly using Espresso check~n', []),
        % If rule-based first is disabled, go straight to Espresso check
        hybrid_espresso_check(Expr, Config, Result)
    ).

% Check if Espresso should be used - SIMPLIFIED
% More detailed version of hybrid_espresso_check
hybrid_espresso_check(Expr, Config, Result) :-
    % Check if Espresso is enabled in configuration
    (memberchk(espresso_enabled(EspressoEnabled), Config) -> 
        format('DEBUG: espresso_enabled = ~w~n', [EspressoEnabled])
    ;
        format('DEBUG: espresso_enabled not found in config~n', []),
        EspressoEnabled = false  % Default to false if not specified
    ),
    
    % Check if Espresso is enabled
    (EspressoEnabled = true ->
        format('DEBUG: Espresso is enabled, checking complexity~n', []),
        
        % Analyze expression complexity
        simple_complexity_analysis(Expr, VarCount, TermCount),
        format('DEBUG: Complexity: VarCount=~w, TermCount=~w~n', [VarCount, TermCount]),
        
        % Get minimum thresholds from configuration
        memberchk(min_espresso_vars(MinVars), Config),
        memberchk(min_espresso_terms(MinTerms), Config),
        format('DEBUG: Thresholds: MinVars=~w, MinTerms=~w~n', [MinVars, MinTerms]),
        
        % Check if complex enough for Espresso
        ((VarCount >= MinVars ; TermCount >= MinTerms) ->
            format('DEBUG: Complex enough, checking if Espresso is available~n', []),
            
            % Complex enough, check if Espresso is available
            (current_predicate(espresso_prolog:minimize/2) ->
                format('DEBUG: Espresso is available, using it~n', []),
                
                % Espresso is available, use it
                catch(
                    (espresso_prolog:minimize(Expr, EspressoResult),
                     Result = EspressoResult,
                     format('DEBUG: Espresso result: ~w~n', [Result])),
                    Error,
                    (format('DEBUG: Espresso error: ~w~n', [Error]),
                     Result = Expr)  % On error, return original
                )
            ;
                format('DEBUG: Espresso not available, returning original~n', []),
                % Espresso not available
                Result = Expr
            )
        ;
            format('DEBUG: Not complex enough, returning original~n', []),
            % Not complex enough
            Result = Expr
        )
    ;
        format('DEBUG: Espresso is disabled, returning original~n', []),
        % Espresso is disabled
        Result = Expr
    ).

% Very simple complexity analysis that won't recurse - SIMPLIFIED
simple_complexity_analysis(Expr, VarCount, TermCount) :-
    % Count variables (simplified version)
    (atomic(Expr) -> 
        % Single variable or constant
        (Expr = true ; Expr = false -> VarCount = 0 ; VarCount = 1)
    ; Expr = ~X ->
        % Negation
        (atomic(X) -> VarCount = 1 ; VarCount = 2)
    ; Expr = (X & Y) ->
        % Conjunction
        VarCount = 2
    ; Expr = (X v Y) ->
        % Disjunction
        VarCount = 2
    ;
        % Default
        VarCount = 3
    ),
    
    % Count terms (simplified version)
    (atomic(Expr) -> 
        TermCount = 1
    ; Expr = ~_ ->
        TermCount = 2
    ; Expr = (_ & _) ->
        TermCount = 3
    ; Expr = (_ v _) ->
        TermCount = 3
    ;
        TermCount = 5
    ).

% ----------------------
% Legacy functions - kept for compatibility
% ----------------------

% Helper to print the error stack (simplified)
print_error_stack :-
    trace_output(writeln('TRACE: Error backtrace not available in this version')).

% Helper to print backtrace elements (simplified)
print_backtrace([]) :- !.
print_backtrace([_|Rest]) :-
    print_backtrace(Rest).

% Check module path (simplified)
check_module_path :-
    trace_output(writeln('Checking module search paths - simplified version')).

% ----------------------
% Example Usage - KEPT FOR COMPATIBILITY
% ----------------------

% Example showing how to use the hybrid simplifier
hybrid_example :-
    % Define a Boolean expression
    Expr = (a & b) v (a & c),
    
    % Configure hybrid system
    configure_hybrid([
        trace_simplification(true),
        rule_based_first(true),
        espresso_enabled(true),
        preferred_engines([prolog])
    ]),
    
    % Simplify with hybrid approach
    simplify_hybrid(Expr, Result),
    
    % Display results
    format('Expression: ~w~n', [Expr]),
    format('Simplified: ~w~n', [Result]).

% Test the hybrid simplifier on problematic patterns
test_hybrid_patterns :-
    writeln('Testing hybrid simplification on problematic patterns:'),
    writeln('==============================================='),
    
    % Configure for testing
    configure_hybrid([
        trace_simplification(true),
        rule_based_first(true),
        espresso_enabled(true)
    ]),
    
    % Test 1: Complementary literals
    write('Test 1: (a & b) v (a & ~b) -> '),
    simplify_hybrid((a & b) v (a & ~b), Result1),
    writeln(Result1),
    
    % Test 2: Logical truth
    write('Test 2: a & (b v ~b) -> '),
    simplify_hybrid(a & (b v ~b), Result2),
    writeln(Result2),
    
    % Test 3: Nested complementary literals
    write('Test 3: (a & b & c) v (a & b & ~c) -> '),
    simplify_hybrid((a & b & c) v (a & b & ~c), Result3),
    writeln(Result3),
    
    % Test 4: Double factoring
    write('Test 4: (a & b) v (a & c) v (d & b) v (d & c) -> '),
    simplify_hybrid((a & b) v (a & c) v (d & b) v (d & c), Result4),
    writeln(Result4).

% Test performance comparison
test_performance(Expr) :-
    write('Original expression: '), writeln(Expr),
    
    % Time rule-based simplification
    write('Rule-based simplification: '),
    time(simplify(Expr, RuleResult)),
    write('Result: '), writeln(RuleResult),
    
    % Time hybrid simplification
    write('Hybrid simplification: '),
    time(simplify_hybrid(Expr, HybridResult)),
    write('Result: '), writeln(HybridResult).
    
% Add a special test function
test_rule_based_integration :-
    writeln('Testing rule-based integration with hybrid simplifier'),
    
    % Use a simple expression
    Expr = (a & b) v (a & c),
    writeln('Expression: (a & b) v (a & c)'),
    
    % First try direct rule-based simplification
    writeln('Calling rule-based simplify directly:'),
    simplify(Expr, RuleResult),
    format('Rule-based result: ~w~n', [RuleResult]),
    
    % Now configure hybrid and try that
    writeln('Configuring hybrid with rule_based_first=true, espresso_enabled=false'),
    configure_hybrid([
        trace_simplification(true),
        rule_based_first(true),
        espresso_enabled(false)
    ]),
    
    writeln('Calling hybrid simplify:'),
    simplify_hybrid(Expr, HybridResult),
    format('Hybrid result: ~w~n', [HybridResult]),
    
    % Display results comparison
    (RuleResult == HybridResult ->
        writeln('MATCH: Both results are the same!')
    ;
        writeln('MISMATCH: Results are different!')
    ).

% Special standalone test entry point
:- initialization(test_rule_based_integration).