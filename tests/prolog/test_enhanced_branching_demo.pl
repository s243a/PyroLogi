% test_enhanced_branching_demo.pl - the standalone enhanced-branching demo
% (core/prolog/prototyped_code/enhanced_branching_demo.pl)
%
% Run from the repository root:
%   swipl -g run_tests -t halt tests/prolog/test_enhanced_branching_demo.pl
%
% Every rewrite the demo proposes must keep the expression's truth table.
% init.pl (the normal entry point) is loaded first, to check that the demo
% and plunit can be loaded together.

:- encoding(utf8).

:- use_module(library(plunit)).
:- use_module(library(process)).
:- ensure_loaded('../../init.pl').
:- use_module(library(random), [random_member/2, set_random/1]).  % not maybe/2
:- use_module('../../core/prolog/prototyped_code/enhanced_branching_demo').

% Reference: same truth table over every atom in either expression.
ref_eval(V, Env, B) :- atom(V), !, memberchk(V-B, Env).
ref_eval(~X, Env, B) :- !, ref_eval(X, Env, BX), ( BX == true -> B = false ; B = true ).
ref_eval(X & Y, Env, B) :- !, ref_eval(X, Env, BX), ref_eval(Y, Env, BY),
    ( BX == true, BY == true -> B = true ; B = false ).
ref_eval(X v Y, Env, B) :- !, ref_eval(X, Env, BX), ref_eval(Y, Env, BY),
    ( (BX == true ; BY == true) -> B = true ; B = false ).

atoms_of(E, As) :- findall(A, ( sub_term(A, E), atom(A) ), L), sort(L, As).

ref_equivalent(X, Y) :-
    atoms_of(X-Y, As),
    forall(( maplist([A, A-V]>>member(V, [true, false]), As, Env) ),
           ( ref_eval(X, Env, R), ref_eval(Y, Env, R) )).

rand_expr(0, E) :- !, random_member(E, [a, b, c, d, ~a, ~b, ~c]).
rand_expr(D, E) :-
    D1 is D - 1,
    random_member(Op, [leaf, and, or, or]),
    (   Op == leaf -> rand_expr(0, E)
    ;   rand_expr(D1, X), rand_expr(D1, Y),
        ( Op == and -> E = (X & Y) ; E = (X v Y) )
    ).

:- begin_tests(enhanced_branching_demo).

test(plunit_keeps_run_tests) :-
    predicate_property(user:run_tests, imported_from(plunit)).

% Loaded on its own in a fresh process, the demo leaves user's operator
% table alone (its ~, & and v are module-local).
test(operators_stay_in_module, Status == exit(0)) :-
    module_property(enhanced_branching_demo, file(File)),
    format(atom(Load), 'use_module(~q)', [File]),
    process_create(path(swipl),
                   ['-q', '-g', Load, '-g',
                    '( current_op(_, _, user:v) -> halt(1) ; halt(0) )'],
                   [process(Pid)]),
    process_wait(Pid, Status).

% The demo's own five cases: the expected answer, and equivalent to the input.
test(demo_cases, Misses == []) :-
    findall(N-Result,
            ( demo_test_case(N, Input, Expected, _),
              demo_enhanced_branching(Input, Result),
              \+ ( Result == Expected, ref_equivalent(Input, Result) ) ),
            Misses).

% 500 random sum-of-products style expressions over a..d: every branch the
% demo proposes is equivalent to its input.
test(branches_keep_truth_table, Wrong == []) :-
    set_random(seed(20261219)),
    findall(E-B,
            ( between(1, 500, _),
              rand_expr(3, E),
              demo_get_all_simplifications(E, Bs),
              member(B, Bs),
              \+ ref_equivalent(E, B) ),
            Wrong).

:- end_tests(enhanced_branching_demo).
