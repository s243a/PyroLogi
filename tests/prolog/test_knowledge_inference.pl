% test_knowledge_inference.pl - attribute inheritance, three-valued
% knowledge literals and the can_fly/2 default (core/prolog/knowledge_rep.pl,
% core/prolog/integration.pl)
%
% Run from the repository root:
%   swipl -g run_tests -t halt tests/prolog/test_knowledge_inference.pl
%
% Each unit builds its own small knowledge base with kb_setup/0. The
% knowledge base lives in user, and plunit runs a test body in its own
% module, so tests that change it name user: explicitly.

:- encoding(utf8).

:- use_module('../../core/prolog/boolean_operators').
:- ensure_loaded('../../core/prolog/integration.pl').
:- use_module(library(plunit)).
:- use_module(library(yall)).

kb_clear :-
    retractall(is_a_fact(_, _)),
    retractall(typically_fact(_)),
    retractall(exception(_)),
    retractall(has_attr(_, _, _)).

% animal > bird > {eagle, penguin}, animal > dog
% legs: animal 4, bird 2 (a nearer category overrides a farther one)
kb_setup :-
    kb_clear,
    assert_is_a(eagle, bird),
    assert_is_a(penguin, bird),
    assert_is_a(bird, animal),
    assert_is_a(dog, animal),
    assert_typically(can_fly(bird)),
    assert_exception(can_fly(penguin)),
    assertz(has_attr(bird, wings, true)),
    assertz(has_attr(bird, feathers, true)),
    assertz(has_attr(animal, eyes, true)),
    assertz(has_attr(animal, legs, 4)),
    assertz(has_attr(bird, legs, 2)).

:- begin_tests(inheritance, [setup(kb_setup), cleanup(kb_clear)]).

test(direct_value, V == true) :-
    inherit_attr(bird, wings, V).

test(inherited_one_level, V == true) :-
    inherit_attr(eagle, wings, V).

test(inherited_two_levels, V == true) :-
    inherit_attr(eagle, eyes, V).

% Before Dec 2026, eagle also inherited animal's 4 legs
test(nearer_category_wins, all(V == [2])) :-
    inherit_attr(eagle, legs, V).

test(farther_value_not_inherited, fail) :-
    inherit_attr(eagle, legs, 4).

test(own_value_overrides, all(V == [modified])) :-
    setup_call_cleanup(
        user:assertz(has_attr(penguin, wings, modified)),
        inherit_attr(penguin, wings, V),
        user:retract(has_attr(penguin, wings, modified))).

test(no_value, fail) :-
    inherit_attr(dog, wings, _).

% Two categories off one chain with different values: both are returned
test(conflict_returns_both, Vs == [false, true]) :-
    setup_call_cleanup(
        ( assert_is_a(bat, mammal), assert_is_a(bat, flyer),
          user:assertz(has_attr(mammal, wings, false)),
          user:assertz(has_attr(flyer, wings, true)) ),
        attr_values(bat, wings, Vs),
        ( user:retractall(is_a_fact(bat, _)),
          user:retractall(has_attr(mammal, _, _)),
          user:retractall(has_attr(flyer, _, _)) )).

test(enumerate_attributes, As == [eyes, feathers, legs, wings]) :-
    setof(A, V^inherit_attr(eagle, A, V), As).

test(enumerate_entities, Es == [bird, eagle, penguin]) :-
    setof(E, inherit_attr(E, wings, true), Es).

:- end_tests(inheritance).

:- begin_tests(kb_literals, [setup(kb_setup), cleanup(kb_clear)]).

test(is_a_true, V == true) :-
    evaluate_expr_kb(is_a(eagle, animal), V).

test(is_a_known_entity_false, V == false) :-
    evaluate_expr_kb(is_a(dog, bird), V).

test(is_a_unknown_category_false, V == false) :-
    evaluate_expr_kb(is_a(eagle, fish), V).

test(is_a_unknown_entity_unknown, V == unknown) :-
    evaluate_expr_kb(is_a(unicorn, animal), V).

test(has_attr_inherited_true, V == true) :-
    evaluate_expr_kb(has_attr(eagle, wings, true), V).

