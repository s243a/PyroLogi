% test_simple_approach.pl - Test the simple approach before replacing files
% Author: Claude
% Date: May 2025

% Enable UTF-8 encoding
:- encoding(utf8).

% Load dependencies 
:- use_module('../../core/prolog/boolean_operators').

% ----------------------
% Copy key functions from the simple version to test
% ----------------------

% Extract literals from AND expression
extract_and_literals_test(Expr, Literals) :-
    (atomic(Expr) ; Expr = ~(_), atomic(_)) ->
        Literals = [Expr], !
    ;
    Expr = true -> Literals = [], !
    ;
    Expr = false -> Literals = [false], !
    ;
    Expr = (X & Y) ->
        extract_and_literals_test(X, XLiterals),
        extract_and_literals_test(Y, YLiterals),
        append(XLiterals, YLiterals, Literals), !
    ;
    Literals = [Expr].

% Rebuild AND term
rebuild_and_term_test([], true) :- !.
rebuild_and_term_test([false|_], false) :- !.
rebuild_and_term_test([Literal], Literal) :- !.
rebuild_and_term_test([Literal|Rest], Literal & RestTerm) :-
    rebuild_and_term_test(Rest, RestTerm).

% Rebuild SOP
rebuild_sop_test([], false) :- !.
rebuild_sop_test([true|_], true) :- !.
rebuild_sop_test([false], false) :- !.
rebuild_sop_test([Term], Term) :- !.
rebuild_sop_test([Term|Rest], Term v RestSop) :-
    rebuild_sop_test(Rest, RestSop).

% Check for complementary literals
has_complementary_literals_test(Literals) :-
    member(Literal, Literals),
    (Literal = ~Var ->
        member(Var, Literals)
    ;
        member(~Literal, Literals)
    ), !.

% Find ONE complementary pair (no recursion)
find_one_complementary_pair_test(Terms, NewTerms) :-
    select(Term1, Terms, RestAfterTerm1),
    select(Term2, RestAfterTerm1, RemainingTerms),
    
    extract_and_literals_test(Term1, Literals1),
    extract_and_literals_test(Term2, Literals2),
    
    subtract(Literals1, Literals2, OnlyIn1),
    subtract(Literals2, Literals1, OnlyIn2),
    intersection(Literals1, Literals2, Common),
    
    % Must differ by exactly one complementary pair
    ((OnlyIn1 = [Var], OnlyIn2 = [~Var]) ; (OnlyIn1 = [~Var], OnlyIn2 = [Var])),
    atomic(Var),
    !,
    
    rebuild_and_term_test(Common, CommonTerm),
    NewTerms = [CommonTerm|RemainingTerms].

% Apply absorption simplification
applies_absorption_simplification_test(A, ComplexTerm, A v SimplifiedTerm) :-
    extract_and_literals_test(ComplexTerm, ComplexLits),
    member(~A, ComplexLits),
    !,
    subtract(ComplexLits, [~A], RemainingLits),
    rebuild_and_term_test(RemainingLits, SimplifiedTerm).

applies_absorption_simplification_test(ComplexTerm, A, A v SimplifiedTerm) :-
    extract_and_literals_test(ComplexTerm, ComplexLits),
    member(~A, ComplexLits),
    !,
    subtract(ComplexLits, [~A], RemainingLits),
    rebuild_and_term_test(RemainingLits, SimplifiedTerm).

% Simple distribution
distribute_simple_test(A, (B v C), [AB, AC]) :- !,
    combine_and_simple_test(A, B, AB),
    combine_and_simple_test(A, C, AC).

distribute_simple_test(A, B, [AB]) :-
    combine_and_simple_test(A, B, AB).

% Simple AND combination
combine_and_simple_test(true, Term, Term) :- !.
combine_and_simple_test(Term, true, Term) :- !.
combine_and_simple_test(false, _, false) :- !.
combine_and_simple_test(_, false, false) :- !.
combine_and_simple_test(Term1, Term2, Result) :-
    extract_and_literals_test(Term1, Lits1),
    extract_and_literals_test(Term2, Lits2),
    append(Lits1, Lits2, AllLits),
    (has_complementary_literals_test(AllLits) ->
        Result = false
    ;
        sort(AllLits, SortedLits),
        rebuild_and_term_test(SortedLits, Result)
    ).

