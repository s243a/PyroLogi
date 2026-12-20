% fixed_hybrid_simplifier.pl - Fixed hybrid Boolean simplifier that prevents infinite loops
% Author: Claude
% Date: May 12, 2025
%
% This module implements a hybrid Boolean simplifier with robust protection against
% infinite loops and oscillations between different forms of expressions.

% Enable UTF-8 encoding
:- encoding(utf8).

:- catch(use_module(library(random), [random/3]), _, true).

% Load required modules
:- use_module('boolean_logic.pl').
:- use_module('boolean_operators.pl').
:- use_module('utils/cycle_detection').

% Optional Espresso support (but don't fail if it's not available)
:- catch(
    ensure_loaded('algorithms/espresso_prolog.pl'),
    _,
    true  % Silently continue if this fails
).

% ----------------------
% Configuration Options
% ----------------------

:- dynamic hybrid_config/1.
% Loop memory: expressions seen during the current simplify_hybrid/2 call.
% Each call starts with an empty memory and puts back what was there when it
% ends, so a call's result doesn't depend on earlier calls, and a call made
% inside another (for example from a trace hook) doesn't reset the outer
% one's memory. The memory is thread-local, so calls in different threads
% don't share it.
:- thread_local global_visited_exprs/1.
:- dynamic global_simplification_id/1. % Global unique ID for all simplifications

% Initialize global visited expressions tracking
:- retractall(global_visited_exprs(_)).
:- assertz(global_visited_exprs([])).

% Default configuration with complexity thresholds
hybrid_default_config([
    % General configuration
    trace_simplification(false),    % Enable tracing (default off)
    rule_based_first(true),         % Try rule-based first
    espresso_enabled(true),         % Enable Espresso
    min_espresso_vars(7),           % Min variables to consider Espresso
    min_espresso_terms(15),         % Min terms to consider Espresso
    max_memory_entries(1000)        % Maximum remembered expressions to avoid memory leaks
]).

:- retractall(hybrid_config(_)). % Clear any existing config
:- hybrid_default_config(Defaults), assertz(hybrid_config(Defaults)).

% Configure the hybrid system. Options not given keep their default value,
% so configure_hybrid([trace_simplification(true)]) only turns tracing on.
configure_hybrid(Options) :-
    must_be(list, Options),
    hybrid_default_config(Defaults),
    exclude(hybrid_option_given(Options), Defaults, Missing),
    append(Options, Missing, Config),
    retractall(hybrid_config(_)),
    assertz(hybrid_config(Config)),
    % Log configuration if tracing is enabled
    (memberchk(trace_simplification(true), Config) -> 
        format('Hybrid configuration set: ~w~n', [Config])
    ; true).

hybrid_option_given(Options, Default) :-
    functor(Default, Name, Arity),
    functor(Probe, Name, Arity),
    memberchk(Probe, Options).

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
% Global Expression Memory to Prevent Loops
% ----------------------

% Initialize the global simplification ID
init_global_simplification_id :-
    (global_simplification_id(OldID) ->
        NewID is OldID + 1,
        retractall(global_simplification_id(_)),
        assertz(global_simplification_id(NewID))
    ;
        % Generate a unique ID using timestamp and random number
        catch(
            (get_time(TimeStamp),
             random:random(0, 1000000, Random),  % Qualified call
             ID is floor(TimeStamp*1000) + Random,
             assertz(global_simplification_id(ID))),
            Error,
            (% Fallback if random fails - just use timestamp
             get_time(TimeStamp),
             ID is floor(TimeStamp*1000),
             assertz(global_simplification_id(ID)),
             format('Warning: Random number generation failed, using timestamp only: ~w~n', [Error]))
        )
    ).

