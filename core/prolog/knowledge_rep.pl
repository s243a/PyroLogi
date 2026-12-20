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
%
% is_a/2 is tabled, so it terminates on a cyclic taxonomy: categories that
% reach each other are each is_a the other. The tabling is incremental, so
% asserting or retracting is_a_fact/2 updates the answers.

:- dynamic([is_a_fact/2], [incremental(true)]).
:- table is_a/2 as incremental.

% Base case: everything is itself
is_a(X, X).

% Transitivity: if X is_a Y and Y is_a Z, then X is_a Z
is_a(X, Z) :-
    direct_is_a(X, Y),
    is_a(Y, Z).

% A directly asserted is_a relationship
direct_is_a(X, Y) :-
    is_a_fact(X, Y).

% Convenience predicate to assert new is_a relationships
assert_is_a(X, Y) :-
    assert(is_a_fact(X, Y)).

% ----------------------
% Explicit negative evidence
% ----------------------
% known_false/1 (declared by maybe.pl, in user) states that a goal is false.
% Failing to prove a knowledge literal is not evidence that it is false:
% only known_false/1, a stated single value (has_attr) or a declared
% complete taxonomy (is_a) makes it false.

assert_known_false(Fact) :-
    assertz(known_false(Fact)).

% assert_known_false_text(+Text): Text holds exactly one ground fact. It is
% read as data, never run; anything else (a syntax error, more than one
% term, a variable) fails and asserts nothing. For callers such as Python
% that hold the fact as a string.
assert_known_false_text(Text) :-
    catch(read_one_term(Text, Fact), _, fail),
    callable(Fact),
    ground(Fact),
    \+ clause_shaped(Fact),
    assertz(known_false(Fact)).

% Exactly one term, optionally ended by a full stop
read_one_term(Text, Term) :-
    split_string(Text, "", " \t\n\r", [Trimmed]),
    (   string_concat(Body, ".", Trimmed) -> true ; Body = Trimmed ),
    string_concat(Body, " .", Clause),
    setup_call_cleanup(
        open_string(Clause, In),
        ( read_term(In, Term, [syntax_errors(error)]),
          Term \== end_of_file,
          read_term(In, End, [syntax_errors(error)]),
          End == end_of_file ),
        close(In)).

clause_shaped((_ :- _)).
clause_shaped((:- _)).
clause_shaped((?- _)).
clause_shaped((_ --> _)).

% complete_is_a(E): E's categories are all listed by is_a_fact/2, so E is
% no other category. is_a(E, C) is false for an unlisted C only if every
% category E reaches (E included) is declared complete.
:- dynamic complete_is_a/1.

assert_complete_is_a(E) :-
    assertz(complete_is_a(E)).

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
% statement wins). Categories that reach each other through a cycle count
% as one level. If the most specific statements give different values,
% all of them are returned: that is a conflict, not a choice.

% attr_values(+Entity, +Attribute, -Values)
% The sorted values stated by the most specific of Entity's categories
% (Entity itself included) that state Attribute. [] if none does.
attr_values(Entity, Attribute, Values) :-
    findall(P, ( is_a(Entity, P), has_attr(P, Attribute, _) ), Ps0),
    sort(Ps0, Ps),
    exclude(attr_shadowed(Ps), Ps, Nearest),
    findall(V, ( member(P, Nearest), has_attr(P, Attribute, V) ), Vs0),
    sort(Vs0, Values).

% P is shadowed if another stating category Q lies strictly between the
% entity and P (Q is_a P, but not the other way round)
attr_shadowed(Ps, P) :-
    member(Q, Ps),
    Q \== P,
    is_a(Q, P),
    \+ is_a(P, Q), !.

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
% is_a(E, C): true if provable. false if known_false(is_a(E, C)), or if
% every category E reaches is declared complete (complete_is_a/1).
% Otherwise unknown.
%
% has_attr(E, A, V): read through inheritance (attr_values/3). true if the
% most specific value is V, false if it is another value or
% known_false(has_attr(E, A, V)), unknown if no category of E states A.
%
% Errors, as maybe/2 raises maybe_conflict for contradictory evidence:
%   kb_conflict(Literal)            proved and also stated known_false
%   attr_conflict(E, A, Values)     the most specific values disagree
kb_literal_value(is_a(E, C), Value) :-
    ground(E-C), !,
    (   is_a(E, C) -> Pos = true
    ;   is_a_complete_for(E) -> Pos = false
    ;   Pos = unknown
    ),
    kb_with_negative(is_a(E, C), Pos, Value).
kb_literal_value(has_attr(E, A, V), Value) :-
    ground(E-A-V), !,
    attr_values(E, A, Values),
    (   Values == [] -> Pos = unknown
    ;   Values = [_, _|_]
    ->  throw(error(attr_conflict(E, A, Values),
                    context(kb_literal_value/2,
                            'most specific categories state different values')))
    ;   Values == [V] -> Pos = true
    ;   Pos = false
    ),
    kb_with_negative(has_attr(E, A, V), Pos, Value).

% Combine the positive reading with known_false/1
kb_with_negative(Lit, Pos, Value) :-
    (   known_false(Lit)
    ->  (   Pos == true
        ->  throw(error(kb_conflict(Lit),
                        context(kb_literal_value/2,
                                'literal and known_false/1 are both provable')))
        ;   Value = false
        )
    ;   Value = Pos
    ).

% Every category E reaches, E included, is declared complete
is_a_complete_for(E) :-
    forall(is_a(E, P), complete_is_a(P)).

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

% can_fly(?Animal, ?Maybe): just(false) when known_false(can_fly(Animal))
% states it (an explicit negative defeats the default), just(true) when a
% category of Animal typically flies and Animal is no exception, otherwise
% nothing. An exception only blocks the default: it proves no negative.
% The answer is computed before it meets a bound Maybe. Ask with a ground
% Animal: with an unbound one the cuts stop at the first answer, so this
% is not an enumerator.
can_fly(Animal, Maybe) :-
    can_fly_value(Animal, Value),
    Maybe = Value.

can_fly_value(Animal, just(false)) :-
    known_false(can_fly(Animal)), !.
can_fly_value(Animal, just(true)) :-
    presumed(can_fly(Animal)), !.
can_fly_value(_, nothing).

% Updated implementation using presumed
typically_can_fly(Animal) :-
    presumed(can_fly(Animal)).
    
% Domain-specific version
typically_can_fly(Domain, Animal) :-
    call(Domain, Animal),
    presumed(can_fly(Animal)).