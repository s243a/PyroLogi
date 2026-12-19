#!/usr/bin/env python3
"""
integration_examples.py - Examples of integrating symbolic logic with knowledge representation

This script demonstrates how to use the PyroLogi library to combine symbolic
boolean logic with knowledge representation concepts.
"""

import os
import sys

# Ensure the package is in the path
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))

from core.symbolic import V, And, Or, Not, Impl, Equiv, TRUE, FALSE
from core.symbolic import simplify, substitute, process
from core.knowledge import assert_is_a, assert_typically, assert_exception
from core.knowledge import is_a, typically, can_fly, typically_can_fly
from core.knowledge import assert_attribute, get_attribute, print_knowledge_base
from core.knowledge import Maybe, Just, Nothing

def setup_knowledge_base():
    """Set up a sample knowledge base for the examples"""
    print("Setting up knowledge base...")
    
    # Taxonomy
    assert_is_a("eagle", "bird")
    assert_is_a("sparrow", "bird")
    assert_is_a("penguin", "bird")
    assert_is_a("ostrich", "bird")
    assert_is_a("bird", "animal")
    assert_is_a("dog", "animal")
    assert_is_a("cat", "animal")
    
    # Default reasoning with typically
    assert_typically("can_fly(bird)")
    assert_exception("can_fly(penguin)")
    assert_exception("can_fly(ostrich)")
    
    # Attributes
    assert_attribute("bird", "has_wings", "true")
    assert_attribute("bird", "has_feathers", "true")
    assert_attribute("animal", "has_eyes", "true")
    
    print("Knowledge base setup complete.\n")

def example1_basic_queries():
    """Basic knowledge base queries"""
    print("\nExample 1: Basic Knowledge Base Queries")
    print("---------------------------------------")
    
    # Taxonomy queries
    print(f"Is an eagle a bird? {is_a('eagle', 'bird')}")
    print(f"Is an eagle an animal? {is_a('eagle', 'animal')}")
    print(f"Is a dog a bird? {is_a('dog', 'bird')}")
    
    # Typically queries
    print(f"Can birds typically fly? {typically('can_fly(bird)')}")
    print(f"Can an eagle typically fly? {typically_can_fly('eagle')}")
    print(f"Can a penguin typically fly? {typically_can_fly('penguin')}")
    
    # Maybe queries
    print(f"Can an eagle fly? {can_fly('eagle')}")
    print(f"Can a penguin fly? {can_fly('penguin')}")
    print(f"Can a dog fly? {can_fly('dog')}")
    
    # Attribute queries
    print(f"Do eagles have wings? {get_attribute('eagle', 'has_wings')}")
    print(f"Do eagles have eyes? {get_attribute('eagle', 'has_eyes')}")

def example2_symbolic_expressions():
    """Using symbolic boolean expressions"""
    print("\nExample 2: Symbolic Boolean Expressions")
    print("--------------------------------------")
    
    # Create variables for logical expressions
    is_bird = V("is_bird")
    can_fly_var = V("can_fly")
    has_wings = V("has_wings")
    
    # Create a logical expression: if something is a bird and can fly, it has wings
    expr = (is_bird & can_fly_var).implies(has_wings)
    print(f"Expression: {expr}")
    
    # Simplify the expression
    simplified = simplify(expr)
    print(f"Simplified: {simplified}")
    
    # Substitute values
    substituted = substitute(expr, {"is_bird": TRUE(), "can_fly": TRUE()})
    print(f"Substituted (bird that can fly): {substituted}")
    
    # Process (substitute and simplify)
    result = process(expr, {"is_bird": TRUE(), "can_fly": FALSE()})
    print(f"Processed (bird that cannot fly): {result}")

def example3_integration():
    """Integrating symbolic logic with knowledge representation"""
    print("\nExample 3: Integration of Logic and Knowledge")
    print("--------------------------------------------")
    
    # Create a more complex query using both symbolic logic and knowledge representation
    
    print("Query: Is it true that all birds that can fly have wings?")
    
    # This would typically be implemented through the integration.pl module
    # Here we'll simulate the integration logic in Python
    
    # Get all birds
    birds = ["eagle", "sparrow", "penguin", "ostrich"]
    
    # Check if all birds that can fly have wings
    all_flying_birds_have_wings = True
    for bird in birds:
        fly_ability = can_fly(bird)
        has_wings = get_attribute(bird, "has_wings")
        
        if isinstance(fly_ability, Just) and fly_ability.value is True:
            print(f"{bird} can fly and has wings: {has_wings == 'true'}")
            if has_wings != "true":
                all_flying_birds_have_wings = False
    
    print(f"All birds that can fly have wings: {all_flying_birds_have_wings}")

def example4_maybe_type():
    """Working with the Maybe type for uncertainty"""
    print("\nExample 4: Maybe Type for Uncertainty")
    print("-----------------------------------")
    
    # Create Maybe values
    m1 = Just(True)
    m2 = Just(False)
    m3 = Nothing()
    
    print(f"m1: {m1}")
    print(f"m2: {m2}")
    print(f"m3: {m3}")
    
    # Check flying ability with Maybe type
    eagle_fly = can_fly("eagle")
    penguin_fly = can_fly("penguin")
    unicorn_fly = can_fly("unicorn")  # Not in KB
    
    print(f"Eagle can fly: {eagle_fly}")
    print(f"Penguin can fly: {penguin_fly}")
    print(f"Unicorn can fly: {unicorn_fly}")
    
    # Working with Maybe values
    def process_maybe(maybe_val):
        if isinstance(maybe_val, Just):
            if maybe_val.value:
                return "Definitely can fly"
            else:
                return "Definitely cannot fly"
        else:  # Nothing
            return "Unknown if it can fly"
    
    print(f"Eagle: {process_maybe(eagle_fly)}")
    print(f"Penguin: {process_maybe(penguin_fly)}")
    print(f"Unicorn: {process_maybe(unicorn_fly)}")

def main():
    """Run all examples"""
    print("PyroLogi - Integration Examples")
    print("===============================")
    
    # Setup the knowledge base
    setup_knowledge_base()
    
    # Run the examples
    example1_basic_queries()
    example2_symbolic_expressions()
    example3_integration()
    example4_maybe_type()
    
    print("\nKnowledge Base Contents:")
    print_knowledge_base()
    
    print("\nDone.")

if __name__ == "__main__":
    main()