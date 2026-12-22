% test_quantifiers_open_world.pl - forall_kb_maybe/4 and exists_kb_maybe/4
% (core/prolog/maybe.pl)
%
% Run from the repository root:
%   swipl -g run_tests -t halt tests/prolog/test_quantifiers_open_world.pl
%
% Each member's evidence (maybe_evidence/2) is set up directly: positive is
% a fact, negative is a known_false/1 fact, none is neither. The reference
% reads positive as true, negative as false and none as unknown, then folds
% with Kleene (K3) min/max, false < unknown < true: forall over no members
% is true and exists over none is false. A member with both kinds of
% evidence is a conflict and must raise, whatever the other members say.

:- encoding(utf8).

:- use_module('../../core/prolog/boolean_operators').
:- use_module('../../core/prolog/maybe').
% For comparing with the closed-world forall_kb/4 and exists_kb/4
:- ensure_loaded('../../core/prolog/integration.pl').
:- use_module(library(plunit)).
:- use_module(library(yall)).
:- use_module(library(apply)).
:- use_module(library(lists)).

:- dynamic qo_p/1, qo_q/1.
:- dynamic user:known_false/1.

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

% Evidence kind -> reference value
kind_value(pos, true).
kind_value(neg_def, false).
kind_value(neg_undef, false).
kind_value(none_def, unknown).
kind_value(none_undef, unknown).

% ---------------------------------------------------------------------
% Atom members
%   pos        - a fact
%   neg_def    - defined, no true clause, and known_false/1 says so
%   neg_undef  - never defined, and known_false/1 says it's false
%   none_def   - defined, no true clause, no known_false/1: closed-world
%                false, open-world unknown
%   none_undef - never defined, no known_false/1
%   conflict   - a fact and a known_false/1 fact
% ---------------------------------------------------------------------

qo_member_name(I, M) :- atom_concat(qo_m_, I, M).

member_names(Kinds, Members) :-
    length(Kinds, N),
    findall(M, ( between(1, N, I), qo_member_name(I, M) ), Members).

setup_atoms(Kinds, Members) :-
    member_names(Kinds, Members),
    maplist(setup_atom, Members, Kinds).

setup_atom(M, Kind) :-
    clear_atom(M),
    atom_def(Kind, M),
    atom_neg(Kind, M).

atom_def(pos, M) :- !, assertz(user:M).
atom_def(conflict, M) :- !, assertz(user:M).
atom_def(neg_def, M) :- !, assertz((user:M :- fail)).
atom_def(none_def, M) :- !, assertz((user:M :- fail)).
atom_def(_, _).

atom_neg(neg_def, M) :- !, assertz(user:known_false(M)).
atom_neg(neg_undef, M) :- !, assertz(user:known_false(M)).
atom_neg(conflict, M) :- !, assertz(user:known_false(M)).
atom_neg(_, _).

clear_atom(M) :-
    catch(abolish(user:M/0), _, true),
    retractall(user:known_false(M)).

cleanup_atoms(Members) :-
    maplist(clear_atom, Members).

run_quant(forall, X, Members, Expr, R) :-
    forall_kb_maybe(X, {Members}/[E]>>member(E, Members), Expr, R).
run_quant(exists, X, Members, Expr, R) :-
    exists_kb_maybe(X, {Members}/[E]>>member(E, Members), Expr, R).

% outcome(+Goal, ?R, -Got): Got is the K3 answer, or error(E) or failed
outcome(Goal, R, Got) :-
    (   catch(Goal, E, (R = error(E)))
    ->  true
    ;   R = failed
    ),
    ( maybe_k3(R, Got) -> true ; Got = R ).

quant_atoms(Q, Sign, Kinds, Got) :-
    setup_atoms(Kinds, Members),
    (   Sign == pos -> Expr = X ; Expr = ~X ),
    call_cleanup(outcome(run_quant(Q, X, Members, Expr, R), R, Got),
                 cleanup_atoms(Members)).

expect_atoms(Q, Sign, Kinds, Want) :-
    maplist(kind_value, Kinds, Vals),
    (   Sign == pos -> MVals = Vals ; maplist(k3_not, Vals, MVals) ),
    k3_quant(Q, MVals, Want).

