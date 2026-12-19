% boolean_sorting.pl - General purpose sorting for boolean expressions
% Author: Claude
% Date: May 2025
%
% This module provides configurable sorting strategies for boolean expressions.
% It can sort literals within AND/OR terms and recursively sort nested expressions.
%
% Integration with boolean_operators:
% - Uses and_terms/2 and or_terms/2 for expression decomposition
% - Uses compose_and/2 and compose_or/2 for expression reconstruction
% - Falls back to local implementations if boolean_operators is not available

:- module(boolean_sorting, [
    % Main sorting predicates
    sort_expression/3,        % sort_expression(+Strategy, +Expr, -SortedExpr)
    sort_literals/3,          % sort_literals(+Strategy, +Literals, -Sorted)
    
    % Configuration
    set_sorting_strategy/1,   % Set default strategy
    get_sorting_strategy/1,   % Get current default strategy
    
    % Utilities
    extract_literals/3,       % extract_literals(+Type, +Expr, -Literals)
    rebuild_expression/3,     % rebuild_expression(+Type, +Literals, -Expr)
    
    % Direct access to boolean_operators functions (when available)
    and_terms/2,             % Decompose AND expression
    or_terms/2,              % Decompose OR expression
    compose_and/2,           % Build AND expression
    compose_or/2,            % Build OR expression
    
    % Sorting strategies
    register_sorting_strategy/2,  % Register a custom sorting strategy
    list_sorting_strategies/1,    % List all available strategies
    
    % Testing
    test_sorting/0
]).

% ----------------------
% Configuration
% ----------------------

:- use_module('../../boolean_operators').
:- ensure_loaded('boolean_expansion').

:- dynamic default_sort_strategy/1.
:- dynamic sorting_strategy/2.  % sorting_strategy(Name, ComparePred)

% Initialize with built-in strategies
:- assertz(default_sort_strategy(alphanumeric)).
:- retractall(sorting_strategy(_,_)),
   assertz(sorting_strategy(alphanumeric, compare_alphanumeric)),
   assertz(sorting_strategy(literal_first, compare_literal_first)).

% Set the default sorting strategy
set_sorting_strategy(Strategy) :-
    (sorting_strategy(Strategy, _) ->
        retractall(default_sort_strategy(_)),
        assertz(default_sort_strategy(Strategy)),
        format('Sorting strategy set to: ~w~n', [Strategy])
    ;
        format('Error: Unknown sorting strategy ~w~n', [Strategy]),
        fail
    ).

% Get the current default strategy
get_sorting_strategy(Strategy) :-
    default_sort_strategy(Strategy).

% Register a new sorting strategy
register_sorting_strategy(Name, ComparePred) :-
    retractall(sorting_strategy(Name, _)),
    assertz(sorting_strategy(Name, ComparePred)).

% List all available strategies
list_sorting_strategies(Strategies) :-
    findall(Name, sorting_strategy(Name, _), Strategies).

% ----------------------
% Main Sorting Functions
% ----------------------

% Sort an entire expression recursively
sort_expression(Strategy, Expr, SortedExpr) :-
    % Handle different expression types
    atomic(Expr) -> 
        SortedExpr = Expr
    ;
    % Constants
    (Expr = true ; Expr = false) ->
        SortedExpr = Expr
    ;
    % Negation
    Expr = ~SubExpr ->
        sort_expression(Strategy, SubExpr, SortedSub),
        SortedExpr = ~SortedSub
    ;
    % AND expression
    Expr = (_ & _) ->
        extract_literals(and, Expr, Literals),
        sort_literals(Strategy, Literals, SortedLiterals),
        rebuild_expression(and, SortedLiterals, SortedExpr)
    ;
    % OR expression
    Expr = (_ v _) ->
        extract_literals(or, Expr, Terms),
        % For OR, we might want to sort the terms themselves
        % and recursively sort within each term
        maplist(sort_expression(Strategy), Terms, SortedTerms),
        sort_literals(Strategy, SortedTerms, SortedOrderedTerms),
        rebuild_expression(or, SortedOrderedTerms, SortedExpr)
    ;
    % Default - return as is
    SortedExpr = Expr.

% Sort literals using specified strategy
sort_literals(default, Literals, Sorted) :-
    !,
    default_sort_strategy(Strategy),
    sort_literals(Strategy, Literals, Sorted).

sort_literals(Strategy, Literals, Sorted) :-
    sorting_strategy(Strategy, ComparePred),
    !,
    insertion_sort_with_compare(Literals, ComparePred, Sorted).

% Fallback to alphanumeric if strategy not found
sort_literals(_, Literals, Sorted) :-
    sort(Literals, Sorted).

% ----------------------
% Expression Decomposition and Reconstruction
% ----------------------

