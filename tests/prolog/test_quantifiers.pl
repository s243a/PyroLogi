% test_quantifiers.pl - forall_kb/4 and exists_kb/4 (core/prolog/integration.pl)
%
% Run from the repository root:
%   swipl -g run_tests -t halt tests/prolog/test_quantifiers.pl
%
% Each quantifier is checked against a Kleene (K3) reference: forall is the
% minimum of its members' values and exists is the maximum, with
% false < unknown < true, forall over no members true and exists over no
% members false. The exhaustive cases are the ones the Dec 2026 parity
% check ran against UnifyWeaver's K3 circuit quantifiers.

:- encoding(utf8).

:- use_module('../../core/prolog/boolean_operators').
:- ensure_loaded('../../core/prolog/integration.pl').
:- use_module(library(plunit)).
:- use_module(library(yall)).
:- use_module(library(apply)).
:- use_module(library(lists)).

% No multi_subst/3 shim: integration.pl supplies its own substitution, so
% this file loads the quantifiers exactly as a user would.
% Lambdas below name their outside variables with {...}/: library(yall)
% compiles a lambda without them and drops those variables.

:- dynamic qt_p/1, qt_q/1.

% ---------------------------------------------------------------------
% K3 reference
% ---------------------------------------------------------------------

k3_rank(false, 0).
k3_rank(unknown, 1).
k3_rank(true, 2).

k3_not(true, false).
k3_not(false, true).
k3_not(unknown, unknown).

k3_min(A, B, C) :- k3_rank(A, RA), k3_rank(B, RB), ( RA =< RB -> C = A ; C = B ).
k3_max(A, B, C) :- k3_rank(A, RA), k3_rank(B, RB), ( RA >= RB -> C = A ; C = B ).

k3_quant(forall, Vs, R) :- foldl(k3_min, Vs, true, R).
k3_quant(exists, Vs, R) :- foldl(k3_max, Vs, false, R).

maybe_k3(just(true), true).
maybe_k3(just(false), false).
maybe_k3(nothing, unknown).

% ---------------------------------------------------------------------
% Members
% Atom members: true = a fact, false = defined with no true clause,
% unknown = undefined. evaluate_kb/2 reads exactly these three cases.
% ---------------------------------------------------------------------

qt_member_name(I, M) :- atom_concat(qt_m_, I, M).

setup_atoms(Vals, Members) :-
    member_names(Vals, Members),
    maplist(setup_atom, Members, Vals).

% One member name per value (numlist/3 fails for an empty range).
member_names(Vals, Members) :-
    length(Vals, N),
    findall(M, ( between(1, N, I), qt_member_name(I, M) ), Members).

setup_atom(M, V) :-
    catch(abolish(user:M/0), _, true),
    (   V == true -> assertz(user:M)
    ;   V == false -> assertz((user:M :- fail))
    ;   true
    ).

cleanup_atoms(Members) :-
    forall(member(M, Members), catch(abolish(user:M/0), _, true)).

run_quant(forall, X, Members, Expr, R) :-
    forall_kb(X, {Members}/[E]>>member(E, Members), Expr, R).
run_quant(exists, X, Members, Expr, R) :-
    exists_kb(X, {Members}/[E]>>member(E, Members), Expr, R).

% quant_atoms(+Q, +Sign, +Vals, -Got) : Got is the K3 answer, or the
% raw answer when it is not a maybe value (an error or a failure).
quant_atoms(Q, Sign, Vals, Got) :-
    setup_atoms(Vals, Members),
    (   Sign == pos -> Expr = X ; Expr = ~X ),
    (   catch(run_quant(Q, X, Members, Expr, R), E, (R = error(E)))
    ->  true
    ;   R = failed
    ),
    cleanup_atoms(Members),
    ( maybe_k3(R, Got) -> true ; Got = R ).

expect_atoms(Q, Sign, Vals, Want) :-
    (   Sign == pos -> MVals = Vals ; maplist(k3_not, Vals, MVals) ),
    k3_quant(Q, MVals, Want).

% Compound members over qt_p/1 and qt_q/1 (closed world: true or false).
body_expr(implies, X, (qt_p(X) ==> qt_q(X))).
body_expr(and, X, (qt_p(X) & qt_q(X))).
body_expr(or_not, X, (qt_p(X) v ~qt_q(X))).

body_value(implies, P, Q, V) :- k3_not(P, NP), k3_max(NP, Q, V).
body_value(and, P, Q, V) :- k3_min(P, Q, V).
body_value(or_not, P, Q, V) :- k3_not(Q, NQ), k3_max(P, NQ, V).

quant_compound(Q, Body, PVals, QVals, Got, Want) :-
    member_names(PVals, Members),
    retractall(qt_p(_)), retractall(qt_q(_)),
    forall(nth1(I, Members, M),
           ( nth1(I, PVals, PV), nth1(I, QVals, QV),
             ( PV == true -> assertz(qt_p(M)) ; true ),
             ( QV == true -> assertz(qt_q(M)) ; true ) )),
    body_expr(Body, X, Expr),
    (   catch(run_quant(Q, X, Members, Expr, R), E, (R = error(E)))
    ->  true
    ;   R = failed
    ),
    retractall(qt_p(_)), retractall(qt_q(_)),
    ( maybe_k3(R, Got) -> true ; Got = R ),
    maplist({Body}/[PV, QV, V]>>body_value(Body, PV, QV, V),
            PVals, QVals, Vs),
    k3_quant(Q, Vs, Want).

