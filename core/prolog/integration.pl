% integration.pl - Integration between symbolic logic and knowledge representation
% Author: Claude (updated for new operators)
% Date: May 14, 2025

% Enable UTF-8 encoding
:- encoding(utf8).

:- use_module('boolean_operators').
:- use_module('boolean_logic').
:- use_module('maybe').

% Load the required modules
:- ensure_loaded('utils/util').
:- ensure_loaded('knowledge_rep').


% ----------------------
% Integration between symbolic expressions and knowledge representation
% ----------------------

% Evaluate an atom in the context of the knowledge base
% evaluate_kb/2 links symbolic expressions with knowledge predicates
evaluate_kb(Atom, Value) :-
    atom(Atom),
    functor(Atom, Functor, Arity),
    current_predicate(Functor/Arity),
    call(Atom),
    Value = true, !.

evaluate_kb(Atom, Value) :-
    atom(Atom),
    functor(Atom, Functor, Arity),
    current_predicate(Functor/Arity),
    \+ call(Atom),
    Value = false, !.

evaluate_kb(_, Value) :-
    Value = unknown.

% evaluate_expr_kb(+Expr, -Value): Value is true, false or unknown.
% Ground is_a/2 and has_attr/3 literals are read three-valued by
% kb_literal_value/2 (knowledge_rep.pl): has_attr through inheritance, and
% unknown where the knowledge base has no evidence. Any other goal is read
% closed-world: provable is true, unprovable is false.
% The value is computed before it meets the caller's Value, so a bound
% Value is only accepted if it is the answer.
evaluate_expr_kb(Expr, Value) :-
    eval_kb(Expr, Value0), !,
    Value = Value0.

eval_kb(Expr, Value) :-
    kb_literal_value(Expr, Value), !.

eval_kb(Expr, Value) :-
    compound(Expr),
    \+ (Expr = ~(_)),
    \+ (Expr = (_ & _)),
    \+ (Expr = (_ v _)),
    \+ (Expr = (_ ==> _)),
    \+ (Expr = (_ <=> _)),
    \+ (Expr = (_ → _)),
    \+ (Expr = (_ ↔ _)),
    (call(Expr) ->
        Value = true
    ;
        Value = false
    ), !.


% Evaluate a symbolic expression in the context of the knowledge base
eval_kb(Expr, Value) :-
    atom(Expr),
    evaluate_kb(Expr, Value), !.

eval_kb(~Expr, Value) :-
    eval_kb(Expr, ExprValue),
    negate_kb(ExprValue, Value), !.

eval_kb(Expr1 & Expr2, Value) :-
    eval_kb(Expr1, Value1),
    eval_kb(Expr2, Value2),
    and_kb(Value1, Value2, Value), !.

eval_kb(Expr1 v Expr2, Value) :-
    eval_kb(Expr1, Value1),
    eval_kb(Expr2, Value2),
    or_kb(Value1, Value2, Value), !.

eval_kb(Expr1 ==> Expr2, Value) :-
    eval_kb(~Expr1 v Expr2, Value), !.

eval_kb(Expr1 <=> Expr2, Value) :-
    eval_kb((Expr1 ==> Expr2) & (Expr2 ==> Expr1), Value), !.

% Support for Unicode arrow operators
eval_kb(Expr1 → Expr2, Value) :-
    eval_kb(Expr1 ==> Expr2, Value), !.

eval_kb(Expr1 ↔ Expr2, Value) :-
    eval_kb(Expr1 <=> Expr2, Value), !.

% Logic operations with unknown values
negate_kb(true, false).
negate_kb(false, true).
negate_kb(unknown, unknown).

and_kb(true, true, true).
and_kb(true, false, false).
and_kb(false, true, false).
and_kb(false, false, false).
and_kb(unknown, true, unknown).
and_kb(true, unknown, unknown).
and_kb(unknown, false, false).
and_kb(false, unknown, false).
and_kb(unknown, unknown, unknown).

or_kb(true, true, true).
or_kb(true, false, true).
or_kb(false, true, true).
or_kb(false, false, false).
or_kb(unknown, true, true).
or_kb(true, unknown, true).
or_kb(unknown, false, unknown).
or_kb(false, unknown, unknown).
or_kb(unknown, unknown, unknown).

% ----------------------
% Integration with Maybe type
% ----------------------

% Convert boolean expression result to maybe type
to_maybe(true, just(true)).
to_maybe(false, just(false)).
to_maybe(unknown, nothing).

