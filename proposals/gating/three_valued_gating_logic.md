# Three-valued gating logic over probability and confidence

Status: theory draft, December 2026. Not implemented. Nothing here is loaded
by `init.pl` or the tests.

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
- **(proposed)** marks the reviewer-facing working-out, which John has not
  confirmed.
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
- **(proposed)** Represent the fuzzy number as an interval: a 95% range for
  P(b belongs in F). Ranker score and hop distance set the range; further
  evidence narrows it. Kleene AND and OR are min and max on the range ends,
  so the K3 truth tables still hold.

## 4. The thresholds

- **(John)** "Likely doesn't belong" = more than 95% probability that the
  chance of belonging is under 25%.
- **(John)** "Likely belongs" is the mirror: more than 95% probability that
  the chance of belonging is 75% or more.
- **(proposed)** Anything else is unknown: either the range sits in the
  middle, or it is too wide to call. As a gate:

| Value | Condition on the 95% range of P(belongs) | Gate action |
|---|---|---|
| `just(true)` — likely belongs | lower end ≥ 0.75 | show / accept as candidate |
| `just(false)` — likely doesn't belong | upper end < 0.25 | rule out |
| `nothing` — unknown | otherwise | keep, needs more work |

- **(John)** Example rule: if the embedding dot product is under 0.25 and the
  folder is more than two hops away, it likely doesn't belong.
- **(proposed)** Keep the shape, but fit the numbers rather than pick 0.25 by
  hand. A dot product is not a probability, and encoders spread their scores
  differently (e5's scores sit mostly high, so a fixed 0.25 would rule out
  almost nothing). Instead, on held-out filings, count for each
  (score band × hop distance) cell how often the true folder lands there. A
  Beta posterior on those counts gives the 95% range directly, and cells with
  little data get wide ranges and so stay unknown on their own. Report the
  rule's cost as the share of true folders it wrongly rules out, and its gain
  as how much it shortens the list.

## 5. The asymmetry

- **(John)** "Likely belongs" is harder to conclude than "likely doesn't
  belong".
