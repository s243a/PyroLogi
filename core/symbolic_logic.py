#!/usr/bin/env python3
"""
symbolic_logic.py - Python wrapper for Prolog symbolic logic engine

This module provides a Python interface to the Prolog-based symbolic logic
system for Boolean expression simplification and substitution.

Requirements:
    - SWI-Prolog installed and in PATH
    - pyswip (pip install pyswip)
"""

import os
from typing import Dict, List, Union, Any
from pyswip import Prolog

# Initialize the Prolog engine
prolog = Prolog()

# Path to the Prolog file - adjust as needed
PROLOG_FILE = os.path.join(os.path.dirname(__file__), "prolog", "boolean_logic.pl")

# Load Prolog function
def load_prolog():
    """Load the Prolog program"""
    if os.path.exists(PROLOG_FILE):
        # Try using full path with explicit query
        path = os.path.abspath(PROLOG_FILE).replace('\\', '/')
        # Use double quotes for the path
        query = f'consult("{path}")'
        list(prolog.query(query))
    else:
        raise FileNotFoundError(f"Prolog file not found: {PROLOG_FILE}")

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
    """Variable expression"""
    def __init__(self, name):
        self.name = name
    
    def __str__(self):
        return self.name
    
    def to_prolog(self):
        return self.name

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


class And(Expr):
    """Conjunction expression"""
    def __init__(self, left, right):
        self.left = left
        self.right = right
    
    def __str__(self):
        return f"({self.left} & {self.right})"
    
    def to_prolog(self):
        return f"({to_prolog_expr(self.left)} and {to_prolog_expr(self.right)})"  # Add back parentheses

class Or(Expr):
    """Disjunction expression"""
    def __init__(self, left, right):
        self.left = left
        self.right = right
    
    def __str__(self):
        return f"({self.left} | {self.right})"
    
    def to_prolog(self):
        return f"({to_prolog_expr(self.left)} or {to_prolog_expr(self.right)})"  # Add back parentheses

class Not(Expr):
    """Negation expression"""
    def __init__(self, expr):
        self.expr = expr
    
    def __str__(self):
        if isinstance(self.expr, (And, Or)):
            return f"~({self.expr})"
        return f"~{self.expr}"
    
    def to_prolog(self):
        inner_prolog = to_prolog_expr(self.expr)
        # Always wrap the negated expression in parentheses when converting to Prolog
        return f"not({inner_prolog})"

class Impl(Expr):
    """Implication expression"""
    def __init__(self, left, right):
        self.left = left
        self.right = right
    
    def __str__(self):
        return f"({self.left} -> {self.right})"
    
    def to_prolog(self):
        return f"({to_prolog_expr(self.left)} impl {to_prolog_expr(self.right)})"
# In the Expr base class (before the method definitions):

class Equiv(Expr):
    """Equivalence expression"""
    def __init__(self, left, right):
        self.left = left
        self.right = right
    
    def __str__(self):
        return f"({self.left} <-> {self.right})"
    
    def to_prolog(self):
        return f"({to_prolog_expr(self.left)} equiv {to_prolog_expr(self.right)})"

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

# Helper function to convert Python objects to Prolog strings
def to_prolog_expr(expr):
    """Convert a Python expression to Prolog syntax"""
    if isinstance(expr, Expr):
        return expr.to_prolog()
    elif expr is True:
        return "true"
    elif expr is False:
        return "false"
    elif isinstance(expr, str):
        return expr
    elif isinstance(expr, bool):
        return "true" if expr else "false"
    else:
        return str(expr)

