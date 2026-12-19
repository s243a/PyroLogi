# Expose the main components for easy import
# core/__init__.py

from .symbolic_logic import V, Not, And, Or, Impl, Equiv, TRUE, FALSE
from .symbolic_logic import simplify, substitute, process
from .knowledge import assert_is_a, is_a, assert_attribute, get_attribute
from .contextual_relations import assert_in_context, in_relation, assert_in_domain

__version__ = "0.1.0"