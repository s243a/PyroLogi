#!/usr/bin/env python3
"""
symbolic_logic.py - Python wrapper for Prolog symbolic logic engine

This module provides a Python interface to the Prolog-based symbolic logic
system for Boolean expression simplification and substitution.

Requirements:
    - SWI-Prolog installed and in PATH
    - pyswip (pip install pyswip)

Expressions go to Prolog in canonical prefix form (&(a, ~(b)), v(a, b),
==>(a, b), <=>(a, b)) so they parse without operator declarations, and come
back through write_canonical/1. The Prolog side is core/prolog/python_bridge.pl.
"""

import os
import re
from typing import Dict, List, Union, Any
from pyswip import Prolog

# Initialize the Prolog engine
prolog = Prolog()

_PLAIN_ATOM = re.compile(r"[a-z][A-Za-z0-9_]*")   # used with fullmatch

def quote_atom(name):
    """Write a Python string as a Prolog atom, quoted when needed.

    Inside the quotes, backslash and quote are escaped and every other
    control character is written as a hex escape, so any string round-trips."""
    name = str(name)
    if _PLAIN_ATOM.fullmatch(name):
        return name
    out = []
    for ch in name:
        if ch == "\\":
            out.append("\\\\")
        elif ch == "'":
            out.append("\\'")
        elif ord(ch) < 0x20 or ord(ch) == 0x7f:
            out.append(f"\\x{ord(ch):x}\\")
        else:
            out.append(ch)
    return "'" + "".join(out) + "'"

# The Prolog side of this interface (it loads boolean_logic.pl itself)
PROLOG_FILE = os.path.join(os.path.dirname(__file__), "prolog", "python_bridge.pl")

def load_prolog():
    """Load the Prolog side of the Python interface"""
    if not os.path.exists(PROLOG_FILE):
        raise FileNotFoundError(f"Prolog file not found: {PROLOG_FILE}")
    path = os.path.abspath(PROLOG_FILE).replace('\\', '/')
    list(prolog.query(f"use_module({quote_atom(path)})"))

load_prolog()

# Define classes for symbolic expressions
class Expr:
    """Base class for logical expressions"""
    def __and__(self, other):
        return And(self, other)
    
    def __or__(self, other):
        return Or(self, other)
    
    def __invert__(self):
        return Not(self)
    
    def simplify(self):
        """Simplify this expression"""
        return simplify(self)
    
    def substitute(self, var_dict):
        """Substitute variables in this expression"""
        return substitute(self, var_dict)
    
    def process(self, var_dict):
        """Substitute and simplify in one step"""
        return process(self, var_dict)
    def implies(self, other):
        return Impl(self, other)
    
class Var(Expr):
    """Variable expression. The names true and false are reserved for the
    constants (use TRUE() and FALSE())."""
    def __init__(self, name):
        if name in ("true", "false"):
            raise ValueError(f"{name!r} is a constant, not a variable name; use TRUE() or FALSE()")
        self.name = name
    
    def __str__(self):
        return self.name
    
    def to_prolog(self):
        return quote_atom(self.name)

    def __eq__(self, other):
        return isinstance(other, Var) and other.name == self.name

    def __hash__(self):
        return hash(("var", self.name))

class Const(Expr):
    """Constant expression (true or false)"""
    def __init__(self, value):
        if isinstance(value, bool):
            self.value = "true" if value else "false"
        else:
            self.value = value
    
    def __str__(self):
        return self.value
    
    def to_prolog(self):
        return self.value

    def __eq__(self, other):
        return isinstance(other, Const) and other.value == self.value

    def __hash__(self):
        return hash(("const", self.value))


class And(Expr):
    """Conjunction expression"""
    def __init__(self, left, right):
        self.left = left
        self.right = right
    
    def __str__(self):
        return f"({self.left} & {self.right})"
    
    def to_prolog(self):
        return f"&({to_prolog_expr(self.left)}, {to_prolog_expr(self.right)})"

class Or(Expr):
    """Disjunction expression"""
    def __init__(self, left, right):
        self.left = left
        self.right = right
    
    def __str__(self):
        return f"({self.left} | {self.right})"
    
    def to_prolog(self):
        return f"v({to_prolog_expr(self.left)}, {to_prolog_expr(self.right)})"

class Not(Expr):
    """Negation expression"""
    def __init__(self, expr):
        self.expr = expr
    
    def __str__(self):
        # And, Or, Impl and Equiv already print their own parentheses
        return f"~{self.expr}"
    
    def to_prolog(self):
        return f"~({to_prolog_expr(self.expr)})"

