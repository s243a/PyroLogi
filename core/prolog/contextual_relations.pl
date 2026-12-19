% contextual_relations.pl - Core contextual relation system

:- ensure_loaded('knowledge_rep.pl').
:- ensure_loaded('boolean_logic.pl').

% ----------------------
% Context Predicates
% ----------------------

:- dynamic in_context/2.  % in_context(Entity, Context)

% Assert that an entity exists in a specific context
assert_in_context(Entity, Context) :-
    assertz(in_context(Entity, Context)).

% Remove a context assertion
retract_in_context(Entity, Context) :-
    retractall(in_context(Entity, Context)).

% ----------------------
% Contextual Relations
% ----------------------

% Contextual is_a: X is_a Y in a shared context
contextual_is_a(X, Y, Context) :-
    is_a(X, Y),
    in_context(X, Context),
    in_context(Y, Context).

% Generic "in" relation with contextual constraint
in(X, Y, Context) :-
    contextual_is_a(X, Y, Context).

% ----------------------
% Domain & Range as Context Specializations
% ----------------------

% Domain and range as specialized contexts
in_domain(X, Domain) :- in_context(X, domain(Domain)).
in_range(Y, Range) :- in_context(Y, range(Range)).

assert_in_domain(X, Domain) :- assert_in_context(X, domain(Domain)).
assert_in_range(Y, Range) :- assert_in_context(Y, range(Range)).

% Relation with domain and range
in_with_domain_range(X, Y, Domain, Range) :-
    is_a(X, Y),
    in_domain(X, Domain),
    in_range(Y, Range).

% ----------------------
% Context Utilities
% ----------------------

% Find all entities in a context
entities_in_context(Context, Entities) :-
    findall(Entity, in_context(Entity, Context), Entities).

% Find all contexts for an entity
contexts_for_entity(Entity, Contexts) :-
    findall(Context, in_context(Entity, Context), Contexts).