% Extract literals/terms from an expression
extract_literals(and, Expr, Literals) :-
    % Try to use and_terms from boolean_operators if available
    (current_predicate(boolean_operators:and_terms/2) ->
        boolean_operators:and_terms(Expr, Literals)
    ;
        % Fallback to local implementation
        extract_and_literals_local(Expr, Literals)
    ).

extract_literals(or, Expr, Terms) :-
    % Try to use or_terms from boolean_operators if available
    (current_predicate(boolean_operators:or_terms/2) ->
        boolean_operators:or_terms(Expr, Terms)
    ;
        % Fallback to local implementation
        extract_or_terms_local(Expr, Terms)
    ).





% Local fallback implementations (only used if boolean_operators not available)
extract_and_literals_local(Expr, Literals) :-
    (atomic(Expr) ; Expr = ~(_), atomic(_)) ->
        Literals = [Expr]
    ;
    Expr = true ->
        Literals = []
    ;
    Expr = false ->
        Literals = [false]
    ;
    Expr = (X & Y) ->
        extract_and_literals_local(X, XLits),
        extract_and_literals_local(Y, YLits),
        append(XLits, YLits, Literals)
    ;
        Literals = [Expr].

extract_or_terms_local(Expr, Terms) :-
    (atomic(Expr) ; Expr = ~(_) ; Expr = (_ & _)) ->
        Terms = [Expr]
    ;
    Expr = true ->
        Terms = [true]
    ;
    Expr = false ->
        Terms = [false]
    ;
    Expr = (X v Y) ->
        extract_or_terms_local(X, XTerms),
        extract_or_terms_local(Y, YTerms),
        append(XTerms, YTerms, Terms)
    ;
        Terms = [Expr].

% Rebuild an expression from literals/terms
rebuild_expression(and, Literals, Expr) :-
    % Try to use compose_and from boolean_operators if available
    (current_predicate(boolean_operators:compose_and/2) ->
        boolean_operators:compose_and(Literals, Expr)
    ;
        % Fallback to local implementation
        rebuild_and_term_local(Literals, Expr)
    ).

rebuild_expression(or, Terms, Expr) :-
    % Try to use compose_or from boolean_operators if available
    (current_predicate(boolean_operators:compose_or/2) ->
        boolean_operators:compose_or(Terms, Expr)
    ;
        % Fallback to local implementation
        rebuild_or_term_local(Terms, Expr)
    ).

% Local fallback implementations
rebuild_and_term_local([], true) :- !.
rebuild_and_term_local([false|_], false) :- !.
rebuild_and_term_local([Lit], Lit) :- !.
rebuild_and_term_local([Lit|Rest], Lit & RestTerm) :-
    rebuild_and_term_local(Rest, RestTerm).

rebuild_or_term_local([], false) :- !.
rebuild_or_term_local([true|_], true) :- !.
rebuild_or_term_local([Term], Term) :- !.
rebuild_or_term_local([Term|Rest], Term v RestTerm) :-
    rebuild_or_term_local(Rest, RestTerm).

% ----------------------
% Generic Insertion Sort
% ----------------------

% Insertion sort with custom comparison predicate
insertion_sort_with_compare([], _, []).
insertion_sort_with_compare([H|T], ComparePred, Sorted) :-
    insertion_sort_with_compare(T, ComparePred, SortedT),
    insert_with_compare(H, SortedT, ComparePred, Sorted).

% Insert maintaining order using comparison predicate
insert_with_compare(Item, [], _, [Item]).
insert_with_compare(Item, [H|T], ComparePred, Result) :-
    call(ComparePred, Order, Item, H),
    (Order = '<' ->
        Result = [Item, H|T]
    ;
        Result = [H|Rest],
        insert_with_compare(Item, T, ComparePred, Rest)
    ).

% ----------------------
% Built-in Comparison Strategies
% ----------------------

% Alphanumeric comparison (standard Prolog ordering)
compare_alphanumeric(Order, Item1, Item2) :-
    compare(Order, Item1, Item2).

% Literal-first comparison: positive literals before negated
compare_literal_first(Order, Item1, Item2) :-
    literal_sort_key(Item1, Key1),
    literal_sort_key(Item2, Key2),
    compare(Order, Key1, Key2).

% Generate sort key for literal-first strategy
% key(NegationStatus, Variable) - this ensures positive literals come first
literal_sort_key(~Var, key(Var, 1)) :- atomic(Var), !.
literal_sort_key(Var, key(Var, 0)) :- atomic(Var), !.
% For compound expressions, treat them as positive and use string representation
literal_sort_key(~Expr, key(ExprStr, 1)) :-
    term_string(Expr, ExprStr).
literal_sort_key(Expr, key(ExprStr, 0)) :-
    term_string(Expr, ExprStr).

% ----------------------
% Testing
% ----------------------

