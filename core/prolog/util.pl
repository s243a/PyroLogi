% util.pl - General utility predicates for PyroLogi
% Author: Claude
% Date: May 2, 2025

% ----------------------
% Generic Caching Mechanism
% ----------------------

% Dynamic cache for any predicate
:- dynamic predicate_cache/2.  % predicate_cache(Goal, Result)

% General caching predicate - wraps any predicate call
cached(Goal) :-
    (predicate_cache(Goal, true) ->
        % Cache hit - use stored result
        true
    ;
        % Cache miss - compute and store result
        call(Goal),
        assertz(predicate_cache(Goal, true))
    ).

% Clear the entire cache
clear_cache :-
    retractall(predicate_cache(_, _)).

% Clear cache for a specific predicate
clear_cache(Predicate) :-
    functor(Template, Predicate, _),  
    retractall(predicate_cache(Template, _)).