% Check if expression is in global memory (including canonical form check)
expr_in_global_memory(Expr) :-
    % Get the global memory
    global_visited_exprs(VisitedExprs),
    
    % Convert expression to string for exact matching
    term_string(Expr, ExprString),
    
    % Check for exact match
    (memberchk(ExprString, VisitedExprs) ->
        trace_output(format('Expression already seen in global memory: ~w~n', [ExprString])),
        true
    ;
        % Try normalizing for semantic equivalence
        normalize_to_canonical(Expr, Canonical),
        term_string(Canonical, CanonicalString),
        
        % Check if canonical form exists in memory
        (memberchk(canonical(CanonicalString), VisitedExprs) ->
            trace_output(format('Semantically equivalent expression found in global memory~n', [])),
            true
        ;
            false  % Not found in global memory
        )
    ).


% Add expression to global memory - FIXED VERSION
add_to_global_memory(Expr) :-
    trace_output(writeln('Get the current memory')),
    global_visited_exprs(OldVisitedExprs),
    
    trace_output(writeln('Convert expression to string for storage')),
    term_string(Expr, ExprString),
    trace_output(format('Expression string=~s~n', [ExprString])),
    
    % Generate canonical form
    normalize_to_canonical(Expr, Canonical),
    trace_output(format('Canonical=~w~n', [Canonical])),
    term_string(Canonical, CanonicalString),
    trace_output(format('term_string=~s~n', [CanonicalString])),
    % Add both forms to memory (exact and canonical)
    NewVisitedExprs = [ExprString, canonical(CanonicalString) | OldVisitedExprs],
    
    % Enforce memory limit to prevent memory leaks
    hybrid_config(Config),
    trace_output(writeln('Configured simplifier')),
    memberchk(max_memory_entries(MaxEntries), Config),
    trace_output(writeln('Checked memory')),


    % Trim the list if necessary - FIXED VERSION
    (length(NewVisitedExprs, Len), Len > MaxEntries ->
        % Use a more direct approach to get the first MaxEntries elements
        take_first_n(NewVisitedExprs, MaxEntries, KeepEntries),
        retractall(global_visited_exprs(_)),
        assertz(global_visited_exprs(KeepEntries))
    ;
        % Keep all entries
        retractall(global_visited_exprs(_)),
        assertz(global_visited_exprs(NewVisitedExprs))
    ).

% Helper predicate to take the first N elements from a list
take_first_n(_, 0, []) :- !.
take_first_n([], _, []) :- !.
take_first_n([H|T], N, [H|Result]) :-
    N > 0,
    N1 is N - 1,
    take_first_n(T, N1, Result).


% ----------------------
% Main Hybrid Simplification
% ----------------------

% Main entry point for hybrid simplification
simplify_hybrid(Expr, Result) :-
    (   global_visited_exprs(Saved)
    ->  true
    ;   Saved = []
    ),
    setup_call_cleanup(
        set_loop_memory([]),
        once(simplify_hybrid_call(Expr, Result)),
        set_loop_memory(Saved)).

set_loop_memory(Memory) :-
    retractall(global_visited_exprs(_)),
    assertz(global_visited_exprs(Memory)).

simplify_hybrid_call(Expr, Result) :-
    trace_output(writeln(' Initialize a new global simplification ID')),
    init_global_simplification_id,
    trace_output(writeln(' Get configuration options')),

    hybrid_config(Config),
    trace_output(writeln(' Log the expression we re simplifying')),

    trace_output(format('Simplifying expression: ~w~n', [Expr])),
    
    % Check if rule_based_first is enabled
    memberchk(rule_based_first(RuleFirst), Config),
    
    % Try different simplification strategies based on configuration
    safe_simplify_with_strategy(Expr, RuleFirst, Config, Result).

