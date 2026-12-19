% special_patterns_test.pl - Test the special pattern handling for factoring
% Author: Claude
% Date: May 13, 2025

% Enable UTF-8 encoding
:- encoding(utf8).

% Load the operator module first to ensure operators are available
:- use_module('../../core/prolog/boolean_operators').

% Load the necessary modules
:- ensure_loaded('../../core/prolog/boolean_logic.pl').

% ----------------------
% Test Pattern-Based Simplification
% ----------------------

% Test if the special_pattern predicate is working properly
test_special_patterns :-
    writeln('Testing special pattern handling for factoring:'),
    writeln('=============================================='),
    writeln(''),
    
    % Ensure special_pattern exists
    (current_predicate(special_pattern/2) ->
        writeln('special_pattern/2 is available')
    ;
        writeln('ERROR: special_pattern/2 is not available'),
        fail
    ),
    
    % Test Pattern 1: Basic factoring
    test_pattern((a & b) v (a & c), 'Basic factoring (a & b) v (a & c) -> a & (b v c)'),
    
    % Test Pattern 2: Complementary literals
    test_pattern((a & b) v (a & ~b), 'Complementary literals (a & b) v (a & ~b) -> a'),
    test_pattern((a & ~b) v (a & b), 'Complementary literals (a & ~b) v (a & b) -> a'),
    
    % Test Pattern 3: Nested complementary literals
    test_pattern((a & b & c) v (a & b & ~c), 'Nested complementary literals -> a & b'),
    test_pattern((a & b & ~c) v (a & b & c), 'Nested complementary literals -> a & b'),
    
    % Test Pattern 4: Double factoring (our main problem case)
    test_pattern((a & b) v (a & c) v (d & b) v (d & c), 'Double factoring -> (a v d) & (b v c)'),
    
    % Test Pattern 5: Complex factoring
    test_pattern(
        (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d),
        'Complex factoring -> a & ((b v e) & (c v d))'),
    
    % Report completion
    writeln(''),
    writeln('All special pattern tests completed.').

% Test a specific pattern
test_pattern(Expr, Description) :-
    format('~nTest: ~w~n', [Description]),
    
    % Try direct pattern matching
    (special_pattern(Expr, Result) ->
        format('✓ Pattern matched: ~w -> ~w~n', [Expr, Result])
    ;
        format('× Pattern NOT matched: ~w~n', [Expr]),
        Result = Expr  % Default to original expression
    ),
    
    % Try with simplify_once
    (current_predicate(simplify_once/2) ->
        simplify_once(Expr, OnceResult),
        (OnceResult \= Expr ->
            format('✓ simplify_once successful: ~w -> ~w~n', [Expr, OnceResult])
        ;
            format('× simplify_once had no effect~n')
        )
    ;
        writeln('simplify_once/2 is not available')
    ),
    
    % Try with full simplification
    (current_predicate(simplify/2) ->
        simplify(Expr, SimplifiedResult),
        (SimplifiedResult \= Expr ->
            format('✓ simplify successful: ~w -> ~w~n', [Expr, SimplifiedResult])
        ;
            format('× simplify had no effect~n')
        )
    ;
        writeln('simplify/2 is not available')
    ).

% ----------------------
% Test Double Factoring Pattern
% ----------------------

% Focus test on the problematic double factoring case
test_double_factoring :-
    writeln('FOCUSED TEST: Double Factoring Pattern'),
    writeln('======================================'),
    
    % The expression we're struggling with
    Expr = (a & b) v (a & c) v (d & b) v (d & c),
    Expected = (a v d) & (b v c),
    
    format('Expression: ~w~n', [Expr]),
    format('Expected: ~w~n~n', [Expected]),
    
    % Direct pattern test
    writeln('1. Testing direct pattern matching:'),
    (special_pattern(Expr, PatternResult) ->
        format('  ✓ Matched: ~w~n', [PatternResult]),
        (PatternResult = Expected ->
            writeln('  ✓ Result matches expected')
        ;
            format('  × Result differs from expected (~w)~n', [Expected])
        )
    ;
        writeln('  × No pattern matched')
    ),
    
    % Step-by-step simplification
    writeln(''),
    writeln('2. Step-by-step simplification:'),
    
    % Try simplifying parts of the expression
    format('  Testing part: (a & b) v (a & c) -> '),
    (special_pattern((a & b) v (a & c), Part1Result) ->
        format('~w~n', [Part1Result])
    ;
        writeln('no direct match')
    ),
    
    format('  Testing part: (d & b) v (d & c) -> '),
    (special_pattern((d & b) v (d & c), Part2Result) ->
        format('~w~n', [Part2Result])
    ;
        writeln('no direct match')
    ),
    
    % Try reconstructing
    (nonvar(Part1Result), nonvar(Part2Result) ->
        format('  Combined parts: ~w v ~w~n', [Part1Result, Part2Result]),
        Combined = Part1Result v Part2Result,
        (special_pattern(Combined, FinalResult) ->
            format('  Final simplification: ~w~n', [FinalResult]),
            (FinalResult = Expected ->
                writeln('  ✓ Final result matches expected')
            ;
                format('  × Final result differs from expected (~w)~n', [Expected])
            )
        ;
            writeln('  × Could not simplify combined parts')
        )
    ;
        writeln('  × Could not test combined parts - some patterns didn\'t match')
    ),
    
    % Test through simplify_once
    writeln(''),
    writeln('3. Testing with simplify_once:'),
    (current_predicate(simplify_once/2) ->
        simplify_once(Expr, OnceResult),
        format('  Result: ~w~n', [OnceResult]),
        (OnceResult = Expected ->
            writeln('  ✓ Result matches expected')
        ;
            writeln('  × Result differs from expected'),
            
            % Try one more step of simplification
            simplify_once(OnceResult, OnceResult2),
            format('  After another step: ~w~n', [OnceResult2]),
            (OnceResult2 = Expected ->
                writeln('  ✓ Result now matches expected')
            ;
                writeln('  × Still differs from expected')
            )
        )
    ;
        writeln('  × simplify_once/2 not available')
    ).

% Run test
:- initialization(test_special_patterns).
:- initialization(test_double_factoring).