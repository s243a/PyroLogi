# Look-ahead: probability ranges on the GPU, logic as the hard gate

Status: look-ahead, theory only. No code. Builds on the gating note
`three_valued_gating_logic.md` (PyroLogi #13), its soft verdicts in
`core/prolog/soft_verdict.pl` (PyroLogi #14), and UnifyWeaver's circuit gates
(`src/unifyweaver/targets/wam_circuit_gates.pl`, UnifyWeaver #4536). Several
things listed under "What comes first" have to happen before any of this is
built.

## The idea

- **(John)** PyroLogi assigns a three-valued logical term to a probability
  expression: a probability on a range, possibly with a confidence interval.
  Compile that to the GPU, with the logic as the hard gate and the probability
  ranges as the soft part.

The pieces split along the line the circuit gates already draw:

| Part | Where it lives today | On the GPU |
|---|---|---|
| Hard logic: provable, refuted, unknown, conflict | `maybe_evidence/2`, `gate/2` | two-channel bits and Kleene AND/OR/NOT (#4536) |
| Soft verdict: likely, unlikely, unknown, conflict | `soft_verdict/2,3` from `hits(K, N)` | bits, precomputed outside the circuit (#4536 today) |
| Probability range `[lo, hi]` | inside `soft_verdict/3` (Beta posterior) | this note |

## 1. A range is a pair of channels

- **(proposed)** Carry a probability range as two wires, `lo` and `hi`, the
  same way a verdict rides on a *for* and an *against* wire. A point estimate
  is `lo = hi`; total ignorance is `[0, 1]`.
- **(proposed)** The verdict is read off the range by threshold tests, which
  matches `soft_verdict/3` exactly when `lo` and `hi` are the posterior's
  one-sided bounds at level `Mass`:
  - *for* = `lo >= High` (more than `Mass` posterior mass above `High`)
  - *against* = `hi < Low`
  - with the defaults (`Low = 0.25`, `High = 0.75`, `Mass = 0.95`) a single
    range can never set both, as in `soft_verdict.pl`.
- **(proposed)** So the circuit needs only `boolean(F, ge(Lo, High))` and
  `boolean(A, lt(Hi, Low))` to hand a range to the existing gates.

## 2. Connectives on ranges

The gating note (section 3) applies Kleene min and max to the *verdicts*, not
to the probabilities behind them, because probabilities don't compose that
way. Ranges are where the probabilities themselves compose. Two cases, and
they lower differently.

- **(proposed) Dependence unknown: Fréchet bounds.** For claims with ranges
  `[a1, a2]` and `[b1, b2]`, without assuming independence:
  - `P(A and B)` lies in `[max(0, a1 + b1 - 1), min(a2, b2)]`
  - `P(A or B)` lies in `[max(a1, b1), min(1, a2 + b2)]`
  - `P(not A)` lies in `[1 - a2, 1 - a1]` (swap and reflect, like NOT swapping
    channels)

  These use only add, clamp, min and max. In the circuit IR, min and max come
  from `boolean(ge(...))` plus `select`, and the clamps from the same, so this
  part lowers exactly with no new primitive. It is also the safe default: it
  never claims more than the evidence supports.
- **(proposed) Independence stated: products.** `P(A and B) = a * b`, applied
  to each end. `reglu` multiplies, but in exact mode a product of two
  fixed-point values needs a rescale (a division), which the exact contract
  (every intermediate an integer within ±2^24) does not allow. So the
  independent case belongs in soft (FP32) mode, or needs a scale exponent
  carried beside the value. Like the `prior(A0, B0)` option in
  `soft_verdict/3`, independence should be something a rule states, never a
  default.

## 3. Counts to a range on the device

`soft_verdict/3` turns `hits(K, N)` into a verdict with a Beta posterior tail
(`beta_upper_tail/4`). That needs log and exp, which the circuit IR does not
have (its primitives are `affine`, `reglu`, `boolean`, `index_read`, `select`).
Two routes:

- **(proposed) Lookup table, fits today.** Precompute the one-sided bounds
  `lo(K, N)` and `hi(K, N)` on the CPU for every `N` up to a cap and every
  `K <= N`, under a stated prior and `Mass`, and pass them as a state table.
  The circuit does `index_read` at `K * (N_max + 1) + N`. The table is about
  `N_max^2 / 2` entries per bound; a cap of 1,000 trials is about half a million,
  which is small. The verdict bits can be tabled the same way when the range
  itself is not needed downstream.
- **(proposed) New primitive, later.** A `log`/`exp` (or `lgamma`) primitive
  would let the device compute bounds for any `N`, at the cost of leaving exact
  mode: these are not integer operations. Worth it only if counts change on the
  device, for example inside a training loop.

## 4. Where the 95% goes

- **(gating note, section 3)** A composed gate needs its own calibration,
  or a stricter level per conjunct, if it is to be read as a 95% claim.
- **(proposed)** Fréchet bounds propagate *ranges*, not *confidence*: if each
  input range holds with 95% probability, the output range holds with at
  least `1 - (0.05 + 0.05) = 90%` for two inputs (a union bound), and less as
  the formula grows. Two ways to keep a stated level: tighten each input's
  `Mass` (for example 0.975 each for a two-input AND), or calibrate the
  composed claim directly on held-out data, as the held-out title-cloud
  calibration in UnifyWeaver does for "likely in the top 50".

## 5. Exact and soft modes

- **(proposed)** In exact mode, probabilities live on a fixed-point grid (for
  example integers in units of 1/4096), so every bound above is an integer and
  the circuit's decisions match the Prolog reference bit for bit. Thresholds
  are rounded *toward caution*: `High` rounded up, `Low` rounded down.
- **(proposed)** In soft mode, ranges are FP32 and the independent case and a
  future log/exp primitive are available. The reference check is then a
  tolerance, as for the other FP32 circuits.

## What comes first

1. Calibrated soft verdicts on held-out data (UnifyWeaver's held-out
   title-cloud calibration, running now), so the bounds mean what they say.
2. A Prolog reference in PyroLogi for ranges: `soft_range/3` returning
   `[Lo, Hi]` from `hits(K, N)` and options, and Fréchet `range_and/3`,
   `range_or/3`, `range_not/2`, checked against `soft_verdict/3` (the verdict
   read off a range must equal the verdict computed directly).
3. The lookup-table lowering in UnifyWeaver (circuit side only, no PyroLogi
   code), with parity against that reference on synthetic counts.
4. Only then, if needed: independence in soft mode, and a log/exp primitive.

## Open questions

1. Is a range always a credible interval from counts, or can a rule also
   state one directly (for example "between 0.6 and 0.9")? Stated ranges skip
   section 3 entirely.
2. Should the conflict verdict carry the two ranges that disagree, or only the
   flag, as the gates do today?
3. Is the Fréchet default too wide to be useful on real gates? The held-out
   calibration may answer this: if composed claims land well inside their
   bounds, a calibrated composition beats the worst case.