% Safe simplification with appropriate strategy
safe_simplify_with_strategy(Expr, RuleFirst, Config, Result) :-
    % Try rule-based simplification first if configured
    (RuleFirst == true ->
        trace_output(writeln('Attempting rule-based simplification first')),
        
        % Try rule-based with timeout and cycle detection
        catch(
            (call_with_time_limit(2, safe_rule_based_simplify(Expr, RuleBasedResult))),
            Error,
            (trace_output(format('Rule-based error: ~w~n', [Error])),
             RuleBasedResult = Expr)  % On error, use original
        ),
        
        trace_output(format('Rule-based result: ~w~n', [RuleBasedResult])),
        
        % Check if rule-based simplification made a change
        (Expr \== RuleBasedResult ->
            % Rule-based made a change, use that result
            trace_output(writeln('Rule-based simplification succeeded')),
            Result = RuleBasedResult
        ;
            % Rule-based didn't change anything, check if Espresso is enabled
            trace_output(writeln('Rule-based made no change, checking Espresso')),
            safe_try_espresso(Expr, Config, Result)
        )
    ;
        % Rule-based first is disabled, go straight to Espresso check
        trace_output(writeln('Skipping rule-based, trying Espresso directly')),
        safe_try_espresso(Expr, Config, Result)
    ).

% Safe rule-based simplification with cycle detection
% Enhanced safe rule-based simplification with better error handling
safe_rule_based_simplify(Expr, Result) :-
    % Check if we've already seen this expression (prevents infinite loops)
    (expr_in_global_memory(Expr) ->
        % Already seen this expression, return it unchanged
        trace_output(writeln('Expression already seen in memory, returning unchanged')),
        Result = Expr
    ;
        % Add to global memory before simplifying
        add_to_global_memory(Expr),
        % Call the standard simplify with a short time limit
        catch(
            (call_with_time_limit(1, simplify(Expr, SimplifiedResult)),
             % Debug output
             trace_output(format('Simplify succeeded: ~w -> ~w~n', [Expr, SimplifiedResult])),
             % Add the result to global memory
             add_to_global_memory(SimplifiedResult),
             Result = SimplifiedResult),
            Error,
            (trace_output(format('Simplify error: ~w~n', [Error])),
             % On error, try a single round of simplification
             catch(
                 (simplify_once(Expr, SimpleResult),
                  trace_output(format('Fallback simplify_once: ~w -> ~w~n', [Expr, SimpleResult])),
                  Result = SimpleResult),
                 Error2,
                 (trace_output(format('Fallback also failed: ~w~n', [Error2])),
                  Result = Expr)
             ))
        )
    ).


% Safe Espresso attempt with error handling
safe_try_espresso(Expr, Config, Result) :-
    % Check if Espresso is enabled in configuration
    memberchk(espresso_enabled(EspressoEnabled), Config),
    
    (EspressoEnabled == true ->
        % Analyze expression complexity (safely)
        safely_analyze_complexity(Expr, VarCount, TermCount),
        trace_output(format('Complexity analysis: ~w variables, ~w terms~n', [VarCount, TermCount])),
        
        % Get minimum thresholds from configuration
        memberchk(min_espresso_vars(MinVars), Config),
        memberchk(min_espresso_terms(MinTerms), Config),
        
        % Check if rule_based_first is disabled - if so, use Espresso regardless of complexity
        memberchk(rule_based_first(RuleFirst), Config),
        
        % If rule_based_first is false or the expression is complex enough, use Espresso
        ((RuleFirst == false ; VarCount >= MinVars ; TermCount >= MinTerms) ->
            trace_output(writeln('Using Espresso for simplification')),
            
            % Check if Espresso is available
            (current_predicate(espresso_prolog:minimize/2) ->
                trace_output(writeln('Espresso is available, using it')),
                
                % Apply Espresso with proper error handling
                catch(
                    (call_with_time_limit(3, 
                        espresso_prolog:minimize(Expr, EspressoResult)),
                     trace_output(format('Espresso result: ~w~n', [EspressoResult])),
                     % Add result to global memory
                     add_to_global_memory(EspressoResult),
                     Result = EspressoResult),
                    Error,
                    (trace_output(format('Espresso error: ~w~n', [Error])),
                     trace_output(writeln('Falling back to original expression')),
                     Result = Expr)  % On error, return original
                )
            ;
                trace_output(writeln('Espresso not available, returning original')),
                Result = Expr
            )
        ;
            trace_output(writeln('Not complex enough for Espresso, returning original')),
            Result = Expr
        )
    ;
        trace_output(writeln('Espresso is disabled, returning original')),
        Result = Expr
    ).

