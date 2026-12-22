% maybe.pl - Maybe type implementation for uncertainty handling
% Author: Claude (updated for new operators)
% Date: May 14, 2025

% Enable UTF-8 encoding


:- encoding(utf8).

:- module(maybe, [
    % Export your maybe predicates
    maybe/2,
    maybe_evidence/2,
    maybe_true/1,
    maybe_false/1,
    % Export logical operations
    or_kb_maybe/3,
    not_kb_maybe/2,
    and_kb_maybe/3,
    % Export evaluation predicates
    evaluate_expr_kb_maybe/2,
    evaluate_symbolic_maybe/2,
    % Open-world quantifiers over a finite domain
    forall_kb_maybe/4,
    exists_kb_maybe/4,
    symbolic_evaluate_kb/2,
    evaluate_expr_kb_bridge/2
]).


:- use_module(library(apply), [foldl/4, maplist/3]).
:- use_module(library(error), [must_be/2, domain_error/2, instantiation_error/1]).
:- use_module('boolean_operators').

% Load boolean_logic.pl for operator definitions
:- use_module('boolean_logic').  % Now this is a proper module import

% ----------------------
% Maybe Type Implementation
% ----------------------
% Inspired by Haskell's Maybe type to handle uncertainty in logic
% maybe/1 represents a value that might be known
% just(X) - Value is known to be X
% nothing - Value is unknown

