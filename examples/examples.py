#!/usr/bin/env python3
"""
Examples of using the symbolic logic system from Python
"""

from symbolic_logic import V, Not, And, Or, Impl, Equiv, TRUE, FALSE
from symbolic_logic import simplify, substitute, process, ForAll, Exists

def example1():
    """Basic expression creation and simplification"""
    print("\nExample 1: Basic expression creation and simplification")
    print("------------------------------------------------")
    
    # Create variables
    a = V("a")
    b = V("b")
    
    # Create an expression: (a & b) | (a & ~b)
    expr = (a & b) | (a & ~b)
    print(f"Original: {expr}")
    
    # Simplify
    simple = simplify(expr)
    print(f"Simplified: {simple}")  # Should be 'a'

def example2():
    """Working with variables and constants"""
    print("\nExample 2: Working with variables and constants")
    print("------------------------------------------------")
    
    p = V("p")
    q = V("q")
    r = V("r")
    
    # Constants
    t = TRUE()
    f = FALSE()
    
    # Create expressions with constants
    expr1 = p & t  # p AND true
    expr2 = p | f  # p OR false
    expr3 = p & f  # p AND false
    expr4 = p | t  # p OR true
    
    print(f"p & true = {expr1} → simplified: {simplify(expr1)}")
    print(f"p | false = {expr2} → simplified: {simplify(expr2)}")
    print(f"p & false = {expr3} → simplified: {simplify(expr3)}")
    print(f"p | true = {expr4} → simplified: {simplify(expr4)}")