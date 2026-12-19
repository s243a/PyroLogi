% test_iterative_simplification.pl - Test the improved iterative version
% Author: Claude
% Date: May 2025

% Enable UTF-8 encoding
:- encoding(utf8).

% Load dependencies 
:- use_module('../../core/prolog/boolean_operators').

% NOTE: This tests the logic before you replace your file
% Copy the key functions here to test them

% Test version of the new iterative approach
test_iterative_pattern_detection(Terms, FinalResult) :-
    test_iterative_pattern_detection_impl(Terms, 0, 10, FinalResult).

test_iterative_pattern_detection_impl(CurrentTerms, Iteration, MaxIterations, FinalResult) :-
    format('  Iteration ~w: Terms = ~w~n', [Iteration, CurrentTerms]),
    (Iteration >= MaxIterations ->
        format('  Max iterations reached, stopping~n'),
        test_rebuild_sop(CurrentTerms, FinalResult)
    ;
        (test_single_round_simplification(CurrentTerms, NewTerms),
         test_terms_actually_changed(CurrentTerms, NewTerms) ->
            format('  -> Changed to: ~w~n', [NewTerms]),
            NextIteration is Iteration + 1,
            test_iterative_pattern_detection_impl(NewTerms, NextIteration, MaxIterations, FinalResult)
        ;
            format('  -> No more changes, stopping~n'),
            test_rebuild_sop(CurrentTerms, FinalResult)
        )
    ).

test_single_round_simplification(Terms, ResultTerms) :-
    format('    Trying complementary simplification...~n'),
    (test_find_single_complementary_simplification(Terms, Step1Result) ->
        format('    Found complementary: ~w~n', [Step1Result]),
        (Step1Result = (_ v _) ->
            test_extract_or_terms(Step1Result, Step1Terms),
            format('    Extracted terms: ~w~n', [Step1Terms]),
            format('    Trying factoring simplification...~n'),
            (test_find_single_factoring_simplification(Step1Terms, Step2Terms) ->
                format('    Found factoring: ~w~n', [Step2Terms]),
                ResultTerms = Step2Terms
            ;
                format('    No factoring found~n'),
                ResultTerms = Step1Terms
            )
        ;
            ResultTerms = [Step1Result]
        )
    ;
        format('    No complementary found, trying factoring...~n'),
        (test_find_single_factoring_simplification(Terms, FactoredTerms) ->
            format('    Found factoring: ~w~n', [FactoredTerms]),
            ResultTerms = FactoredTerms
        ;
            format('    No simplification possible this round~n'),
            ResultTerms = Terms
        )
    ).

test_terms_actually_changed(Terms1, Terms2) :-
    sort(Terms1, Sorted1),
    sort(Terms2, Sorted2),
    Sorted1 \= Sorted2.

% Minimal implementations for testing
test_find_single_complementary_simplification(Terms, Result) :-
    select(Term1, Terms, RestAfterTerm1),
    select(Term2, RestAfterTerm1, RemainingTerms),
    
    test_extract_and_literals(Term1, Literals1),
    test_extract_and_literals(Term2, Literals2),
    
    subtract(Literals1, Literals2, OnlyIn1),
    subtract(Literals2, Literals1, OnlyIn2),
    intersection(Literals1, Literals2, CommonLiterals),
    
    ((OnlyIn1 = [Var], OnlyIn2 = [~Var]) ; (OnlyIn1 = [~Var], OnlyIn2 = [Var])),
    atomic(Var),
    !,
    
    test_rebuild_and_term(CommonLiterals, CommonTerm),
    NewTerms = [CommonTerm|RemainingTerms],
    test_rebuild_sop(NewTerms, Result).

test_find_single_factoring_simplification(Terms, NewTerms) :-
    select(Term1, Terms, RestAfterTerm1),
    select(Term2, RestAfterTerm1, RemainingTerms),
    
    test_extract_and_literals(Term1, Literals1),
    test_extract_and_literals(Term2, Literals2),
    
    intersection(Literals1, Literals2, CommonLits),
    CommonLits \= [],
    
    subtract(Literals1, CommonLits, Diff1),
    subtract(Literals2, CommonLits, Diff2),
    Diff1 \= [], Diff2 \= [],
    !,
    
    test_rebuild_and_term(CommonLits, CommonTerm),
    test_rebuild_and_term(Diff1, DiffTerm1),
    test_rebuild_and_term(Diff2, DiffTerm2),
    
    (test_can_apply_absorption_rule(DiffTerm1, DiffTerm2, SimplifiedOrTerm) ->
        test_distribute_over_or(CommonTerm, SimplifiedOrTerm, DistributedTerms),
        append(DistributedTerms, RemainingTerms, NewTerms)
    ;
        OrTerm = (DiffTerm1 v DiffTerm2),
        test_distribute_over_or(CommonTerm, OrTerm, DistributedTerms),
        append(DistributedTerms, RemainingTerms, NewTerms)
    ).

test_can_apply_absorption_rule(TermA, TermB, TermA v SimplifiedB) :-
    test_extract_and_literals(TermB, LiteralsB),
    member(~TermA, LiteralsB),
    !,
    subtract(LiteralsB, [~TermA], RemainingLiterals),
    test_rebuild_and_term(RemainingLiterals, SimplifiedB).

