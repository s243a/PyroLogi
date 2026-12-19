# microtheory.py - Python interface for microtheories

import os
from pyswip import Prolog
from .contextual_relations import prolog, load_prolog_modules as load_context_modules
from .contextual_relations import _atom, _term

# Load the Prolog files
def load_prolog_modules():
    # First load the core contextual relations
    load_context_modules()
    
    # Then load microtheory extensions
    current_dir = os.path.dirname(os.path.abspath(__file__))
    prolog_dir = os.path.join(current_dir, "prolog")
    
    # Consult the microtheory module
    micro_file = os.path.join(prolog_dir, "micro_theorms.pl")
    if os.path.exists(micro_file):
        prolog.consult(micro_file)
    else:
        print(f"Warning: Microtheory file not found: {micro_file}")

# Load modules
load_prolog_modules()

def assert_microtheory(microtheory):
    """Declare a microtheory"""
    query = f"assert_microtheory({_atom(microtheory)})"
    # True only if Prolog succeeded (e.g. a Layer 3 call fails while
    # full extensions are off, and nothing is stored)
    return bool(list(prolog.query(query)))

def assert_in_microtheory(entity, microtheory):
    """Associate an entity with a microtheory"""
    query = f"assert_in_microtheory({_atom(entity)}, {_atom(microtheory)})"
    # True only if Prolog succeeded (e.g. a Layer 3 call fails while
    # full extensions are off, and nothing is stored)
    return bool(list(prolog.query(query)))

def in_microtheory(entity, microtheory):
    """Check if an entity belongs to a microtheory"""
    query = f"in_microtheory({_atom(entity)}, {_atom(microtheory)})"
    return bool(list(prolog.query(query)))

def get_entities_in_microtheory(microtheory):
    """Get all entities in a microtheory"""
    query = f"entities_in_microtheory({_atom(microtheory)}, Entities)"
    results = list(prolog.query(query))
    if results:
        return results[0]["Entities"]
    return []

def enable_hierarchy():
    """Enable microtheory hierarchy (Layer 2)"""
    query = "enable_mt_hierarchy"
    # True only if Prolog succeeded (e.g. a Layer 3 call fails while
    # full extensions are off, and nothing is stored)
    return bool(list(prolog.query(query)))

def assert_mt_inherits(child, parent):
    """Establish inheritance between microtheories"""
    query = f"assert_mt_inherits({_atom(child)}, {_atom(parent)})"
    # True only if Prolog succeeded (e.g. a Layer 3 call fails while
    # full extensions are off, and nothing is stored)
    return bool(list(prolog.query(query)))

def enable_full_extensions():
    """Enable full microtheory extensions (Layer 3)"""
    query = "enable_full_mt_extensions"
    # True only if Prolog succeeded (e.g. a Layer 3 call fails while
    # full extensions are off, and nothing is stored)
    return bool(list(prolog.query(query)))

def assert_in_mt(fact, microtheory):
    """Assert a fact in a specific microtheory"""
    query = f"term_string(Fact, {_term(fact)}), assert_in_mt(Fact, {_atom(microtheory)})"
    # True only if Prolog succeeded (e.g. a Layer 3 call fails while
    # full extensions are off, and nothing is stored)
    return bool(list(prolog.query(query)))

def holds_in_mt(fact, microtheory):
    """Check if a fact holds in a microtheory"""
    query = f"term_string(Fact, {_term(fact)}), holds_in_mt(Fact, {_atom(microtheory)})"
    return bool(list(prolog.query(query)))

def assert_mt_disjoint(mt1, mt2):
    """Declare two microtheories as disjoint"""
    query = f"assert_mt_disjoint({_atom(mt1)}, {_atom(mt2)})"
    # True only if Prolog succeeded (e.g. a Layer 3 call fails while
    # full extensions are off, and nothing is stored)
    return bool(list(prolog.query(query)))

def consistent_mts(mt1, mt2):
    """Check for consistency between microtheories"""
    query = f"consistent_mts({_atom(mt1)}, {_atom(mt2)})"
    return bool(list(prolog.query(query)))

def find_conflicts(mt1, mt2):
    """Find conflicting assertions between microtheories"""
    query = f"find_conflicts({_atom(mt1)}, {_atom(mt2)}, Conflicts)"
    results = list(prolog.query(query))
    if results:
        return results[0]["Conflicts"]
    return []