% Three-valued, open-world reading of a goal:
%   just(true)  - the goal is provable
%   just(false) - the knowledge base proves it false, by a known_false/1
%                 fact or rule for that goal
%   nothing     - neither: failing to prove a goal is not evidence that it
%                 is false (Prolog's closed-world \+ is not used here)
% If both are provable, maybe/2 raises error(maybe_conflict(Goal), _)
% rather than picking whichever proof ran first; maybe_evidence/2 reports
% it as `conflict` instead.
%
% Contexts: the knowledge base is the module that defines the goal's
% predicate, as seen from the caller (user for a plain query). Negative
% evidence is that module's own known_false/1; a known_false/1 that the
% module only inherits from another module is not used, so a negative in
% one context can't contradict a positive in another.
%
% Undefined predicates: if the goal's own (top-level) predicate has no
% definition at all, nothing is asserted about it, so there is no positive
% evidence; a known_false/1 visible to the caller can still prove it false. An error raised while proving a defined goal, including an
% undefined predicate called inside one of its rules, propagates unchanged.
%
% Defaults: an exception that blocks a default rule (knowledge_rep's
% exception/1) only stops the positive proof; it proves no negative unless
% a known_false/1 rule says so.
%
% This is a ground-query API. With unbound variables, the first positive
% binding decides the answer and can hide evidence about other bindings.

:- dynamic user:known_false/1.

:- meta_predicate
    maybe(0, -),
    maybe_evidence(0, -),
    maybe_true(0),
    maybe_false(0).

% maybe_evidence(:Goal, -Evidence) - positive, negative, none or conflict
maybe_evidence(MGoal, Evidence) :-
    strip_module(MGoal, Caller, Goal),
    (   predicate_property(Caller:Goal, defined)
    ->  predicate_property(Caller:Goal, implementation_module(KB)),
        % Prove through the caller, so an imported meta-predicate still
        % resolves its goal arguments in the caller's module
        ( once(Caller:Goal) -> Pos = yes ; Pos = no )
    ;   undefined_goal_kb(Caller, KB),
        Pos = no
    ),
    (   local_known_false(KB),
        once(KB:known_false(Goal))
    ->  Neg = yes
    ;   Neg = no
    ),
    evidence(Pos, Neg, Evidence).

% For a goal whose predicate is undefined, negatives come from the module
% the caller sees known_false/1 in (user for most callers)
undefined_goal_kb(Caller, KB) :-
    (   predicate_property(Caller:known_false(_), defined)
    ->  predicate_property(Caller:known_false(_), implementation_module(KB))
    ;   KB = Caller
    ).

% KB defines known_false/1 itself (not only by inheriting it)
local_known_false(KB) :-
    predicate_property(KB:known_false(_), defined),
    predicate_property(KB:known_false(_), implementation_module(KB)).

evidence(yes, no,  positive) :- !.
evidence(no,  yes, negative) :- !.
evidence(no,  no,  none) :- !.
evidence(yes, yes, conflict).

% maybe/2 - Returns the maybe state of a goal
maybe(Goal, Value) :-
    maybe_evidence(Goal, Evidence),
    evidence_value(Evidence, Goal, Value).

evidence_value(positive, _, just(true)).
evidence_value(negative, _, just(false)).
evidence_value(none,     _, nothing).
evidence_value(conflict, Goal, _) :-
    throw(error(maybe_conflict(Goal),
                context(maybe/2, 'goal and known_false/1 are both provable'))).

% maybe_true/1 - A goal is possibly true: not provably false
maybe_true(Goal) :-
    maybe(Goal, Value),
    Value \== just(false).

% maybe_false/1 - A goal is possibly false: not provably true
maybe_false(Goal) :-
    maybe(Goal, Value),
    Value \== just(true).

% ----------------------
% Logical Operations for Maybe Type
% ----------------------

% Strong Kleene truth tables. Each call has exactly one answer:
% the clause order no longer matters and backtracking can't produce a
% second, contradictory value (before, and_kb_maybe(nothing, just(false), X)
% gave X = just(false) and then X = nothing).

% OR: just(true) wins, both just(false) gives just(false), otherwise nothing
or_kb_maybe(A, B, R) :-
    (   (A == just(true) ; B == just(true))
    ->  R = just(true)
    ;   A == just(false), B == just(false)
    ->  R = just(false)
    ;   R = nothing
    ).

% NOT operations with Maybe
not_kb_maybe(just(true), just(false)).
not_kb_maybe(just(false), just(true)).
not_kb_maybe(nothing, nothing).

% AND: just(false) wins, both just(true) gives just(true), otherwise nothing
and_kb_maybe(A, B, R) :-
    (   (A == just(false) ; B == just(false))
    ->  R = just(false)
    ;   A == just(true), B == just(true)
    ->  R = just(true)
    ;   R = nothing
    ).

% ----------------------
% Evaluation with Maybe Type
% ----------------------

% The caller's module is the context in which knowledge goals are proved
:- meta_predicate
    evaluate_expr_kb_maybe(:, -),
    evaluate_symbolic_maybe(:, -).

evaluate_expr_kb_maybe(MExpr, Value) :-
    strip_module(MExpr, M, Expr),
    eval_kb_maybe(M, Expr, Value).

evaluate_symbolic_maybe(MExpr, Result) :-
    strip_module(MExpr, M, Expr),
    eval_symbolic_maybe(M, Expr, Result).

% Base case for atoms
eval_kb_maybe(M, Expr, Value) :-
    atom(Expr),
    maybe(M:Expr, Value), !.

% Base case for compound terms (knowledge predicates)
eval_kb_maybe(M, Expr, Value) :-
    compound(Expr),
    \+ (Expr = ~(_)),
    \+ (Expr = (_ & _)),
    \+ (Expr = (_ v _)),
    \+ (Expr = (_ ==> _)),
    \+ (Expr = (_ <=> _)),
    \+ (Expr = (_ → _)),
    \+ (Expr = (_ ↔ _)),
    maybe(M:Expr, Value), !.

% Recursive case for NOT
eval_kb_maybe(M, ~Expr, Value) :-
    eval_kb_maybe(M, Expr, ExprValue),
    not_kb_maybe(ExprValue, Value), !.

% Recursive case for AND
eval_kb_maybe(M, Expr1 & Expr2, Value) :-
    eval_kb_maybe(M, Expr1, Value1),
    eval_kb_maybe(M, Expr2, Value2),
    and_kb_maybe(Value1, Value2, Value), !.

% Recursive case for OR
eval_kb_maybe(M, Expr1 v Expr2, Value) :-
    eval_kb_maybe(M, Expr1, Value1),
    eval_kb_maybe(M, Expr2, Value2),
    or_kb_maybe(Value1, Value2, Value), !.

% Recursive case for Implication
eval_kb_maybe(M, Expr1 ==> Expr2, Value) :-
    eval_kb_maybe(M, ~Expr1 v Expr2, Value), !.

% Recursive case for Equivalence
eval_kb_maybe(M, Expr1 <=> Expr2, Value) :-
    eval_kb_maybe(M, (Expr1 ==> Expr2) & (Expr2 ==> Expr1), Value), !.

% Support for Unicode arrow operators
eval_kb_maybe(M, Expr1 → Expr2, Value) :-
    eval_kb_maybe(M, Expr1 ==> Expr2, Value), !.

eval_kb_maybe(M, Expr1 ↔ Expr2, Value) :-
    eval_kb_maybe(M, Expr1 <=> Expr2, Value), !.

% ----------------------
% Open-world quantifiers
% ----------------------
%
% forall_kb_maybe(-Var, :Domain, :Expr, ?Result)
% exists_kb_maybe(-Var, :Domain, :Expr, ?Result)
%
% Kleene (K3) quantifiers over a finite domain, read open-world: each
% member's value is evaluate_expr_kb_maybe/2 of Expr with Var replaced by
% the member, so lack of evidence is unknown (nothing): an atomic goal is
% false only by an explicit negative (known_false/1), while a compound
% formula can also be false through the K3 connectives (~ of a provable
% goal, for instance). forall_kb_maybe is the
% Kleene AND of the members' values and exists_kb_maybe their Kleene OR:
% forall over no members is just(true), exists over none is just(false).
%
% These are the open-world counterparts of forall_kb/4 and exists_kb/4 in
% integration.pl, which read a defined but unprovable goal as false.
%
% - Domain is called once, in the caller's module, as call(Domain, X), and
%   all its solutions are collected before any member is evaluated.
% - Expr is proved in the caller's module (or the module it is qualified
%   with), as evaluate_expr_kb_maybe/2 does.
% - Var must be unbound. It is substituted (matched with ==), never bound,
%   so the same Expr can be used again.
% - Every member is evaluated before the values are folded, so an error is
%   never hidden by a member that would decide the answer on its own:
%   maybe/2's maybe_conflict error and the evaluator's own exceptions pass
%   through, a member that isn't a formula (evaluate_expr_kb_maybe/2 fails)
%   raises domain_error(kb_expression, E), and a member that is still not
%   ground after substitution raises an instantiation error, because
%   maybe/2 is a ground-query API.
% - A cyclic (rational-tree) body, or a member that makes it cyclic, raises
%   domain_error(acyclic_term, E) instead of looping. This is checked per
%   member, so the empty-domain answers don't depend on it.
% - The answer is computed before it is unified with Result, so a bound
%   Result is only accepted if it is the answer.

