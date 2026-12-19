:- module(boolean_expansion, [
    distribute_and_over_or/3,
    extract_all_or_terms/2,
    create_and_combination/3
]).

:- use_module('../../boolean_operators').
:- use_module('boolean_sorting').


% Distribute AND over OR to create SOP
distribute_and_over_or(X, Y, Result) :-
    % Handle special cases with constants first
    X = false ->
        Result = false, !
    ;
    Y = false ->
        Result = false, !
    ;
    X = true ->
        Result = Y, !
    ;
    Y = true ->
        Result = X, !
    ;
    
    % NEW: Do complete cartesian product distribution
    % Extract all OR terms from both expressions
    extract_all_or_terms(X, XTerms),
    extract_all_or_terms(Y, YTerms),
    
    % Create all possible AND combinations
    findall(AndTerm,
            (member(XTerm, XTerms),
             member(YTerm, YTerms),
             create_and_combination(XTerm, YTerm, AndTerm),
             AndTerm \= false),  % Filter out impossible combinations
            AllTerms),
    
    % Rebuild as OR of all terms
    rebuild_sop(AllTerms, Result).
    
% Helper: Extract ALL OR terms, flattening any nested ORs
extract_all_or_terms(Expr, Terms) :-
    % Use the existing boolean_sorting functionality but ensure complete flattening
    boolean_sorting:extract_literals(or, Expr, InitialTerms),
    flatten_or_terms(InitialTerms, Terms).

% Helper: Recursively flatten any nested OR terms
flatten_or_terms([], []).
flatten_or_terms([Term|Rest], AllTerms) :-
    (Term = (_ v _) ->
        % This term is itself an OR, flatten it
        extract_all_or_terms(Term, TermTerms),
        flatten_or_terms(Rest, RestTerms),
        append(TermTerms, RestTerms, AllTerms)
    ;
        % This term is not an OR, keep it
        flatten_or_terms(Rest, RestTerms),
        AllTerms = [Term|RestTerms]
    ).
    

% Helper: Create AND combination of two terms
create_and_combination(X, Y, Result) :-
    % Handle constants
    X = true ->
        Result = Y, !
    ;
    Y = true ->
        Result = X, !
    ;
    X = false ->
        Result = false, !
    ;
    Y = false ->
        Result = false, !
    ;
    
    % Extract literals from both terms
    boolean_sorting:extract_literals(and, X, XLits),
    boolean_sorting:extract_literals(and, Y, YLits),
    
    % Combine all literals
    append(XLits, YLits, AllLits),
    
    % Check for contradictions (a & ~a)
    (has_complementary_literals(AllLits) ->
        Result = false
    ;
        % Remove duplicates and sort
        sort(AllLits, UniqueLits),
        % Rebuild as AND term
        boolean_sorting:rebuild_expression(and, UniqueLits, Result)
    ).