class Impl(Expr):
    """Implication expression"""
    def __init__(self, left, right):
        self.left = left
        self.right = right
    
    def __str__(self):
        return f"({self.left} -> {self.right})"
    
    def to_prolog(self):
        return f"==>({to_prolog_expr(self.left)}, {to_prolog_expr(self.right)})"

class Equiv(Expr):
    """Equivalence expression"""
    def __init__(self, left, right):
        self.left = left
        self.right = right
    
    def __str__(self):
        return f"({self.left} <-> {self.right})"
    
    def to_prolog(self):
        return f"<=>({to_prolog_expr(self.left)}, {to_prolog_expr(self.right)})"

class ForAll(Expr):
    """Universal quantification"""
    def __init__(self, domain, var, expr):
        self.domain = domain
        self.var = var
        self.expr = expr
    
    def __str__(self):
        return f"∀{self.var} in {self.domain}: {self.expr}"
    
    def evaluate(self):
        """Evaluate the universal quantification"""
        return forall_in(self.domain, self.var, self.expr)

class Exists(Expr):
    """Existential quantification"""
    def __init__(self, domain, var, expr):
        self.domain = domain
        self.var = var
        self.expr = expr
    
    def __str__(self):
        return f"∃{self.var} in {self.domain}: {self.expr}"
    
    def evaluate(self):
        """Evaluate the existential quantification"""
        return exists_in(self.domain, self.var, self.expr)

# Helper function to convert Python objects to Prolog terms
def to_prolog_expr(expr):
    """Convert a Python expression to a canonical Prolog term (as text)"""
    if isinstance(expr, Expr):
        return expr.to_prolog()
    if isinstance(expr, bool):
        return "true" if expr else "false"
    if isinstance(expr, str):
        if expr in ("true", "false"):
            return expr
        return quote_atom(expr)
    return quote_atom(str(expr))

# Parsing write_canonical/1 output back into Python objects
_TOKEN = re.compile(r"""
    \s*(?:
      (?P<quoted>'(?:[^'\\]|\\x[0-9a-fA-F]+\\|\\[0-7]+\\|\\.|'')*')
    | (?P<name>[^\W\d_A-Z]\w*)
    | (?P<symbol>[-+*/\\^<>=~:.?@#&$]+)
    | (?P<number>-?\d+(?:\.\d+)?)
    | (?P<punct>[(),\[\]|])
    )""", re.VERBOSE)

_SIMPLE_ESCAPES = {"n": "\n", "t": "\t", "r": "\r", "a": "\a", "b": "\b",
                   "f": "\f", "v": "\v", "e": "\x1b", "s": " ",
                   "\\": "\\", "'": "'", '"': '"', "`": "`"}
_NUMERIC_ESCAPE = re.compile(r"x([0-9a-fA-F]+)\\|([0-7]+)\\")

def _unquote(body):
    """Decode the inside of a quoted SWI-Prolog atom, escapes included.

    An escape this doesn't know raises ValueError instead of changing the name."""
    out, i = [], 0
    while i < len(body):
        ch = body[i]
        if ch == "'" and body[i + 1:i + 2] == "'":
            out.append("'")
            i += 2
        elif ch != "\\":
            out.append(ch)
            i += 1
        else:
            m = _NUMERIC_ESCAPE.match(body, i + 1)
            nxt = body[i + 1:i + 2]
            if m:
                code = int(m.group(1), 16) if m.group(1) else int(m.group(2), 8)
                out.append(chr(code))
                i = m.end()
            elif nxt in _SIMPLE_ESCAPES:
                out.append(_SIMPLE_ESCAPES[nxt])
                i += 2
            else:
                raise ValueError(f"Unsupported escape in Prolog atom: {body!r}")
    return "".join(out)

def _tokenize(text):
    pos, tokens = 0, []
    text = text.strip()
    while pos < len(text):
        m = _TOKEN.match(text, pos)
        if not m or m.end() == pos:
            raise ValueError(f"Cannot parse Prolog term at {pos}: {text!r}")
        kind = m.lastgroup
        value = m.group(kind)
        if kind == "quoted":
            value = _unquote(value[1:-1])
            kind = "name"
        tokens.append((kind, value))
        pos = m.end()
        while pos < len(text) and text[pos].isspace():
            pos += 1
    return tokens

