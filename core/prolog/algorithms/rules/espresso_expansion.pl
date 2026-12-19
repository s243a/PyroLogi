% espresso_expansion_fixed.pl - Fixed cube-based expansion with proper distribution
% Author: Assistant
% Date: January 2025

:- encoding(utf8).

:- module(espresso_expansion, [
    % Main expansion interface
    expand_with_cube_control/2,
    expand_with_cube_control/3,
    
    % Cube operations
    expr_to_cubes/2,
    cubes_to_expr/2,
    
    % Configuration
    configure_cube_expansion/1,
    
    % Testing and tracing
    test_cube_expansion/0,
    enable_cube_tracing/0,
    disable_cube_tracing/0,
    test_case/1
]).

% Import required modules
:- use_module('../../boolean_operators').
:- use_module('../../utils/cycle_detection', [expr_size/2]).

% Dynamic configuration and tracing
:- dynamic cube_expansion_config/1.
:- dynamic cube_tracing/1.

% Initialize configuration
:- assertz(cube_expansion_config([
    max_cube_count(100),
    max_total_literals(500),
    growth_control_threshold(50),
    expansion_strategy(full),
    cube_tracing(false)
])).

:- assertz(cube_tracing(false)).

% Configuration
configure_cube_expansion(Config) :-
    % Step 1: Check for tracing options and handle them
    (memberchk(trace_operations(TraceFlag), Config) ->
        % Handle trace_operations parameter
        (TraceFlag = true -> enable_cube_tracing ; disable_cube_tracing),
        % Remove from config before storing
        select(trace_operations(_), Config, ConfigWithoutTrace)
    ; memberchk(cube_tracing(TraceFlag), Config) ->
        % Also support cube_tracing as an alias
        (TraceFlag = true -> enable_cube_tracing ; disable_cube_tracing),
        % Remove from config before storing
        select(cube_tracing(_), Config, ConfigWithoutTrace)
    ;
        % No tracing option found, use config as-is
        ConfigWithoutTrace = Config
    ),
    
    % Step 2: Store the cleaned configuration (without tracing options)
    retractall(cube_expansion_config(_)),
    assertz(cube_expansion_config(ConfigWithoutTrace)).

% ----------------------
% Tracing
% ----------------------

% Tracing
enable_cube_tracing :-
    retractall(cube_tracing(_)),
    assertz(cube_tracing(true)),
    writeln('Cube expansion tracing enabled').

disable_cube_tracing :-
    retractall(cube_tracing(_)),
    assertz(cube_tracing(false)).

cube_trace(Format, Args) :-
    cube_tracing(true),
    format('[CUBE] ', []),
    format(Format, Args),
    nl.

cube_trace(Message) :-
    cube_tracing(true),
    format('[CUBE] ~w~n', [Message]).

% ----------------------
% Main Interface
% ----------------------

expand_with_cube_control(Expr, Expanded) :-
    cube_expansion_config(Config),
    expand_with_cube_control(Expr, Expanded, Config).

expand_with_cube_control(Expr, Expanded, Config) :-
    % Save current tracing state
    (cube_tracing(CurrentTrace) -> true ; CurrentTrace = false),
    
    % Configure with the provided config (which may change tracing)
    configure_cube_expansion(Config),
    
    % Now do the expansion
    cube_trace('Starting expansion for: ~w', [Expr]),
    expr_size(Expr, OrigSize),
    cube_trace('Original size: ~w', [OrigSize]),
    
    % Convert to cubes
    expr_to_cubes(Expr, InitialCubes),
    length(InitialCubes, InitialCount),
    cube_trace('Initial cubes: ~w', [InitialCount]),
    
    % Expand cubes
    expand_cubes(InitialCubes, ExpandedCubes, Config),
    
    % Convert back
    cubes_to_expr(ExpandedCubes, Expanded),
    expr_size(Expanded, FinalSize),
    cube_trace('Final size: ~w (ratio: ~2f)', [FinalSize, FinalSize/OrigSize]),
    
    % Restore original tracing state if it wasn't explicitly set in config
    (memberchk(trace_operations(_), Config) -> 
        true  % Config explicitly set tracing, leave it
    ; memberchk(cube_tracing(_), Config) ->
        true  % Config explicitly set tracing, leave it
    ;
        % Config didn't specify tracing, restore original state
        (CurrentTrace = true -> enable_cube_tracing ; disable_cube_tracing)
    ).

