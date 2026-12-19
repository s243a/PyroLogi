% rule_manager.pl - Manages configurable simplification rule sets
% Author: Assistant
% Date: January 2025

:- module(rule_manager, [
    configure_rules/1,
    apply_simplification_rules/2,
    get_all_simplifications/2,
    available_rule_sets/1
]).

% Import the various rule modules
:- use_module('simplification_rules').
:- use_module('boolean_absorption').
:- use_module('boolean_expansion').
:- use_module('general_factoring').

% Dynamic configuration
:- dynamic active_rule_sets/1.
:- assertz(active_rule_sets([basic])).  % Default to basic rules only

% Configure which rule sets to use
configure_rules(RuleSets) :-
    retractall(active_rule_sets(_)),
    assertz(active_rule_sets(RuleSets)).

% Get list of available rule sets
available_rule_sets([basic, absorption, expansion, factoring, espresso_patterns]).

% Apply all active simplification rules to get ONE simplified result
apply_simplification_rules(Expr, Simplified) :-
    active_rule_sets(RuleSets),
    member(RuleSet, RuleSets),
    apply_rule_set(RuleSet, Expr, Simplified),
    Expr \= Simplified.  % Only succeed if there was a change

% Get ALL possible simplifications from all active rule sets
get_all_simplifications(Expr, Simplifications) :-
    active_rule_sets(RuleSets),
    findall(Simplified, 
            (member(RuleSet, RuleSets),
             apply_rule_set(RuleSet, Expr, Simplified),
             Expr \= Simplified),
            AllSimplifications),
    sort(AllSimplifications, Simplifications).  % Remove duplicates

% Apply specific rule set
apply_rule_set(basic, Expr, Simplified) :-
    simplification_rules:simplify_once(Expr, Simplified).

apply_rule_set(absorption, Expr, Simplified) :-
    % Try absorption rules
    (extract_or_terms(Expr, Terms),
     boolean_absorption:apply_absorption(Terms, AbsorbedTerms),
     rebuild_sop(AbsorbedTerms, Simplified)).

apply_rule_set(absorption, Expr, Simplified) :-
    % Try complementary pattern detection
    extract_or_terms(Expr, Terms),
    boolean_absorption:enhanced_pattern_detection(Terms, Simplified).

apply_rule_set(expansion, Expr, Simplified) :-
    % Try distribution of AND over OR
    Expr = (X & Y),
    (Y = (_ v _) ; X = (_ v _)),
    boolean_expansion:distribute_and_over_or(X, Y, Simplified).

apply_rule_set(factoring, Expr, Simplified) :-
    % Try general factoring
    general_factoring:simplify_recursive_factoring(Expr, Simplified).

apply_rule_set(espresso_patterns, Expr, Simplified) :-
    % Specific patterns that Espresso handles well
    espresso_specific_pattern(Expr, Simplified).

% Espresso-inspired patterns
espresso_specific_pattern((A & B) v (A & C) v (D & B) v (D & C), (A v D) & (B v C)) :- !.
espresso_specific_pattern((A & B & C) v (A & B & D) v (A & E & C) v (A & E & D), 
                         A & ((B v E) & (C v D))) :- !.

% Helper predicates (if not available from other modules)
extract_or_terms(Expr, Terms) :-
    catch(boolean_absorption:extract_or_terms(Expr, Terms),
          _,
          fallback_extract_or_terms(Expr, Terms)).

rebuild_sop(Terms, Expr) :-
    catch(boolean_absorption:rebuild_sop(Terms, Expr),
          _,
          fallback_rebuild_sop(Terms, Expr)).

% Fallback implementations
fallback_extract_or_terms(X v Y, Terms) :- !,
    fallback_extract_or_terms(X, XTerms),
    fallback_extract_or_terms(Y, YTerms),
    append(XTerms, YTerms, Terms).
fallback_extract_or_terms(Term, [Term]).

fallback_rebuild_sop([], false) :- !.
fallback_rebuild_sop([Term], Term) :- !.
fallback_rebuild_sop([Term|Rest], Term v RestExpr) :-
    fallback_rebuild_sop(Rest, RestExpr).