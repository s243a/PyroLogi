% soft_verdict.pl - Calibrated (soft) three-valued verdicts for gating
%
% Turns counts from a calibration table into one of four verdicts about a
% probabilistic claim, and gates a claim on hard evidence first and soft
% evidence second. See proposals/gating/three_valued_gating_logic.md,
% sections 4 and 9, and open question 7.
%
% Verdicts (the soft counterpart of maybe_evidence/2's positive, negative,
% none and conflict):
%   likely    - more than Mass posterior probability that p >= High
%   unlikely  - more than Mass posterior probability that p <  Low
%   unknown   - neither
%   conflict  - sources disagree: one says likely, another unlikely
% Defaults: Low = 0.25, High = 0.75, Mass = 0.95, uniform Beta(1,1) prior.
% Beta(1,1) is a documented baseline, not evidence that the trials are
% independent; pass prior(A0, B0) to state another.
% With these disjoint thresholds a single posterior can never be both
% likely and unlikely; a conflict only comes from combining sources.
%
% Soft verdicts are never hard evidence. Nothing here asserts or reads a
% known_false/1 fact on a soft verdict's behalf: "unlikely" prunes a
% candidate from a shortlist, it does not prove the claim false.
%
% Gating (gate/2) puts hard evidence first:
%   hard positive (the claim is provable)        -> show
%   hard negative (known_false/1 proves it)      -> prune
%   hard conflict                                -> keep, flagged
%   otherwise the soft verdict decides:
%     likely -> show, unlikely -> prune, unknown -> keep,
%     soft conflict -> keep, flagged
% Only "unlikely" with no hard positive prunes. Unknown and conflicts stay
% in the candidate pool.

:- encoding(utf8).

:- module(soft_verdict, [
    soft_verdict/2,
    soft_verdict/3,
    soft_combine/2,
    soft_evidence/2,
    soft_value/2,
    soft_channels/2,
    soft_and/3,
    soft_or/3,
    soft_not/2,
    soft_keep/1,
    gate/2,
    beta_upper_tail/4
]).

:- use_module(maybe, [maybe_evidence/2]).

:- meta_predicate
    soft_evidence(:, -),
    gate(:, -).

% ----------------------
% Verdict from counts
% ----------------------

% soft_verdict(+Counts, -Verdict)
% soft_verdict(+Counts, +Options, -Verdict)
%   Counts:  hits(K, N), K successes in N held-out trials (e.g. K of N
%            bookmarks in a score band had their recorded folder in the top k)
%   Options: low(L), high(H), mass(M), prior(A0, B0) with A0, B0 positive
%            integers (pseudo-counts of hits and misses). Each at most once;
%            an unknown or repeated option is an error, not ignored.
soft_verdict(Counts, Verdict) :-
    soft_verdict(Counts, [], Verdict).

soft_verdict(hits(K, N), Options, Verdict) :-
    check_options(Options, [low/1, high/1, mass/1, prior/2]),
    must_be(nonneg, K),
    must_be(nonneg, N),
    (   K =< N -> true
    ;   domain_error(hits_at_most_trials, hits(K, N))
    ),
    rule_values(Options, Low, High, Mass, A0, B0),
    A is A0 + K,
    B is B0 + N - K,
    beta_upper_tail(A, B, High, PrHigh),        % Pr(p >= High)
    beta_upper_tail(A, B, Low, PrAtLeastLow),   % Pr(p >= Low)
    PrLow is 1 - PrAtLeastLow,                  % Pr(p <  Low)
    (   PrHigh > Mass -> Verdict = likely
    ;   PrLow > Mass  -> Verdict = unlikely
    ;   Verdict = unknown
    ).

% rule_values(+Options, -Low, -High, -Mass, -A0, -B0): the rule with
% defaults filled in, every value checked.
rule_values(Options, Low, High, Mass, A0, B0) :-
    option_value(low(Low), Options, 0.25),
    option_value(high(High), Options, 0.75),
    option_value(mass(Mass), Options, 0.95),
    option_value2(prior(A0, B0), Options, 1, 1),
    check_rule(Low, High, Mass, A0, B0).

% check_options(+Options, +Allowed): a proper list of distinct option
% names, each in Allowed (Name/Arity).
check_options(Options, Allowed) :-
    must_be(list, Options),
    (   member(O, Options), \+ allowed_option(O, Allowed)
    ->  domain_error(soft_verdict_option(Allowed), O)
    ;   true
    ),
    findall(N/A, ( member(O, Options), functor(O, N, A) ), Keys),
    msort(Keys, Sorted), sort(Keys, Unique),
    (   Sorted == Unique
    ->  true
    ;   domain_error(options_without_duplicates, Options)
    ).

