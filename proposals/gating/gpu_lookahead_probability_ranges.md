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
- **(proposed)** The verdict is read off the range by threshold tests. With
  `lo = Q(1 - Mass)` and `hi = Q(Mass)`, the posterior's quantiles, the strict
  `> Mass` tests in `soft_verdict/3` become strict tests on the range:
  - *for* = `lo > High` (more than `Mass` posterior mass above `High`)
  - *against* = `hi < Low`
  - both comparisons are strict: a uniform posterior with `Mass = High = 0.5`
    is a tie and must not set *for*.
  - with the defaults (`Low = 0.25`, `High = 0.75`, `Mass = 0.95`) a single
    range can never set both, as in `soft_verdict.pl`.
- **(proposed)** So the circuit needs only two `boolean` comparisons to hand a
  range to the existing gates (on the integer grid of section 5).
- **(proposed)** Rounding the bounds (section 5) can turn a borderline verdict
  into unknown. What the circuit can promise is exact parity with an *integer
  reference* on the same grid, not with the floating-point tails. Where today's
  verdicts must be kept exactly, table the CPU verdict bits directly
  (section 3) and skip the range.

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
  from `boolean(ge(...))` plus `select`, and the clamps from the same, so on
  the integer grid of section 5 this part lowers exactly with no new
  primitive, provided every intermediate fits (section 5). It is also the safe
  default: it never claims more than the evidence supports.
- **(proposed) Independence stated: products.** `P(A and B) = a * b`, applied
  to each end. Independence is a separate assumption about the events, under
  the same conditioning, and like the `prior(A0, B0)` option in
  `soft_verdict/3` it should be something a rule states, never a default.
  `reglu` multiplies, but a product of two fixed-point values needs a rescale.
  FP32 (soft mode) is the practical first implementation. It is not a
  mathematical requirement: fixed-point products could use a wider
  intermediate and directed rescaling (lower ends rounded down, upper ends
  up).

## 3. Counts to a range on the device

`soft_verdict/3` turns `hits(K, N)` into a verdict with a Beta posterior tail
(`beta_upper_tail/4`). That needs log and exp, which the circuit IR does not
have (its primitives are `affine`, `reglu`, `boolean`, `index_read`, `select`).
Two routes:

- **(proposed) Lookup table, fits today.** Precompute the one-sided bounds
  `lo(K, N)` and `hi(K, N)` on the CPU for every `N` up to a cap and every
  `K <= N`, under a stated prior and `Mass`, and pass them as a state table.
  Two layouts:
  - square: `index_read` at `K * (N_max + 1) + N`, about a million slots per
    bound at a cap of 1,000;
  - triangular: CPU-precomputed offsets by `N`, read at `offset[N] + K`, about
    half that.

  Either way, check `0 <= K <= N <= cap` before the read: an invalid count
  must not alias a valid row or turn into negative evidence. The verdict bits
  can be tabled the same way, and should be the first version unless a real
  downstream claim needs the bounds themselves.
- **(proposed) Device-side quantiles, later.** A `log`/`exp` primitive alone
  would not compute Beta quantiles: that still needs a CDF evaluation and its
  inversion, or a documented approximation, and it leaves exact mode. Worth it
  only if profiling shows the table or the CPU path limiting, for example when
  counts change on the device inside a training loop.

## 4. Where the 95% goes

- **(gating note, section 3)** A composed gate needs its own calibration,
  or a stricter level per conjunct, if it is to be read as a 95% claim.
- **(proposed)** Fréchet bounds propagate *ranges*, not *confidence*, and the
  error chances add up by the union bound. Keep one-sided `Mass` and joint
  coverage apart:
  - two one-sided 95% endpoint bounds give at least 90% for one full interval;
  - two such intervals give at least 80% jointly, not 90%;
  - one composed endpoint (say the lower end of an AND) uses one endpoint from
    each input, so 97.5% each suffices for 95%;
  - both endpoints of a composed range use four separate bounds: 98.75% each,
    or an explicit allocation of the 5%.
- **(proposed)** State the common probability and conditioning context for
  every input. Held-out calibration of the composed claim, as the held-out
  title-cloud calibration in UnifyWeaver does for "likely in the top 50", is a
  separate empirical check, not a replacement for the bound.

## 5. Exact and soft modes

- **(proposed)** In exact mode, probabilities live on a fixed-point grid of
  scale `S` (for example `S = 4096`). Round outward: `lo` down to an integer
  `L`, `hi` up to `U`. The strict tests become integer tests:
  - *for*: `L >= floor(S * High) + 1`
  - *against*: `U <= ceil(S * Low) - 1`
- **(proposed)** Fréchet AND/OR/NOT are exact on that grid if every
  intermediate fits the exact contract (integers within ±2^24). The sums as
  written need `2S <= 2^24`, which `S = 4096` easily meets. The circuit's
  decisions then match an integer Prolog reference on the same grid bit for
  bit.
- **(proposed)** In soft mode, ranges are FP32 and the independent case and a
  future log/exp primitive are available. The reference check is then a
  tolerance, as for the other FP32 circuits.

## What comes first

1. In parallel:
   - calibrated soft verdicts on held-out data (UnifyWeaver's held-out
     title-cloud calibration, running now), so the bounds mean what they say;
   - a Prolog reference in PyroLogi for ranges: `soft_range/3` returning
     `[Lo, Hi]` from `hits(K, N)` and options, the integer-grid form of
     section 5, and Fréchet `range_and/3`, `range_or/3`, `range_not/2`, with
     synthetic parity against `soft_verdict/3` (a verdict read off a range
     must equal the verdict computed directly, or be unknown where outward
     rounding moved it, and the tests say which).
2. The lookup-table lowering in UnifyWeaver (circuit side only, no PyroLogi
   code), starting with tabled verdict bits, with parity against that
   reference on synthetic counts.
3. Only then, and only if profiling calls for it: independence in soft mode,
   and device-side quantiles.

## Open questions

1. Is a range always a credible interval from counts, or can a rule also
   state one directly (for example "between 0.6 and 0.9")? Stated ranges skip
   section 3 entirely. **(dot)** A rule-stated range is fine, but it should
   carry its provenance and not be assigned posterior `Mass` by default.
2. Should the conflict verdict carry the two ranges that disagree, or only the
   flag, as the gates do today?
3. Is the Fréchet default too wide to be useful on real gates? The held-out
   calibration may answer this: if composed claims land well inside their
   bounds, a calibrated composition beats the worst case.
