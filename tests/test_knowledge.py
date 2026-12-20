#!/usr/bin/env python3
"""
test_knowledge.py - Unit tests for the knowledge representation module

Run with pytest:
    pytest -xvs tests/test_knowledge.py
"""

import os
import sys
import unittest

# Ensure the package is in the path
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))

from core.knowledge import assert_is_a, is_a
from core.knowledge import assert_typically, typically
from core.knowledge import assert_exception, assert_known_false
from core.knowledge import assert_attribute, get_attribute
from core.knowledge import can_fly, typically_can_fly
from core.knowledge import Maybe, Just, Nothing

class TestKnowledgeRepresentation(unittest.TestCase):
    """Test cases for knowledge representation functionality"""
    
    def setUp(self):
        """Set up a test knowledge base before each test"""
        # Clear existing knowledge base (would depend on your implementation)
        
        # Set up taxonomy
        assert_is_a("eagle", "bird")
        assert_is_a("sparrow", "bird")
        assert_is_a("penguin", "bird")
        assert_is_a("bird", "animal")
        assert_is_a("dog", "animal")
        
        # Set up typical behaviors
        assert_typically("can_fly(bird)")
        assert_exception("can_fly(penguin)")
        assert_known_false("can_fly(penguin)")
        
        # Set up attributes
        assert_attribute("bird", "has_wings", "true")
        assert_attribute("animal", "has_eyes", "true")
    
    def test_is_a_direct(self):
        """Test direct is_a relationships"""
        self.assertTrue(is_a("eagle", "bird"))
        self.assertTrue(is_a("penguin", "bird"))
        self.assertTrue(is_a("bird", "animal"))
    
    def test_is_a_transitive(self):
        """Test transitive is_a relationships"""
        self.assertTrue(is_a("eagle", "animal"))
        self.assertTrue(is_a("penguin", "animal"))
    
    def test_is_a_reflexive(self):
        """Test reflexive is_a relationships"""
        self.assertTrue(is_a("eagle", "eagle"))
        self.assertTrue(is_a("animal", "animal"))
    
    def test_is_a_negative(self):
        """Test negative is_a cases"""
        self.assertFalse(is_a("eagle", "dog"))
        self.assertFalse(is_a("dog", "bird"))
        self.assertFalse(is_a("animal", "bird"))  # Hierarchy goes the other way
    
    def test_typically(self):
        """Test typically predicate"""
        self.assertTrue(typically("can_fly(bird)"))
        self.assertFalse(typically("can_fly(penguin)"))  # Exception
    
    def test_attribute_direct(self):
        """Test direct attribute inheritance"""
        self.assertEqual(get_attribute("bird", "has_wings"), "true")
        self.assertEqual(get_attribute("animal", "has_eyes"), "true")
    
    def test_attribute_inheritance(self):
        """Test attribute inheritance"""
        self.assertEqual(get_attribute("eagle", "has_wings"), "true")
        self.assertEqual(get_attribute("eagle", "has_eyes"), "true")
        self.assertEqual(get_attribute("penguin", "has_wings"), "true")
    
    def test_maybe_type_direct(self):
        """Test Maybe type with direct queries"""
        eagle_fly = can_fly("eagle")
        penguin_fly = can_fly("penguin")
        dog_fly = can_fly("dog")
        
        self.assertIsInstance(eagle_fly, Just)
        self.assertTrue(eagle_fly.value)
        
        self.assertIsInstance(penguin_fly, Just)
        self.assertFalse(penguin_fly.value)
        
        self.assertIsInstance(dog_fly, Nothing)
    
    def test_typically_can_fly(self):
        """Test the typically_can_fly helper function"""
        self.assertTrue(typically_can_fly("eagle"))
        self.assertFalse(typically_can_fly("penguin"))
        
        # Add a new bird and check default behavior
        assert_is_a("robin", "bird")
        self.assertTrue(typically_can_fly("robin"))
        
        # Add an exception and check again
        assert_exception("can_fly(robin)")
        self.assertFalse(typically_can_fly("robin"))
        # The exception blocks the default but states no negative
        self.assertEqual(can_fly("robin"), Nothing())
    
    def _known_false(self):
        from core.knowledge import prolog
        return [str(r["F"]) for r in prolog.query("known_false(F)")]
    
    def test_known_false_asserts_one_ground_fact(self):
        """assert_known_false reads its text as one ground fact"""
        self.assertTrue(assert_known_false("can_fly(kiwi)"))
        self.assertIn("can_fly(kiwi)", self._known_false())
        assert_is_a("kiwi", "bird")
        self.assertEqual(can_fly("kiwi"), Just(False))
    
    def test_known_false_rejects_other_text(self):
        """Malformed, nonground or query-shaped text asserts nothing"""
        before = self._known_false()
        for text in ["can_fly(", "can_fly(X)", "_",
                     "can_fly(a)), retractall(known_false(_)",
                     "can_fly(a). can_fly(b)", "can_fly(a) :- true, x(Y)",
                     "'unclosed"]:
            self.assertFalse(assert_known_false(text), text)
            self.assertEqual(self._known_false(), before, text)
    
    def test_adding_new_knowledge(self):
        """Test adding new knowledge dynamically"""
        # Add a new animal
        assert_is_a("fish", "animal")
        assert_attribute("fish", "has_gills", "true")
        
        # Check the new knowledge
        self.assertTrue(is_a("fish", "animal"))
        self.assertEqual(get_attribute("fish", "has_gills"), "true")
        self.assertEqual(get_attribute("fish", "has_eyes"), "true")  # Inherited
        
        # Add a specific fish
        assert_is_a("salmon", "fish")
        
        # Check inheritance
        self.assertTrue(is_a("salmon", "fish"))
        self.assertTrue(is_a("salmon", "animal"))
        self.assertEqual(get_attribute("salmon", "has_gills"), "true")
    
    def test_maybe_equality(self):
        """Test equality operators for Maybe type"""
        just_true1 = Just(True)
        just_true2 = Just(True)
        just_false = Just(False)
        nothing1 = Nothing()
        nothing2 = Nothing()
        
        # Same values should be equal
        self.assertEqual(just_true1, just_true2)
        self.assertEqual(nothing1, nothing2)
        
        # Different values should not be equal
        self.assertNotEqual(just_true1, just_false)
        self.assertNotEqual(just_true1, nothing1)
        self.assertNotEqual(just_false, nothing1)
    
    def test_maybe_string_representation(self):
        """Test string representation of Maybe types"""
        just_true = Just(True)
        just_false = Just(False)
        nothing = Nothing()
        
        self.assertEqual(str(just_true), "Just(True)")
        self.assertEqual(str(just_false), "Just(False)")
        self.assertEqual(str(nothing), "Nothing")

if __name__ == "__main__":
    unittest.main()