test_sorting :-
    writeln('=== Testing Boolean Expression Sorting ==='),
    writeln(''),
    
    % Test 1: Literal sorting
    test_literal_sorting,
    
    % Test 2: Expression sorting
    test_expression_sorting,
    
    % Test 3: Custom strategies
    test_custom_strategies,
    
    % Test 4: OR expression sorting
    test_or_sorting,
    
    % Test 5: test edge cases
    test_edge_cases.

test_literal_sorting :-
    writeln('1. Testing literal sorting:'),
    Literals = [p, r, ~q],
    
    % Test alphanumeric
    sort_literals(alphanumeric, Literals, AlphaResult),
    format('   Alphanumeric: ~w -> ~w~n', [Literals, AlphaResult]),
    
    % Test literal-first
    sort_literals(literal_first, Literals, LiteralResult),
    format('   Literal-first: ~w -> ~w~n', [Literals, LiteralResult]),
    
    % Show the difference with more literals
    MoreLits = [~a, p, ~q, r, b],
    sort_literals(alphanumeric, MoreLits, AlphaMore),
    sort_literals(literal_first, MoreLits, LiteralMore),
    format('   More complex: ~w~n', [MoreLits]),
    format('     Alphanumeric: ~w~n', [AlphaMore]),
    format('     Literal-first: ~w (positive first)~n', [LiteralMore]),
    writeln(''),
    
    MixedLits = [~c, a, ~b, d],
    sort_literals(literal_first, MixedLits, LiteralFirstResult),
    format(' Mixed literals: ~w -> ~w~n', [MixedLits, LiteralFirstResult]),
    writeln('').

test_expression_sorting :-
    writeln('2. Testing expression sorting:'),
    
    % Test AND expression
    AndExpr = p & ~q & r,
    sort_expression(alphanumeric, AndExpr, SortedAnd1),
    sort_expression(literal_first, AndExpr, SortedAnd2),
    format('   AND expression: ~w~n', [AndExpr]),
    format('     Alphanumeric: ~w~n', [SortedAnd1]),
    format('     Literal-first: ~w~n', [SortedAnd2]),
    writeln('').

test_or_sorting :-
    writeln('3. Testing OR expression sorting:'),
    
    % Test OR expression
    OrExpr = (p & q) v (a & b) v (x & y),
    sort_expression(alphanumeric, OrExpr, SortedOr),
    format('   OR expression: ~w~n', [OrExpr]),
    format('     Sorted: ~w~n', [SortedOr]),
    
    % Test nested sorting
    NestedExpr = (r & ~q) v (p & ~s) v (a & b),
    sort_expression(literal_first, NestedExpr, SortedNested),
    format('   Nested OR with negations: ~w~n', [NestedExpr]),
    format('     Sorted (literal-first): ~w~n', [SortedNested]),
    writeln(''),
    
        ComplexOr = (b & ~a) v (z) v (~c),
    sort_expression(literal_first, ComplexOr, SortedComplexOr),
    format(' Complex OR: ~w -> ~w~n', [ComplexOr, SortedComplexOr]),
    writeln('').

test_custom_strategies :-
    writeln('4. Testing custom strategy registration:'),
    
    % Register a reverse alphabetical strategy
    register_sorting_strategy(reverse_alpha, compare_reverse_alpha),
    
    % Test it
    Literals = [a, b, c, ~a, ~b],
    sort_literals(reverse_alpha, Literals, Reversed),
    format('   Reverse alphabetical: ~w -> ~w~n', [Literals, Reversed]),
    
    % List all strategies
    list_sorting_strategies(AllStrategies),
    format('   Available strategies: ~w~n', [AllStrategies]),
    writeln('').

% Example custom comparison predicate
compare_reverse_alpha(Order, Item1, Item2) :-
    compare(TempOrder, Item1, Item2),
    (TempOrder = '<' -> Order = '>' ; 
     TempOrder = '>' -> Order = '<' ; 
     Order = '=').

% ----------------------
% Utility predicates for other modules
% ----------------------

% Normalize expression for comparison (useful for tests)
normalize_for_comparison(Expr, Normalized) :-
    % Recursively sort the entire expression with a fixed strategy
    sort_expression(literal_first, Expr, Normalized).

test_edge_cases :-
    sort_expression(alphanumeric, true, SortedTrue),
    sort_expression(literal_first, false, SortedFalse),
    format(' Edge case (true): ~w~n', [SortedTrue]),
    format(' Edge case (false): ~w~n', [SortedFalse]),
    sort_expression(alphanumeric, ~true, SortedNotTrue),
    format(' Edge case (~~true): ~w~n', [SortedNotTrue]),
    sort_expression(alphanumeric, ~(a & b), SortedNotAnd),
    format(' Edge case (~~(a & b)): ~w~n', [SortedNotAnd]).


%:- initialization(test_sorting).