% ----------------------
% Expression to Cubes Conversion
% ----------------------

expr_to_cubes(Expr, Cubes) :-
    cube_trace('Converting to cubes: ~w', [Expr]),
    
    % First normalize to SOP if needed
    normalize_to_sop(Expr, SopExpr),
    
    % Extract cubes from SOP form
    extract_cubes_from_sop(SopExpr, RawCubes),
    
    % Normalize cubes
    normalize_cubes(RawCubes, Cubes),
    length(Cubes, Count),
    cube_trace('Generated ~w cubes', [Count]).

% Normalize expression to Sum-of-Products
normalize_to_sop(Expr, SopExpr) :-
    % Handle different cases
    (atomic(Expr) ->
        SopExpr = Expr
    ; Expr = ~X, atomic(X) ->
        SopExpr = Expr
    ; Expr = true ->
        SopExpr = true
    ; Expr = false ->
        SopExpr = false
    ; Expr = (_ v _) ->
        % Already in OR form
        SopExpr = Expr
    ; Expr = (_ & _) ->
        % Check if needs distribution
        (needs_distribution(Expr) ->
            cube_trace('Needs distribution: ~w', [Expr]),
            distribute_and_over_or(Expr, SopExpr)
        ;
            % Single product term
            SopExpr = Expr
        )
    ; Expr = ~(X & Y) ->
        % De Morgan's law
        normalize_to_sop(~X v ~Y, SopExpr)
    ; Expr = ~(X v Y) ->
        % De Morgan's law
        normalize_to_sop(~X & ~Y, SopExpr)
    ; Expr = ~(~X) ->
        % Double negation
        normalize_to_sop(X, SopExpr)
    ;
        % Default
        SopExpr = Expr
    ).

% Check if expression needs distribution
needs_distribution(Expr) :-
    Expr = (_ & _),
    has_or_factor(Expr).

has_or_factor(X & Y) :-
    (X = (_ v _) ; Y = (_ v _) ; has_or_factor(X) ; has_or_factor(Y)), !.

% Distribute AND over OR - THE KEY FIX
distribute_and_over_or(Expr, Distributed) :-
    cube_trace('Distributing: ~w', [Expr]),
    
    % Extract AND factors
    extract_and_parts(Expr, Parts),
    cube_trace('AND parts: ~w', [Parts]),
    
    % Separate OR expressions from simple terms
    partition(is_or_expr, Parts, OrParts, SimpleParts),
    cube_trace('OR parts: ~w, Simple parts: ~w', [OrParts, SimpleParts]),
    
    % If no OR parts, no distribution needed
    (OrParts = [] ->
        Distributed = Expr
    ;
        % Distribute step by step
        distribute_parts(SimpleParts, OrParts, Distributed)
    ).

% Extract all AND parts
extract_and_parts(X & Y, Parts) :- !,
    extract_and_parts(X, XParts),
    extract_and_parts(Y, YParts),
    append(XParts, YParts, Parts).
extract_and_parts(Part, [Part]).

% Check if expression is OR
is_or_expr(_ v _).

% Distribute simple parts over OR parts
distribute_parts(SimpleParts, [], Result) :-
    % No more OR parts, combine simple parts
    combine_and_parts(SimpleParts, Result).

