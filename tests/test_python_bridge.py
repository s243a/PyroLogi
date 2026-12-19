#!/usr/bin/env python3
"""
test_python_bridge.py - Tests for the Python <-> Prolog bridge
(core/symbolic_logic.py and core/prolog/python_bridge.pl).

Run with pytest from the repository root:
    pytest -q tests/test_python_bridge.py
"""

import os
import random
import sys
from itertools import product

import pytest

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))

from core.symbolic_logic import (V, And, Or, Not, Impl, Equiv, TRUE, FALSE, Const, Var,
                                 simplify, substitute, process, forall_in, exists_in,
                                 from_prolog_expr, to_prolog_expr, quote_atom)


def evaluate(expr, env):
    """Reference two-valued evaluation in Python"""
    if isinstance(expr, Const):
        return expr.value == "true"
    if isinstance(expr, Var):
        return env[expr.name]
    if isinstance(expr, Not):
        return not evaluate(expr.expr, env)
    if isinstance(expr, And):
        return evaluate(expr.left, env) and evaluate(expr.right, env)
    if isinstance(expr, Or):
        return evaluate(expr.left, env) or evaluate(expr.right, env)
    if isinstance(expr, Impl):
        return (not evaluate(expr.left, env)) or evaluate(expr.right, env)
    if isinstance(expr, Equiv):
        return evaluate(expr.left, env) == evaluate(expr.right, env)
    raise TypeError(expr)


def variables(expr, acc=None):
    acc = set() if acc is None else acc
    if isinstance(expr, Var):
        acc.add(expr.name)
    for attr in ("left", "right", "expr"):
        if hasattr(expr, attr):
            variables(getattr(expr, attr), acc)
    return acc


# --- Round trip through Prolog's canonical form -------------------------

@pytest.mark.parametrize("expr", [
    V("a") & V("b"),
    V("a") | ~V("b"),
    Impl(V("a"), V("b") & V("c")),
    Equiv(~V("a"), V("b")),
    ~(~(V("x_1") | TRUE())),
    And(FALSE(), Or(V("p"), V("q"))),
])
def test_round_trip_through_prolog(expr):
    # substitute with no bindings returns the expression unchanged from Prolog
    back = substitute(expr, {"zz_unused": TRUE()})
    assert str(back) == str(expr)


def test_awkward_names_are_quoted():
    # Upper case would be a Prolog variable, spaces and quotes need escaping
    for name in ["A", "Has Wings", "it's", "back\\slash", "1st", "v", "und_"]:
        expr = V(name) & V("b")
        assert str(substitute(expr, {"b": TRUE()})) == f"({name} & true)"
        assert str(simplify(V(name) & V(name))) == name


@pytest.mark.parametrize("name", ["new\nline", "a\n", "\na", "back\\slash", "it's", "tab\there",
                                  "both \\ and ' and \n", "bell\a", "del\x7f", "ünï", "\\x41\\"])
def test_names_round_trip_losslessly(name):
    # Prolog writes these back with escapes (\n, \\, \', \xHH\); each must
    # decode to the same name, not drop the backslash.
    expr = V(name) & V("b")
    back = substitute(expr, {"b": TRUE()})
    assert isinstance(back.left, Var)
    assert back.left.name == name


def test_unknown_escape_is_rejected():
    with pytest.raises(ValueError):
        from_prolog_expr("'a\\qb'")


def test_true_and_false_are_not_variable_names():
    for name in ("true", "false"):
        with pytest.raises(ValueError):
            V(name)


def test_quote_atom():
    assert quote_atom("abc") == "abc"
    assert quote_atom("Abc") == "'Abc'"
    assert quote_atom("it's") == "'it\\'s'"
    assert quote_atom("a\nb") == "'a\\xa\\b'"
    assert quote_atom("a\n") == "'a\\xa\\'"   # $ would match before a final newline