% ----------------------
% Integration with symbolic substitution
% ----------------------

% Substitute knowledge base predicates in symbolic expressions
kb_subst(Expr, Substs, Result) :-
    kb_subst_bindings(Expr, Substs, Temp),
    evaluate_expr_kb(Temp, EvalResult),
    to_maybe(EvalResult, Result).

% kb_subst_bindings(+Expr, +[Var=Value, ...], -Expr1)
% Replaces each Var in Expr by its Value. A Var matches only itself
% (==), so it is never bound and the same Expr can be substituted again
% for the next element. python_bridge.pl's multi_subst/3 matches atomic terms
% only, while this helper matches any term with ==, so the quantifiers
% keep using it.
kb_subst_bindings(Expr, Substs, Result) :-
    foldl(kb_subst_pair, Substs, Expr, Result).

kb_subst_pair(Var=Value, Expr0, Expr) :-
    kb_subst_term(Expr0, Var, Value, Expr).

kb_subst_term(Term, Var, Value, Value) :-
    Term == Var, !.
kb_subst_term(Term, Var, Value, Result) :-
    compound(Term), !,
    compound_name_arguments(Term, Name, Args),
    kb_subst_args(Args, Var, Value, Args1),
    compound_name_arguments(Result, Name, Args1).
kb_subst_term(Term, _, _, Term).

kb_subst_args([], _, _, []).
kb_subst_args([A|As], Var, Value, [B|Bs]) :-
    kb_subst_term(A, Var, Value, B),
    kb_subst_args(As, Var, Value, Bs).

% ----------------------
% CycL-inspired Quantifiers
% ----------------------
%
% Kleene (K3) quantifiers over the members Domain enumerates. Each member's
% value comes from evaluate_expr_kb/2: a ground is_a/2 or has_attr/3 literal
% is read three-valued (kb_literal_value/2) and raises its conflict errors,
% any other unprovable goal is false, an undefined atom is unknown, and an
% undefined compound goal raises an existence error. forall_kb is the
% minimum of the members' values and exists_kb the maximum, with
% false < unknown < true: forall over no members is just(true), exists
% over none is just(false). Only an unknown value folds as nothing. A member
% the evaluator can't read (it fails) raises domain_error(kb_expression, E),
% so a malformed member is never hidden by a decisive one, and the
% evaluator's own exceptions pass through.
%
% The answer is computed before it is unified with the caller's Result,
% so a bound Result is only accepted if it is the answer.
%
% For open-world quantifiers, where a goal with no evidence is unknown
% rather than false, see forall_kb_maybe/4 and exists_kb_maybe/4 in maybe.pl.

% forall_kb(+Var, :Domain, +Expr, ?Result)
forall_kb(Var, Domain, Expr, Result) :-
    kb_member_values(Var, Domain, Expr, Values),
    (   memberchk(just(false), Values) -> Answer = just(false)
    ;   memberchk(nothing, Values) -> Answer = nothing
    ;   Answer = just(true)
    ),
    Result = Answer.

% exists_kb(+Var, :Domain, +Expr, ?Result)
exists_kb(Var, Domain, Expr, Result) :-
    kb_member_values(Var, Domain, Expr, Values),
    (   memberchk(just(true), Values) -> Answer = just(true)
    ;   memberchk(nothing, Values) -> Answer = nothing
    ;   Answer = just(false)
    ),
    Result = Answer.

% kb_member_values(+Var, :Domain, +Expr, -Values)
% One maybe value per member of Domain: Expr with Var replaced by it.
kb_member_values(Var, Domain, Expr, Values) :-
    findall(X, call(Domain, X), Elements),
    maplist({Var, Expr}/[Elem, Value]>>kb_member_value(Var, Expr, Elem, Value),
            Elements, Values).

kb_member_value(Var, Expr, Elem, Value) :-
    kb_subst_bindings(Expr, [Var=Elem], Expr1),
    (   evaluate_expr_kb(Expr1, EvalResult)
    ->  to_maybe(EvalResult, Value)
    ;   domain_error(kb_expression, Expr1)
    ).

% ----------------------
% Example Integration
% ----------------------

% Example: Evaluate a complex expression involving knowledge base
% "All birds that can fly have wings"
example_complex_query(Result) :-
    ForallExpr = (is_a(X, bird) & can_fly(X, just(true))) ==> has_attr(X, wings, true),
    forall_kb(X, {}/[X]>>is_a(X, bird), ForallExpr, Result).