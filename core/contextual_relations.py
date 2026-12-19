# contextual_relations.py - Python interface for contextual relations

import os

from .knowledge import is_a, prolog
from .symbolic_logic import Expr

CONTEXT_FILE = os.path.join(os.path.dirname(__file__), "prolog", "contextual_relations.pl")


def _atom(value):
    """Quote a Python value as a Prolog atom, so it can't change the query"""
    text = str(value).replace("\\", "\\\\").replace("'", "\\'")
    return f"'{text}'"


def _term(text):
    """Pass Prolog term text as a string that Prolog parses into one term"""
    text = str(text).replace("\\", "\\\\").replace('"', '\\"')
    return f'"{text}"'


def load_prolog_modules():
    """Consult contextual_relations.pl into the shared Prolog engine"""
    path = os.path.abspath(CONTEXT_FILE).replace('\\', '/')
    list(prolog.query(f'consult("{path}")'))


load_prolog_modules()

def assert_in_context(entity, context):
    """Assert that an entity exists in a specific context"""
    query = f"assert_in_context({_atom(entity)}, {_atom(context)})"
    # True only if Prolog succeeded (e.g. a Layer 3 call fails while
    # full extensions are off, and nothing is stored)
    return bool(list(prolog.query(query)))

def retract_in_context(entity, context):
    """Remove a context assertion"""
    query = f"retract_in_context({_atom(entity)}, {_atom(context)})"
    # True only if Prolog succeeded (e.g. a Layer 3 call fails while
    # full extensions are off, and nothing is stored)
    return bool(list(prolog.query(query)))

def in_relation(x, y, context):
    """Check if X is related to Y within a specific context"""
    query = f"in({_atom(x)}, {_atom(y)}, {_atom(context)})"
    return bool(list(prolog.query(query)))

def assert_in_domain(entity, domain):
    """Assert that an entity is in a specific domain"""
    query = f"assert_in_domain({_atom(entity)}, {_atom(domain)})"
    # True only if Prolog succeeded (e.g. a Layer 3 call fails while
    # full extensions are off, and nothing is stored)
    return bool(list(prolog.query(query)))

def assert_in_range(entity, range_):
    """Assert that an entity is in a specific range"""
    query = f"assert_in_range({_atom(entity)}, {_atom(range_)})"
    # True only if Prolog succeeded (e.g. a Layer 3 call fails while
    # full extensions are off, and nothing is stored)
    return bool(list(prolog.query(query)))

def in_domain_range(x, y, domain, range_):
    """Check if X is related to Y with domain and range constraints"""
    query = f"in_with_domain_range({_atom(x)}, {_atom(y)}, {_atom(domain)}, {_atom(range_)})"
    return bool(list(prolog.query(query)))

def get_entities_in_context(context):
    """Get all entities in a specific context"""
    query = f"entities_in_context({_atom(context)}, Entities)"
    results = list(prolog.query(query))
    if results:
        return results[0]["Entities"]
    return []

def get_contexts_for_entity(entity):
    """Get all contexts for a specific entity"""
    query = f"contexts_for_entity({_atom(entity)}, Contexts)"
    results = list(prolog.query(query))
    if results:
        return results[0]["Contexts"]
    return []