def test_parse_canonical_text():
    assert str(from_prolog_expr("&(a,v(b,~(c)))")) == "(a & (b | ~c))"
    assert str(from_prolog_expr(b"==>('Big Cat',false)")) == "(Big Cat -> false)"
    with pytest.raises(ValueError):
        from_prolog_expr("foo(a)")
    with pytest.raises(ValueError):
        from_prolog_expr("&(a,b) c")


def test_to_prolog_uses_canonical_operators():
    assert to_prolog_expr(Impl(V("a"), ~V("b"))) == "==>(a, ~(b))"
    assert to_prolog_expr(Equiv(V("a"), V("b") | V("c"))) == "<=>(a, v(b, c))"
    assert to_prolog_expr(True) == "true"


# --- Constant folding that simplify/2 alone doesn't do ------------------

@pytest.mark.parametrize("expr, expected", [
    (~TRUE(), "false"),
    (~FALSE(), "true"),
    (Impl(TRUE(), FALSE()), "false"),
    (Impl(FALSE(), V("a")), "true"),
    (Impl(V("a"), TRUE()), "true"),
    (Impl(V("a"), FALSE()), "~a"),
    (Equiv(TRUE(), V("a")), "a"),
    (Equiv(V("a"), FALSE()), "~a"),
    (Equiv(TRUE(), FALSE()), "false"),
])
def test_constant_folding(expr, expected):
    assert str(simplify(expr)) == expected


def test_multi_subst_is_simultaneous():
    # a -> b and b -> a at once: a swap, not b everywhere
    expr = V("a") & ~V("b")
    assert str(substitute(expr, {"a": V("b"), "b": V("a")})) == "(b & ~a)"


# --- simplify and process keep the truth table ---------------------------

def random_expr(rng, names, depth):
    if depth == 0 or rng.random() < 0.25:
        r = rng.random()
        if r < 0.1:
            return rng.choice([TRUE(), FALSE()])
        return V(rng.choice(names))
    op = rng.choice(["and", "or", "not", "impl", "equiv"])
    if op == "not":
        return Not(random_expr(rng, names, depth - 1))
    left = random_expr(rng, names, depth - 1)
    right = random_expr(rng, names, depth - 1)
    return {"and": And, "or": Or, "impl": Impl, "equiv": Equiv}[op](left, right)


def random_exprs(count, seed=20261219):
    rng = random.Random(seed)
    return [random_expr(rng, ["a", "b", "c"], 3) for _ in range(count)]


@pytest.mark.parametrize("expr", random_exprs(60), ids=str)
def test_simplify_preserves_truth_table(expr):
    simple = simplify(expr)
    names = sorted(variables(expr))
    assert variables(simple) <= set(names)
    for values in product([True, False], repeat=len(names)):
        env = dict(zip(names, values))
        assert evaluate(simple, env) == evaluate(expr, env), (str(expr), str(simple), env)


@pytest.mark.parametrize("expr", random_exprs(30, seed=7), ids=str)
def test_process_with_full_assignment_is_constant(expr):
    names = sorted(variables(expr))
    for values in product([True, False], repeat=len(names)):
        env = dict(zip(names, values))
        result = process(expr, env)
        assert str(result) == ("true" if evaluate(expr, env) else "false"), (str(expr), env)


# --- Quantifiers over finite domains -------------------------------------

def test_forall_and_exists_constant():
    x = V("x")
    # Constant results come back as Python booleans
    assert forall_in([True, False], "x", x | ~x) is True
    assert forall_in([True, False], "x", x) is False
    assert exists_in([True, False], "x", x & ~x) is False
    assert exists_in([True, False], "x", x) is True
    # Empty domain: forall is true, exists is false
    assert forall_in([], "x", x) is True
    assert exists_in([], "x", x) is False


def test_forall_with_free_variable_stays_symbolic():
    # With another variable free, the result is a residual expression
    x, y = V("x"), V("y")
    assert isinstance(forall_in([True, False], "x", x | y), Var)
    # forall x in {true,false}: (x v y)  ==  y
    assert str(forall_in([True, False], "x", x | y)) == "y"
    # exists x in {true,false}: (x & y)  ==  y
    assert str(exists_in([True, False], "x", x & y)) == "y"
