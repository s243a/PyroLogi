% test_soft_verdict.pl - Soft (calibrated) verdicts and gating, made-up data only
% Run from the repository root:
%   swipl -g run_tests -t halt tests/prolog/test_soft_verdict.pl

:- encoding(utf8).
:- use_module(library(plunit)).
:- use_module('../../core/prolog/maybe').
:- use_module('../../core/prolog/soft_verdict').

close_to(X, Y) :- abs(X - Y) < 1.0e-9.

% ----------------------
% Beta tails
% ----------------------

:- begin_tests(beta_tail).

% Beta(1,1) is uniform: Pr(p >= x) = 1 - x
test(uniform) :-
    forall(member(X, [0.1, 0.25, 0.5, 0.75, 0.9]),
           ( beta_upper_tail(1, 1, X, P), Want is 1 - X,
             assertion(close_to(P, Want)) )).

% Beta(2,1): Pr(p >= x) = 1 - x^2 ;  Beta(1,2): Pr(p >= x) = (1-x)^2
test(small_closed_forms) :-
    beta_upper_tail(2, 1, 0.3, P1), W1 is 1 - 0.3**2, assertion(close_to(P1, W1)),
    beta_upper_tail(1, 2, 0.3, P2), W2 is 0.7**2,     assertion(close_to(P2, W2)).

% Symmetry: Pr_{Beta(a,b)}(p >= x) = Pr_{Beta(b,a)}(p <= 1-x)
test(symmetry) :-
    forall(member(A-B-X, [3-7-0.2, 10-4-0.6, 50-60-0.45, 200-3-0.97]),
           ( beta_upper_tail(A, B, X, P),
             beta_upper_tail(B, A, 1 - X, Q),
             S is P + Q, assertion(close_to(S, 1.0)) )).

% Both summation branches agree around the switch point
test(branches_agree) :-
    beta_upper_tail(30, 31, 0.5, P), beta_upper_tail(31, 30, 0.5, Q),
    S is P + Q, assertion(close_to(S, 1.0)).

% Large counts stay finite and in [0, 1]
test(large_counts) :-
    beta_upper_tail(5001, 15001, 0.25, P),
    assertion((P >= 0.0, P =< 1.0)),
    assertion(P > 0.4), assertion(P < 0.6).

:- end_tests(beta_tail).

