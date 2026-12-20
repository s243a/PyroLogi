#!/usr/bin/env python3
"""
test_symbolic.py - Unit tests for the symbolic logic module

Run with pytest:
    pytest -xvs tests/test_symbolic.py
"""

import os
import sys
import unittest

# Ensure the package is in the path
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))

from core.symbolic_logic import V, And, Or, Not, Impl, Equiv, TRUE, FALSE
from core.symbolic_logic import simplify, substitute, process

class TestSymbolicLogic(unittest.TestCase):
    """Test cases for symbolic logic functionality"""
    
    def test_constants(self):
        """Test boolean constants"""
        t = TRUE()
        f = FALSE()
        self.assertEqual(str(t), "true")
        self.assertEqual(str(f), "false")
    
    def test_variables(self):
        """Test variable creation"""
        a = V("a")
        b = V("b")
        self.assertEqual(str(a), "a")
        self.assertEqual(str(b), "b")
    
    def test_and(self):
        """Test AND operator"""
        a = V("a")
        b = V("b")
        expr = a & b
        self.assertEqual(str(expr), "(a & b)")
    
    def test_or(self):
        """Test OR operator"""
        a = V("a")
        b = V("b")
        expr = a | b
        self.assertEqual(str(expr), "(a | b)")
    
    def test_not(self):
        """Test NOT operator"""
        a = V("a")
        expr = ~a
        self.assertEqual(str(expr), "~a")
    
    def test_impl(self):
        """Test IMPLIES operator"""
        a = V("a")
        b = V("b")
        expr = Impl(a, b)
        self.assertEqual(str(expr), "(a -> b)")
    
    def test_equiv(self):
        """Test EQUIVALENT operator"""
        a = V("a")
        b = V("b")
        expr = Equiv(a, b)
        self.assertEqual(str(expr), "(a <-> b)")
    
    def test_complex_expression(self):
        """Test complex expression creation"""
        a = V("a")
        b = V("b")
        c = V("c")
        expr = (a & b) | (a & ~c) | (~a & b & c)
        self.assertEqual(str(expr), "(((a & b) | (a & ~c)) | ((~a & b) & c))")
    
    def test_simplify_identity(self):
        """Test simplification with identity laws"""
        a = V("a")
        t = TRUE()
        f = FALSE()
        
        # a AND true = a
        expr1 = a & t
        self.assertEqual(str(simplify(expr1)), "a")
        
        # a OR false = a
        expr2 = a | f
        self.assertEqual(str(simplify(expr2)), "a")
    
    def test_simplify_domination(self):
        """Test simplification with domination laws"""
        a = V("a")
        t = TRUE()
        f = FALSE()
        
        # a AND false = false
        expr1 = a & f
        self.assertEqual(str(simplify(expr1)), "false")
        
        # a OR true = true
        expr2 = a | t
        self.assertEqual(str(simplify(expr2)), "true")
    
    def test_simplify_complement(self):
        """Test simplification with complement laws"""
        a = V("a")
        
        # a AND (NOT a) = false
        expr1 = a & ~a
        self.assertEqual(str(simplify(expr1)), "false")
        
        # a OR (NOT a) = true
        expr2 = a | ~a
        self.assertEqual(str(simplify(expr2)), "true")
    
    def test_simplify_idempotent(self):
        """Test simplification with idempotent laws"""
        a = V("a")
        
        # a AND a = a
        expr1 = a & a
        self.assertEqual(str(simplify(expr1)), "a")
        
        # a OR a = a
        expr2 = a | a
        self.assertEqual(str(simplify(expr2)), "a")
    
    def test_simplify_double_negation(self):
        """Test simplification with double negation law"""
        a = V("a")
        
        # NOT (NOT a) = a
        expr = ~(~a)
        self.assertEqual(str(simplify(expr)), "a")
    
    def test_simplify_absorption(self):
        """Test simplification with absorption laws"""
        a = V("a")
        b = V("b")
        
        # a AND (a OR b) = a
        expr1 = a & (a | b)
        self.assertEqual(str(simplify(expr1)), "a")
        
        # a OR (a AND b) = a
        expr2 = a | (a & b)
        self.assertEqual(str(simplify(expr2)), "a")
    
    def test_simplify_de_morgan(self):
        """Test simplification with De Morgan's laws"""
        a = V("a")
        b = V("b")
        
        # The simplifier doesn't push negation inward: ~(a & b) is already
        # smaller than (~a | ~b), so either form is accepted, as long as it
        # has the same truth table as the De Morgan form.
        expr1 = ~(a & b)
        result1 = simplify(expr1)
        self.assertIn(str(result1), ("~(a & b)", "(~a | ~b)"))
        self.assertSameTruthTable(result1, ~a | ~b, ["a", "b"])

        expr2 = ~(a | b)
        result2 = simplify(expr2)
        self.assertIn(str(result2), ("~(a | b)", "(~a & ~b)"))
        self.assertSameTruthTable(result2, ~a & ~b, ["a", "b"])

    def assertSameTruthTable(self, left, right, names):
        """Check two expressions agree on every assignment (via process)"""
        from itertools import product
        for values in product([True, False], repeat=len(names)):
            binding = dict(zip(names, values))
            self.assertEqual(str(process(left, binding)),
                             str(process(right, binding)), binding)
    
    def test_simplify_complex(self):
        """Test simplification of complex expressions"""
        a = V("a")
        b = V("b")
        
        # (a AND b) OR (a AND (NOT b)) = a
        expr = (a & b) | (a & ~b)
        self.assertEqual(str(simplify(expr)), "a")
    
    def test_substitute_single(self):
        """Test single variable substitution"""
        a = V("a")
        b = V("b")
        
        expr = a & b
        result = substitute(expr, {"a": TRUE()})
        self.assertEqual(str(result), "(true & b)")
    
    def test_substitute_multiple(self):
        """Test multiple variable substitution"""
        a = V("a")
        b = V("b")
        c = V("c")
        
        expr = (a & b) | c
        result = substitute(expr, {"a": TRUE(), "b": FALSE(), "c": TRUE()})
        self.assertEqual(str(result), "((true & false) | true)")
    
    def test_process(self):
        """Test process (substitute and simplify)"""
        a = V("a")
        b = V("b")
        
        expr = (a & b) | (a & ~b)
        result = process(expr, {"a": TRUE(), "b": FALSE()})
        self.assertEqual(str(result), "true")

if __name__ == "__main__":
    unittest.main()