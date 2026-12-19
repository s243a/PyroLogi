#!/usr/bin/env python3
"""
test_context_micro.py - Test the contextual and microtheory systems
"""

import os
import sys

# Add the parent directory to the path for imports
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))

# Import from the core module
from core.contextual_relations import assert_in_context, in_relation
from core.knowledge import assert_is_a, is_a

# Test microtheories only if enabled
test_microtheories = True
if test_microtheories:
    # Adjust import path as needed
    from core.microtheory import assert_microtheory, assert_in_microtheory, in_microtheory

def test_contextual_relations():
    """Test the contextual relations functionality"""
    print("\n=== Testing Contextual Relations ===")
    
    # Create a taxonomy within contexts
    assert_is_a("eagle", "bird")
    assert_is_a("salmon", "fish")
    
    # Assign contexts
    assert_in_context("eagle", "air")
    assert_in_context("bird", "air")
    assert_in_context("salmon", "water")
    assert_in_context("fish", "water")
    
    # Test contextual relations
    eagle_bird_air = in_relation("eagle", "bird", "air")
    salmon_fish_water = in_relation("salmon", "fish", "water")
    cross_context = in_relation("eagle", "fish", "water")
    
    print(f"Is eagle a bird in air context? {eagle_bird_air}")
    print(f"Is salmon a fish in water context? {salmon_fish_water}")
    print(f"Is eagle a fish in water context? {cross_context}")
    
    return eagle_bird_air and salmon_fish_water and not cross_context

def test_microtheories():
    """Test the microtheory functionality"""
    if not test_microtheories:
        print("\n=== Microtheory Testing Disabled ===")
        return None
        
    print("\n=== Testing Microtheories ===")
    
    # Create microtheories
    assert_microtheory("biology")
    assert_microtheory("physics")
    
    # Associate entities with microtheories
    assert_in_microtheory("cell", "biology")
    assert_in_microtheory("atom", "physics")
    
    # Test basic membership
    cell_in_biology = in_microtheory("cell", "biology")
    atom_in_physics = in_microtheory("atom", "physics")
    cross_mt = in_microtheory("cell", "physics")
    
    print(f"Is cell in biology microtheory? {cell_in_biology}")
    print(f"Is atom in physics microtheory? {atom_in_physics}")
    print(f"Is cell in physics microtheory? {cross_mt}")
    
    return cell_in_biology and atom_in_physics and not cross_mt

def main():
    """Run all tests"""
    print("Contextual and Microtheory System Test")
    print("=====================================")
    
    cr_result = test_contextual_relations()
    mt_result = test_microtheories()
    
    print("\n=== Test Results ===")
    print(f"Contextual Relations: {'PASS' if cr_result else 'FAIL'}")
    if mt_result is None:
        print(f"Microtheories: SKIPPED")
    else:
        print(f"Microtheories: {'PASS' if mt_result else 'FAIL'}")
    
    if cr_result and (mt_result is True or mt_result is None):
        print("\nTests PASSED!")
        return 0
    else:
        print("\nSome tests FAILED.")
        return 1

if __name__ == "__main__":
    sys.exit(main())