% ----------------------
% Verdicts from counts (John's rule: 25% / 75% / 95% mass, one-sided)
% ----------------------

:- begin_tests(soft_verdict).

test(no_data_is_unknown) :-
    soft_verdict(hits(0, 0), V), assertion(V == unknown).

test(thin_band_stays_unknown) :-
    soft_verdict(hits(3, 3), A), assertion(A == unknown),
    soft_verdict(hits(0, 3), B), assertion(B == unknown).

test(strong_hit_rate_is_likely) :-
    soft_verdict(hits(90, 100), V), assertion(V == likely).

test(weak_hit_rate_is_unlikely) :-
    soft_verdict(hits(5, 100), V), assertion(V == unlikely).

test(middle_rate_is_unknown_however_much_data) :-
    soft_verdict(hits(5000, 10000), V), assertion(V == unknown).

% One-sided: hits(18, 19) under Beta(1,1) gives Pr(p >= 0.75) = 0.9757
% (= 1 - 5 * 0.75^19 - 0.75^20), likely at 95% mass but not at 99%;
% hits(14, 15) gives 0.9365, unknown at 95%
test(one_sided_mass) :-
    soft_verdict(hits(18, 19), A), assertion(A == likely),
    soft_verdict(hits(18, 19), [mass(0.99)], B), assertion(B == unknown),
    soft_verdict(hits(14, 15), C), assertion(C == unknown).

% Just above and below the high threshold with plenty of data
test(near_threshold) :-
    soft_verdict(hits(7800, 10000), A), assertion(A == likely),
    soft_verdict(hits(7400, 10000), B), assertion(B == unknown).

test(custom_thresholds) :-
    soft_verdict(hits(60, 100), [low(0.1), high(0.5)], V), assertion(V == likely).

test(prior_pseudo_counts) :-
    soft_verdict(hits(18, 19), [prior(1, 20)], V), assertion(V == unknown).

test(bad_counts, [throws(error(domain_error(_, _), _))]) :-
    soft_verdict(hits(5, 3), _).

test(bad_thresholds, [throws(error(domain_error(_, _), _))]) :-
    soft_verdict(hits(1, 2), [low(0.8), high(0.2)], _).

test(bad_prior, [throws(error(type_error(_, _), _))]) :-
    soft_verdict(hits(1, 2), [prior(0.5, 1)], _).

test(one_answer) :-
    findall(V, soft_verdict(hits(90, 100), V), Vs), assertion(Vs == [likely]).

test(unknown_option, [throws(error(domain_error(_, hgih(0.5)), _))]) :-
    soft_verdict(hits(1, 2), [hgih(0.5)], _).

test(duplicate_option, [throws(error(domain_error(options_without_duplicates, _), _))]) :-
    soft_verdict(hits(1, 2), [mass(0.9), mass(0.99)], _).

test(options_must_be_a_list, [throws(error(type_error(list, _), _))]) :-
    soft_verdict(hits(1, 2), mass(0.9), _).

:- end_tests(soft_verdict).

% ----------------------
% Combining sources and the two-channel connectives
% ----------------------

:- begin_tests(soft_combine).

test(combine_table) :-
    forall(member(Vs-Want,
                  [ []-unknown, [unknown]-unknown, [likely, unknown]-likely,
                    [unlikely, unknown, unlikely]-unlikely,
                    [likely, unlikely]-conflict, [conflict]-conflict,
                    [likely, conflict]-conflict ]),
           ( soft_combine(Vs, V), assertion(V == Want) )).

test(bad_verdict, [throws(error(_, _))]) :-
    soft_combine([maybe_so], _).

% Without conflicts, the two-channel AND/OR/NOT equal the strong Kleene
% tables of maybe.pl under soft_value/2
test(kleene_agreement) :-
    Vs = [likely, unlikely, unknown],
    forall(( member(A, Vs), member(B, Vs) ),
           ( soft_and(A, B, AB), soft_value(AB, VAB),
             soft_value(A, MA), soft_value(B, MB),
             and_kb_maybe(MA, MB, WAB), assertion(VAB == WAB),
             soft_or(A, B, OB), soft_value(OB, VOB),
             or_kb_maybe(MA, MB, WOB), assertion(VOB == WOB) )),
    forall(member(A, Vs),
           ( soft_not(A, NA), soft_value(NA, VNA), soft_value(A, MA),
             not_kb_maybe(MA, WNA), assertion(VNA == WNA) )).

% Conflicts propagate through the channels rather than disappearing
test(conflict_channels) :-
    soft_and(conflict, likely, A),   assertion(A == conflict),
    soft_and(conflict, unlikely, B), assertion(B == unlikely),
    soft_or(conflict, unlikely, C),  assertion(C == conflict),
    soft_or(conflict, likely, D),    assertion(D == likely),
    soft_not(conflict, E),           assertion(E == conflict).

test(de_morgan_two_channel) :-
    Vs = [likely, unlikely, unknown, conflict],
    forall(( member(A, Vs), member(B, Vs) ),
           ( soft_and(A, B, AB), soft_not(AB, L),
             soft_not(A, NA), soft_not(B, NB), soft_or(NA, NB, R),
             assertion(L == R) )).

% Keep mask: prune only on "against only"
test(keep_mask) :-
    assertion(soft_keep(likely)),
    assertion(soft_keep(unknown)),
    assertion(soft_keep(conflict)),
    assertion(\+ soft_keep(unlikely)).

:- end_tests(soft_combine).

% ----------------------
% Soft evidence and the gate, on a made-up filing knowledge base
% ----------------------

% Hard evidence: recorded filings and one explicit negative
:- dynamic user:belongs/2.
user:belongs(b1, folder_a).
user:belongs(b5, folder_d).
user:known_false(belongs(b2, folder_x)).
user:known_false(belongs(b5, folder_d)).    % contradicts the filing above

% Soft evidence: calibration counts per claim, made up
:- dynamic user:soft_source/2.
user:soft_source(belongs(b1, folder_b), hits(2, 100)).       % unlikely
user:soft_source(belongs(b2, folder_b), hits(95, 100)).      % likely
user:soft_source(belongs(b3, folder_c), hits(95, 100)).      % likely ...
user:soft_source(belongs(b3, folder_c), hits(1, 100)).       % ... and unlikely
user:soft_source(belongs(b4, folder_c), hits(3, 6)).         % thin: unknown
user:soft_source(belongs(b1, folder_a), hits(0, 100)).       % overridden by hard
user:soft_source(belongs(b6, folder_e), hits(1, 50, [prior(1, 1)])).  % unlikely
% A claim with its own rule: 60/100 is unknown under the defaults
user:soft_source(belongs(b7, folder_f), hits(60, 100)).
user:soft_policy(belongs(b7, folder_f), [high(0.5), low(0.1)]).
% Bad knowledge-base entries, one per claim
user:soft_source(belongs(b8, folder_g), hits(60, 100, [high(0.5)])).    % cutoff per source
user:soft_source(belongs(b8, folder_h), verdict(likely)).               % precomputed verdict
user:soft_source(belongs(b8, folder_i), hits(60, 100)).
user:soft_policy(belongs(b8, folder_i), []).
user:soft_policy(belongs(b8, folder_i), [mass(0.9)]).                   % two policies
user:soft_policy(belongs(b8, folder_j), [mass(2)]).                     % bad value, no sources
user:soft_source(belongs(b8, folder_k), hits(5, 10, [prior(1, 1)])).
user:soft_policy(belongs(b8, folder_k), [prior(0, 1)]).                 % bad prior, hidden by source

:- begin_tests(gate).

test(soft_evidence_values) :-
    soft_evidence(belongs(b1, folder_b), A), assertion(A == unlikely),
    soft_evidence(belongs(b2, folder_b), B), assertion(B == likely),
    soft_evidence(belongs(b3, folder_c), C), assertion(C == conflict),
    soft_evidence(belongs(b4, folder_c), D), assertion(D == unknown),
    soft_evidence(belongs(b9, folder_z), E), assertion(E == unknown).

% A soft conflict never throws, unlike maybe/2 on a hard conflict
test(soft_conflict_does_not_throw) :-
    catch(soft_evidence(belongs(b3, folder_c), V), _, fail),
    assertion(V == conflict).

test(hard_positive_beats_soft_negative) :-
    gate(belongs(b1, folder_a), G), assertion(G == gate(show, hard)).

test(hard_negative_prunes) :-
    gate(belongs(b2, folder_x), G), assertion(G == gate(prune, hard)).

test(hard_conflict_kept_and_flagged) :-
    gate(belongs(b5, folder_d), G), assertion(G == gate(keep, hard_conflict)).

test(soft_gates) :-
    gate(belongs(b1, folder_b), A), assertion(A == gate(prune, soft)),
    gate(belongs(b2, folder_b), B), assertion(B == gate(show, soft)),
    gate(belongs(b3, folder_c), C), assertion(C == gate(keep, soft_conflict)),
    gate(belongs(b4, folder_c), D), assertion(D == gate(keep, unknown)),
    gate(belongs(b9, folder_z), E), assertion(E == gate(keep, unknown)),
    gate(belongs(b6, folder_e), F), assertion(F == gate(prune, soft)).

% A soft "unlikely" never becomes hard evidence
test(soft_unlikely_is_not_known_false) :-
    gate(belongs(b1, folder_b), _),
    maybe_evidence(belongs(b1, folder_b), H), assertion(H == none),
    assertion(\+ user:known_false(belongs(b1, folder_b))).

test(one_answer) :-
    findall(G, gate(belongs(b3, folder_c), G), Gs), assertion(length(Gs, 1)).

test(claim_policy) :-
    soft_evidence(belongs(b7, folder_f), V), assertion(V == likely),
    soft_verdict(hits(60, 100), D), assertion(D == unknown).

test(nonground_claim, [throws(error(instantiation_error, _))]) :-
    soft_evidence(belongs(b3, _), _).

test(nonground_gate, [throws(error(instantiation_error, _))]) :-
    gate(belongs(_, folder_c), _).

test(cutoff_per_source_rejected, [throws(error(domain_error(_, high(0.5)), _))]) :-
    soft_evidence(belongs(b8, folder_g), _).

test(verdict_source_rejected, [throws(error(domain_error(soft_source, verdict(likely)), _))]) :-
    soft_evidence(belongs(b8, folder_h), _).

test(bad_policy_value_without_sources, [throws(error(domain_error(_, 2), _))]) :-
    soft_evidence(belongs(b8, folder_j), _).

test(bad_policy_prior_not_hidden_by_source, [throws(error(type_error(positive_integer, 0), _))]) :-
    soft_evidence(belongs(b8, folder_k), _).

% Hard evidence still decides first, before the soft policy is read
test(hard_short_circuit_skips_policy) :-
    gate(belongs(b1, folder_a), G), assertion(G == gate(show, hard)).

test(two_policies_rejected, [throws(error(domain_error(at_most_one_soft_policy, _), _))]) :-
    soft_evidence(belongs(b8, folder_i), _).

:- end_tests(gate).
