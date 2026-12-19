% verify_fix_standalone.pl - Standalone test to verify the fix works
% Author: Claude
% Date: May 2025

% This file tests the fix independently before you replace your existing files

% Enable UTF-8 encoding
:- encoding(utf8).

% Load only what we need
:- use_module('../../core/prolog/boolean_operators').

% ----------------------
% Copy of the key functions from the fixed version
% ----------------------

% Extract all literals from an AND expression
extract_and_literals_test(Expr, Literals) :-
    % Base case for atomic expressions
    (atomic(Expr) ; Expr = ~(_), atomic(_)) ->
        Literals = [Expr], !
    ;
    
    % Constants
    Expr = true ->
        Literals = [], !
    ;
    Expr = false ->
        Literals = [false], !
    ;
    
    % AND expression - extract literals from both sides
    Expr = (X & Y) ->
        extract_and_literals_test(X, XLiterals),
        extract_and_literals_test(Y, YLiterals),
        append(XLiterals, YLiterals, Literals), !
    ;
    
    % Default case
    Literals = [Expr].

% Extract all OR terms from an expression
extract_or_terms_test(Expr, Terms) :-
    % Base case for non-OR expressions
    (atomic(Expr) ; Expr = ~(_) ; Expr = (_ & _)) ->
        Terms = [Expr], !
    ;
    
    % Constants
    Expr = true ->
        Terms = [true], !
    ;
    Expr = false ->
        Terms = [false], !
    ;
    
    % OR expression - extract terms from both sides
    Expr = (X v Y) ->
        extract_or_terms_test(X, XTerms),
        extract_or_terms_test(Y, YTerms),
        append(XTerms, YTerms, Terms), !
    ;
    
    % Default case
    Terms = [Expr].

% Rebuild an AND term from sorted literals
rebuild_and_term_test([], true) :- !.
rebuild_and_term_test([false|_], false) :- !.
rebuild_and_term_test([Literal], Literal) :- !.
rebuild_and_term_test([Literal|Rest], Literal & RestTerm) :-
    rebuild_and_term_test(Rest, RestTerm).

% Rebuild an SOP from normalized terms
rebuild_sop_test([], false) :- !.
rebuild_sop_test([true|_], true) :- !.
rebuild_sop_test([false], false) :- !.
rebuild_sop_test([Term], Term) :- !.
rebuild_sop_test([Term|Rest], Term v RestSop) :-
    rebuild_sop_test(Rest, RestSop).

% Check if two terms are complementary (differ by exactly one literal)
are_complementary_terms_test(Term1, Term2, CommonPart) :-
    extract_and_literals_test(Term1, Literals1),
    extract_and_literals_test(Term2, Literals2),
    
    % Find differences
    subtract(Literals1, Literals2, OnlyIn1),
    subtract(Literals2, Literals1, OnlyIn2),
    intersection(Literals1, Literals2, Common),
    
    % Must differ by exactly one complementary pair
    ((OnlyIn1 = [Var], OnlyIn2 = [~Var]) ; (OnlyIn1 = [~Var], OnlyIn2 = [Var])),
    atomic(Var),
    
    % Build the common part
    rebuild_and_term_test(Common, CommonPart).

% Find and apply complementary pairs iteratively
find_and_apply_complementary_pairs_test(Terms, Result) :-
    % Look for a pair of terms that differ only in one complementary literal
    select(Term1, Terms, RestAfterTerm1),
    select(Term2, RestAfterTerm1, RemainingTerms),
    
    % Check if they form a complementary pair
    are_complementary_terms_test(Term1, Term2, CommonPart),
    !,
    
    % Replace the pair with their common part
    NewTerms = [CommonPart|RemainingTerms],
    
    % Continue iteratively
    (find_and_apply_complementary_pairs_test(NewTerms, FurtherResult) ->
        Result = FurtherResult
    ;
        rebuild_sop_test(NewTerms, Result)
    ).

find_and_apply_complementary_pairs_test(Terms, Result) :-
    % No more complementary pairs found
    rebuild_sop_test(Terms, Result).

