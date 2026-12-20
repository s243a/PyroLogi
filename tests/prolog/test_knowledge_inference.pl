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
    retractall(has_attr(_, _, _)),
    retractall(known_false(_)),
    retractall(complete_is_a(_)).

% animal > bird > {eagle, penguin}, animal > dog
% eagle, penguin, bird and animal list all their categories; dog doesn't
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
    assertz(has_attr(bird, legs, 2)),
    forall(member(E, [eagle, penguin, bird, animal]), assert_complete_is_a(E)),
    assert_known_false(can_fly(penguin)).

% Runs Goal with bat under mammal (no wings) and flyer (wings), two
% categories off one chain
with_bat(Goal) :-
    setup_call_cleanup(
        ( assert_is_a(bat, mammal), assert_is_a(bat, flyer),
          assertz(has_attr(mammal, wings, false)),
          assertz(has_attr(flyer, wings, true)) ),
        Goal,
        ( retractall(is_a_fact(bat, _)),
          retractall(has_attr(mammal, _, _)),
          retractall(has_attr(flyer, _, _)) )).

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
    with_bat(attr_values(bat, wings, Vs)).

test(enumerate_attributes, As == [eyes, feathers, legs, wings]) :-
    setof(A, V^inherit_attr(eagle, A, V), As).

test(enumerate_entities, Es == [bird, eagle, penguin]) :-
    setof(E, inherit_attr(E, wings, true), Es).

:- end_tests(inheritance).

:- begin_tests(kb_literals, [setup(kb_setup), cleanup(kb_clear)]).

test(is_a_true, V == true) :-
    evaluate_expr_kb(is_a(eagle, animal), V).

test(is_a_declared_complete_false, V == false) :-
    evaluate_expr_kb(is_a(eagle, fish), V).

test(is_a_named_but_not_complete_unknown, V == unknown) :-
    evaluate_expr_kb(is_a(dog, bird), V).

test(is_a_stated_negative_false, V == false) :-
    setup_call_cleanup(
        assert_known_false(is_a(dog, bird)),
        evaluate_expr_kb(is_a(dog, bird), V),
        user:retract(known_false(is_a(dog, bird)))).

% Completeness has to hold all the way up: dog is complete, animal is not
test(is_a_incomplete_ancestor_unknown, V == unknown) :-
    setup_call_cleanup(
        ( user:retract(complete_is_a(animal)), assert_complete_is_a(dog) ),
        evaluate_expr_kb(is_a(dog, bird), V),
        ( user:retract(complete_is_a(dog)), assert_complete_is_a(animal) )).

test(is_a_unknown_entity_unknown, V == unknown) :-
    evaluate_expr_kb(is_a(unicorn, animal), V).

test(is_a_proved_and_stated_false,
     error(kb_conflict(is_a(eagle, bird)))) :-
    setup_call_cleanup(
        assert_known_false(is_a(eagle, bird)),
        evaluate_expr_kb(is_a(eagle, bird), _),
        user:retract(known_false(is_a(eagle, bird)))).

test(has_attr_inherited_true, V == true) :-
    evaluate_expr_kb(has_attr(eagle, wings, true), V).

test(has_attr_other_value_false, V == false) :-
    evaluate_expr_kb(has_attr(eagle, legs, 4), V).

test(has_attr_unstated_unknown, V == unknown) :-
    evaluate_expr_kb(has_attr(dog, wings, true), V).

test(has_attr_unknown_entity_unknown, V == unknown) :-
    evaluate_expr_kb(has_attr(unicorn, wings, true), V).

test(has_attr_stated_negative_false, V == false) :-
    setup_call_cleanup(
        assert_known_false(has_attr(dog, wings, true)),
        evaluate_expr_kb(has_attr(dog, wings, true), V),
        user:retract(known_false(has_attr(dog, wings, true)))).

% Conflicting most specific values are an error, whatever value is asked
test(has_attr_conflict_true, error(attr_conflict(bat, wings, [false, true]))) :-
    with_bat(evaluate_expr_kb(has_attr(bat, wings, true), _)).

test(has_attr_conflict_other, error(attr_conflict(bat, wings, [false, true]))) :-
    with_bat(evaluate_expr_kb(has_attr(bat, wings, maybe), _)).

