#!/usr/bin/env python3
"""
test_fft_boolean.py - Repeatable checks for the FFT / Reed-Muller experiments

Run from the repository root (needs numpy):
    python3 -m pytest -q tests/test_fft_boolean.py
"""

import os
import random
import sys
import unittest

FFT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), '..',
                                       'core', 'prolog', 'algorithms', 'rules', 'FFT'))
sys.path.insert(0, FFT_DIR)

import fft_boolean  # noqa: E402
import reed_muller_ops  # noqa: E402


def gf2_multiply(a, b):
    """Exact schoolbook product of two GF(2) coefficient lists"""
    out = [0] * (len(a) + len(b) - 1)
    for i, x in enumerate(a):
        if x % 2:
            for j, y in enumerate(b):
                if y % 2:
                    out[i + j] ^= 1
    return out


def trim(poly):
    """Drop high-order zero coefficients (keep at least one)"""
    poly = [int(c) % 2 for c in poly]
    while len(poly) > 1 and poly[-1] == 0:
        poly.pop()
    return poly


class TestFFTMultiply(unittest.TestCase):

    def test_known_products(self):
        self.assertEqual(trim(fft_boolean.multiply_polynomials([1, 1], [1, 1])), [1, 0, 1])
        self.assertEqual(trim(fft_boolean.multiply_polynomials([1, 1], [1, 1, 1])), [1, 0, 0, 1])

    def test_matches_exact_gf2_product(self):
        rng = random.Random(20251219)
        for _ in range(300):
            a = [rng.randint(0, 1) for _ in range(rng.randint(1, 40))]
            b = [rng.randint(0, 1) for _ in range(rng.randint(1, 40))]
            with self.subTest(a=a, b=b):
                self.assertEqual(trim(fft_boolean.multiply_polynomials(a, b)),
                                 trim(gf2_multiply(a, b)))


class TestReedMuller(unittest.TestCase):

    def test_known_anf(self):
        # AND = xy, XOR = x + y, OR = x + y + xy over GF(2)
        self.assertEqual(list(reed_muller_ops.truth_table_to_anf([0, 0, 0, 1])), [0, 0, 0, 1])
        self.assertEqual(list(reed_muller_ops.truth_table_to_anf([0, 1, 1, 0])), [0, 1, 1, 0])
        self.assertEqual(list(reed_muller_ops.truth_table_to_anf([0, 1, 1, 1])), [0, 1, 1, 1])

    def test_round_trip(self):
        rng = random.Random(1)
        for n in range(1, 7):
            for _ in range(20):
                tt = [rng.randint(0, 1) for _ in range(2 ** n)]
                anf = reed_muller_ops.truth_table_to_anf(tt)
                back = reed_muller_ops.anf_to_truth_table(anf, n)
                with self.subTest(n=n, tt=tt):
                    self.assertEqual([int(v) for v in back], tt)


if __name__ == '__main__':
    unittest.main()
