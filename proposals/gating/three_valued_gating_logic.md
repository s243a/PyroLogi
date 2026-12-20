# Three-valued gating logic over probability and confidence

Status: theory draft, December 2026. The verdict semantics of sections 4
and 9 (soft verdicts, combining sources, the gate and the keep mask) are in
`core/prolog/soft_verdict.pl`, tested on made-up data in
`tests/prolog/test_soft_verdict.pl`. Calibration and the circuit lowering
are not implemented here.

## The idea in one paragraph

PyroLogi's three-valued logic (`maybe/2`: `just(true)`, `just(false)`,
`nothing`) does not have to be about raw facts. It can be about *statements
about probability and confidence*, such as "with high confidence, bookmark b
is unlikely to belong in folder F". Each such statement gets one of three
values, and the value decides what happens next: show the candidate, rule it
out, or do more work. In John's words: "Our three level logic assigns logical
values to statements about probability and confidence, so what we effectively
have is a gating logic."

The running example is filing a bookmark into one of about 2,300 folders of a
personal Pearltrees collection, with an embedding ranker proposing folders.
The theory is not specific to bookmarks.

### How to read this note

- **(John)** marks ideas John stated in the discussion (Dec 20, 2026).
- **(proposed)** marks working-out added while writing the note, which
  John has not confirmed.
- **Open questions** are collected at the end.

No folder names, titles, URLs or account details appear here. The only
figures taken from John's own export are aggregate counts.

## 1. Defaults about folders

- **(John)** If collection A is a subcollection of B, default to A ⊆ B: what
  is filed in A also belongs, by default, under B.
- **(John)** Only one filing is observed per bookmark. So the reading is open
  world: the filed folder (and, by default, its ancestors) is true; other
  folders are unknown, not false. This is exactly `maybe/2`'s open-world
  reading: false needs negative evidence (`known_false/1`).
- **(proposed)** These are defaults with exceptions, in the style of
  `typically`/`exception`. Topic-free folders ("to read", project folders) are
  the obvious exceptions.

## 2. Locality

- **(John)** The correct folder is usually within two hops of the ranker's
  best-ranked folder.
- **(proposed)** Use this as a *shortlist* rule, not a falsity rule. In John's
  export, deliberate second filings are often far apart: of URLs filed in two
  folders, about 38% of the pairs are within two hops and about 40% are five
  or more hops apart. So "far away" alone must leave a folder unknown, never
  false. Distance should only count against a folder together with a low
  ranker score (section 4).

## 3. Verdicts are statements about fuzzy numbers

- **(John)** Add a layer: a three-valued verdict is a statement about a fuzzy
  number. The claim "b belongs in F" carries an uncertain probability, and
  the verdict is about where that probability lies.
- **(proposed)** Represent the fuzzy number as a posterior distribution for
  P(b belongs in F), set by ranker score and hop distance and narrowed by
  further evidence. The verdict reads posterior mass on each side of a
  threshold (section 4).
- **(proposed)** Kleene AND and OR (min and max) apply
  to the three-valued *verdicts*, not to the probabilities behind them.
  Probabilities don't compose that way: two disjoint 40% events have an 80%
  union, not 40%.
- **(proposed)** Confidence doesn't compose either. A Kleene AND of several
  verdicts, each held at 95%, carries no 95% *joint* guarantee: the error
  chances add up across conjuncts (by the union bound, up to 5% each). A
  composed gate needs its own calibration, or a stricter level per
  conjunct, if it is to be read as a 95% claim.
- **(proposed)** Two encodings of the verdicts appear below, and Kleene
  AND/OR looks different in each:

| Encoding | Kleene AND | Kleene OR |
|---|---|---|
| One scalar wire, false/unknown/true = 0/1/2 | min | max |
| Two channels (for, against) | (for₁ ∧ for₂, against₁ ∨ against₂) | (for₁ ∨ for₂, against₁ ∧ against₂) |

  On the two-channel wires these are plain Boolean operations, and they also
  carry the soft-conflict case (both channels on) that the scalar wire
  can't represent.

## 4. The thresholds