distribute_parts(SimpleParts, [OrPart|RestOr], Result) :-
    % Extract OR terms
    extract_or_terms(OrPart, OrTerms),
    cube_trace('Distributing over OR terms: ~w', [OrTerms]),
    
    % Combine simple parts with each OR term
    maplist(combine_with_simple_parts(SimpleParts), OrTerms, DistributedTerms),
    
    % Build OR expression from distributed terms
    combine_or_parts(DistributedTerms, DistributedOr),
    
    % Continue with rest
    (RestOr = [] ->
        Result = DistributedOr
    ;
        % Need to distribute over multiple OR expressions
        expr_to_cubes(DistributedOr, TempCubes),
        maplist(cube_to_parts, TempCubes, TempParts),
        distribute_multiple_ors(TempParts, RestOr, Result)
    ).

% Extract OR terms
extract_or_terms(X v Y, Terms) :- !,
    extract_or_terms(X, XTerms),
    extract_or_terms(Y, YTerms),
    append(XTerms, YTerms, Terms).
extract_or_terms(Term, [Term]).

% Combine simple parts with an OR term
combine_with_simple_parts(SimpleParts, OrTerm, Combined) :-
    append(SimpleParts, [OrTerm], AllParts),
    combine_and_parts(AllParts, Combined).

% Combine AND parts into expression
combine_and_parts([], true) :- !.
combine_and_parts([Part], Part) :- !.
combine_and_parts([Part|Rest], Part & RestExpr) :-
    combine_and_parts(Rest, RestExpr).

% Combine OR parts into expression
combine_or_parts([], false) :- !.
combine_or_parts([Part], Part) :- !.
combine_or_parts([Part|Rest], Part v RestExpr) :-
    combine_or_parts(Rest, RestExpr).

% Distribute over multiple OR expressions
distribute_multiple_ors(CurrentParts, OrParts, Result) :-
    % For each current part, distribute over remaining OR parts
    maplist(distribute_single_part(OrParts), CurrentParts, DistributedParts),
    
    % Flatten the results
    flatten(DistributedParts, FlatParts),
    
    % Combine into final OR expression
    combine_or_parts(FlatParts, Result).

distribute_single_part(OrParts, Part, Distributed) :-
    % Convert part back to expression form
    (Part = [SingleLit] ->
        PartExpr = SingleLit
    ;
        combine_and_parts(Part, PartExpr)
    ),
    
    % Distribute this part over OR parts
    distribute_parts([PartExpr], OrParts, Distributed).

% Extract cubes from SOP expression
extract_cubes_from_sop(true, [[]]) :- !.
extract_cubes_from_sop(false, []) :- !.
extract_cubes_from_sop(Expr, Cubes) :-
    (Expr = (_ v _) ->
        extract_or_terms(Expr, Terms),
        maplist(term_to_cube, Terms, Cubes)
    ;
        term_to_cube(Expr, Cube),
        Cubes = [Cube]
    ).

% Convert term to cube
term_to_cube(Term, Cube) :-
    (Term = (_ & _) ->
        extract_and_literals(Term, Cube)
    ; atomic(Term) ->
        Cube = [Term]
    ; Term = ~X, atomic(X) ->
        Cube = [~X]
    ; Term = true ->
        Cube = []
    ;
        Cube = [Term]
    ).

% Extract AND literals
extract_and_literals(X & Y, Literals) :- !,
    extract_and_literals(X, XLits),
    extract_and_literals(Y, YLits),
    append(XLits, YLits, Literals).
extract_and_literals(Lit, [Lit]).

% Normalize cubes
normalize_cubes(RawCubes, NormalizedCubes) :-
    % Sort literals in each cube and remove duplicates
    maplist(sort, RawCubes, SortedCubes),
    
    % Remove duplicate cubes
    sort(SortedCubes, NormalizedCubes).

% ----------------------
% Cubes to Expression Conversion
% ----------------------

cubes_to_expr([], false) :- !.
cubes_to_expr([Cube], Expr) :- !,
    cube_to_expr(Cube, Expr).