:- meta_predicate
    forall_kb_maybe(-, 1, :, ?),
    exists_kb_maybe(-, 1, :, ?).

forall_kb_maybe(Var, Domain, MExpr, Result) :-
    maybe_member_values(Var, Domain, MExpr, Values),
    foldl(and_kb_maybe, Values, just(true), Answer),
    Result = Answer.

exists_kb_maybe(Var, Domain, MExpr, Result) :-
    maybe_member_values(Var, Domain, MExpr, Values),
    foldl(or_kb_maybe, Values, just(false), Answer),
    Result = Answer.

% maybe_member_values(+Var, :Domain, :Expr, -Values)
% One maybe value per solution of Domain, in order.
maybe_member_values(Var, Domain, MExpr, Values) :-
    must_be(var, Var),
    strip_module(MExpr, M, Expr),
    findall(X, call(Domain, X), Elements),
    maplist(maybe_member_value(M, Var, Expr), Elements, Values).

maybe_member_value(M, Var, Expr, Elem, Value) :-
    must_be_acyclic(Expr),
    maybe_subst_term(Expr, Var, Elem, Expr1),
    must_be_acyclic(Expr1),
    (   ground(Expr1)
    ->  true
    ;   instantiation_error(Expr1)
    ),
    (   eval_kb_maybe(M, Expr1, Value0)
    ->  Value = Value0
    ;   domain_error(kb_expression, Expr1)
    ).

must_be_acyclic(Term) :-
    (   acyclic_term(Term)
    ->  true
    ;   domain_error(acyclic_term, Term)
    ).

% maybe_subst_term(+Term, +Var, +Value, -Term1): Term with each subterm
% that is == Var replaced by Value.
maybe_subst_term(Term, Var, Value, Value) :-
    Term == Var, !.
maybe_subst_term(Term, Var, Value, Result) :-
    compound(Term), !,
    compound_name_arguments(Term, Name, Args),
    maybe_subst_args(Args, Var, Value, Args1),
    compound_name_arguments(Result, Name, Args1).
maybe_subst_term(Term, _, _, Term).

maybe_subst_args([], _, _, []).
maybe_subst_args([A|As], Var, Value, [B|Bs]) :-
    maybe_subst_term(A, Var, Value, B),
    maybe_subst_args(As, Var, Value, Bs).

% Recursive evaluation of symbolic expressions using maybe/2
eval_symbolic_maybe(M, Expr, Result) :-
    % Base case for atoms
    atom(Expr),
    maybe(M:Expr, Result), !.

