% knowledge_rep.pl - Knowledge representation predicates for PyroLogi
% Author: Claude (updated for new operators)
% Date: May 14, 2025

% Enable UTF-8 encoding
:- encoding(utf8).

% Load the operator module first to ensure operators are available
:- use_module('boolean_operators').
:- use_module('boolean_logic').  % Load to ensure operator definitions are available
:- use_module('maybe').

% Load dependencies
:- ensure_loaded('utils/util').


% ----------------------
% Taxonomy (is_a) Implementation
% ----------------------
% is_a/2 - Defines taxonomic relationships

% Base case: everything is itself
is_a(X, X).

% Transitivity: if X is_a Y and Y is_a Z, then X is_a Z
is_a(X, Z) :- 
    direct_is_a(X, Y), 
    is_a(Y, Z).

% Helper to check if is_a is directly asserted
direct_is_a(X, Y) :- 
    clause(is_a_fact(X, Y), true).

% Use is_a_fact/2 to assert new is_a relationships
% This keeps base facts separate from the inference rules
:- dynamic is_a_fact/2.

% Convenience predicate to assert new is_a relationships
assert_is_a(X, Y) :-
    assert(is_a_fact(X, Y)).

% ----------------------
% Typically Implementation
% ----------------------
% Implements default reasoning - "X is typically true unless there's an exception"

:- dynamic typically_fact/1.
:- dynamic exception/1.

% Assert a typical case
assert_typically(Fact) :-
    assert(typically_fact(Fact)).

% Assert an exception to a typical case
assert_exception(Fact) :-
    assert(exception(Fact)).

% typically/1 - Check if something is typically true
typically(Fact) :-
    typically_fact(Fact),
    \+ exception(Fact).

% ----------------------
% Attribute Inference
% ----------------------
% has_attr/3 - Defines that an entity has an attribute with a value
:- dynamic has_attr/3.

% inherit_attr/3 - Entity inherits attribute if:
% 1. It directly has the attribute
% 2. Its parent class has the attribute and there's no exception
inherit_attr(Entity, Attribute, Value) :-
    has_attr(Entity, Attribute, Value), !.

inherit_attr(Entity, Attribute, Value) :-
    is_a(Entity, Parent),
    Entity \= Parent,
    has_attr(Parent, Attribute, Value),
    \+ has_attr(Entity, Attribute, _).
    
% ----------------------
% General Presumption Mechanism
% ----------------------

% Compositional predicate for default reasoning about properties
presumed(Property) :-
    % Extract the functor and arguments
    Property =.. [Functor|Args],
    % Get the subject
    Args = [Subject|RestArgs],
    % Find applicable category
    is_a(Subject, Category),
    % Reconstruct category-level property
    CategoryArgs = [Category|RestArgs],
    CategoryProperty =.. [Functor|CategoryArgs],
    % Check if this typically applies to the category
    typically(CategoryProperty),
    % Ensure no exception for this specific subject
    \+ exception(Property).

% Check if an entity presumably cannot do something
presumed_cannot(Property) :-
    Property =.. [Functor|Args],
    Args = [Subject|RestArgs],
    is_a(Subject, Category),
    CategoryArgs = [Category|RestArgs],
    CategoryProperty =.. [Functor|CategoryArgs],
    typically(CategoryProperty),      % The category typically has this property
    exception(Property).              % But this specific entity is an exception

% Domain-restricted presumption
presumed_in_domain(Domain, Property) :-
    Property =.. [Functor|Args],
    Args = [Subject|RestArgs],
    call(Domain, Subject),  % Subject is in the specified domain
    is_a(Subject, Category),
    CategoryArgs = [Category|RestArgs],
    CategoryProperty =.. [Functor|CategoryArgs],
    typically(CategoryProperty),
    \+ exception(Property).    

% ----------------------
% Specific Default Reasoning Predicates
% ----------------------

% Predicate for "Can this animal fly?" using default reasoning
presumed_can_fly(Animal) :-
    presumed(can_fly(Animal)).

% "Cannot fly" predicate
presumed_can_not_fly(Animal) :-
    presumed_cannot(can_fly(Animal)).

% Domain-restricted versions
presumed_can_fly_in_domain(Domain, Animal) :-
    call(Domain, Animal),            
    presumed(can_fly(Animal)).

% Cached version
cached_presumed_can_fly_in_domain(Domain, Animal) :-
    cached(presumed_can_fly_in_domain(Domain, Animal)).

presumed_can_not_fly_in_domain(Domain, Animal) :-
    call(Domain, Animal),            
    presumed_cannot(can_fly(Animal)).

% ----------------------
% Can_fly Example Implementation
% ----------------------
% Using the concepts above to implement the bird/flying example

% Example predicates for can_fly using maybe
can_fly(Animal, just(true)) :-
    is_a(Animal, bird),
    \+ exception(can_fly(Animal)), !.

can_fly(Animal, just(false)) :-
    is_a(Animal, bird),
    exception(can_fly(Animal)), !.

can_fly(_, nothing).

% Updated implementation using presumed
typically_can_fly(Animal) :-
    presumed(can_fly(Animal)).
    
% Domain-specific version
typically_can_fly(Domain, Animal) :-
    call(Domain, Animal),
    presumed(can_fly(Animal)).