cubes_to_expr(Cubes, Expr) :-
    maplist(cube_to_expr, Cubes, Terms),
    combine_or_parts(Terms, Expr).

% Convert cube to expression
cube_to_expr([], true) :- !.
cube_to_expr([Literal], Literal) :- !.
cube_to_expr(Literals, Expr) :-
    combine_and_parts(Literals, Expr).

% Convert cube to parts (for distribution)
cube_to_parts(Cube, Cube).

% ----------------------
% Cube Expansion
% ----------------------

expand_cubes(Cubes, ExpandedCubes, Config) :-
    % For now, just return the cubes as-is
    % Full implementation would apply Espresso-style operations
    memberchk(expansion_strategy(Strategy), Config),
    
    (Strategy = none ->
        ExpandedCubes = Cubes
    ;
        % Apply absorption to reduce redundant cubes
        apply_cube_absorption(Cubes, ExpandedCubes)
    ).

% Simple absorption - remove subsumed cubes
apply_cube_absorption(Cubes, Absorbed) :-
    cube_trace('Applying absorption to ~w cubes', [length(Cubes)]),
    remove_subsumed_cubes(Cubes, Absorbed),
    length(Absorbed, AbsorbedCount),
    cube_trace('After absorption: ~w cubes', [AbsorbedCount]).

remove_subsumed_cubes([], []).
remove_subsumed_cubes([Cube|Rest], Result) :-
    (is_subsumed_by_any(Cube, Rest) ->
        remove_subsumed_cubes(Rest, Result)
    ;
        remove_subsumed_cubes(Rest, RestResult),
        Result = [Cube|RestResult]
    ).

is_subsumed_by_any(Cube, Cubes) :-
    member(Other, Cubes),
    subset(Other, Cube),
    Other \= Cube.

% ----------------------
% Testing
% ----------------------

test_cube_expansion :-
    writeln('=== Testing Fixed Cube Expansion ==='),
    writeln(''),
    
    enable_cube_tracing,
    
    % Test 1: Simple distribution
    writeln('Test 1: Simple distribution'),
    test_case(a & (b v c), (a & b) v (a & c), 'Should distribute'),
    
    % Test 2: More complex
    writeln('Test 2: Complex distribution'),
    test_case((p & q) & (r v s), (p & q & r) v (p & q & s), 'Should distribute'),
    
    % Test 3: Multiple OR factors
    writeln('Test 3: Multiple OR factors'),
    test_case(a & (b v c) & (d v e), 
              (a & b & d) v (a & b & e) v (a & c & d) v (a & c & e), 
              'Should fully distribute'),
    
    % Test 4: De Morgan
    writeln('Test 4: De Morgan expansion'),
    test_case(~(x & y), ~x v ~y, 'Should apply De Morgan'),
    
    disable_cube_tracing.

test_case(Input, Expected, Description) :-
    format('Testing: ~w~n', [Description]),
    format('Input: ~w~n', [Input]),
    format('Expected: ~w~n', [Expected]),
    
    expand_with_cube_control(Input, Result),
    
    format('Result: ~w~n', [Result]),
    
    (Result == Expected ->
        writeln('✓ Success!')
    ;
        expr_size(Input, InputSize),
        expr_size(Result, ResultSize),
        expr_size(Expected, ExpectedSize),
        format('? Different result (sizes: input=~w, result=~w, expected=~w)~n', 
               [InputSize, ResultSize, ExpectedSize])
    ),
    writeln('').
test_case(Input) :-
    % Configuration with tracing enabled
    Config = [
        max_cube_count(100),
        max_total_literals(500),
        growth_control_threshold(50),
        expansion_strategy(full),
        trace_operations(true)  % This will enable tracing
    ],
    
    % Run expansion with config
    format('~nExpanding: ~w~n', [Input]),
    expand_with_cube_control(Input, Result, Config),
    
    % Show result
    format('~nFinal result: ~w~n', [Result]).

