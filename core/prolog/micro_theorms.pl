% micro_theorms.pl - Microtheory extensions for contextual relations

% Load the core contextual relations
:- ensure_loaded('contextual_relations.pl').

% ----------------------
% Layer 1: Core Microtheory Tagging (Lightweight Base)
% ----------------------

:- dynamic microtheory/1.         % Declares something as a microtheory
:- dynamic belongs_to_mt/2.       % Entity belongs to a microtheory

% Declare a context as a microtheory
assert_microtheory(MT) :-
    assertz(microtheory(MT)),
    assert_in_context(MT, microtheory_context).

% Associate an entity with a microtheory
assert_in_microtheory(Entity, MT) :-
    microtheory(MT),  % Ensure MT is a microtheory
    assertz(belongs_to_mt(Entity, MT)).

% Check if an entity belongs to a microtheory (base version)
in_microtheory(Entity, MT) :-
    belongs_to_mt(Entity, MT).

% Get all entities in a microtheory
entities_in_microtheory(MT, Entities) :-
    findall(Entity, belongs_to_mt(Entity, MT), Entities).

% ----------------------
% Layer 2: Microtheory Hierarchy (First Extension)
% ----------------------

% Only load when advanced functionality is needed
:- dynamic mt_extension_level/1.
:- dynamic mt_inherits/2.

% Default to basic level (Layer 1)
:- assertz(mt_extension_level(1)).

% Enable hierarchical extensions
enable_mt_hierarchy :-
    retractall(mt_extension_level(_)),
    assertz(mt_extension_level(2)).

% Establish inheritance between microtheories (Layer 2+)
assert_mt_inherits(Child, Parent) :-
    mt_extension_level(Level), Level >= 2,
    assertz(mt_inherits(Child, Parent)).

% Transitive closure for microtheory inheritance (Layer 2+)
mt_inherits_trans(MT, Ancestor) :-
    mt_extension_level(Level), Level >= 2,
    mt_inherits(MT, Ancestor).
mt_inherits_trans(MT, Ancestor) :-
    mt_extension_level(Level), Level >= 2,
    mt_inherits(MT, Parent),
    mt_inherits_trans(Parent, Ancestor).

% Enhanced in_microtheory that includes inheritance (Layer 2+)
in_microtheory(Entity, MT) :-
    mt_extension_level(Level), Level >= 2,
    belongs_to_mt(Entity, MT).
in_microtheory(Entity, MT) :-
    mt_extension_level(Level), Level >= 2,
    mt_inherits(MT, Parent),
    in_microtheory(Entity, Parent).

% ----------------------
% Layer 3: Assertion Management (Full Cyc-like Extensions)
% ----------------------

% Only load when full functionality is needed
:- dynamic assertion_in_mt/2.     % Maps assertions to microtheories
:- dynamic mt_disjoint_with/2.    % Declares two microtheories as disjoint

% Enable full extensions
enable_full_mt_extensions :-
    enable_mt_hierarchy,
    retractall(mt_extension_level(_)),
    assertz(mt_extension_level(3)).

% Assert a fact in a specific microtheory (Layer 3+)
assert_in_mt(Fact, MT) :-
    mt_extension_level(Level), Level >= 3,
    (microtheory(MT) -> true ; assert_microtheory(MT)),
    assertz(assertion_in_mt(Fact, MT)).

% Check if a fact holds in a microtheory (Layer 3+)
holds_in_mt(Fact, MT) :-
    mt_extension_level(Level), Level >= 3,
    microtheory(MT),
    (assertion_in_mt(Fact, MT) -> true ;
     (mt_inherits(MT, Parent), holds_in_mt(Fact, Parent))).

% Declare two microtheories as disjoint (Layer 3+)
assert_mt_disjoint(MT1, MT2) :-
    mt_extension_level(Level), Level >= 3,
    assertz(mt_disjoint_with(MT1, MT2)),
    assertz(mt_disjoint_with(MT2, MT1)).

% Check for consistency between microtheories (Layer 3+)
consistent_mts(MT1, MT2) :-
    mt_extension_level(Level), Level >= 3,
    \+ mt_disjoint_with(MT1, MT2),
    \+ (assertion_in_mt(Fact, MT1), 
        assertion_in_mt(not(Fact), MT2)).

% Find conflicting assertions between microtheories (Layer 3+)
find_conflicts(MT1, MT2, Conflicts) :-
    mt_extension_level(Level), Level >= 3,
    findall(Fact, (
        assertion_in_mt(Fact, MT1),
        assertion_in_mt(not(Fact), MT2)
    ), Conflicts).