% Check if a list of literals contains complementary ones (x and ~x)
has_complementary_literals_test(Literals) :-
    member(Literal, Literals),
    (Literal = ~Var ->
        % If Literal is ~Var, check for Var
        member(Var, Literals)
    ;
        % If Literal is Var, check for ~Var
        member(~Literal, Literals)
    ), !.

% Simplify OR expressions with special patterns
% Pattern: A v (~A & B) = A v B (absorption law variant)
simplify_or_expression_test((A v ComplexTerm), Simplified) :-
    extract_and_literals_test(ComplexTerm, ComplexLits),
    (member(~A, ComplexLits) ; (A = ~Var, member(Var, ComplexLits))),
    !,
    (A = ~Var ->
        subtract(ComplexLits, [Var], RemainingLits)
    ;
        subtract(ComplexLits, [~A], RemainingLits)
    ),
    rebuild_and_term_test(RemainingLits, RemainingTerm),
    Simplified = (A v RemainingTerm).

simplify_or_expression_test(Expr, Expr).

% Distribute a term over an OR expression
distribute_term_over_or_test(Term, (A v B), (TermA v TermB)) :- !,
    combine_and_terms_test(Term, A, TermA),
    combine_and_terms_test(Term, B, TermB).

distribute_term_over_or_test(Term, SingleTerm, Combined) :-
    combine_and_terms_test(Term, SingleTerm, Combined).

% Combine two terms with AND
combine_and_terms_test(true, Term, Term) :- !.
combine_and_terms_test(Term, true, Term) :- !.
combine_and_terms_test(false, _, false) :- !.
combine_and_terms_test(_, false, false) :- !.
combine_and_terms_test(Term1, Term2, Result) :-
    extract_and_literals_test(Term1, Literals1),
    extract_and_literals_test(Term2, Literals2),
    append(Literals1, Literals2, AllLiterals),
    
    % Check for contradictions
    (has_complementary_literals_test(AllLiterals) ->
        Result = false
    ;
        sort(AllLiterals, SortedLiterals),
        rebuild_and_term_test(SortedLiterals, Result)
    ).

% Check if two terms can be factored and return the factored result
can_be_factored_test(Term1, Term2, FactoredResult) :-
    extract_and_literals_test(Term1, Literals1),
    extract_and_literals_test(Term2, Literals2),
    
    % Find common literals
    intersection(Literals1, Literals2, CommonLits),
    CommonLits \= [],  % Must have some common literals
    
    % Find differences
    subtract(Literals1, CommonLits, Diff1),
    subtract(Literals2, CommonLits, Diff2),
    Diff1 \= [], Diff2 \= [],  % Both must have some unique literals
    
    % Build the factored form: Common & (Diff1 v Diff2)
    rebuild_and_term_test(CommonLits, CommonTerm),
    rebuild_and_term_test(Diff1, DiffTerm1),
    rebuild_and_term_test(Diff2, DiffTerm2),
    
    % Create the OR part
    OrPart = (DiffTerm1 v DiffTerm2),
    
    % Apply special simplification to the OR part if possible
    (simplify_or_expression_test(OrPart, SimplifiedOr) ->
        FactoredOr = SimplifiedOr
    ;
        FactoredOr = OrPart
    ),
    
    % Distribute Common over the simplified OR
    distribute_term_over_or_test(CommonTerm, FactoredOr, FactoredResult).

% Apply factoring simplification
apply_factoring_simplification_test(Terms, Result) :-
    % Look for terms that can be factored
    select(Term1, Terms, RestAfterTerm1),
    select(Term2, RestAfterTerm1, RemainingTerms),
    
    % Check if they can be factored
    can_be_factored_test(Term1, Term2, FactoredResult),
    !,
    
    % Replace the pair with the factored result
    % The factored result might be multiple terms, so we need to handle that
    (FactoredResult = (_ v _) ->
        extract_or_terms_test(FactoredResult, FactoredTerms),
        append(FactoredTerms, RemainingTerms, NewTerms)
    ;
        NewTerms = [FactoredResult|RemainingTerms]
    ),
    
    % Continue with the new terms
    (apply_factoring_simplification_test(NewTerms, FurtherResult) ->
        Result = FurtherResult
    ;
        rebuild_sop_test(NewTerms, Result)
    ).

