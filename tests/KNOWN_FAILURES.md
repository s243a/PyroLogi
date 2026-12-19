# Known test failures

Recorded when the experimental folder (May 30 - Jun 13 2025) was brought
into GitHub, Dec 2026. Checked with SWI-Prolog 9.0.4 and Python 3.13 +
pyswip on Linux, running each `tests/prolog/*.pl` from the repository root.
These are known gaps, not passes. Update this file when one is fixed.

## Prolog: `tests/prolog/test_knowledge_rep.pl` (8 of 38 checks fail)

Before Dec 2026 the result helper never compared results with the expected
value, so these showed as passes.

- `evaluate_expr_kb(is_a(unicorn,animal), V)` gives `false`; expected `unknown`.
- `evaluate_expr_kb(is_a(unicorn,animal) & is_a(eagle,bird), V)`: expected `unknown`.
- `evaluate_expr_kb(is_a(unicorn,animal) v is_a(dog,bird), V)`: expected `unknown`.
  These three are `integration.pl`'s closed-world evaluator; `maybe.pl`'s
  `evaluate_expr_kb_maybe/2` now gives `nothing` for unknowns.
- `evaluate_expr_kb(is_a(eagle,bird) & has_attr(eagle,wings,true), V)`: expected `true`.
- `evaluate_expr_kb(is_a(eagle,bird) ==> has_attr(eagle,wings,true), V)`: expected `true`.
- `test_forall_kb` "Universal (true)" (all birds have feathers): expected `just(true)`.
- `test_exists_kb` "Existential (false)": expected `just(false)`.
- `test_example_query_simple` "with ==> operator": expected `just(true)`.
  The last five look like `has_attr/3` not being inherited from the category.

## Prolog: missing predicates

- `semantically_equal/2`: `verify_hybrid.pl`, `enhanced_integration_test.pl`, `integration_test.pl`
- `enhanced_term_string/2`: `test_boolean_logic.pl`
- `expr_size/2` not imported: `test_enhanced_logic.pl`
- Test entry points that don't exist: `test_disagreement_set/0`,
  `test_advanced_disagreement/0`, `test_fixed_implementation/0`,
  `run_all_tests/0`, `special_pattern/2`, `simple_expression/3`,
  `clear_global_memory/0`

## Prolog: missing files

- `core/prolog/robust_fixed_hybrid_simplifier.pl` (`test_robust_hybrid.pl`)
- `core/prolog/algorithms/DNF_boolean_forms_v2.pl` (`test_semantic_equivalence.pl`)
- `core/prolog/unified_hybrid_simplifier.pl` (`examples/hybird_simplifier/`)
- `proto('bdd_equivalence.pl')`, `proto('sat_equivalence.pl')`,
  `proto('truth_table_equivalence.pl')` need `init.pl`'s `proto` alias
  (`equivalence_methods_benchmark.pl`, `espresso_benchmark.pl`)

## README quickstart

- `multi_subst/3` and `simplify_hybrid/2` are not loaded by `init.pl`.
- `help.` after `[init].` reaches SWI-Prolog's own `help/0`, not
  `help/prolog/help.pl`.

## Python (14 of 36 fail)

`tests/test_symbolic.py` (11) and `tests/test_integration.py` (3):
`core/symbolic_logic.py` still writes `and` / `or` / `not`, while
`boolean_logic.pl` moved to `&`, `v` and `~` in May 2025, so Prolog
raises a syntax error. `tests/test_knowledge.py` passes.

## Not run

- `core/prolog/algorithms/rules/FFT/python_test*.pl` need `library(janus)`
  (SWI-Prolog 9.1+) and hard-code a WinPython path.

## Espresso

The C bridge (`tests/prolog/test_espresso_c_bridge.pl`) and the PyEDA bridge
(`tests/test_espresso_bridges.py`) pass since Dec 2026; before that the C
bridge returned its input unchanged and the PyEDA bridge garbled names and
output. Both need tools that aren't installed by default (the `espresso`
program, pyeda), and skip their tests without them. The Windows script
`core/bridges/espresso_c_bridge.bat` is experimental: it hasn't been run on
Windows.

The pure-Prolog Espresso (`espresso_prolog.pl`'s default `prolog`
implementation) gives wrong answers: on the 15 non-empty two-variable
functions it returns `true` for 6, for example `(~a & b) v (a & ~b)`. Use
`set_espresso_implementation(c_bridge)` where Espresso's answer matters.