eval_symbolic_maybe(M, Expr, Result) :-
    % Base case for compound terms (not logical operators)
    compound(Expr),
    \+ (Expr = ~(_)),
    \+ (Expr = (_ & _)),
    \+ (Expr = (_ v _)),
    \+ (Expr = (_ ==> _)),
    \+ (Expr = (_ <=> _)),
    \+ (Expr = (_ → _)),
    \+ (Expr = (_ ↔ _)),
    maybe(M:Expr, Result), !.

eval_symbolic_maybe(M, ~Expr, Result) :-
    % Recursive case for negation
    eval_symbolic_maybe(M, Expr, SubResult),
    not_kb_maybe(SubResult, Result), !.

eval_symbolic_maybe(M, Expr1 & Expr2, Result) :-
    % Recursive case for conjunction
    eval_symbolic_maybe(M, Expr1, Result1),
    eval_symbolic_maybe(M, Expr2, Result2),
    and_kb_maybe(Result1, Result2, Result), !.

eval_symbolic_maybe(M, Expr1 v Expr2, Result) :-
    % Recursive case for disjunction
    eval_symbolic_maybe(M, Expr1, Result1),
    eval_symbolic_maybe(M, Expr2, Result2),
    or_kb_maybe(Result1, Result2, Result), !.

eval_symbolic_maybe(M, Expr1 ==> Expr2, Result) :-
    % Recursive case for implication
    eval_symbolic_maybe(M, ~Expr1 v Expr2, Result), !.

eval_symbolic_maybe(M, Expr1 <=> Expr2, Result) :-
    % Recursive case for equivalence
    eval_symbolic_maybe(M, (Expr1 ==> Expr2) & (Expr2 ==> Expr1), Result), !.

% Support for Unicode arrow operators
eval_symbolic_maybe(M, Expr1 → Expr2, Result) :-
    eval_symbolic_maybe(M, Expr1 ==> Expr2, Result), !.

eval_symbolic_maybe(M, Expr1 ↔ Expr2, Result) :-
    eval_symbolic_maybe(M, Expr1 <=> Expr2, Result), !.
    
% Symbolic substitution version
symbolic_evaluate_kb(Expr, SubstitutedExpr) :-
    Expr =.. [Op|Args],
    (Op = & ->
        [Expr1, Expr2] = Args,
        symbolic_evaluate_kb(Expr1, Sub1),
        symbolic_evaluate_kb(Expr2, Sub2),
        SubstitutedExpr =.. [&, Sub1, Sub2]
    ; Op = v ->
        [Expr1, Expr2] = Args,
        symbolic_evaluate_kb(Expr1, Sub1),
        symbolic_evaluate_kb(Expr2, Sub2),
        SubstitutedExpr =.. [v, Sub1, Sub2]
    ; Op = ~ ->
        [SubExpr] = Args,
        symbolic_evaluate_kb(SubExpr, Sub),
        SubstitutedExpr =.. [~, Sub]
    ; Op = ==> ->
        [Expr1, Expr2] = Args,
        symbolic_evaluate_kb(Expr1, Sub1),
        symbolic_evaluate_kb(Expr2, Sub2),
        SubstitutedExpr =.. [==>, Sub1, Sub2]
    ; Op = <=> ->
        [Expr1, Expr2] = Args,
        symbolic_evaluate_kb(Expr1, Sub1),
        symbolic_evaluate_kb(Expr2, Sub2),
        SubstitutedExpr =.. [<=>, Sub1, Sub2]
    ; Op = → ->
        [Expr1, Expr2] = Args,
        symbolic_evaluate_kb(Expr1, Sub1),
        symbolic_evaluate_kb(Expr2, Sub2),
        SubstitutedExpr =.. [→, Sub1, Sub2]
    ; Op = ↔ ->
        [Expr1, Expr2] = Args,
        symbolic_evaluate_kb(Expr1, Sub1),
        symbolic_evaluate_kb(Expr2, Sub2),
        SubstitutedExpr =.. [↔, Sub1, Sub2]
    ; % Base case for knowledge predicates
        maybe(Expr, Result),
        (Result = just(true) ->
            SubstitutedExpr = true
        ; Result = just(false) ->
            SubstitutedExpr = false
        ; Result = nothing ->
            SubstitutedExpr = Expr  % Keep original expression if unknown
        )
    ).
    
% Bridge function that converts maybe results to expected test format
evaluate_expr_kb_bridge(Expr, Value) :-
    evaluate_expr_kb_maybe(Expr, MaybeResult),
    (MaybeResult = just(true) -> Value = true
    ; MaybeResult = just(false) -> Value = false
    ; MaybeResult = nothing -> Value = unknown
    ).