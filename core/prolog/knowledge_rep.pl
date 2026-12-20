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

% Attributes are single-valued: an entity has at most one value for an
% attribute. A value stated on an entity overrides any value its categories
% state, and a nearer category overrides a farther one (the most specific
% statement wins). If two categories that don't lie on one chain state
% different values, both are returned: that is a conflict, not a choice.

% attr_values(+Entity, +Attribute, -Values)
% The sorted values stated by the most specific of Entity's categories
% (Entity itself included) that state Attribute. [] if none does.
attr_values(Entity, Attribute, Values) :-
    findall(P, ( is_a(Entity, P), has_attr(P, Attribute, _) ), Ps0),
    sort(Ps0, Ps),
    exclude(attr_shadowed(Ps), Ps, Nearest),
    findall(V, ( member(P, Nearest), has_attr(P, Attribute, V) ), Vs0),
    sort(Vs0, Values).

% P is shadowed if another stating category Q lies between the entity and P
attr_shadowed(Ps, P) :-
    member(Q, Ps),
    Q \== P,
    is_a(Q, P), !.

% inherit_attr(?Entity, ?Attribute, ?Value) - Value is a most specific
% value of Attribute for Entity: stated on Entity itself, or else inherited
% from the nearest categories that state it.
inherit_attr(Entity, Attribute, Value) :-
    (   var(Entity)
    ->  setof(E, kb_subject(E), Es),
        member(Entity, Es)
    ;   true
    ),
    (   var(Attribute)
    ->  setof(A, P^W^( is_a(Entity, P), has_attr(P, A, W) ), As),
        member(Attribute, As)
    ;   true
    ),
    attr_values(Entity, Attribute, Values),
    member(Value, Values).

% Entities the knowledge base names: in the taxonomy or with an attribute
kb_subject(E) :- is_a_fact(E, _).
kb_subject(E) :- is_a_fact(_, E).
kb_subject(E) :- has_attr(E, _, _).

% ----------------------
% Three-valued reading of knowledge literals
% ----------------------
% kb_literal_value(+Literal, -Value) gives true, false or unknown for a
% ground is_a/2 or has_attr/3 literal. It fails for anything else, so a
% caller can fall back to its own reading.
%
% is_a(E, C): true if provable. The taxonomy is complete for the entities
% it names, so for such an E it is false otherwise. An entity the taxonomy
% never names gives unknown: there is no evidence either way.
%
% has_attr(E, A, V): read through inheritance (attr_values/3). true if the
% most specific value is V, false if it is another value, unknown if no
% category of E states A, or if the most specific categories conflict.
kb_literal_value(is_a(E, C), Value) :-
    ground(E-C), !,
    (   is_a(E, C) -> Value = true
    ;   kb_taxonomy_entity(E) -> Value = false
    ;   Value = unknown
    ).
kb_literal_value(has_attr(E, A, V), Value) :-
    ground(E-A-V), !,
    attr_values(E, A, Values),
    (   Values == [] -> Value = unknown
    ;   Values == [V] -> Value = true
    ;   memberchk(V, Values) -> Value = unknown
    ;   Value = false
    ).

kb_taxonomy_entity(E) :-
    ( is_a_fact(E, _) ; is_a_fact(_, E) ), !.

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

% can_fly(?Animal, -Maybe): just(true) when a category of Animal typically
% flies and Animal is no exception, just(false) when such a default exists
% but Animal is an exception to it, nothing when no default applies. With
% no flying default in the knowledge base, nothing is known either way.
can_fly(Animal, just(true)) :-
    presumed(can_fly(Animal)), !.

can_fly(Animal, just(false)) :-
    presumed_cannot(can_fly(Animal)), !.

can_fly(_, nothing).

% Updated implementation using presumed
typically_can_fly(Animal) :-
    presumed(can_fly(Animal)).
    
% Domain-specific version
typically_can_fly(Domain, Animal) :-
    call(Domain, Animal),
    presumed(can_fly(Animal)).