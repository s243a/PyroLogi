#!/usr/bin/env python3
"""
knowledge.py - Python wrapper for Prolog knowledge representation

This module provides a Python interface to the Prolog-based knowledge
representation system with support for taxonomies (is_a), default reasoning
(typically), and uncertainty handling (maybe).

Requirements:
    - SWI-Prolog installed and in PATH
    - pyswip (pip install pyswip)
"""

import os
from typing import Dict, List, Union, Any, Optional, Tuple
from pyswip import Prolog

# Initialize the Prolog engine
prolog = Prolog()

# Path to the Prolog files - adjust as needed
PROLOG_DIR = os.path.join(os.path.dirname(__file__), "prolog")
KNOWLEDGE_FILE = os.path.join(PROLOG_DIR, "knowledge_rep.pl")

# Or alternatively, normalize the paths for PySwip:
# In the load_prolog() function:
def load_prolog():
    """Load the Prolog program"""
    if os.path.exists(KNOWLEDGE_FILE):
        # Try using full path with explicit query
        path = os.path.abspath(KNOWLEDGE_FILE).replace('\\', '/')
        # Use double quotes for the path
        query = f'consult("{path}")'
        list(prolog.query(query))
    else:
        raise FileNotFoundError(f"Prolog file not found: {KNOWLEDGE_FILE}")

load_prolog()

# Maybe class to represent uncertainty
class Maybe:
    """
    Represents a value that might be known (inspired by Haskell's Maybe type).
    
    Can be:
    - Just(value): The value is known
    - Nothing: The value is unknown
    """
    @staticmethod
    def just(value):
        """Create a Just value"""
        return Just(value)
    
    @staticmethod
    def nothing():
        """Create a Nothing value"""
        return Nothing()

class Just(Maybe):
    """Represents a known value"""
    def __init__(self, value):
        self.value = value
    
    def __str__(self):
        return f"Just({self.value})"
    
    def __eq__(self, other):
        if isinstance(other, Just):
            return self.value == other.value
        return False

class Nothing(Maybe):
    """Represents an unknown value"""
    def __str__(self):
        return "Nothing"
    
    def __eq__(self, other):
        return isinstance(other, Nothing)

# Taxonomy (is_a) operations
def assert_is_a(entity: str, category: str) -> bool:
    """
    Assert that entity is_a category
    
    Args:
        entity: The entity name
        category: The category name
        
    Returns:
        bool: True if assertion was successful
    """
    query = f"assert_is_a({entity}, {category})"
    list(prolog.query(query))
    return True

def is_a(entity: str, category: str) -> bool:
    """
    Check if entity is_a category
    
    Args:
        entity: The entity name
        category: The category name
        
    Returns:
        bool: True if entity is_a category
    """
    query = f"is_a({entity}, {category})"
    return bool(list(prolog.query(query)))

# Typically operations
def assert_typically(fact: str) -> bool:
    """
    Assert a typical case
    
    Args:
        fact: The fact that is typically true
        
    Returns:
        bool: True if assertion was successful
    """
    query = f"assert_typically({fact})"
    list(prolog.query(query))
    return True

def assert_exception(fact: str) -> bool:
    """
    Assert an exception to a typical case
    
    Args:
        fact: The fact that is an exception
        
    Returns:
        bool: True if assertion was successful
    """
    query = f"assert_exception({fact})"
    list(prolog.query(query))
    return True

def _quote_atom(text: str) -> str:
    """Write a Python string as a quoted Prolog atom (as
    symbolic_logic.quote_atom does), so it reaches Prolog as data."""
    out = []
    for ch in str(text):
        if ch == "\\":
            out.append("\\\\")
        elif ch == "'":
            out.append("\\'")
        elif ord(ch) < 0x20 or ord(ch) == 0x7f:
            out.append(f"\\x{ord(ch):x}\\")
        else:
            out.append(ch)
    return "'" + "".join(out) + "'"