allowed_option(O, Allowed) :-
    compound(O),
    functor(O, N, A),
    memberchk(N/A, Allowed).

option_value(Opt, Options, Default) :-
    arg(1, Opt, V),
    (   memberchk(Opt, Options) -> true ; V = Default ).

option_value2(Opt, Options, D1, D2) :-
    arg(1, Opt, V1), arg(2, Opt, V2),
    (   memberchk(Opt, Options) -> true ; V1 = D1, V2 = D2 ).

check_rule(Low, High, Mass, A0, B0) :-
    must_be(number, Low), must_be(number, High), must_be(number, Mass),
    must_be(positive_integer, A0), must_be(positive_integer, B0),
    (   0 < Low, Low =< High, High < 1 -> true
    ;   domain_error(thresholds_0_lt_low_le_high_lt_1, Low-High)
    ),
    (   0.5 =< Mass, Mass < 1 -> true
    ;   domain_error(mass_in_half_open_0_5_1, Mass)
    ).

% beta_upper_tail(+A, +B, +X, -P)
%   P = Pr(p >= X) for p ~ Beta(A, B), A and B positive integers, 0 < X < 1.
%   For integer parameters the identity Pr(p >= X) =
%   Pr(Binomial(A+B-1, X) =< A-1) is exact; this evaluates it numerically,
%   in floating point (log-space terms, lgamma), so P carries rounding
%   error. Cost: one term per entry on the shorter side of the sum.
beta_upper_tail(A, B, X, P) :-
    must_be(positive_integer, A),
    must_be(positive_integer, B),
    N is A + B - 1,
    LX is log(X),
    L1X is log(1 - X),
    (   A =< N - A + 1
    ->  binom_log_sum(N, 0, A - 1, LX, L1X, LS),     % Pr(Bin =< A-1)
        P0 is exp(LS)
    ;   binom_log_sum(N, A, N, LX, L1X, LS),         % Pr(Bin >= A)
        P0 is 1 - exp(LS)
    ),
    P is min(1.0, max(0.0, P0)).

% log of sum_{j=Lo}^{Hi} C(N,j) x^j (1-x)^(N-j)
binom_log_sum(N, Lo0, Hi0, LX, L1X, LS) :-
    Lo is Lo0, Hi is Hi0,
    LgN is lgamma(N + 1),
    findall(T,
            ( between(Lo, Hi, J),
              T is LgN - lgamma(J + 1) - lgamma(N - J + 1)
                   + J * LX + (N - J) * L1X ),
            Ts),
    log_sum_exp(Ts, LS).

log_sum_exp([], LS) :- !, LS is -inf.
log_sum_exp(Ts, LS) :-
    max_list(Ts, M),
    foldl([T, S0, S]>>(S is S0 + exp(T - M)), Ts, 0.0, S),
    LS is M + log(S).

% ----------------------
% Combining sources
% ----------------------

% soft_combine(+Verdicts, -Verdict)
%   Unknown sources add nothing. Likely and unlikely together is a conflict;
%   a source that is already a conflict stays one.
soft_combine(Verdicts, Verdict) :-
    maplist(must_be_verdict, Verdicts),
    (   memberchk(conflict, Verdicts) -> Verdict = conflict
    ;   memberchk(likely, Verdicts), memberchk(unlikely, Verdicts)
    ->  Verdict = conflict
    ;   memberchk(likely, Verdicts) -> Verdict = likely
    ;   memberchk(unlikely, Verdicts) -> Verdict = unlikely
    ;   Verdict = unknown
    ).

must_be_verdict(V) :-
    (   verdict(V) -> true ; must_be(oneof([likely, unlikely, unknown, conflict]), V) ).

verdict(likely).
verdict(unlikely).
verdict(unknown).
verdict(conflict).

% soft_evidence(:Claim, -Verdict)
%   Collects every soft_source(Claim, Source) the knowledge base gives for a
%   ground claim and combines them. The knowledge base is the calling module
%   (user for a plain query), as for maybe_evidence/2. Never throws on a
%   conflict; with no sources the verdict is unknown.
%
%   The rule (low, high, mass, and a default prior) belongs to the claim:
%   soft_policy(Claim, Options) in the knowledge base, at most one, or the
%   defaults. Every source of the claim is judged under that one rule, so
%   verdicts about different cutoffs are never combined. A source is
%   hits(K, N), or hits(K, N, [prior(A0, B0)]) to give that source its own
%   prior; thresholds and mass are not accepted per source. Sources should
%   count the same event in the same population; that is the knowledge
%   base's responsibility.
soft_evidence(MClaim, Verdict) :-
    strip_module(MClaim, KB, Claim),
    must_be(ground, Claim),
    claim_policy(KB, Claim, Policy),
    (   predicate_property(KB:soft_source(_, _), defined)
    ->  findall(S, KB:soft_source(Claim, S), Ss)
    ;   Ss = []
    ),
    maplist(source_verdict(Policy), Ss, Vs),
    soft_combine(Vs, Verdict).

