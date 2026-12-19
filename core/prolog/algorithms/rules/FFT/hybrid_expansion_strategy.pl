% hybrid_expansion_strategy.pl - Combining different expansion approaches
% Author: Assistant
% Date: January 2025

:- module(hybrid_expansion_strategy, [
    smart_expand/2,
    benchmark_expansion/2
]).

% Smart expansion that chooses strategy based on expression structure
smart_expand(Expr, Result) :-
    analyze_for_expansion(Expr, Analysis),
    choose_expansion_method(Analysis, Method),
    format('Chosen method: ~w~n', [Method]),
    apply_method(Method, Expr, Result).

% Analyze expression characteristics
analyze_for_expansion(Expr, analysis(
    and_depth(AndDepth),
    or_widths(OrWidths),
    total_expansion(TotalSize),
    structure_type(Type)
)) :-
    count_and_depth(Expr, AndDepth),
    find_or_widths(Expr, OrWidths),
    product_list(OrWidths, TotalSize),
    classify_structure(AndDepth, OrWidths, Type).

% Count AND nesting depth
count_and_depth(Expr, Depth) :-
    count_and_depth(Expr, 0, Depth).

count_and_depth(X & Y, Acc, Depth) :- !,
    Acc1 is Acc + 1,
    count_and_depth(X, Acc1, D1),
    count_and_depth(Y, Acc1, D2),
    Depth is max(D1, D2).
count_and_depth(_, Acc, Acc).

% Find widths of OR expressions
find_or_widths(X & Y, Widths) :- !,
    find_or_widths(X, W1),
    find_or_widths(Y, W2),
    append(W1, W2, Widths).
find_or_widths(Expr, [Width]) :-
    Expr = (_ v _), !,
    count_or_terms(Expr, Width).
find_or_widths(_, []).

count_or_terms(X v Y, Count) :- !,
    count_or_terms(X, C1),
    count_or_terms(Y, C2),
    Count is C1 + C2.
count_or_terms(_, 1).

% Product of list
product_list([], 1).
product_list([H|T], Product) :-
    product_list(T, P),
    Product is H * P.

% Classify structure type
classify_structure(Depth, Widths, Type) :-
    length(Widths, NumOrs),
    max_list(Widths, MaxWidth),
    (NumOrs > 4, MaxWidth > 3 ->
        Type = wide_shallow  % Good for FFT-style
    ; Depth > 5 ->
        Type = deep_narrow   % Good for bottom-up
    ; NumOrs =< 2 ->
        Type = simple        % Standard is fine
    ;
        Type = mixed         % Hybrid approach
    ).

% Choose method based on analysis
choose_expansion_method(analysis(_, _, TotalSize, Type), Method) :-
    (TotalSize > 1000 ->
        Method = staged_fft
    ; Type = wide_shallow ->
        Method = fft_with_pruning
    ; Type = deep_narrow ->
        Method = bottom_up_absorb
    ; Type = simple ->
        Method = standard
    ;
        Method = hybrid
    ).

% ----------------------
% Method Implementations
% ----------------------

% Standard distribution
apply_method(standard, Expr, Result) :-
    distribute_fully(Expr, Result).

% Bottom-up with absorption
apply_method(bottom_up_absorb, Expr, Result) :-
    extract_factors(Expr, Factors),
    sort_by_size(Factors, Sorted),
    incremental_multiply_absorb(Sorted, Result).

% FFT with pruning
apply_method(fft_with_pruning, Expr, Result) :-
    % Convert to "polynomial" form
    expr_to_terms(Expr, Terms),
    
    % Group by common factors for FFT
    group_for_fft(Terms, Groups),
    
    % Apply FFT-style multiplication with early pruning
    fft_multiply_with_pruning(Groups, Multiplied),
    
    % Final absorption
    absorb_terms(Multiplied, Result).

% Staged FFT for very large expressions
apply_method(staged_fft, Expr, Result) :-
    % Break into manageable chunks
    partition_expression(Expr, Chunks),
    
    % Process each chunk
    maplist(fft_chunk, Chunks, Processed),
    
    % Combine with absorption
    combine_chunks(Processed, Result).

% Hybrid approach
apply_method(hybrid, Expr, Result) :-
    % Use different strategies for different parts
    decompose_expression(Expr, Simple, Complex),
    
    % Simple parts: standard
    distribute_fully(Simple, SimpleResult),
    
    % Complex parts: FFT-style
    apply_method(fft_with_pruning, Complex, ComplexResult),
    
    % Combine
    combine_results(SimpleResult, ComplexResult, Result).

% ----------------------
% Helper Predicates
% ----------------------

% Extract AND factors
extract_factors(X & Y, Factors) :- !,
    extract_factors(X, XF),
    extract_factors(Y, YF),
    append(XF, YF, Factors).
extract_factors(F, [F]).