# Helper function to parse Prolog result back to Python objects
def from_prolog_expr(expr_str):
    """Convert a Prolog expression string back to a Python object"""
    # Handle constants and simple negations
    if expr_str == "true":
        return Const(True)
    elif expr_str == "false":
        return Const(False)
    elif expr_str == "not false":
        return Const(True)  # ~false = true
    elif expr_str == "not true":
        return Const(False)  # ~true = false
    
    # Check for Prolog-style function notation
    if '(' in expr_str and expr_str.endswith(')'):
        # Find the function name and arguments
        func_name_end = expr_str.find('(')
        func_name = expr_str[:func_name_end]
        args_str = expr_str[func_name_end+1:-1]
        
        # Split arguments (handling nested expressions)
        args = split_args(args_str)
        
        if func_name == "and" and len(args) == 2:
            return And(from_prolog_expr(args[0]), from_prolog_expr(args[1]))
        elif func_name == "or" and len(args) == 2:
            return Or(from_prolog_expr(args[0]), from_prolog_expr(args[1]))
        elif func_name == "not" and len(args) == 1:
            return Not(from_prolog_expr(args[0]))
        elif func_name == "impl" and len(args) == 2:
            return Impl(from_prolog_expr(args[0]), from_prolog_expr(args[1]))
        elif func_name == "equiv" and len(args) == 2:
            return Equiv(from_prolog_expr(args[0]), from_prolog_expr(args[1]))
    
    # Handle infix notation (fallback)
    elif expr_str.startswith("not "):
        inner = expr_str[4:]
        inner_expr = from_prolog_expr(inner)
        # Handle special cases where not can be simplified immediately
        if isinstance(inner_expr, Const):
            if inner_expr.value == "true":
                return Const(False)
            elif inner_expr.value == "false":
                return Const(True)
        return Not(inner_expr)
    elif " and " in expr_str:
        left, right = expr_str.split(" and ", 1)
        return And(from_prolog_expr(left), from_prolog_expr(right))
    elif " or " in expr_str:
        left, right = expr_str.split(" or ", 1)
        return Or(from_prolog_expr(left), from_prolog_expr(right))
    elif " impl " in expr_str:
        left, right = expr_str.split(" impl ", 1)
        return Impl(from_prolog_expr(left), from_prolog_expr(right))
    elif " equiv " in expr_str:
        left, right = expr_str.split(" equiv ", 1)
        return Equiv(from_prolog_expr(left), from_prolog_expr(right))
    
    # Default to variable
    return Var(expr_str)
def split_args(args_str):
    """Split argument string respecting nested parentheses"""
    args = []
    current_arg = ""
    paren_count = 0
    
    for char in args_str:
        if char == '(':
            paren_count += 1
        elif char == ')':
            paren_count -= 1
        elif char == ',' and paren_count == 0:
            args.append(current_arg.strip())
            current_arg = ""
            continue
        
        current_arg += char
    
    if current_arg:
        args.append(current_arg.strip())
    
    return args
    
# Core functions that interact with Prolog
def simplify(expr):
    """Simplify a logical expression"""
    query = f"simplify({to_prolog_expr(expr)}, X)"
    result = list(prolog.query(query))
    if result:
        return from_prolog_expr(result[0]["X"])
    return expr

def substitute(expr, var_dict):
    """Substitute variables in an expression"""
    if isinstance(var_dict, dict):
        items = list(var_dict.items())
        if len(items) == 1:
            var, val = items[0]
            query = f"subst({to_prolog_expr(expr)}, {var}, {to_prolog_expr(val)}, X)"
            result = list(prolog.query(query))
            if result:
                return from_prolog_expr(result[0]["X"])
        else:
            subst_list = [f"{var}={to_prolog_expr(val)}" for var, val in items]
            subst_str = "[" + ", ".join(subst_list) + "]"
            query = f"multi_subst({to_prolog_expr(expr)}, {subst_str}, X)"
            result = list(prolog.query(query))
            if result:
                return from_prolog_expr(result[0]["X"])
    return expr

def process(expr, var_dict):
    """Substitute and simplify in one step"""
    if isinstance(var_dict, dict):
        subst_list = [f"{var}={to_prolog_expr(val)}" for var, val in var_dict.items()]
        subst_str = "[" + ", ".join(subst_list) + "]"
        query = f"process({to_prolog_expr(expr)}, {subst_str}, X)"
        result = list(prolog.query(query))
        if result:
            return from_prolog_expr(result[0]["X"])
    return expr

def forall_in(domain, var, expr):
    """Universal quantification over a finite domain"""
    domain_str = "[" + ", ".join([to_prolog_expr(val) for val in domain]) + "]"
    query = f"forall_in({domain_str}, {var}, {to_prolog_expr(expr)}, X)"
    result = list(prolog.query(query))
    if result:
        return result[0]["X"] == "true"
    return False

def exists_in(domain, var, expr):
    """Existential quantification over a finite domain"""
    domain_str = "[" + ", ".join([to_prolog_expr(val) for val in domain]) + "]"
    query = f"exists_in({domain_str}, {var}, {to_prolog_expr(expr)}, X)"
    result = list(prolog.query(query))
    if result:
        return result[0]["X"] == "true"
    return False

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