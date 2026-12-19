% test_maybe.pl - Truth tables of the Maybe (three-valued) connectives
% Run from the repository root:
%   swipl -g run_tests -t halt tests/prolog/test_maybe.pl

:- encoding(utf8).
:- use_module(library(plunit)).
:- use_module('../../core/prolog/maybe').
:- use_module('../../core/prolog/boolean_operators').

values([just(true), just(false), nothing]).

% Strong Kleene reference tables
kleene_and(just(false), _, just(false)) :- !.
kleene_and(_, just(false), just(false)) :- !.
kleene_and(just(true), just(true), just(true)) :- !.
kleene_and(_, _, nothing).

kleene_or(just(true), _, just(true)) :- !.
kleene_or(_, just(true), just(true)) :- !.
kleene_or(just(false), just(false), just(false)) :- !.
kleene_or(_, _, nothing).

:- begin_tests(maybe_connectives).

test(and_table) :-
    values(Vs),
    forall(( member(A, Vs), member(B, Vs) ),
           ( findall(R, and_kb_maybe(A, B, R), Rs),
             kleene_and(A, B, Want),
             assertion(Rs == [Want]) )).

test(or_table) :-
    values(Vs),
    forall(( member(A, Vs), member(B, Vs) ),
           ( findall(R, or_kb_maybe(A, B, R), Rs),
             kleene_or(A, B, Want),
             assertion(Rs == [Want]) )).

test(not_table) :-
    values(Vs),
    forall(member(A, Vs),
           ( findall(R, not_kb_maybe(A, R), Rs),
             assertion(length(Rs, 1)) )),
    not_kb_maybe(nothing, nothing).

test(de_morgan) :-
    values(Vs),
    forall(( member(A, Vs), member(B, Vs) ),
           ( and_kb_maybe(A, B, AB), not_kb_maybe(AB, L),
             not_kb_maybe(A, NA), not_kb_maybe(B, NB), or_kb_maybe(NA, NB, R),
             assertion(L == R) )).

:- end_tests(maybe_connectives).

% ----------------------
% Open-world evidence: maybe/2 and maybe_evidence/2
% ----------------------

% A small knowledge base in user, with explicit negatives in known_false/1
:- dynamic user:bird/1, user:grounded/1.
user:bird(tweety).
user:bird(pingu).
user:bird(odd).
user:grounded(pingu).
% Default rule blocked by an exception: proves no negative by itself
user:flies(X) :- user:bird(X), \+ user:grounded(X).
user:known_false(bird(rex)).
user:known_false(bird(odd)).          % contradicts bird(odd)
user:known_false(bird(odd2)).         % ctx_a's bird/1 is a different KB
user:known_false(dragon(smaug)).      % dragon/1 is never defined

% An imported meta-predicate (run_mod:run_goal/1) used from ctx_b, calling
% a fact defined only in ctx_b
:- run_mod:dynamic(placeholder/0).
:- run_mod:meta_predicate(run_goal(0)).
run_mod:run_goal(G) :- call(G).
:- run_mod:export(run_mod:run_goal/1).
:- ctx_b:import(run_mod:run_goal/1).
:- ctx_b:dynamic(local_fact/0).
ctx_b:local_fact.
user:broken :- X is foo + 1, X > 0.   % raises a type error

% A defined rule that calls a missing predicate with the same name/arity
% in a module that doesn't inherit from user: a broken rule, not "unknown"
:- ghost_mod:dynamic(placeholder/0).
:- set_module(ghost_mod:base(system)).
user:ghost(X) :- ghost_mod:ghost(X).

% Two contexts: ctx_a says bird(odd2); user says known_false(bird(odd2))
% and known_false(dragon(smaug)) for a predicate it never defines.
:- ctx_a:dynamic(bird/1).
ctx_a:bird(odd2).

:- begin_tests(maybe_evidence).

test(positive) :-
    maybe(bird(tweety), V), assertion(V == just(true)),
    maybe_evidence(bird(tweety), E), assertion(E == positive).

test(negative) :-
    maybe(bird(rex), V), assertion(V == just(false)),
    maybe_evidence(bird(rex), E), assertion(E == negative).

test(absent_is_unknown_not_false) :-
    maybe(bird(nemo), V), assertion(V == nothing),
    maybe_evidence(bird(nemo), E), assertion(E == none).

test(undefined_predicate_is_unknown) :-
    maybe(unicorn(sparkle), V), assertion(V == nothing).

test(contradiction_is_reported, [throws(error(maybe_conflict(_), _))]) :-
    maybe(bird(odd), _).

test(contradiction_evidence) :-
    maybe_evidence(bird(odd), E), assertion(E == conflict).

test(exception_blocks_default_without_negative) :-
    maybe(flies(tweety), T), assertion(T == just(true)),
    maybe(flies(pingu), P), assertion(P == nothing).

test(errors_propagate, [throws(error(type_error(_, _), _))]) :-
    maybe(broken, _).

test(one_answer) :-
    findall(V, maybe(bird(nemo), V), Vs), assertion(Vs == [nothing]).

test(possibly_true_and_false) :-
    assertion(maybe_true(bird(nemo))),
    assertion(maybe_false(bird(nemo))),
    assertion(\+ maybe_true(bird(rex))),
    assertion(\+ maybe_false(bird(tweety))).

test(expression_uses_open_world) :-
    evaluate_expr_kb_maybe(bird(nemo) & bird(tweety), A), assertion(A == nothing),
    evaluate_expr_kb_maybe(bird(rex) & bird(nemo), B), assertion(B == just(false)),
    evaluate_expr_kb_maybe(bird(nemo) v bird(tweety), C), assertion(C == just(true)),
    evaluate_expr_kb_maybe(~ bird(rex), D), assertion(D == just(true)).

test(missing_predicate_inside_rule_raises,
     [throws(error(existence_error(procedure, ghost_mod:ghost/1), _))]) :-
    maybe(ghost(1), _).

test(contexts_do_not_conflict) :-
    maybe(ctx_a:bird(odd2), A), assertion(A == just(true)),
    maybe(user:bird(odd2), U), assertion(U == just(false)).

test(context_ignores_inherited_negatives) :-
    maybe(ctx_a:bird(rex), V), assertion(V == nothing).

test(negative_without_positive_predicate) :-
    maybe(dragon(smaug), V), assertion(V == just(false)).

test(expression_in_caller_context) :-
    ctx_a:evaluate_expr_kb_maybe(bird(odd2) & ~ bird(nemo), V),
    assertion(V == nothing),
    ctx_a:evaluate_expr_kb_maybe(bird(odd2), W),
    assertion(W == just(true)).

test(imported_meta_predicate_uses_caller_context) :-
    maybe(ctx_b:run_goal(local_fact), V), assertion(V == just(true)).

:- end_tests(maybe_evidence).