% Sort factors by size (OR width)
sort_by_size(Factors, Sorted) :-
    maplist(factor_size, Factors, Sizes),
    pairs_keys_values(Pairs, Sizes, Factors),
    keysort(Pairs, SortedPairs),
    pairs_values(SortedPairs, Sorted).

factor_size(F, Size) :-
    (F = (_ v _) -> count_or_terms(F, Size) ; Size = 1).

% Incremental multiplication with absorption
incremental_multiply_absorb([], true).
incremental_multiply_absorb([F], F).
incremental_multiply_absorb([F1, F2|Rest], Result) :-
    multiply_and_absorb(F1, F2, Intermediate),
    
    % Check if we should continue or switch strategies
    (should_switch_strategy(Intermediate, Rest) ->
        % Switch to FFT for remaining factors
        apply_method(fft_with_pruning, Intermediate & Rest, Result)
    ;
        incremental_multiply_absorb([Intermediate|Rest], Result)
    ).

% Multiply two factors with immediate absorption
multiply_and_absorb(F1, F2, Result) :-
    distribute_factors(F1, F2, Expanded),
    apply_absorption_aggressive(Expanded, Result).

% Check if we should switch strategies
should_switch_strategy(Current, Remaining) :-
    expr_size(Current, CurrentSize),
    length(Remaining, NumRemaining),
    CurrentSize * NumRemaining > 100.

% ----------------------
% FFT-Style Operations
% ----------------------

% Convert expression to term list
expr_to_terms(Expr, Terms) :-
    collect_or_terms(Expr, Terms).

collect_or_terms(X v Y, Terms) :- !,
    collect_or_terms(X, XT),
    collect_or_terms(Y, YT),
    append(XT, YT, Terms).
collect_or_terms(T, [T]).

% Group terms for FFT
group_for_fft(Terms, Groups) :-
    % Find common prefixes
    find_common_prefixes(Terms, Prefixes),
    
    % Group by prefix
    maplist(group_by_prefix(Terms), Prefixes, Groups).

% FFT multiplication with pruning
fft_multiply_with_pruning(Groups, Result) :-
    % Apply FFT-style multiplication
    fft_core(Groups, Multiplied),
    
    % Prune during multiplication
    prune_redundant(Multiplied, Result).

% ----------------------
% Benchmarking
% ----------------------

benchmark_expansion(Expr, Report) :-
    writeln('=== Expansion Method Benchmark ==='),
    format('Expression: ~w~n', [Expr]),
    
    % Test each method
    Methods = [standard, bottom_up_absorb, fft_with_pruning, hybrid],
    maplist(benchmark_method(Expr), Methods, Results),
    
    % Generate report
    generate_report(Results, Report),
    print_report(Report).

benchmark_method(Expr, Method, result(Method, Size, Time, Success)) :-
    get_time(Start),
    catch(
        (apply_method(Method, Expr, Result),
         expr_size(Result, Size),
         Success = true),
        _,
        (Size = 0, Success = false)
    ),
    get_time(End),
    Time is End - Start.

generate_report(Results, report(
    best_method(Best),
    all_results(Results),
    recommendation(Rec)
)) :-
    % Find best by size
    include(succeeded, Results, Successful),
    (Successful = [] ->
        Best = none,
        Rec = 'All methods failed'
    ;
        sort(2, @=<, Successful, [result(Best, BestSize, _, _)|_]),
        format(atom(Rec), 'Use ~w (size: ~w)', [Best, BestSize])
    ).

succeeded(result(_, Size, _, true)) :- Size > 0.

print_report(report(best_method(Best), all_results(Results), recommendation(Rec))) :-
    writeln('Results:'),
    maplist(print_result, Results),
    format('~nBest method: ~w~n', [Best]),
    format('Recommendation: ~w~n', [Rec]).

print_result(result(Method, Size, Time, Success)) :-
    (Success = true ->
        format('  ~w: size=~w, time=~3f sec~n', [Method, Size, Time])
    ;
        format('  ~w: FAILED~n', [Method])
    ).

% ----------------------
% Example Usage
% ----------------------

demo_smart_expansion :-
    writeln('=== Smart Expansion Demo ==='),
    
    % Test different expression types
    writeln('~n1. Simple expression:'),
    E1 = (a v b) & (c v d),
    smart_expand(E1, R1),
    format('Result: ~w~n', [R1]),
    
    writeln('~n2. Wide shallow expression:'),
    E2 = (a v b v c v d) & (e v f v g v h) & (i v j v k v l),
    smart_expand(E2, R2),
    expr_size(R2, Size2),
    format('Result size: ~w~n', [Size2]),
    
    writeln('~n3. Deep narrow expression:'),
    E3 = a & (b v c) & (d v e) & (f v g) & (h v i) & (j v k),
    smart_expand(E3, R3),
    expr_size(R3, Size3),
    format('Result size: ~w~n', [Size3]).