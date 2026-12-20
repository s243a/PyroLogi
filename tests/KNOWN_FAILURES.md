# Known test failures

Recorded when the experimental folder (May 30 - Jun 13 2025) was brought
into GitHub, Dec 2026. Checked with SWI-Prolog 9.0.4 and Python 3.13 +
pyswip on Linux, running each `tests/prolog/*.pl` from the repository root.
These are known gaps, not passes. Update this file when one is fixed.

## Prolog: `tests/prolog/test_knowledge_rep.pl` (all 38 checks pass)

Fixed Dec 2026; `tests/prolog/test_knowledge_inference.pl` covers the same
ground as plunit tests. Before, 8 checks failed (the result helper never
compared results before Dec 2026, so they had shown as passes):

- `evaluate_expr_kb/2` read every goal closed-world, so `is_a(unicorn,
  animal)` was `false`. Ground `is_a/2` and `has_attr/3` literals are now
  read three-valued by `kb_literal_value/2` (`knowledge_rep.pl`): `false`
  needs evidence (`known_false/1`, another stated value, or a taxonomy
  declared complete with `complete_is_a/1`), otherwise `unknown`. The test
  file's setup now declares its taxonomy complete.
- `has_attr/3` in an expression wasn't inherited from a category, so
  `has_attr(eagle, wings, true)` was `false`. It is now read through
  inheritance. `inherit_attr/3` also takes the most specific value: before,
  a farther category's value leaked past a nearer one's.
- `can_fly/2` ignored the flying default (`typically_fact/1`), so removing
  it changed nothing. An exception now only blocks the default; the test
  file's setup states `known_false(can_fly(penguin))` for `just(false)`.

`is_a/2` is now tabled (incremental), so a cyclic taxonomy terminates.

## Prolog: missing predicates

- `semantically_equal/2`: `verify_hybrid.pl`, `enhanced_integration_test.pl`, `integration_test.pl`,
  `test_fixed_hybrid.pl` (it stopped earlier, silently, before
  `simplify_hybrid/2` was fixed)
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

## README quickstart (passes)

Fixed Dec 2026; `tests/prolog/test_quickstart.pl` runs every `?-` example in
the README's "Prolog Interface" section and in `pyrologi_help(examples)`. Before:

- `init.pl` didn't load `multi_subst/3` or `simplify_hybrid/2`. It now
  imports `multi_subst/3` and `process/3` from `python_bridge.pl` and loads
  `hybrid_simplifier.pl`. `test_knowledge_rep.pl` no longer defines its own
  (unused) `multi_subst/3` and `subst/4`, which would clash with the import.
- `simplify_hybrid/2` returned its input unchanged unless Espresso took over:
  it put the input in its loop memory before the rule-based step, which then
  skipped it. The memory also carried over between calls. It is now cleared
  at the start of each call and put back when the call ends, so a call made
  inside another doesn't reset the outer one's memory, and it is
  thread-local. `configure_hybrid/1` with a partial option list
  dropped the other defaults, and `simplify_hybrid/2` then failed; options
  not given now keep their defaults.
- The README said `help.` showed PyroLogi's help, but `help/0` is
  SWI-Prolog's. PyroLogi's help is `pyrologi_help/0,1`, and the README now
  says so; SWI-Prolog's `help/0,1` are left alone. `pyrologi_help/1` also
  takes `hybrid_simplifier`, `hybrid` and `espresso` as short names, no
  longer prints the "Unknown Help Topic" page on backtracking, and its search
  ignores case. The help pages' examples used the old `and` / `or` / `not`
  syntax and named predicates that don't exist; they now match the code.

## Threads

`simplify/2` (and so `simplify_hybrid/2`) is not thread-safe: the
rule-based simplifier keeps global state, for example `cycle_detection.pl`'s
`global_visited_exprs/1`. Run from several threads at once, calls sometimes
fail, and once crashed SWI-Prolog 9.0.4 with a segmentation fault (checked
Dec 2026 with 6 threads). Use them from one thread at a time.

## Python

All of `tests/test_symbolic.py`, `tests/test_integration.py`,
`tests/test_knowledge.py` and `tests/test_python_bridge.py` pass (fixed Dec
2026: the wrapper wrote `and` / `or` / `not`, which `boolean_logic.pl` stopped
reading in May 2025, and called `subst/4`, `multi_subst/3`, `process/3`,
`forall_in/4` and `exists_in/4`, which no core file defined; they now live in
`core/prolog/python_bridge.pl`). `tests/test_fft_boolean.py` needs numpy.

The rule-based `simplify/2` leaves `~true` and implications with a constant
side alone; the Python bridge folds those constants itself.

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
implementation, now `core/prolog/algorithms/espresso_cubes.pl`) was rewritten
in Dec 2026; before that it returned `true` for 6 of the 15 non-empty
two-variable functions, for example `(~a & b) v (a & ~b)`.
`tests/prolog/test_espresso_prolog.pl` checks it on every function of 2 and
3 variables (exact minimum every time) and samples of 4 and 5 variables.
Like the C program it is a heuristic: on all 65,536 functions of 4 variables
it is always right, and exactly minimal for 65,424; 32 come out one cube
over the minimum and 80 have the fewest cubes but extra literals.
`test_espresso_c_bridge.pl` compares it with the C program when that is
installed (checked Dec 2026, Espresso built from classabbyamp/espresso-logic
8526513): both always right, the same size on every 3-variable function and
on 300 random expressions; on 300 sampled 4-variable functions Prolog is
smaller on 2 and C on none, and on 60 sampled 5-variable functions Prolog is
smaller on 4 and C on 2. It now returns a sum of products for every input, so the factored
answers `espresso_integration_test.pl` lists as expected (such as
`a & (b v c)`) come out as `a & b v a & c`; the old special case for its
nine-term "case 6" gave a wrong answer on 6 of 32 rows.