_BUILDERS = {
    ("&", 2): lambda a: And(a[0], a[1]),
    ("v", 2): lambda a: Or(a[0], a[1]),
    ("~", 1): lambda a: Not(a[0]),
    ("==>", 2): lambda a: Impl(a[0], a[1]),
    ("<=>", 2): lambda a: Equiv(a[0], a[1]),
}

def _parse(tokens, i):
    kind, value = tokens[i]
    if kind not in ("name", "symbol", "number"):
        raise ValueError(f"Unexpected token {value!r}")
    i += 1
    if i < len(tokens) and tokens[i] == ("punct", "("):
        args, i = [], i + 1
        while True:
            arg, i = _parse(tokens, i)
            args.append(arg)
            if tokens[i] == ("punct", ","):
                i += 1
                continue
            if tokens[i] == ("punct", ")"):
                i += 1
                break
            raise ValueError(f"Expected , or ) but got {tokens[i][1]!r}")
        builder = _BUILDERS.get((value, len(args)))
        if builder is None:
            raise ValueError(f"Unsupported Prolog functor {value}/{len(args)}")
        return builder(args), i
    if value in ("true", "false"):
        return Const(value == "true"), i
    return Var(value), i

def from_prolog_expr(expr_str):
    """Convert canonical Prolog text (write_canonical/1) to a Python object"""
    if isinstance(expr_str, bytes):
        expr_str = expr_str.decode("utf-8")
    tokens = _tokenize(expr_str)
    result, i = _parse(tokens, 0)
    if i != len(tokens):
        raise ValueError(f"Trailing text in Prolog term: {expr_str!r}")
    return result

def _bindings(var_dict):
    pairs = [f"{quote_atom(var)}={to_prolog_expr(val)}" for var, val in var_dict.items()]
    return "[" + ", ".join(pairs) + "]"

def _run(goal):
    """Run python_bridge:Goal binding R, and return R parsed"""
    query = f"python_bridge:{goal}, python_bridge:canonical_string(R, S)"
    result = list(prolog.query(query))
    if not result:
        raise RuntimeError(f"Prolog query failed: {query}")
    return from_prolog_expr(result[0]["S"])

# Core functions that interact with Prolog
def simplify(expr):
    """Simplify a logical expression"""
    return _run(f"py_simplify({to_prolog_expr(expr)}, R)")

def substitute(expr, var_dict):
    """Substitute variables in an expression (no simplification)"""
    if not var_dict:
        return expr
    return _run(f"multi_subst({to_prolog_expr(expr)}, {_bindings(var_dict)}, R)")

def process(expr, var_dict):
    """Substitute and simplify in one step"""
    return _run(f"process({to_prolog_expr(expr)}, {_bindings(var_dict or {})}, R)")

def _quantify(pred, domain, var, expr):
    domain_str = "[" + ", ".join(to_prolog_expr(val) for val in domain) + "]"
    result = _run(f"{pred}({domain_str}, {quote_atom(var)}, {to_prolog_expr(expr)}, R)")
    if isinstance(result, Const):
        return result.value == "true"
    return result

def forall_in(domain, var, expr):
    """Two-valued universal quantification over a finite domain.

    Returns True or False when every instance is constant. When another
    variable stays free it returns an expression instead (the simplified
    conjunction of the instances), so check the type. This is separate from
    the three-valued (K3) forall_kb/exists_kb in integration.pl."""
    return _quantify("forall_in", domain, var, expr)

def exists_in(domain, var, expr):
    """Two-valued existential quantification over a finite domain.

    Returns True, False, or a residual expression (see forall_in)."""
    return _quantify("exists_in", domain, var, expr)

# Convenience constructors
def TRUE():
    return Const(True)

def FALSE():
    return Const(False)

def V(name):
    return Var(name)

# Example usage
if __name__ == "__main__":
    a = V("a")
    b = V("b")
    
    # Create an expression: (a & b) | (a & ~b)
    expr = (a & b) | (a & ~b)
    print(f"Expression: {expr}")
    
    # Simplify
    simple = simplify(expr)
    print(f"Simplified: {simple}")
    
    # Substitute
    subst = substitute(expr, {"a": True, "b": False})
    print(f"Substituted: {subst}")
    
    # Process (substitute and simplify)
    result = process(expr, {"a": True, "b": False})
    print(f"Processed: {result}")
    
    # Quantifiers
    domain = [True, False]
    forall_expr = ForAll(domain, "x", V("x") | ~V("x"))
    print(f"{forall_expr} = {forall_expr.evaluate()}")
    
    exists_expr = Exists(domain, "x", V("x") & ~V("x"))
    print(f"{exists_expr} = {exists_expr.evaluate()}")