- **(John)** "Likely doesn't belong" = more than 95% probability that the
  chance of belonging is under 25%.
- **(John)** "Likely belongs" is the mirror: more than 95% probability that
  the chance of belonging is 75% or more.
- **(proposed)** Anything else is unknown. Test the posterior mass directly,
  one-sided, as John's rule says. (Using the ends of a central 95% interval
  instead would test at 97.5% on each side and make the gate stricter than
  intended.) As a gate:

| Value | Condition | Gate action |
|---|---|---|
| `just(true)`: likely belongs | Pr(p ≥ 0.75 \| data) > 0.95 | show as candidate |
| `just(false)`: likely doesn't belong | Pr(p < 0.25 \| data) > 0.95 | rule out |
| `nothing`: unknown | otherwise | keep, needs more work |

- **(John)** Example rule: if the embedding dot product is under 0.25 and the
  folder is more than two hops away, it likely doesn't belong.
- **(proposed)** Keep the shape, but fit the numbers rather than pick 0.25 by
  hand. A dot product is not a probability, and encoders spread their scores
  differently (e5's scores sit mostly high, so a fixed 0.25 would rule out
  almost nothing). Report the rule's cost (true home folders wrongly ruled
  out) and its gain (how much it shortens the list) together.
- **(proposed)** Tie the verdict to the event the data
  measures. A gate trained on filings says "unlikely to be the *recorded
  destination*", not "unlikely to belong". Membership (would the bookmark be
  acceptable in F?) is a separate claim that needs its own evidence.

### What the labels can calibrate

Only one filing is observed per bookmark (section 1), so the data says where
a bookmark *was filed*, not every folder where it *would be acceptable*.
Counting every other folder as a "wrong" example would turn unobserved
filings into millions of negatives and contradict the open-world reading.
So the labels calibrate the *recorded destination*, not acceptable folders.