seqs(N, Vals, Seq) :- length(Seq, N), maplist({Vals}/[V]>>member(V, Vals), Seq).

:- begin_tests(quantifiers).

% The two cases that answered unknown before Dec 2026: the success branch
% checked each member but never bound the member's result.

test(forall_all_true, Got == true) :-
    quant_atoms(forall, pos, [true, true, true], Got).

test(exists_all_false, Got == false) :-
    quant_atoms(exists, pos, [false, false, false], Got).

test(forall_all_true_compound, Got == true) :-
    quant_compound(forall, implies, [true, true], [true, true], Got, _).

test(exists_all_false_compound, Got == false) :-
    quant_compound(exists, and, [true, false], [false, true], Got, _).

test(forall_one_false, Got == false) :-
    quant_atoms(forall, pos, [true, false, true], Got).

test(forall_one_unknown, Got == unknown) :-
    quant_atoms(forall, pos, [true, unknown, true], Got).

test(exists_one_true, Got == true) :-
    quant_atoms(exists, pos, [false, true, unknown], Got).

test(exists_one_unknown, Got == unknown) :-
    quant_atoms(exists, pos, [false, unknown, false], Got).

test(forall_empty, Got == true) :-
    quant_atoms(forall, pos, [], Got).

test(exists_empty, Got == false) :-
    quant_atoms(exists, pos, [], Got).

% The answer is computed before it meets a bound Result, so a wrong
% expected answer fails instead of being accepted unevaluated.

test(forall_empty_not_nothing, fail) :-
    forall_kb(X, [_]>>fail, X, nothing).

test(exists_empty_not_nothing, fail) :-
    exists_kb(X, [_]>>fail, X, nothing).

test(forall_bound_checked) :-
    setup_atoms([true, true], Ms),
    call_cleanup(
        ( forall_kb(X, {Ms}/[E]>>member(E, Ms), X, just(true)),
          \+ forall_kb(X, {Ms}/[E]>>member(E, Ms), X, nothing),
          \+ forall_kb(X, {Ms}/[E]>>member(E, Ms), X, just(false)) ),
        cleanup_atoms(Ms)).

test(exists_bound_checked) :-
    setup_atoms([false, false], Ms),
    call_cleanup(
        ( exists_kb(X, {Ms}/[E]>>member(E, Ms), X, just(false)),
          \+ exists_kb(X, {Ms}/[E]>>member(E, Ms), X, nothing),
          \+ exists_kb(X, {Ms}/[E]>>member(E, Ms), X, just(true)) ),
        cleanup_atoms(Ms)).

% A member the evaluator can't read is an error, even next to a member
% that would decide the answer on its own.
test(forall_malformed_member_not_hidden,
     error(domain_error(kb_expression, 1))) :-
    setup_atoms([false], [M]),
    call_cleanup(forall_kb(X, {M}/[E]>>member(E, [1, M]), X, _),
                 cleanup_atoms([M])).

test(exists_malformed_member_not_hidden,
     error(domain_error(kb_expression, 1))) :-
    setup_atoms([true], [M]),
    call_cleanup(exists_kb(X, {M}/[E]>>member(E, [M, 1]), X, _),
                 cleanup_atoms([M])).

% False next to unknown is still false (K3).
test(forall_false_beats_unknown, Got == false) :-
    quant_atoms(forall, pos, [unknown, false], Got).

% The quantified variable is substituted, never bound, so Expr is reusable.
test(variable_left_unbound) :-
    setup_atoms([true], Ms),
    Expr = X,
    call_cleanup(forall_kb(X, {Ms}/[E]>>member(E, Ms), Expr, _),
                 cleanup_atoms(Ms)),
    var(X).

% Exhaustive: 0 to 4 atom members over true/false/unknown, with X and ~X.
test(atoms_match_k3, Misses == []) :-
    findall(miss(Q, S, Vals, Got, Want),
            ( between(0, 4, N),
              seqs(N, [true, false, unknown], Vals),
              member(Q, [forall, exists]),
              member(S, [pos, neg]),
              quant_atoms(Q, S, Vals, Got),
              expect_atoms(Q, S, Vals, Want),
              Got \== Want ),
            Misses).

% Exhaustive: 0 to 3 members over true/false for qt_p and qt_q, three bodies.
test(compound_match_k3, Misses == []) :-
    findall(miss(Q, B, PVals-QVals, Got, Want),
            ( between(0, 3, N),
              seqs(N, [true, false], PVals),
              seqs(N, [true, false], QVals),
              member(Q, [forall, exists]),
              member(B, [implies, and, or_not]),
              quant_compound(Q, B, PVals, QVals, Got, Want),
              Got \== Want ),
            Misses).

:- end_tests(quantifiers).