test(has_attr_other_value_false, V == false) :-
    evaluate_expr_kb(has_attr(eagle, legs, 4), V).

test(has_attr_unstated_unknown, V == unknown) :-
    evaluate_expr_kb(has_attr(dog, wings, true), V).

test(has_attr_unknown_entity_unknown, V == unknown) :-
    evaluate_expr_kb(has_attr(unicorn, wings, true), V).

test(has_attr_conflict, [Vt, Vf, Vo] == [unknown, unknown, false]) :-
    setup_call_cleanup(
        ( assert_is_a(bat, mammal), assert_is_a(bat, flyer),
          user:assertz(has_attr(mammal, wings, false)),
          user:assertz(has_attr(flyer, wings, true)) ),
        ( evaluate_expr_kb(has_attr(bat, wings, true), Vt),
          evaluate_expr_kb(has_attr(bat, wings, false), Vf),
          evaluate_expr_kb(has_attr(bat, wings, maybe), Vo) ),
        ( user:retractall(is_a_fact(bat, _)),
          user:retractall(has_attr(mammal, _, _)),
          user:retractall(has_attr(flyer, _, _)) )).

test(unknown_and_true, V == unknown) :-
    evaluate_expr_kb(is_a(unicorn, animal) & is_a(eagle, bird), V).

test(unknown_and_false, V == false) :-
    evaluate_expr_kb(is_a(unicorn, animal) & is_a(dog, bird), V).

test(unknown_or_true, V == true) :-
    evaluate_expr_kb(is_a(unicorn, animal) v is_a(eagle, bird), V).

test(implication_through_inheritance, V == true) :-
    evaluate_expr_kb(is_a(eagle, bird) ==> has_attr(eagle, wings, true), V).

% Other goals are still read closed-world
test(other_goal_closed_world, V == false) :-
    evaluate_expr_kb(typically(can_fly(dog)), V).

:- end_tests(kb_literals).

:- begin_tests(can_fly_default, [setup(kb_setup), cleanup(kb_clear)]).

test(default_applies, R == just(true)) :-
    can_fly(eagle, R).

test(exception, R == just(false)) :-
    can_fly(penguin, R).

test(no_default_for_category, R == nothing) :-
    can_fly(dog, R).

test(unknown_entity, R == nothing) :-
    can_fly(unicorn, R).

% Before Dec 2026, can_fly/2 ignored the default and gave just(true) here
test(default_removed, [Re, Rp] == [nothing, nothing]) :-
    setup_call_cleanup(
        user:retractall(typically_fact(can_fly(_))),
        ( can_fly(eagle, Re), can_fly(penguin, Rp) ),
        assert_typically(can_fly(bird))).

:- end_tests(can_fly_default).

:- begin_tests(kb_quantifiers, [setup(kb_setup), cleanup(kb_clear)]).

test(all_birds_feathered, R == just(true)) :-
    forall_kb(X, [Y]>>is_a(Y, bird), has_attr(X, feathers, true), R).

test(flying_birds_have_wings, R == just(true)) :-
    example_complex_query(R).

test(wingless_flyer_breaks_rule, R == just(false)) :-
    setup_call_cleanup(
        ( assert_is_a(alien_bird, bird),
          user:assertz(has_attr(alien_bird, wings, false)) ),
        example_complex_query(R),
        ( user:retractall(is_a_fact(alien_bird, _)),
          user:retractall(has_attr(alien_bird, _, _)) )).

% Every bird has wings, but nothing states wings for dog or animal, so
% "all animals have wings" is unknown rather than false
test(unstated_attribute_unknown, R == nothing) :-
    forall_kb(X, [Y]>>is_a(Y, animal), has_attr(X, wings, true), R).

test(no_flyers_without_default, R == just(false)) :-
    setup_call_cleanup(
        user:retractall(typically_fact(can_fly(_))),
        exists_kb(X, [Y]>>is_a(Y, animal), can_fly(X, just(true)), R),
        assert_typically(can_fly(bird))).

:- end_tests(kb_quantifiers).