% Find ONE factoring opportunity (no recursion)
find_one_factoring_opportunity_test(Terms, NewTerms) :-
    select(Term1, Terms, RestAfterTerm1),
    select(Term2, RestAfterTerm1, RemainingTerms),
    
    extract_and_literals_test(Term1, Literals1),
    extract_and_literals_test(Term2, Literals2),
    
    intersection(Literals1, Literals2, CommonLits),
    CommonLits \= [],
    
    subtract(Literals1, CommonLits, Diff1),
    subtract(Literals2, CommonLits, Diff2),
    Diff1 \= [], Diff2 \= [],
    !,
    
    rebuild_and_term_test(CommonLits, CommonTerm),
    rebuild_and_term_test(Diff1, DiffTerm1),
    rebuild_and_term_test(Diff2, DiffTerm2),
    
    % Check for absorption
    (applies_absorption_simplification_test(DiffTerm1, DiffTerm2, SimplifiedOr) ->
        distribute_simple_test(CommonTerm, SimplifiedOr, DistributedTerms),
        append(DistributedTerms, RemainingTerms, NewTerms)
    ;
        OrPart = (DiffTerm1 v DiffTerm2),
        distribute_simple_test(CommonTerm, OrPart, DistributedTerms),
        append(DistributedTerms, RemainingTerms, NewTerms)
    ).

% Simple pattern detection (no infinite loops)
simple_pattern_detection_test(Terms, SimplifiedResult) :-
    (find_one_complementary_pair_test(Terms, NewTerms) ->
        (find_one_factoring_opportunity_test(NewTerms, FinalTerms) ->
            rebuild_sop_test(FinalTerms, SimplifiedResult)
        ;
            rebuild_sop_test(NewTerms, SimplifiedResult)
        )
    ;
        (find_one_factoring_opportunity_test(Terms, FactoredTerms) ->
            rebuild_sop_test(FactoredTerms, SimplifiedResult)
        ;
            rebuild_sop_test(Terms, SimplifiedResult)
        )
    ).

% ----------------------
% Test Cases
% ----------------------

test_problematic_case :-
    writeln('=== TESTING PROBLEMATIC CASE WITH SIMPLE APPROACH ==='),
    writeln(''),
    
    Terms = [(p & q & r), (p & q & ~r), (p & ~q & r)],
    format('Input terms: ~w~n', [Terms]),
    
    % This should NOT cause infinite recursion
    (simple_pattern_detection_test(Terms, Result) ->
        format('✓ SUCCESS: Got result without stack overflow: ~w~n', [Result])
    ;
        writeln('✗ FAILURE: Pattern detection failed')
    ).

test_step_by_step :-
    writeln(''),
    writeln('=== STEP BY STEP ANALYSIS ==='),
    
    Terms = [(p & q & r), (p & q & ~r), (p & ~q & r)],
    format('Original terms: ~w~n', [Terms]),
    
    % Step 1: Find complementary pair
    (find_one_complementary_pair_test(Terms, Step1Terms) ->
        format('After finding ONE complementary pair: ~w~n', [Step1Terms]),
        
        % Step 2: Find factoring opportunity
        (find_one_factoring_opportunity_test(Step1Terms, Step2Terms) ->
            format('After finding ONE factoring opportunity: ~w~n', [Step2Terms]),
            rebuild_sop_test(Step2Terms, FinalResult),
            format('Final result: ~w~n', [FinalResult])
        ;
            format('No factoring opportunity found~n'),
            rebuild_sop_test(Step1Terms, FinalResult),
            format('Final result: ~w~n', [FinalResult])
        )
    ;
        writeln('No complementary pairs found - trying direct factoring'),
        (find_one_factoring_opportunity_test(Terms, DirectFactored) ->
            format('Direct factoring result: ~w~n', [DirectFactored]),
            rebuild_sop_test(DirectFactored, FinalResult),
            format('Final result: ~w~n', [FinalResult])
        ;
            rebuild_sop_test(Terms, FinalResult),
            format('No changes possible: ~w~n', [FinalResult])
        )
    ).

test_simple_cases :-
    writeln(''),
    writeln('=== TESTING SIMPLE CASES ==='),
    
    % Simple complementary
    Simple1 = [(a & b), (a & ~b)],
    format('Simple complementary ~w: ', [Simple1]),
    (simple_pattern_detection_test(Simple1, Result1) ->
        format('~w~n', [Result1])
    ;
        writeln('failed')
    ),
    
    % Simple factoring
    Simple2 = [(a & b), (a & c)],
    format('Simple factoring ~w: ', [Simple2]),
    (simple_pattern_detection_test(Simple2, Result2) ->
        format('~w~n', [Result2])
    ;
        writeln('failed')
    ).

% Run all tests
run_tests :-
    test_problematic_case,
    test_step_by_step,
    test_simple_cases,
    writeln(''),
    writeln('=== ALL TESTS COMPLETED WITHOUT STACK OVERFLOW! ===').

:- initialization(run_tests).