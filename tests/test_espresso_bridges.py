#!/usr/bin/env python3
"""
test_espresso_bridges.py - The two command-line Espresso bridges:

- core/bridges/espresso_c_bridge.sh (Berkeley Espresso C program, via swipl)
- core/espresso_python.py (PyEDA's copy of Espresso)

Both take a PyroLogi expression and print a minimized sum of products, which
must have the input's truth table. Tests skip when a tool is missing.

Run from the repository root:
    pytest -q tests/test_espresso_bridges.py
"""

import os
import random
import re
import shutil
import subprocess
import sys
from itertools import product

import pytest

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
sys.path.insert(0, ROOT)
SCRIPT = os.path.join(ROOT, "core", "bridges", "espresso_c_bridge.sh")


# --- A small reference evaluator for PyroLogi expressions ----------------

_TOKEN = re.compile(r"\s*(?:('(?:[^'\\]|\\.)*')|(<=>|==>|[~&()])|([a-z][A-Za-z0-9_]*))")
_PREC = {"&": 400, "v": 500, "==>": 600, "<=>": 650}


def parse(text):
    """PyroLogi text -> nested tuples ('&', l, r), ('~', x), 'atom', True/False"""
    toks, pos = [], 0
    text = text.strip()
    while pos < len(text):
        m = _TOKEN.match(text, pos)
        assert m and m.end() > pos, text[pos:]
        quoted, op, name = m.groups()
        if quoted:
            toks.append(("atom", quoted[1:-1].replace("\\'", "'")))
        elif op:
            toks.append(("op", op))
        else:
            toks.append(("op", "v") if name == "v" else ("atom", name))
        pos = m.end()
        while pos < len(text) and text[pos].isspace():
            pos += 1
    i = 0

    def expr(maxp):
        nonlocal i
        left = primary()
        while i < len(toks) and toks[i][0] == "op" and _PREC.get(toks[i][1], 9999) <= maxp:
            op = toks[i][1]
            i += 1
            left = (op, left, expr(_PREC[op]))
        return left

    def primary():
        nonlocal i
        kind, val = toks[i]
        i += 1
        if (kind, val) == ("op", "~"):
            return ("~", expr(300))
        if (kind, val) == ("op", "("):
            inner = expr(1200)
            assert toks[i] == ("op", ")")
            i += 1
            return inner
        assert kind == "atom", val
        return {"true": True, "false": False}.get(val, val)

    tree = expr(1200)
    assert i == len(toks), text
    return tree


def ev(t, env):
    if t is True or t is False:
        return t
    if isinstance(t, str):
        return env[t]
    if t[0] == "~":
        return not ev(t[1], env)
    a, b = ev(t[1], env), ev(t[2], env)
    return {"&": a and b, "v": a or b, "==>": (not a) or b, "<=>": a == b}[t[0]]


def names(t, acc=None):
    acc = set() if acc is None else acc
    if isinstance(t, str):
        acc.add(t)
    elif isinstance(t, tuple):
        for x in t[1:]:
            names(x, acc)
    return acc


def same_truth_table(a, b):
    ta, tb = parse(a), parse(b)
    vs = sorted(names(ta) | names(tb))
    return all(ev(ta, dict(zip(vs, bits))) == ev(tb, dict(zip(vs, bits)))
               for bits in product([False, True], repeat=len(vs)))


def is_sop(text):
    t = parse(text)
    if t is True or t is False:
        return True

    def lit(x):
        return isinstance(x, str) or (isinstance(x, tuple) and x[0] == "~" and isinstance(x[1], str))

    def prod(x):
        return lit(x) or (x[0] == "&" and prod(x[1]) and prod(x[2]))

    def sop(x):
        return prod(x) or (x[0] == "v" and sop(x[1]) and sop(x[2]))
    return sop(t)


def random_expr(rng, depth):
    if depth == 0 or rng.random() < 0.2:
        return rng.choice(["a", "b", "c", "d", "'Has Wings'", "true", "false"])
    op = rng.choice(["&", "v", "==>", "<=>", "~"])
    if op == "~":
        return f"~({random_expr(rng, depth - 1)})"
    return f"({random_expr(rng, depth - 1)} {op} {random_expr(rng, depth - 1)})"


RANDOM = [random_expr(random.Random(20261219 + k), 4) for k in range(40)]
KNOWN = [
    ("(a & b) v (a & ~b)", "a"),
    ("(a ==> b) & (b ==> c) & a", "a & b & c"),
    ("a & ~a", "false"),
    ("a v ~a", "true"),
    ("'Has Wings' & x1 v 'Has Wings' & ~x1", "'Has Wings'"),
]


# --- C bridge script ------------------------------------------------------

needs_c = pytest.mark.skipif(
    not (shutil.which(os.environ.get("ESPRESSO", "espresso")) and shutil.which("swipl")
         and shutil.which("bash")),
    reason="needs bash, swipl and the espresso program")


def run_script(*args, env=None):
    return subprocess.run(["bash", SCRIPT, *args], capture_output=True, text=True,
                          timeout=60, env=env)


@needs_c
@pytest.mark.parametrize("expr, expected", KNOWN)
def test_c_script_known(expr, expected):
    out = run_script(expr)
    assert out.returncode == 0, out.stderr
    assert same_truth_table(out.stdout.strip(), expected)


@needs_c
@pytest.mark.parametrize("expr", RANDOM)
def test_c_script_keeps_truth_table(expr):
    out = run_script(expr)
    assert out.returncode == 0, out.stderr
    result = out.stdout.strip()
    assert is_sop(result), result
    assert same_truth_table(expr, result), (expr, result)


@needs_c
def test_c_script_pla_mode_and_output_file(tmp_path):
    pla = tmp_path / "in.pla"
    pla.write_text(".i 2\n.o 1\n.ilb a b\n.ob f\n11 1\n10 1\n.e\n")
    out_file = tmp_path / "out.pla"
    out = run_script("--pla", str(pla), "-o", str(out_file))
    assert out.returncode == 0, out.stderr
    assert "1- 1" in out_file.read_text()


@needs_c
def test_c_script_errors():
    assert run_script().returncode == 2
    assert run_script("X & a").returncode == 1            # Prolog variable
    assert run_script("a & foo(b)").returncode == 1       # not an expression
    env = dict(os.environ, ESPRESSO="/nonexistent/espresso")
    missing = run_script("a & b v c", env=env)
    assert missing.returncode != 0
    assert "espresso" in missing.stderr


# --- PyEDA bridge ---------------------------------------------------------

pyeda = pytest.importorskip("pyeda", reason="needs pyeda")
from core.espresso_python import minimize_expr, main as espresso_main  # noqa: E402


@pytest.mark.parametrize("expr, expected", KNOWN)
def test_pyeda_known(expr, expected):
    assert same_truth_table(minimize_expr(expr), expected)


@pytest.mark.parametrize("expr", RANDOM)
def test_pyeda_keeps_truth_table(expr):
    result = minimize_expr(expr)
    assert is_sop(result), result
    assert same_truth_table(expr, result), (expr, result)


def test_pyeda_names_are_not_mangled():
    # the old version replaced "and"/"or"/"not" inside names
    assert minimize_expr("band & order & notes") == "band & order & notes"


def test_pyeda_rejects_bad_input(capsys):
    with pytest.raises(ValueError):
        minimize_expr("a & foo(b)")
    assert espresso_main(["a &"]) == 1
