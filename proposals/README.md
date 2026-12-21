# Proposals

Design notes and ideas. Nothing here is loaded by `init.pl` or the tests.

- `gating/three_valued_gating_logic.md`: three-valued verdicts on
  statements about probability and confidence, used as a gate (theory only).
- `gating/gpu_lookahead_probability_ranges.md`: look-ahead on compiling
  probability ranges to the GPU, with the logic as the hard gate and the
  ranges as the soft part (theory only).

Some proposals include prototype code. It is experimental and unreviewed,
kept next to the note it illustrates, and may not load:

- `espresso/threshold_hybird_simplifier.pl`
- `factorizing/tree-based/embeddings and SVD/svd_based_factorization.py`
- `factorizing/tree-based/original-concept/decesion_tree.py`,
  `decision_tree.pl`, `factoring.pl` (already on `main` before 2026)
- `symbolic-extension-mechanisms/rule_registration.pl`,
  `typed_rule_registration.pl`

Working code lives under `core/`.