def assert_known_false(fact: str) -> bool:
    """
    State that a fact is false (explicit negative evidence). An exception
    only blocks a default; this is what makes can_fly give Just(False).
    
    The text is passed to Prolog as data and read there as exactly one
    ground fact; it is never run as a query.
    
    Args:
        fact: The fact that is false, e.g. "can_fly(penguin)"
        
    Returns:
        bool: True if the fact was asserted, False if the text isn't one
        ground fact (nothing is asserted then)
    """
    query = f"assert_known_false_text({_quote_atom(fact)})"
    return bool(list(prolog.query(query)))

def typically(fact: str) -> bool:
    """
    Check if a fact is typically true
    
    Args:
        fact: The fact to check
        
    Returns:
        bool: True if fact is typically true
    """
    query = f"typically({fact})"
    return bool(list(prolog.query(query)))

# Attribute operations
def assert_attribute(entity: str, attribute: str, value: Any) -> bool:
    """
    Assert that entity has attribute with value
    
    Args:
        entity: The entity name
        attribute: The attribute name
        value: The attribute value
        
    Returns:
        bool: True if assertion was successful
    """
    query = f"assert(has_attr({entity}, {attribute}, {value}))"
    list(prolog.query(query))
    return True

def get_attribute(entity: str, attribute: str) -> Any:
    """
    Get the value of an attribute for an entity
    
    Args:
        entity: The entity name
        attribute: The attribute name
        
    Returns:
        Any: The attribute value, or None if not found
    """
    query = f"inherit_attr({entity}, {attribute}, Value)"
    results = list(prolog.query(query))
    if results:
        return results[0]["Value"]
    return None

# Maybe operations
def can_fly(animal: str) -> Union[Just, Nothing]:
    """
    Check if an animal can fly
    
    Args:
        animal: The animal name
        
    Returns:
        Maybe: Just(True), Just(False), or Nothing
    """
    query = f"can_fly({animal}, Result)"
    results = list(prolog.query(query))
    if not results:
        return Nothing()
    
    result = results[0]["Result"]
    if result == "just(true)":
        return Just(True)
    elif result == "just(false)":
        return Just(False)
    else:
        return Nothing()

def typically_can_fly(animal: str) -> bool:
    """
    Check if an animal typically can fly
    
    Args:
        animal: The animal name
        
    Returns:
        bool: True if the animal typically can fly
    """
    query = f"typically_can_fly({animal})"
    return bool(list(prolog.query(query)))

# Helper function to pretty print the knowledge base
def print_knowledge_base():
    """Print the current knowledge base"""
    print("=== Is-A Relationships ===")
    isa_facts = list(prolog.query("is_a_fact(X, Y)"))
    for fact in isa_facts:
        print(f"{fact['X']} is_a {fact['Y']}")
    
    print("\n=== Typical Facts ===")
    typical_facts = list(prolog.query("typically_fact(X)"))
    for fact in typical_facts:
        print(f"Typically: {fact['X']}")
    
    print("\n=== Exceptions ===")
    exceptions = list(prolog.query("exception(X)"))
    for ex in exceptions:
        print(f"Exception: {ex['X']}")
    
    print("\n=== Attributes ===")
    attrs = list(prolog.query("has_attr(E, A, V)"))
    for attr in attrs:
        print(f"{attr['E']} has {attr['A']} = {attr['V']}")

# Example usage
if __name__ == "__main__":
    # Taxonomy examples
    assert_is_a("eagle", "bird")
    assert_is_a("penguin", "bird")
    assert_is_a("bird", "animal")
    
    # Typically examples
    assert_typically("can_fly(bird)")
    assert_exception("can_fly(penguin)")
    
    # Attribute examples
    assert_attribute("bird", "has_wings", "true")
    assert_attribute("penguin", "has_wings", "true")
    
    # Test queries
    print(f"Is an eagle a bird? {is_a('eagle', 'bird')}")
    print(f"Is an eagle an animal? {is_a('eagle', 'animal')}")
    print(f"Can an eagle fly? {can_fly('eagle')}")
    print(f"Can a penguin fly? {can_fly('penguin')}")
    print(f"Can a dog fly? {can_fly('dog')}")
    
    # Print knowledge base
    print_knowledge_base()