claim_policy(KB, Claim, Policy) :-
    (   predicate_property(KB:soft_policy(_, _), defined)
    ->  findall(P, KB:soft_policy(Claim, P), Ps)
    ;   Ps = []
    ),
    (   Ps == []
    ->  Policy = []
    ;   Ps = [Policy]
    ->  check_options(Policy, [low/1, high/1, mass/1, prior/2]),
        % names and values, before any source is read
        rule_values(Policy, _, _, _, _, _)
    ;   domain_error(at_most_one_soft_policy, Claim)
    ).

source_verdict(Policy, hits(K, N), V) :- !,
    soft_verdict(hits(K, N), Policy, V).
source_verdict(Policy, hits(K, N, SourceOptions), V) :- !,
    check_options(SourceOptions, [prior/2]),
    (   memberchk(prior(A0, B0), SourceOptions)
    ->  exclude([O]>>functor(O, prior, 2), Policy, P0),
        Options = [prior(A0, B0) | P0]
    ;   Options = Policy
    ),
    soft_verdict(hits(K, N), Options, V).
source_verdict(_, S, _) :-
    domain_error(soft_source, S).

% ----------------------
% K3 view and two-channel connectives
% ----------------------

% soft_value(+Verdict, -Maybe): the verdict as a maybe/2 value, for
% composing with and_kb_maybe/3 and friends. A soft conflict reads as
% nothing (it stays in the pool); report it separately.
soft_value(likely,   just(true)).
soft_value(unlikely, just(false)).
soft_value(unknown,  nothing).
soft_value(conflict, nothing).

% soft_channels(?Verdict, ?For-Against): the two-channel encoding
% (soft for wire, soft against wire), as in UnifyWeaver's circuit IR A7.
soft_channels(V, F-A) :-
    (   nonvar(V)
    ->  verdict_channels(V, F, A)
    ;   Key is 2 * F + A,
        channels_verdict(Key, V)
    ).

verdict_channels(likely,   1, 0).
verdict_channels(unlikely, 0, 1).
verdict_channels(unknown,  0, 0).
verdict_channels(conflict, 1, 1).

channels_verdict(0, unknown).
channels_verdict(1, unlikely).
channels_verdict(2, likely).
channels_verdict(3, conflict).

% Kleene connectives on the two channels:
%   AND = (for1 and for2, against1 or against2)
%   OR  = (for1 or for2,  against1 and against2)
%   NOT swaps the channels.
% On verdicts without conflict these are the strong Kleene tables of
% and_kb_maybe/3 and or_kb_maybe/3 under soft_value/2.
soft_and(V1, V2, V) :-
    soft_channels(V1, F1-A1), soft_channels(V2, F2-A2),
    F is F1 /\ F2, A is A1 \/ A2,
    soft_channels(V, F-A).

soft_or(V1, V2, V) :-
    soft_channels(V1, F1-A1), soft_channels(V2, F2-A2),
    F is F1 \/ F2, A is A1 /\ A2,
    soft_channels(V, F-A).

soft_not(V1, V) :-
    soft_channels(V1, F-A),
    soft_channels(V, A-F).

% soft_keep(+Verdict): the keep mask. Prune only on "against only".
soft_keep(V) :-
    soft_channels(V, F-A),
    \+ (A =:= 1, F =:= 0).

% ----------------------
% Gate: hard evidence first, then soft
% ----------------------

% gate(:Claim, -gate(Action, Basis))
%   Action: show, keep or prune. Basis: hard, soft, unknown, hard_conflict
%   or soft_conflict. Hard evidence comes from maybe_evidence/2 on the same
%   claim; soft evidence from soft_evidence/2. The claim must be ground.
gate(MClaim, gate(Action, Basis)) :-
    strip_module(MClaim, _, Claim),
    must_be(ground, Claim),
    maybe_evidence(MClaim, Hard),
    (   Hard == positive -> Action = show,  Basis = hard
    ;   Hard == negative -> Action = prune, Basis = hard
    ;   Hard == conflict -> Action = keep,  Basis = hard_conflict
    ;   soft_evidence(MClaim, Soft),
        soft_gate(Soft, Action, Basis)
    ).

soft_gate(likely,   show,  soft).
soft_gate(unlikely, prune, soft).
soft_gate(unknown,  keep,  unknown).
soft_gate(conflict, keep,  soft_conflict).