% A bound result is only accepted if it is the answer (before, the
% inherited true fell through to the direct lookup and false succeeded)
test(bound_result_checked, fail) :-
    evaluate_expr_kb(has_attr(eagle, wings, true), false).

test(bound_result_checked_unknown, fail) :-
    evaluate_expr_kb(is_a(unicorn, animal), false).

test(bound_result_accepted) :-
    evaluate_expr_kb(has_attr(eagle, wings, true), true).

test(unknown_and_true, V == unknown) :-
    evaluate_expr_kb(is_a(unicorn, animal) & is_a(eagle, bird), V).

test(unknown_and_false, V == false) :-
    evaluate_expr_kb(is_a(unicorn, animal) & is_a(eagle, fish), V).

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

test(stated_negative, R == just(false)) :-
    can_fly(penguin, R).

% An exception blocks the default but proves no negative
test(exception_alone_unknown, R == nothing) :-
    setup_call_cleanup(
        user:retract(known_false(can_fly(penguin))),
        can_fly(penguin, R),
        assert_known_false(can_fly(penguin))).

% A stated negative defeats the default even without an exception
test(negative_defeats_default, R == just(false)) :-
    setup_call_cleanup(
        assert_known_false(can_fly(eagle)),
        can_fly(eagle, R),
        user:retract(known_false(can_fly(eagle)))).

test(no_default_for_category, R == nothing) :-
    can_fly(dog, R).

test(unknown_entity, R == nothing) :-
    can_fly(unicorn, R).

% Before Dec 2026, can_fly/2 ignored the default and gave just(true) here
test(default_removed, R == nothing) :-
    setup_call_cleanup(
        user:retractall(typically_fact(can_fly(_))),
        can_fly(eagle, R),
        assert_typically(can_fly(bird))).

test(bound_result_checked, fail) :-
    can_fly(eagle, nothing).

% Text is read as one ground fact, never run
test(known_false_text_one_fact, R == just(false)) :-
    setup_call_cleanup(
        assert_known_false_text("can_fly(eagle)."),
        can_fly(eagle, R),
        user:retract(known_false(can_fly(eagle)))).

test(known_false_text_rejects, Before == After) :-
    findall(F, known_false(F), Before),
    forall(member(T, ["can_fly(", "can_fly(X)", "_", "a :- b",
                      "can_fly(a). can_fly(b)",
                      "can_fly(a)), retractall(known_false(_)"]),
           assertion(\+ assert_known_false_text(T))),
    findall(F, known_false(F), After).

:- end_tests(can_fly_default).

:- begin_tests(cycles, [setup(kb_setup), cleanup(kb_clear)]).

% a and b reach each other: is_a terminates, and each is_a the other
cycle_setup :-
    assert_is_a(a, b),
    assert_is_a(b, a),
    assert_is_a(c, a).

cycle_clear :-
    user:retractall(is_a_fact(a, _)),
    user:retractall(is_a_fact(b, _)),
    user:retractall(is_a_fact(c, _)),
    user:retractall(has_attr(a, _, _)),
    user:retractall(has_attr(b, _, _)),
    user:retractall(has_attr(c, _, _)).

test(two_node_cycle_terminates, Cs == [a, b]) :-
    setup_call_cleanup(cycle_setup,
                       setof(C, is_a(a, C), Cs),
                       cycle_clear).

test(cycle_inherits, V == true) :-
    setup_call_cleanup(
        ( cycle_setup, user:assertz(has_attr(b, color, true)) ),
        evaluate_expr_kb(has_attr(c, color, true), V),
        cycle_clear).

test(cycle_own_value_wins, V == true) :-
    setup_call_cleanup(
        ( cycle_setup, user:assertz(has_attr(b, color, red)),
          user:assertz(has_attr(c, color, true)) ),
        evaluate_expr_kb(has_attr(c, color, true), V),
        cycle_clear).

% Categories on one cycle are one level, so their values conflict
test(cycle_members_conflict, error(attr_conflict(c, color, [blue, red]))) :-
    setup_call_cleanup(
        ( cycle_setup, user:assertz(has_attr(a, color, blue)),
          user:assertz(has_attr(b, color, red)) ),
        evaluate_expr_kb(has_attr(c, color, blue), _),
        cycle_clear).

:- end_tests(cycles).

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