% ----------------------
% Safe Complexity Analysis
% ----------------------

% Safely analyze complexity without infinite recursion risk
safely_analyze_complexity(Expr, VarCount, TermCount) :-
    % Count variables safely
    count_vars_safely(Expr, VarCount),
    
    % Count terms safely
    count_terms_safely(Expr, TermCount),
    
    trace_output(format('Complexity analysis: ~w variables, ~w terms~n', [VarCount, TermCount])).

% Variables
count_vars_safely(Expr, VarCount) :-
    (atomic(Expr) -> 
        % Single variable or constant
        (Expr = true ; Expr = false -> VarCount = 0 ; VarCount = 1)
    ; compound(Expr) ->
        % Compound expression - break into parts
        functor(Expr, Functor, _),
        Expr =.. [Functor|Args],
        
        % Handle different types of expressions
        (Functor = ~ ->
            % Negation: count inner expression
            [InnerExpr] = Args,
            count_vars_safely(InnerExpr, VarCount)
        ; (Functor = & ; Functor = v ; Functor = ==> ; Functor = <=>) ->
            % Binary operators: count both sides
            [Left, Right] = Args,
            count_vars_safely(Left, LeftCount),
            count_vars_safely(Right, RightCount),
            VarCount is LeftCount + RightCount
        ; (Functor = '→' ; Functor = '↔') ->
            % Unicode operators: count both sides
            [Left, Right] = Args,
            count_vars_safely(Left, LeftCount),
            count_vars_safely(Right, RightCount),
            VarCount is LeftCount + RightCount
        ;
            % Unknown - just assume it's at least 1
            VarCount = 1
        )
    ;
        % Fallback
        VarCount = 0
    ).

% Terms
count_terms_safely(Expr, TermCount) :-
    (atomic(Expr) -> 
        % Single variable or constant
        TermCount = 1
    ; compound(Expr) ->
        % Compound expression - break into parts
        functor(Expr, Functor, _),
        Expr =.. [Functor|Args],
        
        % Handle different types of expressions
        (Functor = ~ ->
            % Negation: count inner expression + 1
            [InnerExpr] = Args,
            count_terms_safely(InnerExpr, InnerCount),
            TermCount is InnerCount + 1
        ; (Functor = & ; Functor = v ; Functor = ==> ; Functor = <=>) ->
            % Binary operators: count both sides + 1
            [Left, Right] = Args,
            count_terms_safely(Left, LeftCount),
            count_terms_safely(Right, RightCount),
            TermCount is LeftCount + RightCount + 1
        ; (Functor = '→' ; Functor = '↔') ->
            % Unicode operators: count both sides + 1
            [Left, Right] = Args,
            count_terms_safely(Left, LeftCount),
            count_terms_safely(Right, RightCount),
            TermCount is LeftCount + RightCount + 1
        ;
            % Unknown - just count as 1
            TermCount = 1
        )
    ;
        % Fallback
        TermCount = 1
    ).

% ----------------------
% Helper Functions
% ----------------------

% Clear global memory - useful for testing
clear_global_memory :-
    retractall(global_visited_exprs(_)),
    assertz(global_visited_exprs([])),
    trace_output(writeln('Global expression memory cleared')).

% Show current memory contents - useful for debugging
show_global_memory :-
    global_visited_exprs(Memory),
    format('Global memory contains ~w entries~n', [length(Memory)]),
    (tracing_enabled ->
        forall(member(Entry, Memory), 
               format('- ~w~n', [Entry]))
    ;
        true
    ).

% ----------------------
% Simple Tracing Control Functions
% ----------------------