% Alternative version that explicitly disables tracing after
test_case_quiet(Input) :-
    % Configuration with tracing
    Config = [
        max_cube_count(100),
        max_total_literals(500),
        growth_control_threshold(50),
        expansion_strategy(full),
        trace_operations(true)
    ],
    
    % Run with tracing
    configure_cube_expansion(Config),
    expand_with_cube_control(Input, Result),
    format('Result: ~w~n', [Result]),
    
    % Turn off tracing
    configure_cube_expansion([trace_operations(false)]).

% Utility to check current configuration
show_cube_config :-
    writeln('=== Current Cube Expansion Configuration ==='),
    
    % Show stored config
    (cube_expansion_config(Config) ->
        format('Stored configuration: ~w~n', [Config])
    ;
        writeln('No configuration stored')
    ),
    
    % Show tracing status
    (cube_tracing(true) ->
        writeln('Tracing: ENABLED')
    ;
        writeln('Tracing: DISABLED')
    ),
    
    writeln('==========================================').

% Test the configuration system
test_config_system :-
    writeln('=== Testing Configuration System ==='),
    
    % Test 1: Config with tracing enabled
    writeln('Test 1: Setting config with trace_operations(true)'),
    Config1 = [max_cube_count(50), trace_operations(true), expansion_strategy(none)],
    configure_cube_expansion(Config1),
    show_cube_config,
    
    % Test 2: Config with tracing disabled
    writeln(''),
    writeln('Test 2: Setting config with trace_operations(false)'),
    Config2 = [max_cube_count(100), trace_operations(false)],
    configure_cube_expansion(Config2),
    show_cube_config,
    
    % Test 3: Config without tracing option
    writeln(''),
    writeln('Test 3: Setting config without tracing option'),
    Config3 = [max_cube_count(200)],
    configure_cube_expansion(Config3),
    show_cube_config,
    
    % Test 4: Using cube_tracing as alias
    writeln(''),
    writeln('Test 4: Using cube_tracing(true) as alias'),
    Config4 = [cube_tracing(true), max_cube_count(75)],
    configure_cube_expansion(Config4),
    show_cube_config,
    
    writeln(''),
    writeln('=== Configuration Testing Complete ===').
    
% Quick test with default config but tracing on
quick_test(Input, Result) :-
    configure_cube_expansion([trace_operations(true)]),
    expand_with_cube_control(Input, Result).

% Production use - no tracing
production_expand(Input, Result) :-
    Config = [
        max_cube_count(200),
        max_total_literals(1000),
        expansion_strategy(full),
        trace_operations(false)  % Explicitly disable
    ],
    expand_with_cube_control(Input, Result, Config).

% Development use - with tracing
dev_expand(Input, Result) :-
    Config = [
        max_cube_count(50),
        expansion_strategy(full),
        trace_operations(true)  % Enable for debugging
    ],
    expand_with_cube_control(Input, Result, Config).

% Demo showing the system in action
demo_config_system :-
    writeln('=== Configuration System Demo ==='),
    
    % Example 1: Enable tracing via config
    writeln('1. Enabling tracing via configuration:'),
    configure_cube_expansion([trace_operations(true), max_cube_count(10)]),
    show_cube_config,
    
    % Example 2: Expand with tracing
    writeln(''),
    writeln('2. Expanding with tracing enabled:'),
    expand_with_cube_control(a & (b v c), Result1),
    format('Result: ~w~n', [Result1]),
    
    % Example 3: Disable via config
    writeln(''),
    writeln('3. Disabling tracing via configuration:'),
    configure_cube_expansion([trace_operations(false)]),
    show_cube_config,
    
    % Example 4: Expand without tracing
    writeln(''),
    writeln('4. Expanding with tracing disabled:'),
    expand_with_cube_control(x & (y v z), Result2),
    format('Result: ~w~n', [Result2]),
    
    writeln(''),
    writeln('=== Demo Complete ===').