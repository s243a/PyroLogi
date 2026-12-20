#!/usr/bin/env python3
"""
espresso_python.py - Minimize a PyroLogi Boolean expression with Espresso,
through PyEDA's built-in copy of the Espresso C code (pip install pyeda).

Input and output use PyroLogi's syntax: ~ (not), & (and), v (or),
==> (implies), <=> (iff), true, false, and atoms as variables
(plain like a or x_1, or quoted like 'Has Wings').

    python core/espresso_python.py '(a & b) v (a & ~b)'      # prints: a
"""

import argparse
import re
import sys

from pyeda.inter import Or, And, Not, Implies, Equal, exprvar, espresso_exprs
from pyeda.boolalg.expr import Variable, Complement, OrOp, AndOp, Constant

_TOKEN = re.compile(r"""
    \s*(?:
      (?P<quoted>'(?:[^'\\]|\\.|'')*')
    | (?P<op><=>|==>|[~&()])
    | (?P<name>[a-z][A-Za-z0-9_]*)
    )""", re.VERBOSE)

# Operator priorities follow boolean_operators.pl:
# ~ 300 fy, & 400 xfy, v 500 xfy, ==> 600 xfy, <=> 650 xfy
_BINARY = {"&": 400, "v": 500, "==>": 600, "<=>": 650}


def _tokenize(text):
    tokens, pos = [], 0
    text = text.strip()
    while pos < len(text):
        m = _TOKEN.match(text, pos)
        if not m or m.end() == pos:
            raise ValueError(f"cannot read expression at position {pos}: {text!r}")
        if m.group("quoted") is not None:
            raw = m.group("quoted")[1:-1].replace("''", "'")
            tokens.append(("atom", re.sub(r"\\(.)", r"\1", raw)))
        elif m.group("op") is not None:
            tokens.append(("op", m.group("op")))
        else:
            name = m.group("name")
            tokens.append(("op", name) if name == "v" else ("atom", name))
        pos = m.end()
        while pos < len(text) and text[pos].isspace():
            pos += 1
    return tokens


class _Parser:
    """Precedence-climbing parser for PyroLogi expressions into PyEDA"""

    def __init__(self, tokens):
        self.tokens = tokens
        self.i = 0
        self.names = {}      # PyroLogi atom -> PyEDA variable

    def peek(self):
        return self.tokens[self.i] if self.i < len(self.tokens) else (None, None)

    def take(self):
        tok = self.peek()
        self.i += 1
        return tok

    def parse(self):
        result = self.expr(1200)
        if self.i != len(self.tokens):
            raise ValueError(f"unexpected {self.peek()[1]!r}")
        return result

    def expr(self, max_prec):
        left = self.primary()
        while True:
            kind, value = self.peek()
            prec = _BINARY.get(value) if kind == "op" else None
            if prec is None or prec > max_prec:
                return left
            self.take()
            right = self.expr(prec)          # xfy: right-associative
            left = {"&": And, "v": Or, "==>": Implies, "<=>": Equal}[value](left, right)

    def primary(self):
        kind, value = self.take()
        if kind == "op" and value == "~":
            return Not(self.expr(300))
        if kind == "op" and value == "(":
            inner = self.expr(1200)
            if self.take() != ("op", ")"):
                raise ValueError("missing )")
            return inner
        if kind == "atom":
            if value == "true":
                return And()          # empty And is the constant 1
            if value == "false":
                return Or()           # empty Or is the constant 0
            if value not in self.names:
                self.names[value] = exprvar(f"x{len(self.names)}")
            return self.names[value]
        raise ValueError(f"unexpected {value!r}")


def _atom(name):
    if re.fullmatch(r"[a-z][A-Za-z0-9_]*", name) and name not in ("v", "true", "false"):
        return name
    escaped = name.replace("\\", "\\\\").replace("'", "\\'")
    return f"'{escaped}'"


def _to_pyrologi(f, back):
    """Write a minimized PyEDA DNF in PyroLogi syntax"""
    if isinstance(f, Constant):
        return "true" if f.is_one() else "false"
    if isinstance(f, Variable):
        return _atom(back[f])
    if isinstance(f, Complement):
        return "~" + _atom(back[~f])
    if isinstance(f, AndOp):
        return " & ".join(_to_pyrologi(x, back) for x in _ordered(f.xs, back))
    if isinstance(f, OrOp):
        return " v ".join(_to_pyrologi(x, back) for x in f.xs)
    raise ValueError(f"unexpected PyEDA result {f}")


def _ordered(literals, back):
    """Literals in the order their variables first appeared in the input"""
    def key(lit):
        var = lit if isinstance(lit, Variable) else ~lit
        return int(str(var)[1:])
    return sorted(literals, key=key)


def minimize_expr(expr_str):
    """Minimize a PyroLogi expression; returns the result as PyroLogi text"""
    parser = _Parser(_tokenize(expr_str))
    f = parser.parse()
    back = {var: name for name, var in parser.names.items()}
    dnf = f.to_dnf()
    if isinstance(dnf, Constant):
        return _to_pyrologi(dnf, back)
    (minimized,) = espresso_exprs(dnf)
    return _to_pyrologi(minimized, back)


def main(argv=None):
    """Command-line use"""
    parser = argparse.ArgumentParser(
        description="Minimize a PyroLogi Boolean expression with Espresso (PyEDA).")
    parser.add_argument("expression", nargs="?", help="expression, e.g. '(a & b) v (a & ~b)'")
    parser.add_argument("--file", "-f", help="read the expression from a file")
    parser.add_argument("--output", "-o", help="write the result to a file")
    args = parser.parse_args(argv)

    if args.file:
        try:
            with open(args.file, "r", encoding="utf-8") as fh:
                expr_str = fh.read().strip()
        except OSError as e:
            print(f"Error reading file: {e}", file=sys.stderr)
            return 1
    elif args.expression:
        expr_str = args.expression
    else:
        print("Error: no expression provided", file=sys.stderr)
        parser.print_help()
        return 2

    try:
        result = minimize_expr(expr_str)
    except ValueError as e:
        print(f"Error: {e}", file=sys.stderr)
        return 1

    if args.output:
        with open(args.output, "w", encoding="utf-8") as fh:
            fh.write(result + "\n")
    else:
        print(result)
    return 0


if __name__ == "__main__":
    sys.exit(main())