% ---------------------------------------------------------------------
% Compound members over qo_p/1 and qo_q/1, each pos, neg or none
% ---------------------------------------------------------------------

body_expr(implies, X, (qo_p(X) ==> qo_q(X))).
body_expr(and, X, (qo_p(X) & qo_q(X))).
body_expr(or_not, X, (qo_p(X) v ~qo_q(X))).

body_value(implies, P, Q, V) :- k3_not(P, NP), k3_max(NP, Q, V).
body_value(and, P, Q, V) :- k3_min(P, Q, V).
body_value(or_not, P, Q, V) :- k3_not(Q, NQ), k3_max(P, NQ, V).

ev_value(pos, true).
ev_value(neg, false).
ev_value(none, unknown).

clear_pq :-
    retractall(qo_p(_)), retractall(qo_q(_)),
    retractall(user:known_false(qo_p(_))),
    retractall(user:known_false(qo_q(_))).

setup_ev(_, _, none) :- !.
setup_ev(Name, M, pos) :- !, G =.. [Name, M], assertz(user:G).
setup_ev(Name, M, neg) :- G =.. [Name, M], assertz(user:known_false(G)).

quant_compound(Q, Body, PKinds, QKinds, Got, Want) :-
    member_names(PKinds, Members),
    clear_pq,
    forall(nth1(I, Members, M),
           ( nth1(I, PKinds, PK), nth1(I, QKinds, QK),
             setup_ev(qo_p, M, PK), setup_ev(qo_q, M, QK) )),
    body_expr(Body, X, Expr),
    call_cleanup(outcome(run_quant(Q, X, Members, Expr, R), R, Got),
                 clear_pq),
    maplist(ev_value, PKinds, PVals),
    maplist(ev_value, QKinds, QVals),
    maplist({Body}/[PV, QV, V]>>body_value(Body, PV, QV, V),
            PVals, QVals, Vs),
    k3_quant(Q, Vs, Want).

seqs(N, Vals, Seq) :- length(Seq, N), maplist({Vals}/[V]>>member(V, Vals), Seq).

% A goal that raises a type error when proved
user:qo_broken(_) :- X is foo + 1, X > 0.

% A second context: qo_bird/1, its negatives and the domains qo_dom/1 and
% qo_dom2/1 exist only in ctx_qo. user says the opposite about even, so a
% leak from the wrong context would show as true or as a conflict.
:- ctx_qo:dynamic(qo_bird/1).
:- ctx_qo:dynamic(known_false/1).
ctx_qo:qo_bird(odd).
ctx_qo:known_false(qo_bird(even)).
ctx_qo:qo_dom(odd).
ctx_qo:qo_dom(even).
ctx_qo:qo_dom2(even).
ctx_qo:qo_dom2(third).
user:qo_bird(even).

% A domain that counts how often it is called
qo_counted(X) :- flag(qo_domain_calls, N, N + 1), member(X, [a, b, c]).

:- begin_tests(quantifiers_open_world).

test(forall_all_positive, Got == true) :-
    quant_atoms(forall, pos, [pos, pos, pos], Got).

test(exists_all_negative, Got == false) :-
    quant_atoms(exists, pos, [neg_def, neg_undef, neg_def], Got).

test(forall_no_evidence_is_unknown, Got == unknown) :-
    quant_atoms(forall, pos, [pos, none_def, pos], Got).

test(exists_no_evidence_is_unknown, Got == unknown) :-
    quant_atoms(exists, pos, [neg_def, none_undef], Got).

test(forall_negative_beats_unknown, Got == false) :-
    quant_atoms(forall, pos, [none_def, neg_def, none_undef], Got).

test(exists_positive_beats_unknown, Got == true) :-
    quant_atoms(exists, pos, [none_undef, pos, neg_def], Got).

test(negated_body, Got == true) :-
    quant_atoms(forall, neg, [neg_def, neg_undef], Got).

test(forall_empty, Got == true) :-
    quant_atoms(forall, pos, [], Got).

test(exists_empty, Got == false) :-
    quant_atoms(exists, pos, [], Got).

