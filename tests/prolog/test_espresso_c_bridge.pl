% test_espresso_c_bridge.pl - Espresso C bridge
% (core/prolog/algorithms/espresso_pla.pl, core/bridges/espresso_c_bridge.sh,
%  and espresso_prolog.pl's c_bridge implementation)
%
% Run from the repository root (needs the espresso program on PATH, or
% ESPRESSO=/path/to/espresso):
%   swipl -g run_tests -t halt tests/prolog/test_espresso_c_bridge.pl
%
% Every expression over 2 variables (all 16 functions) and a fixed set of
% random expressions over 4 variables go through the C bridge; the result
% must have the input's truth table and be a sum of products.

:- encoding(utf8).

:- use_module('../../core/prolog/boolean_operators').
:- use_module('../../core/prolog/algorithms/espresso_pla').
:- use_module('../../core/prolog/algorithms/espresso_prolog').
:- use_module(library(plunit)).
:- use_module(library(apply)).
:- use_module(library(lists)).
:- use_module(library(random)).

% ---------------------------------------------------------------------
% Helpers
% ---------------------------------------------------------------------

same_truth_table(A, B) :-
    expr_variables(A & B, Vars),
    forall(env(Vars, Env),
           ( eval_expr(A, Env, VA), eval_expr(B, Env, VB), VA == VB )).

env([], []).
env([V|Vs], [V-B|E]) :- member(B, [false, true]), env(Vs, E).

% Sum of products: an OR of ANDs of literals, or a constant
sop(true) :- !.
sop(false) :- !.
sop(X v Y) :- !, product(X), sop(Y).
sop(X) :- product(X).

product(X & Y) :- !, literal(X), product(Y).
product(X) :- literal(X).

literal(~X) :- !, atom(X), X \== true, X \== false.
literal(X) :- atom(X), X \== true, X \== false.

% Every Boolean function of a and b, written as its minterm sum
two_var_function(Mask, Expr) :-
    between(0, 15, Mask),
    findall(T, ( nth0(I, [~a & ~b, ~a & b, a & ~b, a & b], T),
                 Mask /\ (1 << I) =\= 0 ),
            Ts),
    (   Ts == [] -> Expr = false
    ;   foldl([T, Acc, Acc v T]>>true, Ts, false, Expr)
    ).

random_expr(_, 0, Var) :- !, random_member(Var, [a, b, c, d]).
random_expr(Names, D, E) :-
    D1 is D - 1,
    random_member(Op, [and, or, not, impl, iff, leaf]),
    (   Op == leaf -> random_member(E, [a, b, c, d, true, false])
    ;   Op == not  -> random_expr(Names, D1, X), E = ~X
    ;   random_expr(Names, D1, X), random_expr(Names, D1, Y),
        op_term(Op, X, Y, E)
    ).

op_term(and, X, Y, X & Y).
op_term(or, X, Y, X v Y).
op_term(impl, X, Y, X ==> Y).
op_term(iff, X, Y, X <=> Y).

check(Expr) :-
    espresso_minimize(Expr, R),
    (   same_truth_table(Expr, R)
    ->  true
    ;   format(user_error, "~nwrong: ~q => ~q~n", [Expr, R]), fail
    ),
    (   sop(R)
    ->  true
    ;   format(user_error, "~nnot a sum of products: ~q => ~q~n", [Expr, R]), fail
    ).

% ---------------------------------------------------------------------
% Tests that need no espresso
% ---------------------------------------------------------------------

:- begin_tests(espresso_pla).

test(variables) :-
    expr_variables((b & ~a) v (true ==> 'Has Wings'), Vs),
    Vs == ['Has Wings', a, b].

test(pla_text) :-
    expr_to_pla(a & ~b, [a, b], T),
    split_string(T, "\n", "", Lines),
    memberchk(".i 2", Lines),
    memberchk(".ilb a b", Lines),
    memberchk("10 1", Lines),
    \+ memberchk("11 1", Lines).

test(pla_labels_for_awkward_names) :-
    expr_to_pla('Has Wings' & x, ['Has Wings', x], T),
    once(sub_string(T, _, _, _, ".ilb x1 x\n")).

test(read_cover) :-
    pla_to_expr(".i 3\n.o 1\n.p 2\n1-0 1\n-1- 1\n.e\n", [a, b, c], E),
    E == (a & ~c) v b.

test(read_cover_without_space) :-
    pla_to_expr(".i 2\n.o 1\n1-1\n.e\n", [a, b], E),
    E == a.

test(read_empty_and_full_cover) :-
    pla_to_expr(".i 2\n.o 1\n.p 0\n.e\n", [a, b], F), F == false,
    pla_to_expr(".i 2\n.o 1\n--1\n.e\n", [a, b], T), T == true.

test(reject_bad_covers, [forall(bad_cover_text(Text))]) :-
    catch(pla_to_expr(Text, [a, b], E), error(domain_error(espresso_cover, _), _), E = rejected),
    E == rejected.

bad_cover_text("").
bad_cover_text(".i 2\n.o 1\n.p 1\n1- 1\n").            % cut off before .e
bad_cover_text(".i 2\n.o 1\n.p 2\n1- 1\n.e\n").        % .p says 2, one cube
bad_cover_text(".i 3\n.o 1\n1-- 1\n.e\n").              % wrong width
bad_cover_text(".i 2\n.o 1\n1- 1\n-1x 1\n.e\n").       % bad character
bad_cover_text(".i 2\n.o 1\n1- 0\n.e\n").               % output 0
bad_cover_text(".i 2\n.o 2\n1- 11\n.e\n").              % two outputs
bad_cover_text("1- 1\n.i 2\n.o 1\n.e\n").               % cube before .i
bad_cover_text(".o 1\n.e\n").                            % no .i
bad_cover_text(".i 2\n.o 1\n.mv 2 0\n.e\n").            % unknown directive
bad_cover_text("espresso: some error\n").
bad_cover_text(".i 2\n.o 1\n.phase 0\n1- 1\n.e\n").       % cubes would be the OFF-set
bad_cover_text(".i 2\n.o 1\n.pair 1 (a b)\n1- 1\n.e\n").
bad_cover_text(".i 2\n.o 1\n.symbolic a b ;\n1- 1\n.e\n").
bad_cover_text(".i 2\n.o 1\n.type fr\n1- 1\n.e\n").        % ON- and OFF-set rows
bad_cover_text(".i 2\n.o 1\n1- 1\n.e extra\n").
bad_cover_text(".i 2\n.o 1\n1- 1\n.e\n-1 1\n").            % cube after the end
bad_cover_text(".i 2 3\n.o 1\n1- 1\n.e\n").

test(accepted_cover_forms) :-
    pla_to_expr(".i 2\n.o 1\n.ilb a b\n.ob f\n.type fd\n.p 1\n1- 1\n.end\n# done\n\n", [a, b], E1),
    E1 == a,
    pla_to_expr("# comment\n.i 2\n.o 1\n.type f\n-0 1\n.e\n", [a, b], E2),
    E2 == ~b.

test(constants_skip_espresso) :-
    % no variables, an empty ON-set and a full ON-set never reach espresso
    setup_call_cleanup(setenv('ESPRESSO', '/nonexistent/espresso'),
        ( espresso_minimize(true & ~false, R1), R1 == true,
          espresso_minimize(a & ~a, R2), R2 == false,
          espresso_minimize(a v ~a, R3), R3 == true ),
        unsetenv('ESPRESSO')).

test(missing_espresso_is_an_error,
     [error(existence_error(program, espresso))]) :-
    setup_call_cleanup(setenv('ESPRESSO', '/nonexistent/espresso'),
        espresso_minimize(a & b v c, _),
        unsetenv('ESPRESSO')).

test(too_many_variables, [error(domain_error(at_most_variables(2), _))]) :-
    espresso_minimize(a & b & c, _, [max_vars(2)]).

test(not_an_expression, [error(domain_error(boolean_expression, foo(a)))]) :-
    espresso_minimize(a & foo(a), _).

test(default_script_exists) :-
    espresso_c_bridge(Script),
    exists_file(Script).

:- end_tests(espresso_pla).

% ---------------------------------------------------------------------
% Tests that run espresso
% ---------------------------------------------------------------------

:- begin_tests(espresso_c_bridge, [condition(espresso_available)]).

test(known_results) :-
    espresso_minimize((a & b) v (a & ~b), R1), R1 == a,
    espresso_minimize((a ==> b) & (b ==> c) & a, R2), R2 == a & b & c,
    espresso_minimize('Has Wings' & x v 'Has Wings' & ~x, R3), R3 == 'Has Wings'.

test(all_two_variable_functions) :-
    forall(two_var_function(_, E), check(E)).

test(random_four_variable_expressions) :-
    numlist(1, 80, Ns),
    set_random(seed(20261219)),
    maplist([_, E]>>random_expr(_, 4, E), Ns, Es),
    forall(member(E, Es), check(E)).

test(unicode_operators) :-
    espresso_minimize('∨'('∧'(a, b), '∧'(a, '¬'(b))), R), R == a.

test(c_bridge_through_minimize) :-
    setup_call_cleanup(set_espresso_implementation(c_bridge),
        minimize((a & b & c) v (a & b & ~c) v (a & ~b), R),
        set_espresso_implementation(prolog)),
    R == a.

test(bad_script_reports_error, [error(existence_error(file, '/nonexistent/bridge.sh'))]) :-
    espresso_c_bridge(Old),
    setup_call_cleanup(set_espresso_c_bridge('/nonexistent/bridge.sh'),
        espresso_minimize(a & b v c, _),
        set_espresso_c_bridge(Old)).

% Fake bridges: scripts that stand in for espresso_c_bridge.sh

with_fake_bridge(Body, Goal) :-
    tmp_file_stream(text, Script, S),
    format(S, "#!/usr/bin/env bash~n~w~n", [Body]),
    close(S),
    espresso_c_bridge(Old),
    setup_call_cleanup(set_espresso_c_bridge(Script),
        Goal,
        ( set_espresso_c_bridge(Old), delete_file(Script) )).

test(fake_bridge_empty_output, [error(domain_error(espresso_cover, _))]) :-
    with_fake_bridge("exit 0", espresso_minimize(a & b v c, _)).

test(fake_bridge_truncated_output, [error(domain_error(espresso_cover, _))]) :-
    with_fake_bridge("printf '.i 3\\n.o 1\\n.p 2\\n11- 1\\n'",
                     espresso_minimize(a & b v c, _)).

test(fake_bridge_failure_reports_stderr,
     [error(process_error(_, exit(3)), context(_, Msg))]) :-
    with_fake_bridge("echo 'bridge broke' >&2; exit 3",
                     espresso_minimize(a & b v c, _)),
    Msg == "bridge broke".

test(fake_bridge_noisy_stderr) :-
    % 1 MB on stderr before any stdout: must not block
    with_fake_bridge("head -c 1000000 /dev/zero | tr '\\0' x >&2; exec espresso \"$2\"",
                     espresso_minimize((a & b) v (a & ~b) v c, R)),
    same_truth_table(R, a v c).

:- end_tests(espresso_c_bridge).