% Turn on tracing with sensible defaults
enable_hybrid_tracing :-
    configure_hybrid([
        trace_simplification(true),
        rule_based_first(true),
        espresso_enabled(true),
        min_espresso_vars(7),
        min_espresso_terms(15),
        max_memory_entries(1000)
    ]),
    writeln('Hybrid tracing enabled').

% Turn off tracing
disable_hybrid_tracing :-
    configure_hybrid([
        trace_simplification(false),
        rule_based_first(true),
        espresso_enabled(true),
        min_espresso_vars(7),
        min_espresso_terms(15),
        max_memory_entries(1000)
    ]),
    writeln('Hybrid tracing disabled').

% Quick test with tracing enabled
test_with_tracing :-
    enable_hybrid_tracing,
    test_hybrid_patterns,
    disable_hybrid_tracing.

% Simple wrapper that temporarily enables tracing for one expression
trace_simplify(Expr, Result) :-
    % Save current config
    hybrid_config(OldConfig),
    % Enable tracing temporarily
    enable_hybrid_tracing,
    % Simplify with tracing
    simplify_hybrid(Expr, Result),
    % Restore old config
    configure_hybrid(OldConfig).


% ----------------------
% Example Usage
% ----------------------

% Example showing how to use the hybrid simplifier
hybrid_example :-
    % Define a Boolean expression
    Expr = (a & b) v (a & c),
    
    % Configure hybrid system
    configure_hybrid([
        trace_simplification(true),
        rule_based_first(true),
        espresso_enabled(true)
    ]),
    
    % Simplify with hybrid approach
    simplify_hybrid(Expr, Result),
    
    % Display results
    format('Expression: ~w~n', [Expr]),
    format('Simplified: ~w~n', [Result]).

% Test the hybrid simplifier on problematic patterns
test_hybrid_patterns :-
    % Clear memory for fresh testing
    clear_global_memory,
    
    writeln('Testing hybrid simplification on problematic patterns:'),
    writeln('==============================================='),
    
    % Configure for testing
    configure_hybrid([
        trace_simplification(false),
        rule_based_first(true),
        espresso_enabled(true),
        min_espresso_vars(7),
        min_espresso_terms(15),
        max_memory_entries(1000)  % This was missing!
    ]),
    
    % Test 1: Complementary literals
    writeln('Test 1: (a & b) v (a & ~b) -> '),
    simplify_hybrid((a & b) v (a & (~b)), Result1),
    writeln(Result1),
    
    % Test 2: Logical truth
    writeln('Test 2: a & (b v ~b) -> '),
    simplify_hybrid(a & (b v ~b), Result2),
    writeln(Result2),
    
    % Test 3: Nested complementary literals
    writeln('Test 3: (a & b & c) v (a & b & ~c) -> '),
    simplify_hybrid((a & b & c) v (a & b & ~c), Result3),
    writeln(Result3),
    
    % Test 4: Double factoring (known to cause oscillation)
    writeln('Test 4: (a & b) v (a & c) v (d & b) v (d & c) -> '),
    simplify_hybrid((a & b) v (a & c) v (d & b) v (d & c), Result4),
    writeln(Result4),
    
    % After testing, show memory usage
    show_global_memory,
    flush_output.
    
test_simple_hybrid :-
    % Clear memory
    retractall(global_visited_exprs(_)),
    assertz(global_visited_exprs([])),
    
    % Test without memory interference
    TestExpr = (a & b) v (a & ~b),
    format('Testing: ~w~n', [TestExpr]),
    
    % Try rule-based directly first
    catch(
        (simplify(TestExpr, DirectResult),
         format('Direct boolean_logic result: ~w~n', [DirectResult])),
        Error,
        format('Direct simplify error: ~w~n', [Error])
    ),
    
    % Now try hybrid
    simplify_hybrid(TestExpr, HybridResult),
    format('Hybrid result: ~w~n', [HybridResult]).