- **First version: calibrate set statements.** Calibrate top-k coverage
  directly, one hit or miss per bookmark ("the recorded folder is in the
  top k"), and evaluate on a separate test split grouped by bookmark.
- **Pair gate, if wanted:** fit score and hops jointly with a simple
  regularized logistic model, and choose the uncertainty method explicitly.
  To use John's rule literally as posterior mass, the model must be Bayesian
  (e.g. Bayesian logistic regression). Resampling whole bookmarks and
  refitting (a bookmark bootstrap) gives a one-sided confidence bound
  instead; its replicate fractions are not posterior probabilities, so the
  rule then reads as "the 95% upper confidence bound is below 25%".
- **Baseline:** Beta posteriors per (score band × hop distance) cell are a
  useful baseline, but naive pair counts overstate precision because pairs
  from one bookmark aren't independent. Pooling neighbouring bands with an
  isotonic fit adds a monotonicity assumption; it does not add observations.

## 5. The asymmetry

- **(John)** "Likely belongs" is harder to conclude than "likely doesn't
  belong".
- **(proposed)** The counts point the same way: about 20,000 bookmarks across
  about 2,300 folders, one recorded destination each, so positive examples
  are scarce. Per the caution above, the large number of unobserved pairs
  can't simply be counted as negatives. Reaching "likely belongs" from
  scores alone will be rare; it usually needs extra evidence (a nearby
  existing filing, the user's confirmation).

## 6. Words, numbers and bits

- **(John)** Modifier words are optional and arbitrary. We could use numbers
  only, or words such as "somewhat likely". The question is whether a word
  grammar helps understanding. The vocabulary should be configurable, and
  could follow the IPCC scale.
- **(proposed)** Numbers are the source of truth; words are a display and
  rule-writing layer, each word fixed to one range. Probability and
  confidence are separate axes, so no stacked modifiers. The IPCC precedent:
  "likely" 66–100%, "very likely" 90–100%, "unlikely" 0–33%, with confidence
  stated separately (very low … very high).
- **(John)** Bits have nice unit properties: talk in bits above or below even
  odds, and select a modifier vocabulary based on bits.
- **(proposed)** Use log-odds in bits, log2(p / (1 − p)). Evidence adds in
  bits only when its likelihood ratios are conditionally independent; a
  jointly fitted model avoids that assumption.
  - IPCC "likely" starts at about +0.96 bits (2:1) and "very likely" at
    +3.17 bits (9:1), so they are about two bits apart. What does hold neatly
    is the middle: "about as likely as not" is within about one bit of even.
  - A whole-bit vocabulary is a configurable alternative: +1 bit = 67%,
    +2 = 80%, +3 = 89%. It stays near IPCC at the first and third steps and
    adds a step between them.
  - Priors in bits: a uniform choice of one folder out of 2,288 starts at
    about −11.2 bits, so reaching "likely" takes about 12 bits of evidence.
    That uniform prior is for one recorded destination, not for belonging
    in any of several acceptable folders.

## 7. Statements about sets

- **(John)** Statements about sets are more precise and more useful than
  statements about single folders, e.g. "the folder is likely in the top 10
  ranked items", because they relate to page sizes.
- **(proposed)** A set statement is a hit rate (R@k / hit@k), which can be
  measured directly, one hit or miss per bookmark; UnifyWeaver's curation
  metrics already compute R@1, R@5 and R@10. In bits, the top-10 set starts
  at about −7.8 bits rather than −11.2, another reason set claims come
  easier. Measured top-10 and top-50 rates would read as "likely on page 1,
  very likely within five pages". Caution: the hit rates quoted in the
  discussion (e5-base top-1 ≈ 41%, top-10 ≈ 79%) come from the WordNet noun
  tree, not from the Pearltrees folders. Those still need measuring.

## 8. Confidence and precision

- **(John)** Confidence is a second statement about a set. It depends on
  variability, which needs a large sample to estimate with high confidence.
- **(proposed)** Call the width, in bits, of the
  log-odds' 95% interval *precision*. It shrinks roughly as 1/√n. As a
  planning estimate (normal approximation, independent Bernoulli outcomes),
  a 1-bit-wide interval (±0.5 bit) needs about 128 held-out bookmarks at even
  odds and about 355 at 10%. A 1-bit width is a sensible target, not a
  guarantee. John's rule from section 4 in bits: "95% chance it's under 25%"
  is "the one-sided 95% upper bound of the log-odds is below about −1.6 bits".
- **(proposed)** IPCC *confidence* is broader than precision: it also weighs
  whether sources agree. Our analogues are two encoders giving different
  answers, or a calibration measured on WordNet being applied to Pearltrees.
  Either should lower confidence even when precision is high.

## 9. Why "gating"

- **(John)** The three-valued logic assigns truth values to statements about
  probability and confidence, so it acts as a gating logic.
- **(proposed)** The gate sits between a statistical layer (ranker scores,
  calibrated posteriors) and a logical layer (defaults, rules, K3
  connectives). The statistical layer never leaks raw scores into the logic;
  it only emits `just(true)`, `just(false)` or `nothing` for a stated claim
  at a stated threshold. Rules then compose verdicts with Kleene AND/OR, and
  `nothing` routes the case to more work.
- **(proposed)** Both calibrated verdicts are *soft*
  evidence. "Likely doesn't belong" must never assert
  `known_false(belongs(...))` in PyroLogi, and never set the hard presence
  bit P in UnifyWeaver's circuit IR (section A7). In the two-channel
  encoding, "likely belongs" feeds the soft *for* wire and "likely doesn't
  belong" the soft *against* wire; both firing is a soft conflict to report.
- **(proposed)** Keep the *keep* mask separate from the
  *show* bit, and keep soft conflicts out of the pruning path. After any hard
  evidence is resolved, prune only on *against only*. Unknown and soft
  conflict both stay in the candidate pool, with conflicts reported
  separately. (A single posterior with these disjoint thresholds can't set
  both bits; a soft conflict comes from combining sources or rules.)

## 10. Link to the GPU work: circuit IR and gated activations

- **(John)** The gating logic fits the GPU work, such as UnifyWeaver's
  circuit IR, and the recent discussion of gated activations.
- **(proposed)** The gate lowers onto the circuit IR's
  primitives (`affine`, `boolean`, `reglu`; see A7 and the defaults section
  of `WAM_CIRCUIT_IR_PROPOSAL.md`). In the exact mode, calibration runs
  outside the circuit: the verdicts are precomputed as integer bits and fed
  in, rather than promising exact fractional log-odds inside it.

| Step in this note | Circuit primitive |
|---|---|
| Score from a jointly fitted model (sections 4, 6) | `affine` (relaxed mode); summing score and hop terms as *independent* evidence needs conditional likelihood ratios |
| "Likely belongs" verdict | precomputed 0/1 bit (exact) or `boolean` on the model output → soft *for* wire |
| "Likely doesn't belong" verdict | precomputed 0/1 bit (exact) or `boolean` → soft *against* wire |
| Keep mask, separate from the show bit | `boolean`: keep = not (against ∧ ¬for), after hard evidence; a soft conflict is kept and flagged |
| Soft-conflict flag | `boolean`: for ∧ against |
| Let a candidate's value through only when its gate is open | `reglu(Out, Gate, Val)` = relu(Gate) · Val |
| Compose verdicts with Kleene AND / OR, two-channel | `boolean`: AND = (for₁ ∧ for₂, against₁ ∨ against₂), OR = (for₁ ∨ for₂, against₁ ∧ against₂) |
| Same, on a scalar 0/1/2 wire | min / max, each affine plus ReLU |

- **(proposed)** The `reglu` row is the gated activation: a value branch
  multiplied by a gate branch, as in GLU-style layers (ReGLU, SwiGLU).
  Here the gate branch is not an opaque learned unit but the truth of a
  stated claim about probability, so each gate has a readable meaning
  ("this folder is likely within the top 10").
- **(proposed)** In the relaxed mode used for training, each threshold test
  becomes a steep sigmoid, σ((x − τ)/T), the same device the circuit IR uses
  for its "hard-ish" veto gate L, so gradients reach the thresholds and
  model weights. The exact mode keeps the K3 tables.
- **(proposed)** Both calibrated verdicts stay on the soft wires and never
  set the Boolean presence bit P (section 9).

## Where the pieces live

- **PyroLogi:** the verdict semantics (what `just(true)`, `just(false)` and
  `nothing` mean for a probabilistic claim) and their provenance.
- **UnifyWeaver:** ranker calibration, pruning metrics (exclusions and
  savings) and the circuit lowering.

## Open questions

1. Should the probability thresholds (25%, 75%) and the 95% mass be fixed
   defaults or per-rule parameters?
2. Which vocabulary ships by default: IPCC, the whole-bit scale, or numbers
   only?
3. Besides score and hop distance, does the calibration model need folder
   size or depth as features?
4. How should exceptions to the A ⊆ B default (topic-free folders) be
   declared: by hand, or detected from low internal similarity?
5. The split above puts calibration in UnifyWeaver and verdict semantics
   in PyroLogi. Does John agree?
6. How should disagreement between encoders lower confidence: a fixed
   penalty in bits, or a mixture of their posteriors?
7. How should a soft conflict (both verdicts firing) surface in PyroLogi?
   `maybe/2` raises an error on a conflict, but `maybe_evidence/2` already
   returns `positive`, `negative`, `none` or `conflict` without throwing.
   Soft verdicts could reuse that shape, with a tag that tells a soft
   conflict from a hard one. (Done this way in `soft_verdict.pl`:
   `soft_evidence/2` returns `likely`, `unlikely`, `unknown` or `conflict`,
   and `gate/2` tags a conflict as `hard_conflict` or `soft_conflict`.)
8. In the relaxed (training) mode, should the fitted calibration model be a
   frozen table read with `index_read`, or a small learnable layer?

## Related

- `core/prolog/maybe.pl`: the open-world three-valued reading this builds on.
- `core/prolog/soft_verdict.pl`: soft verdicts from calibration counts and
  the hard-then-soft gate.
- UnifyWeaver `docs/proposals/WAM_CIRCUIT_IR_PROPOSAL.md`, section A7
  (K3 and the two-channel encoding).
- UnifyWeaver `docs/proposals/CURATION_QUALITY_METRICS.md` (R@k metrics).