apply_factoring_simplification_test(Terms, Result) :-
    % No more factoring possible
    rebuild_sop_test(Terms, Result).

% Main enhanced pattern detection (TEST VERSION)
enhanced_pattern_detection_test(Terms, SimplifiedResult) :-
    % Try complementary simplification first
    (find_and_apply_complementary_pairs_test(Terms, IntermediateResult) ->
        % If we got a simplification, try factoring on the result
        (IntermediateResult = (_ v _) ->
            extract_or_terms_test(IntermediateResult, NewTerms),
            (apply_factoring_simplification_test(NewTerms, FinalResult) ->
                SimplifiedResult = FinalResult
            ;
                SimplifiedResult = IntermediateResult
            )
        ;
            SimplifiedResult = IntermediateResult
        )
    ;
        % No complementary simplification, try factoring directly
        (apply_factoring_simplification_test(Terms, FactoredResult) ->
            SimplifiedResult = FactoredResult
        ;
            % If nothing works, just rebuild the original
            rebuild_sop_test(Terms, SimplifiedResult)
        )
    ).

% ----------------------
% Test the fix
% ----------------------

test_fix :-
    writeln('=== STANDALONE FIX VERIFICATION ==='),
    writeln(''),
    
    % Test the problematic case
    Terms = [(p & q & r), (p & q & ~r), (p & ~q & r)],
    format('Input terms: ~w~n', [Terms]),
    
    % Apply the fixed pattern detection
    (enhanced_pattern_detection_test(Terms, Result) ->
        format('Pattern detection result: ~w~n', [Result]),
        
        % Check if it matches the expected result
        Expected = (p & q) v (p & r),
        (Result = Expected ->
            writeln('✓ SUCCESS: Got expected result!')
        ;
            format('Result differs from expected ~w~n', [Expected]),
            % Check if they're at least structurally similar
            (Result = (_ v _) ->
                extract_or_terms_test(Result, ResultTerms),
                extract_or_terms_test(Expected, ExpectedTerms),
                format('Result terms: ~w~n', [ResultTerms]),
                format('Expected terms: ~w~n', [ExpectedTerms]),
                (sort(ResultTerms, SortedResult),
                 sort(ExpectedTerms, SortedExpected),
                 SortedResult = SortedExpected ->
                    writeln('✓ SUCCESS: Terms match when sorted!')
                ;
                    writeln('✗ FAILURE: Terms do not match')
                )
            ;
                writeln('✗ FAILURE: Result is not in expected form')
            )
        )
    ;
        writeln('✗ FAILURE: Pattern detection failed completely')
    ).

% Test step by step
test_step_by_step :-
    writeln(''),
    writeln('=== STEP BY STEP ANALYSIS ==='),
    
    Terms = [(p & q & r), (p & q & ~r), (p & ~q & r)],
    format('Original terms: ~w~n', [Terms]),
    
    % Step 1: Complementary simplification
    writeln(''),
    writeln('Step 1: Complementary simplification'),
    (find_and_apply_complementary_pairs_test(Terms, Step1Result) ->
        format('After complementary: ~w~n', [Step1Result]),
        
        % Extract terms if it's an OR
        (Step1Result = (_ v _) ->
            extract_or_terms_test(Step1Result, Step1Terms),
            format('Step1 terms: ~w~n', [Step1Terms]),
            
            % Step 2: Factoring
            writeln(''),
            writeln('Step 2: Factoring simplification'),
            (apply_factoring_simplification_test(Step1Terms, Step2Result) ->
                format('After factoring: ~w~n', [Step2Result]),
                
                % Show final terms
                (Step2Result = (_ v _) ->
                    extract_or_terms_test(Step2Result, FinalTerms),
                    format('Final terms: ~w~n', [FinalTerms])
                ;
                    format('Final single term: ~w~n', [Step2Result])
                )
            ;
                writeln('Factoring failed')
            )
        ;
            format('Step 1 result is single term: ~w~n', [Step1Result])
        )
    ;
        writeln('Complementary simplification failed')
    ).

% Run both tests
run_verification :-
    test_fix,
    test_step_by_step.

:- initialization(run_verification).