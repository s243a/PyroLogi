#!/usr/bin/env python3
"""
test_microtheory_layers.py - Layer 3 facts in microtheories, through Python

Run from the repository root:
    python3 -m pytest -q tests/test_microtheory_layers.py
"""

import os
import sys
import unittest

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))

from core.microtheory import (  # noqa: E402
    assert_microtheory, assert_in_mt, holds_in_mt, enable_full_extensions, prolog)


class TestMicrotheoryLayers(unittest.TestCase):

    def test_layer3_disabled_then_round_trip(self):
        # Start from the default level (1): Layer 3 calls must fail
        list(prolog.query("retractall(mt_extension_level(_)), assertz(mt_extension_level(1))"))
        self.assertTrue(assert_microtheory('bio'))
        self.assertFalse(assert_in_mt('cell(c1)', 'bio'))
        self.assertFalse(holds_in_mt('cell(c1)', 'bio'))

        # With full extensions on, the fact is stored and read back
        self.assertTrue(enable_full_extensions())
        self.assertFalse(holds_in_mt('cell(c1)', 'bio'))   # nothing was stored earlier
        self.assertTrue(assert_in_mt('cell(c1)', 'bio'))
        self.assertTrue(holds_in_mt('cell(c1)', 'bio'))
        self.assertFalse(holds_in_mt('cell(c2)', 'bio'))

    def test_malformed_fact_is_refused(self):
        with self.assertRaises(Exception):
            holds_in_mt('cell(c1)), halt, (x', 'bio')


if __name__ == '__main__':
    unittest.main()