% The difference from the closed-world quantifiers: a defined goal with no
% true clause is false there and unknown here, unless known_false/1 says so.
test(open_world_differs_from_closed_world) :-
    setup_atoms([pos, none_def], Ms),
    call_cleanup(
        ( forall_kb(X, {Ms}/[E]>>member(E, Ms), X, Closed),
          forall_kb_maybe(X, {Ms}/[E]>>member(E, Ms), X, Open) ),
        cleanup_atoms(Ms)),
    assertion(Closed == just(false)),
    assertion(Open == nothing).

test(compound_open_world_differs_from_closed_world) :-
    clear_pq,
    assertz(user:qo_p(m1)),
    call_cleanup(
        ( forall_kb(X, [E]>>member(E, [m1]), qo_p(X) ==> qo_q(X), Closed),
          forall_kb_maybe(X, [E]>>member(E, [m1]), qo_p(X) ==> qo_q(X), Open) ),
        clear_pq),
    assertion(Closed == just(false)),
    assertion(Open == nothing).

% The answer is computed before it meets a bound Result.
test(forall_empty_not_nothing, fail) :-
    forall_kb_maybe(X, [_]>>fail, X, nothing).

test(exists_empty_not_nothing, fail) :-
    exists_kb_maybe(X, [_]>>fail, X, nothing).

test(bound_result_checked) :-
    setup_atoms([pos, none_def], Ms),
    call_cleanup(
        ( forall_kb_maybe(X, {Ms}/[E]>>member(E, Ms), X, nothing),
          \+ forall_kb_maybe(X, {Ms}/[E]>>member(E, Ms), X, just(true)),
          \+ forall_kb_maybe(X, {Ms}/[E]>>member(E, Ms), X, just(false)),
          exists_kb_maybe(X, {Ms}/[E]>>member(E, Ms), X, just(true)),
          \+ exists_kb_maybe(X, {Ms}/[E]>>member(E, Ms), X, nothing) ),
        cleanup_atoms(Ms)).

test(one_answer) :-
    setup_atoms([pos, none_undef], Ms),
    call_cleanup(
        findall(R, forall_kb_maybe(X, {Ms}/[E]>>member(E, Ms), X, R), Rs),
        cleanup_atoms(Ms)),
    assertion(Rs == [nothing]).

% Errors are never hidden by a member that decides the answer.
test(forall_conflict_not_hidden, error(maybe_conflict(_), _)) :-
    setup_atoms([neg_def, conflict], Ms),
    call_cleanup(forall_kb_maybe(X, {Ms}/[E]>>member(E, Ms), X, _),
                 cleanup_atoms(Ms)).

test(exists_conflict_not_hidden, error(maybe_conflict(_), _)) :-
    setup_atoms([pos, conflict], Ms),
    call_cleanup(exists_kb_maybe(X, {Ms}/[E]>>member(E, Ms), X, _),
                 cleanup_atoms(Ms)).

test(forall_malformed_member_not_hidden,
     error(domain_error(kb_expression, 1))) :-
    setup_atoms([neg_def], [M]),
    call_cleanup(forall_kb_maybe(X, {M}/[E]>>member(E, [1, M]), X, _),
                 cleanup_atoms([M])).

test(exists_malformed_member_not_hidden,
     error(domain_error(kb_expression, 1))) :-
    setup_atoms([pos], [M]),
    call_cleanup(exists_kb_maybe(X, {M}/[E]>>member(E, [M, 1]), X, _),
                 cleanup_atoms([M])).

test(evaluator_errors_pass_through, error(type_error(_, _), _)) :-
    setup_atoms([neg_def], [M]),
    call_cleanup(forall_kb_maybe(X, {M}/[E]>>member(E, [M, z]),
                                 X & qo_broken(X), _),
                 cleanup_atoms([M])).

% maybe/2 answers ground queries only.
test(nonground_member_raises, error(instantiation_error)) :-
    forall_kb_maybe(X, [E]>>member(E, [a, _]), qo_p(X), _).

test(other_free_variable_raises, error(instantiation_error)) :-
    exists_kb_maybe(_X, [E]>>member(E, [a]), qo_p(_Y), _).