test_can_apply_absorption_rule(TermA, TermB, SimplifiedA v TermB) :-
    test_extract_and_literals(TermA, LiteralsA),
    member(~TermB, LiteralsA),
    !,
    subtract(LiteralsA, [~TermB], RemainingLiterals),
    test_rebuild_and_term(RemainingLiterals, SimplifiedA).

test_distribute_over_or(CommonTerm, (LeftTerm v RightTerm), [CombinedLeft, CombinedRight]) :- !,
    test_combine_with_and(CommonTerm, LeftTerm, CombinedLeft),
    test_combine_with_and(CommonTerm, RightTerm, CombinedRight).

test_distribute_over_or(CommonTerm, SingleTerm, [Combined]) :-
    test_combine_with_and(CommonTerm, SingleTerm, Combined).

test_combine_with_and(true, Term, Term) :- !.
test_combine_with_and(Term, true, Term) :- !.
test_combine_with_and(false, _, false) :- !.
test_combine_with_and(_, false, false) :- !.
test_combine_with_and(Term1, Term2, Result) :-
    test_extract_and_literals(Term1, Literals1),
    test_extract_and_literals(Term2, Literals2),
    append(Literals1, Literals2, AllLiterals),
    sort(AllLiterals, SortedLiterals),
    test_rebuild_and_term(SortedLiterals, Result).

% Basic utility functions
test_extract_and_literals(Expr, Literals) :-
    (atomic(Expr) ; Expr = ~(_), atomic(_)) ->
        Literals = [Expr], !
    ;
    Expr = true -> Literals = [], !
    ;
    Expr = false -> Literals = [false], !
    ;
    Expr = (X & Y) ->
        test_extract_and_literals(X, XLiterals),
        test_extract_and_literals(Y, YLiterals),
        append(XLiterals, YLiterals, Literals), !
    ;
    Literals = [Expr].

test_extract_or_terms(Expr, Terms) :-
    (atomic(Expr) ; Expr = ~(_) ; Expr = (_ & _)) ->
        Terms = [Expr], !
    ;
    Expr = true -> Terms = [true], !
    ;
    Expr = false -> Terms = [false], !
    ;
    Expr = (X v Y) ->
        test_extract_or_terms(X, XTerms),
        test_extract_or_terms(Y, YTerms),
        append(XTerms, YTerms, Terms), !
    ;
    Terms = [Expr].

test_rebuild_and_term([], true) :- !.
test_rebuild_and_term([false|_], false) :- !.
test_rebuild_and_term([Literal], Literal) :- !.
test_rebuild_and_term([Literal|Rest], Literal & RestTerm) :-
    test_rebuild_and_term(Rest, RestTerm).

test_rebuild_sop([], false) :- !.
test_rebuild_sop([true|_], true) :- !.
test_rebuild_sop([false], false) :- !.
test_rebuild_sop([Term], Term) :- !.
test_rebuild_sop([Term|Rest], Term v RestSop) :-
    test_rebuild_sop(Rest, RestSop).

% ----------------------
% Test Cases
% ----------------------

test_original_case :-
    writeln('=== TESTING ORIGINAL PROBLEMATIC CASE ==='),
    Terms = [(p & q & r), (p & q & ~r), (p & ~q & r)],
    format('Input: ~w~n', [Terms]),
    writeln(''),
    
    test_iterative_pattern_detection(Terms, Result),
    writeln(''),
    format('Final result: ~w~n', [Result]).

test_multiple_rounds :-
    writeln(''),
    writeln('=== TESTING CASE REQUIRING MULTIPLE ROUNDS ==='),
    % This case should require multiple rounds:
    % (a&b&c) v (a&b&~c) v (a&~b&d) v (a&~b&~d)
    % Round 1: (a&b&c) v (a&b&~c) -> (a&b)
    %          (a&~b&d) v (a&~b&~d) -> (a&~b) 
    %          Result: [(a&b), (a&~b)]
    % Round 2: (a&b) v (a&~b) -> a
    %          Result: [a]
    Terms = [(a & b & c), (a & b & ~c), (a & ~b & d), (a & ~b & ~d)],
    format('Input: ~w~n', [Terms]),
    writeln(''),
    
    test_iterative_pattern_detection(Terms, Result),
    writeln(''),
    format('Final result: ~w~n', [Result]).

test_no_changes :-
    writeln(''),
    writeln('=== TESTING CASE WITH NO POSSIBLE SIMPLIFICATIONS ==='),
    Terms = [(a & b), (c & d), (e & f)],
    format('Input: ~w~n', [Terms]),
    writeln(''),
    
    test_iterative_pattern_detection(Terms, Result),
    writeln(''),
    format('Final result: ~w~n', [Result]).

run_iterative_tests :-
    test_original_case,
    test_multiple_rounds,
    test_no_changes,
    writeln(''),
    writeln('=== ALL ITERATIVE TESTS COMPLETED ===').

:- initialization(run_iterative_tests).