- **(proposed)** The data makes this concrete. About 20,000 bookmarks each
  have one right folder and about 2,300 wrong ones. "Doesn't belong" cells see
  millions of pairs and reach high confidence easily; "belongs" cells get one
  example per bookmark and stay wide. A monotone (isotonic) fit across
  neighbouring score bands can narrow the thin cells without inventing data.
  Reaching "likely belongs" from scores alone will be rare; it usually needs
  extra evidence (a nearby existing filing, the user's confirmation).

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
- **(proposed)** Use log-odds in bits, log2(p / (1 − p)). Independent pieces
  of evidence then add.
  - IPCC "likely" starts at about +0.96 bits (2:1) and "very likely" at
    +3.17 bits (9:1), so they are about two bits apart. What does hold neatly
    is the middle: "about as likely as not" is within about one bit of even.
  - A whole-bit vocabulary is a configurable alternative: +1 bit = 67%,
    +2 = 80%, +3 = 89%. It stays near IPCC at the first and third steps and
    adds a step between them.
  - Priors in bits: one folder out of 2,288 starts at about −11.2 bits, so
    reaching "likely" takes about 12 bits of evidence.

## 7. Statements about sets

- **(John)** Statements about sets are more precise and more useful than
  statements about single folders, e.g. "the folder is likely in the top 10
  ranked items", because they relate to page sizes.
- **(proposed)** A set statement is a hit rate (R@k / hit@k), which can be
  measured directly; UnifyWeaver's curation metrics already compute R@1, R@5
  and R@10. In bits, the top-10 set starts at about −7.8 bits rather than
  −11.2, another reason set claims come easier. Measured top-10 and top-50
  rates would read as "likely on page 1, very likely within five pages".
  Caution: the hit rates quoted in the discussion (e5-base top-1 ≈ 41%,
  top-10 ≈ 79%) come from the WordNet noun tree, not from the Pearltrees
  folders. Those still need measuring.

## 8. Confidence

- **(John)** Confidence is a second statement about a set. It depends on
  variability, which needs a large sample to estimate with high confidence.
- **(proposed)** Define confidence as the width, in bits, of the 95% range of
  the log-odds for a cell or set. The width shrinks roughly as 1/√n. A range
  1 bit wide (±0.5 bit) needs about 130 held-out filings at even odds and
  about 360 at 10%. A 1-bit width is a sensible target for "high confidence",
  but it is not built in. John's rule from section 4 fits: "95% chance it's
  under 25%" is "the top of the 95% range is below about −1.6 bits".
- **(proposed)** As in IPCC, confidence should also drop when sources
  disagree: two encoders giving different answers, or a calibration measured
  on WordNet being applied to Pearltrees. Either widens the range.

## 9. Why "gating"

- **(John)** The three-valued logic assigns truth values to statements about
  probability and confidence, so it acts as a gating logic.
- **(proposed)** The gate sits between a statistical layer (ranker scores,
  calibrated ranges) and a logical layer (defaults, rules, K3 connectives).
  The statistical layer never leaks raw scores into the logic; it only emits
  `just(true)`, `just(false)` or `nothing` for a stated claim at a stated
  threshold and confidence. Rules then compose gates with Kleene AND/OR, and
  `nothing` routes the case to more work. This also fits the two-channel
  (evidence for / evidence against) encoding in UnifyWeaver's WAM circuit IR
  proposal (section A7): "likely belongs" feeds the *for* channel, "likely
  doesn't belong" the *against* channel, and both firing is a conflict to
  report, not to resolve silently.

## 10. Link to the GPU work: circuit IR and gated activations

- **(John)** The gating logic fits the GPU work, such as UnifyWeaver's
  circuit IR, and the recent discussion of gated activations.
- **(proposed)** Every step of the gate lowers onto the circuit IR's
  primitives (`affine`, `boolean`, `reglu`; see A7 and the defaults section
  of `WAM_CIRCUIT_IR_PROPOSAL.md`):

| Step in this note | Circuit primitive |
|---|---|
| Sum independent evidence in bits (section 6) | `affine`: log-odds add, so a calibrated score plus a hop-distance term is one weighted sum |
| Range ends: centre ± half-width in bits (section 8) | `affine` on two wires |
| "Likely belongs": lower end ≥ τ_hi | `boolean` comparison → *for* wire |
| "Likely doesn't belong": upper end < τ_lo | `boolean` comparison → *against* wire |
| "High confidence": width < w_max | `boolean` comparison → a confidence gate |
| Let a candidate's value through only when its gate is open | `reglu(Out, Gate, Val)` = relu(Gate) · Val |
| Compose claims with Kleene AND / OR | min / max, each affine plus ReLU |

- **(proposed)** That last row is the gated activation: a value branch
  multiplied by a gate branch, as in GLU-style layers (ReGLU, SwiGLU).
  Here the gate branch is not an opaque learned unit but the truth of a
  stated claim about probability and confidence, so each gate has a
  readable meaning ("this folder is likely within the top 10, with high
  confidence").
- **(proposed)** The two modes carry over unchanged. In exact mode the
  thresholds are hard comparisons and the gates are 0/1. In the relaxed
  mode used for training, each comparison becomes a steep sigmoid,
  σ((x − τ)/T), the same device the circuit IR uses for its "hard-ish"
  veto gate L. Gradients then reach the thresholds and the evidence
  weights, while the exact mode keeps the K3 tables.
- **(proposed)** The circuit IR's hard/soft split fits as well: a
  calibrated "likely doesn't belong" is soft evidence (a default-strength
  *against*), not a proof, so it should never set the Boolean presence bit
  P that lets hard evidence veto defaults.

## Open questions

1. Should the probability thresholds (25%, 75%) and the 95% level be fixed
   defaults or per-rule parameters?
2. Which vocabulary ships by default: IPCC, the whole-bit scale, or numbers
   only?
3. Is a cell keyed on (score band × hop distance) enough, or does folder size
   or depth need to be a key too?
4. How should exceptions to the A ⊆ B default (topic-free folders) be
   declared: by hand, or detected from low internal similarity?
5. Where does calibration live: in UnifyWeaver next to the ranker, with
   PyroLogi only consuming three-valued verdicts?
6. How should disagreement between encoders widen the range: a fixed
   penalty in bits, or a mixture of their ranges?
7. What happens to `maybe/2` when both gates fire: raise a conflict, as it
   does for `known_false/1` today, or report it as a value?
8. In the circuit, should the calibration table (score band × hop distance →
   range) be an `index_read` over a frozen table, or a small learned
   monotone function?

## Related

- `core/prolog/maybe.pl`: the open-world three-valued reading this builds on.
- UnifyWeaver `docs/proposals/WAM_CIRCUIT_IR_PROPOSAL.md`, section A7
  (K3 and the two-channel encoding).
- UnifyWeaver `docs/proposals/CURATION_QUALITY_METRICS.md` (R@k metrics).
