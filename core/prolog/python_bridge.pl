% python_bridge.pl - Prolog side of the Python interface (core/symbolic_logic.py)
%
% The Python wrapper sends expressions in canonical prefix form, for example
% &(a, ~(b)), v(a, b), ==>(a, b), <=>(a, b), so they parse without any
% operator declarations, and reads results back with write_canonical/1.
%
% Predicates are module-qualified from Python (python_bridge:process/3 and so
% on), so they don't clash with test files that define their own subst/4 or
% multi_subst/3 in user.

:- encoding(utf8).

:- module(python_bridge, [
    py_simplify/2,        % py_simplify(+Expr, -Result)
    subst/4,              % subst(+Expr, +Var, +Value, -Result)
    multi_subst/3,        % multi_subst(+Expr, +[Var=Value, ...], -Result)
    process/3,            % process(+Expr, +[Var=Value, ...], -Result)
    fold_constants/2,     % fold_constants(+Expr, -Folded)
    forall_in/4,          % forall_in(+Domain, +Var, +Expr, -TrueOrFalse)
    exists_in/4,          % exists_in(+Domain, +Var, +Expr, -TrueOrFalse)
    canonical_string/2    % canonical_string(+Term, -String)
]).

:- use_module(boolean_operators).
:- use_module(boolean_logic, [simplify/2]).

%% py_simplify(+Expr, -Result)
%  Fold constants first (simplify/2 leaves ~true and implications with
%  constant sides alone), then run the rule-based simplifier, then fold again.
py_simplify(Expr, Result) :-
    fold_constants(Expr, Folded),
    (   boolean_constant(Folded)
    ->  Result = Folded
    ;   simplify(Folded, Simplified),
        fold_constants(Simplified, Result)
    ).

%% subst(+Expr, +Var, +Value, -Result)
%  Replace every occurrence of the atom Var by Value. No simplification.
subst(Var, Var, Value, Value) :- !.
subst(Expr, _Var, _Value, Expr) :-
    atomic(Expr), !.
subst(Expr, Var, Value, Result) :-
    compound(Expr),
    Expr =.. [F|Args],
    maplist(subst_arg(Var, Value), Args, NewArgs),
    Result =.. [F|NewArgs].

subst_arg(Var, Value, Arg, NewArg) :-
    subst(Arg, Var, Value, NewArg).

%% multi_subst(+Expr, +Bindings, -Result)
%  Bindings is a list of Var=Value. All bindings apply to the original
%  expression at once, so a value that mentions another variable is not
%  substituted again.
multi_subst(Expr, Bindings, Result) :-
    must_be(list, Bindings),
    msubst(Expr, Bindings, Result).

msubst(Expr, Bindings, Value) :-
    atomic(Expr),
    memberchk(Expr=Value0, Bindings), !,
    Value = Value0.
msubst(Expr, _, Expr) :-
    atomic(Expr), !.
msubst(Expr, Bindings, Result) :-
    Expr =.. [F|Args],
    maplist(msubst_arg(Bindings), Args, NewArgs),
    Result =.. [F|NewArgs].

msubst_arg(Bindings, Arg, NewArg) :-
    msubst(Arg, Bindings, NewArg).

%% process(+Expr, +Bindings, -Result)
%  Substitute, then simplify.
process(Expr, Bindings, Result) :-
    multi_subst(Expr, Bindings, Substituted),
    py_simplify(Substituted, Result).

%% fold_constants(+Expr, -Folded)
%  Bottom-up evaluation of the two-valued identities for true and false,
%  for ~, &, v, ==> and <=>. Anything else is left as it is.
fold_constants(Expr, Expr) :-
    atomic(Expr), !.
fold_constants(~X, R) :- !,
    fold_constants(X, FX),
    fold_not(FX, R).
fold_constants(X & Y, R) :- !,
    fold_constants(X, FX), fold_constants(Y, FY),
    fold_and(FX, FY, R).
fold_constants(X v Y, R) :- !,
    fold_constants(X, FX), fold_constants(Y, FY),
    fold_or(FX, FY, R).
fold_constants(X ==> Y, R) :- !,
    fold_constants(X, FX), fold_constants(Y, FY),
    fold_impl(FX, FY, R).
fold_constants(X <=> Y, R) :- !,
    fold_constants(X, FX), fold_constants(Y, FY),
    fold_equiv(FX, FY, R).
fold_constants(Expr, Expr).

fold_not(true, false) :- !.
fold_not(false, true) :- !.
fold_not(X, ~X).

fold_and(false, _, false) :- !.
fold_and(_, false, false) :- !.
fold_and(true, Y, Y) :- !.
fold_and(X, true, X) :- !.
fold_and(X, Y, X & Y).

fold_or(true, _, true) :- !.
fold_or(_, true, true) :- !.
fold_or(false, Y, Y) :- !.
fold_or(X, false, X) :- !.
fold_or(X, Y, X v Y).

fold_impl(false, _, true) :- !.
fold_impl(_, true, true) :- !.
fold_impl(true, Y, Y) :- !.
fold_impl(X, false, R) :- !, fold_not(X, R).
fold_impl(X, Y, X ==> Y).

fold_equiv(true, Y, Y) :- !.
fold_equiv(X, true, X) :- !.
fold_equiv(false, Y, R) :- !, fold_not(Y, R).
fold_equiv(X, false, R) :- !, fold_not(X, R).
fold_equiv(X, Y, X <=> Y).

boolean_constant(true).
boolean_constant(false).

%% forall_in(+Domain, +Var, +Expr, -Result)
%  Result is true if Expr processes to true for every value in Domain,
%  false if it processes to false for some value. If neither holds (some
%  instance stays symbolic), Result is the conjunction of the instances.
forall_in(Domain, Var, Expr, Result) :-
    must_be(list, Domain),
    maplist(instance(Var, Expr), Domain, Instances),
    compose_list(Instances, &, true, Conj),
    py_simplify(Conj, Result).

%% exists_in(+Domain, +Var, +Expr, -Result)
exists_in(Domain, Var, Expr, Result) :-
    must_be(list, Domain),
    maplist(instance(Var, Expr), Domain, Instances),
    compose_list(Instances, v, false, Disj),
    py_simplify(Disj, Result).

instance(Var, Expr, Value, Instance) :-
    process(Expr, [Var=Value], Instance).

compose_list([], _, Empty, Empty).
compose_list([X], _, _, X) :- !.
compose_list([X|Xs], Op, Empty, R) :-
    compose_list(Xs, Op, Empty, R0),
    R =.. [Op, X, R0].

%% canonical_string(+Term, -String)
%  The form the Python side parses: write_canonical, no operators.
canonical_string(Term, String) :-
    with_output_to(string(String), write_canonical(Term)).