test(bound_variable_raises, error(uninstantiation_error(a))) :-
    forall_kb_maybe(a, [E]>>member(E, [a]), qo_p(a), _).

% The quantified variable is substituted, never bound.
test(variable_left_unbound) :-
    Expr = qo_p(X),
    forall_kb_maybe(X, [E]>>member(E, [a, b]), Expr, _),
    var(X).

test(domain_called_once) :-
    flag(qo_domain_calls, _, 0),
    exists_kb_maybe(X, qo_counted, qo_p(X), R),
    flag(qo_domain_calls, N, N),
    assertion(N == 1),
    assertion(R == nothing).

% Domain and Expr are read in the caller's module.
test(caller_context) :-
    ctx_qo:exists_kb_maybe(X, qo_dom, qo_bird(X), E),
    ctx_qo:forall_kb_maybe(X, qo_dom, qo_bird(X), F),
    ctx_qo:exists_kb_maybe(X, qo_dom2, qo_bird(X), U),
    assertion(E == just(true)),
    assertion(F == just(false)),
    assertion(U == nothing).

test(qualified_expr_context) :-
    forall_kb_maybe(X, [Y]>>member(Y, [odd]), ctx_qo:qo_bird(X), R),
    forall_kb_maybe(X, [Y]>>member(Y, [odd, even]), ctx_qo:qo_bird(X), F),
    forall_kb_maybe(X, [Y]>>member(Y, [even]), qo_bird(X), T),
    assertion(R == just(true)),
    assertion(F == just(false)),
    assertion(T == just(true)).

% A compound formula can be false without a known_false/1 fact.
test(compound_false_through_k3) :-
    forall_kb_maybe(X, [Y]>>member(Y, [even]), ~qo_bird(X), R),
    assertion(R == just(false)).

% Cyclic terms are refused rather than walked forever.
test(cyclic_body_refused, error(domain_error(acyclic_term, _))) :-
    Body = (qo_p(X) & Body),
    forall_kb_maybe(X, [Y]>>member(Y, [a]), Body, _).

test(cyclic_member_refused, error(domain_error(acyclic_term, _))) :-
    exists_kb_maybe(X, [Y]>>(Y = f(Y)), qo_p(X), _).

test(cyclic_body_empty_domain) :-
    Body = (qo_p(X) & Body),
    forall_kb_maybe(X, [_]>>fail, Body, F),
    exists_kb_maybe(X, [_]>>fail, Body, E),
    assertion(F == just(true)),
    assertion(E == just(false)).

% Exhaustive: 0 to 4 atom members over the five evidence kinds, X and ~X.
test(atoms_match_k3, Misses == []) :-
    findall(miss(Q, S, Kinds, Got, Want),
            ( between(0, 4, N),
              seqs(N, [pos, neg_def, neg_undef, none_def, none_undef], Kinds),
              member(Q, [forall, exists]),
              member(S, [pos, neg]),
              quant_atoms(Q, S, Kinds, Got),
              expect_atoms(Q, S, Kinds, Want),
              Got \== Want ),
            Misses).

% Exhaustive: 0 to 3 members, qo_p and qo_q each pos/neg/none, three bodies.
test(compound_match_k3, Misses == []) :-
    findall(miss(Q, B, PKinds-QKinds, Got, Want),
            ( between(0, 3, N),
              seqs(N, [pos, neg, none], PKinds),
              seqs(N, [pos, neg, none], QKinds),
              member(Q, [forall, exists]),
              member(B, [implies, and, or_not]),
              quant_compound(Q, B, PKinds, QKinds, Got, Want),
              Got \== Want ),
            Misses).

% Any conflicting member raises, wherever it is and whatever the rest say.
test(conflict_always_raises, Escaped == []) :-
    findall(Q-Kinds-Got,
            ( between(1, 3, N),
              seqs(N, [pos, neg_def, none_def, conflict], Kinds),
              memberchk(conflict, Kinds),
              member(Q, [forall, exists]),
              quant_atoms(Q, pos, Kinds, Got),
              Got \= error(error(maybe_conflict(_), _)) ),
            Escaped).

:- end_tests(quantifiers_open_world).
