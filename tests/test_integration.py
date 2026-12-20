#!/usr/bin/env python3
"""
test_integration.py - Unit tests for the integration between symbolic logic and knowledge representation

Run with pytest:
    pytest -xvs tests/test_integration.py
"""

import os
import sys
import unittest

# Ensure the package is in the path
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))

from core.symbolic_logic import V, And, Or, Not, Impl, Equiv, TRUE, FALSE
from core.symbolic_logic import simplify, substitute, process
from core.knowledge import assert_is_a, is_a
from core.knowledge import assert_typically, typically
from core.knowledge import assert_exception, assert_known_false
from core.knowledge import assert_attribute, get_attribute
from core.knowledge import can_fly, typically_can_fly
from core.knowledge import Maybe, Just, Nothing

class TestIntegration(unittest.TestCase):
    """Test cases for integration between symbolic logic and knowledge representation"""
    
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
        assert_attribute("dog", "barks", "true")
    
    def test_simple_inference(self):
        """Test simple inference combining knowledge and logic"""
        # If X is a bird and X can fly, then X has wings
        
        # Create variables
        x_is_bird = V("x_is_bird")
        x_can_fly = V("x_can_fly")
        x_has_wings = V("x_has_wings")
        
        # Create the rule
        rule = (x_is_bird & x_can_fly).implies(x_has_wings)
        
        # Verify the rule is correct
        self.assertEqual(str(rule), "((x_is_bird & x_can_fly) -> x_has_wings)")
        
        # Now check with concrete values
        for animal in ["eagle", "sparrow", "penguin", "dog"]:
            # Get the facts from the knowledge base
            is_bird_fact = is_a(animal, "bird")
            can_fly_fact = isinstance(can_fly(animal), Just) and can_fly(animal).value
            has_wings_fact = get_attribute(animal, "has_wings") == "true"
            
            # Substitute into the rule
            result = process(rule, {
                "x_is_bird": is_bird_fact, 
                "x_can_fly": can_fly_fact, 
                "x_has_wings": has_wings_fact
            })
            
            # The rule should always evaluate to true when we use real knowledge
            self.assertEqual(str(result), "true", f"Rule failed for {animal}")
    
    def test_complex_inference(self):
        """Test more complex inference combining knowledge and logic"""
        # A more complex rule: 
        # If X is a bird, then (X can fly OR X is a penguin)
        
        # Create variables
        x_is_bird = V("x_is_bird")
        x_can_fly = V("x_can_fly")
        x_is_penguin = V("x_is_penguin")
        
        # Create the rule
        rule = x_is_bird.implies(x_can_fly | x_is_penguin)
        
        # Now check with concrete values
        for animal in ["eagle", "sparrow", "penguin", "dog"]:
            # Get the facts from the knowledge base
            is_bird_fact = is_a(animal, "bird")
            can_fly_fact = isinstance(can_fly(animal), Just) and can_fly(animal).value
            is_penguin_fact = animal == "penguin"
            
            # Substitute into the rule
            result = process(rule, {
                "x_is_bird": is_bird_fact, 
                "x_can_fly": can_fly_fact, 
                "x_is_penguin": is_penguin_fact
            })
            
            # The rule should evaluate to true for all animals in our KB
            self.assertEqual(str(result), "true", f"Rule failed for {animal}")
    
    def test_default_reasoning_with_logic(self):
        """Test combining default reasoning with symbolic logic"""
        # Create a rule using typically
        # If X is a bird, then X typically can fly
        
        # For each animal, check if the default reasoning is correct
        for animal in ["eagle", "sparrow", "penguin", "dog"]:
            is_bird = is_a(animal, "bird")
            should_fly = typically_can_fly(animal)
            
            # There are two correct cases:
            # 1. Not a bird (dog) - rule doesn't apply
            # 2. Bird (eagle, sparrow) that typically flies
            # 3. Bird (penguin) with exception - doesn't fly
            
            if not is_bird:
                # Not a bird, rule doesn't apply
                pass
            elif animal == "penguin":
                # A bird with exception
                self.assertFalse(should_fly)
            else:
                # A normal bird
                self.assertTrue(should_fly)
    
    def test_maybe_integration(self):
        """Test integration of Maybe type with symbolic logic"""
        # We need to handle cases where the knowledge is uncertain
        
        # Add an animal with uncertain flying ability
        assert_is_a("bat", "animal")  # Not a bird in our KB
        
        # For each animal, check their flying ability
        for animal in ["eagle", "penguin", "bat"]:
            flying_ability = can_fly(animal)
            
            if animal == "eagle":
                self.assertEqual(flying_ability, Just(True))
            elif animal == "penguin":
                self.assertEqual(flying_ability, Just(False))
            elif animal == "bat":
                # Not a bird, so flying ability is unknown in our KB
                self.assertEqual(flying_ability, Nothing())
    
    def test_attribute_integration(self):
        """Test integration of attributes with symbolic logic"""
        # Create rule: If X is an animal and X barks, then X is a dog
        
        # Create variables
        x_is_animal = V("x_is_animal")
        x_barks = V("x_barks")
        x_is_dog = V("x_is_dog")
        
        # Create the rule
        rule = (x_is_animal & x_barks).implies(x_is_dog)
        
        # Check with concrete values
        for animal in ["dog", "eagle", "penguin"]:
            # Get the facts from the knowledge base
            is_animal_fact = is_a(animal, "animal")
            barks_fact = get_attribute(animal, "barks") == "true"
            is_dog_fact = animal == "dog"
            
            # Substitute into the rule
            result = process(rule, {
                "x_is_animal": is_animal_fact, 
                "x_barks": barks_fact, 
                "x_is_dog": is_dog_fact
            })
            
            # The rule should evaluate to true for all animals in our KB
            self.assertEqual(str(result), "true", f"Rule failed for {animal}")

if __name__ == "__main__":
    unittest.main()