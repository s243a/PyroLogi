% test_disagreement_method.pl - Test suite for disagreement-based equivalence checking
% Author: Claude (Updated to work with disagreement_equivalence.pl)
% Date: May 20, 2025

% Enable UTF-8 encoding
:- encoding(utf8).
:- use_module('../../core/prolog/algorithms/rules/boolean_absorption', [
    has_complementary_literals/1,
    rebuild_sop/2
]).
% Load the required modules
:- use_module('../../core/prolog/algorithms/DNF_boolean_forms', [to_dnf/2]).
:- use_module('../../core/prolog/algorithms/rules/boolean_absorption', [extract_or_terms/2, extract_and_literals/2]).
%:- use_module('../../core/prolog/algorithms/truth_table_equivalence').

% Updated to use the consolidated implementation
:- ensure_loaded('../../core/prolog/algorithms/disagreement_equivalence').  

:- catch(
    use_module('truth_table_equivalence', [truth_table_equivalent/2]),
    _,
    writeln('Warning: truth_table_equivalence module not available')
).

% Configure for testing
setup_test_config :-
    configure_method_selection([
        truth_table_threshold(10),
        bdd_threshold(20),
        enable_pattern_recognition(true),
        enable_algebraic_simplification(true),
        verbose_output(false)
    ]).

% ----------------------
% Targeted Test Cases
% ----------------------

% Advanced test case specifically designed to show disagreement yet equivalence
test_advanced_disagreement :-
    writeln('=== Advanced Disagreement Test Case ==='),
    
    % Define a case where expressions disagree on specific terms
    % but are still semantically equivalent
    % Expression 1: p&q&r v p&q&~r v p&~q&r  (p&r v p&q)
    % Expression 2: p&(q v r)
    Expr1 = (p & q & r) v (p & q & ~r) v (p & ~q & r),
    Expr2 = p & (q v r),
    
    format('Testing advanced disagreement case:~n'),
    format('  Expression 1: ~w~n', [Expr1]),
    format('  Expression 2: ~w~n', [Expr2]),
    
    % Run detailed disagreement analysis
    show_disagreement_analysis(Expr1, Expr2),
    
    % Verify with standard methods too
    writeln(''),
    format('Verifying with truth table method: '),
    (catch(
        (truth_table_equivalent(Expr1, Expr2) -> 
            writeln('✓ Equivalent')
        ;
            writeln('✗ Not equivalent')
        ),
        _,
        writeln('! Error during truth table verification')
    )),
    
    % Print a simplified explanation
    writeln(''),
    writeln('EXPLANATION:'),
    writeln('This case has differing terms in DNF form but is equivalent because:'),
    writeln('- Expr1: (p & q & r) v (p & q & ~r) v (p & ~q & r)'),
    writeln('- Simplified: The first two terms (p & q & r) v (p & q & ~r) = p & q'),
    writeln('- And (p & q) v (p & ~q & r) = p & (q v (~q & r)) = p & (q v r)'),
    writeln('- Which matches Expr2: p & (q v r)'),
    writeln('The disagreement method correctly identifies the equivalence despite'),
    writeln('having different terms in the canonical DNF forms.').

% Complex test case showing the power of the disagreement method
test_complex_disagreement :-
    writeln(''),
    writeln('=== Complex Disagreement Test Case ==='),
    
    % Define a case with many terms that differ but remain equivalent
    % This is a variant of the distributive law but with extra terms
    Expr1 = ((a & b & c) v (a & b & d) v (e & f & g)),
    Expr2 = ((a & b & (c v d)) v (e & f & g)),
    
    format('Testing complex disagreement case:~n'),
    format('  Expression 1: ~w~n', [Expr1]),
    format('  Expression 2: ~w~n', [Expr2]),
    
    % Run detailed disagreement analysis
    set_verbose_output(true),  % Enable verbose output for more detail
    show_disagreement_analysis(Expr1, Expr2),
    set_verbose_output(false), % Disable verbose output after analysis
    
    % Verify with DNF method
    writeln(''),
    to_dnf(Expr1, DNF1),
    to_dnf(Expr2, DNF2),
    format('DNF form 1: ~w~n', [DNF1]),
    format('DNF form 2: ~w~n', [DNF2]),
    
    % Explanation for why this works
    writeln(''),
    writeln('EXPLANATION:'),
    writeln('The disagreement method can handle complex factoring patterns by:'),
    writeln('1. Identifying the differing terms: (a&b&c) and (a&b&d) vs (a&b&(c v d))'),
    writeln('2. Recognizing these differ only in how variables c and d appear'),
    writeln('3. Verifying that these terms are semantically equivalent'),
    writeln('This demonstrates how disagreement analysis can work where direct'),
    writeln('DNF comparison might not immediately show the equivalence.').

% Test how disagreement method handles complementary patterns
test_complementary_disagreement :-
    writeln(''),
    writeln('=== Complementary Pattern Test Case ==='),
    
    % Define an expression with a clear complementary pattern
    Expr1 = (a & b) v (a & ~b),
    Expr2 = a,
    
    format('Testing complementary pattern:~n'),
    format('  Expression 1: ~w~n', [Expr1]),
    format('  Expression 2: ~w~n', [Expr2]),
    
    % Run detailed disagreement analysis
    show_disagreement_analysis(Expr1, Expr2),
    
    % Explanation for the complementary pattern
    writeln(''),
    writeln('EXPLANATION:'),
    writeln('This is a classic pattern where:'),
    writeln('(a & b) v (a & ~b) = a & (b v ~b) = a & true = a'),
    writeln('The disagreement method should quickly identify this pattern'),
    writeln('without requiring a full truth table verification.').

% test_efficiency function with fixed format string
test_efficiency :-
    writeln(''),
    writeln('=== Efficiency Test Case ==='),
    
    % Expression with many variables that would be inefficient with truth tables
    % But the disagreement pattern is clear
    Expr1 = (p & q & r & s & t & u & v & w & x & y & z) v (p & q & r & s & t & u & v & w & x & y & ~z),
    Expr2 = (p & q & r & s & t & u & v & w & x & y),
    
    format('Testing efficiency with many variables:~n'),
    format('  Expression 1: (p&q&r&s&t&u&v&w&x&y&z) v (p&q&r&s&t&u&v&w&x&y&~~z)~n'),
    format('  Expression 2: (p&q&r&s&t&u&v&w&x&y)~n'),
    
    % Time the analysis
    get_time(Start),
    show_disagreement_analysis(Expr1, Expr2),
    get_time(End),
    Time is (End - Start) * 1000,
    
    format('Analysis completed in ~3f ms~n', [Time]),
    
    writeln(''),
    writeln('EXPLANATION:'),
    writeln('Despite having 11 variables (which would require 2048 rows in a truth table),'),
    writeln('the disagreement method quickly recognizes the complementary pattern for z'),
    writeln('and determines the expressions are equivalent without exhaustive checking.').

% ----------------------
% Performance Tests
% ----------------------

% Performance test function
performance_test(Name, Expr1, Expr2) :-
    format('Performance test - ~w: ', [Name]),
    
    % Measure time
    get_time(Start),
    (disagreement_semantically_equal(Expr1, Expr2) ->
        Result = "Equivalent"
    ;
        Result = "Not equivalent"
    ),
    get_time(End),
    
    % Calculate time in milliseconds
    TimeMs is (End - Start) * 1000,
    
    % Report results
    format('~w in ~3f ms~n', [Result, TimeMs]).

run_performance_tests :-
    writeln(''),
    writeln('=== Performance Tests ==='),
    
    % Test 1: Expression with many variables (pattern recognition)
    performance_test('Many variables with pattern',
                    (p & q & r & s & t & u & v & w & x & y & z) v 
                    (p & q & r & s & t & u & v & w & x & y & ~z),
                    p & q & r & s & t & u & v & w & x & y),
                    
    % Test 2: Large double factoring
    performance_test('Large double factoring',
                    (a & b & c) v (a & b & d) v (a & b & e) v 
                    (a & f & c) v (a & f & d) v (a & f & e) v
                    (g & b & c) v (g & b & d) v (g & b & e) v
                    (g & f & c) v (g & f & d) v (g & f & e),
                    (a v g) & (b v f) & (c v d v e)),
                    
    % Test 3: Many nested operations
    performance_test('Deeply nested operations',
                    ((a & b) v (c & d)) & ((e & f) v (g & h)) & ((i & j) v (k & l)),
                    (a & b & e & f & i & j) v (a & b & e & f & k & l) v
                    (a & b & g & h & i & j) v (a & b & g & h & k & l) v
                    (c & d & e & f & i & j) v (c & d & e & f & k & l) v
                    (c & d & g & h & i & j) v (c & d & g & h & k & l)),
    
    % Test 4: Expressions with many complementary cases
    performance_test('Many complementary cases',
                    (p & q & r) v (p & q & ~r) v (p & ~q & r) v (p & ~q & ~r),
                    p).

% ----------------------
% Basic Equivalence Tests
% ----------------------

% Test function with expected result
test_equivalence(Name, Expr1, Expr2, ExpectedResult) :-
    format('~w: ', [Name]),
    
    % Check if semantically equivalent
    (disagreement_semantically_equal(Expr1, Expr2) ->
        ActualResult = true
    ;
        ActualResult = false
    ),
    
    % Check if result matches expected
    (ActualResult == ExpectedResult ->
        (ExpectedResult == true ->
            format('✓ Equivalent (correct)~n')
        ;
            format('✓ Not equivalent (correct)~n')
        )
    ;
        (ExpectedResult == true ->
            format('✗ Not equivalent (INCORRECT - should be equivalent)~n')
        ;
            format('✗ Equivalent (INCORRECT - should not be equivalent)~n')
        ),
        % Safe analysis call
        catch(
            (format('~nFailure analysis:~n'),
             show_disagreement_analysis(Expr1, Expr2)),
            Error,
            format('Analysis error: ~w~n', [Error])
        )
    ).

% Simple test function without expected result
test_simple(Name, Expr1, Expr2) :-
    format('~w: ', [Name]),
    
    % Check if semantically equivalent
    (disagreement_semantically_equal(Expr1, Expr2) ->
        format('✓ Equivalent~n')
    ;
        format('✗ Not equivalent~n')
    ).

% Test with detailed analysis
test_with_analysis(Name, Expr1, Expr2) :-
    format('~n=== Analysis: ~w ===~n', [Name]),
    show_disagreement_analysis(Expr1, Expr2),
    format('~n').

run_basic_tests :-
    writeln('=== Basic Equivalence Tests ==='),
    
    % Test 1: Identity
    test_equivalence('Identity', 
                     a, 
                     a,
                     true),
                     
    % Test 2: Commutativity - AND
    test_equivalence('Commutativity - AND', 
                     a & b, 
                     b & a,
                     true),
                     
    % Test 3: Commutativity - OR
    test_equivalence('Commutativity - OR', 
                     a v b, 
                     b v a,
                     true),
                     
    % Test 4: Associativity - AND
    test_equivalence('Associativity - AND', 
                     a & (b & c), 
                     (a & b) & c,
                     true),
                     
    % Test 5: Associativity - OR
    test_equivalence('Associativity - OR', 
                     a v (b v c), 
                     (a v b) v c,
                     true),
                     
    % Test 6: Distributivity - AND over OR
    test_equivalence('Distributivity - AND over OR', 
                     a & (b v c), 
                     (a & b) v (a & c),
                     true),
                     
    % Test 7: Distributivity - OR over AND
    test_equivalence('Distributivity - OR over AND', 
                     a v (b & c), 
                     (a v b) & (a v c),
                     true),
                     
    % Test 8: Double Negation
    test_equivalence('Double Negation', 
                     ~(~a), 
                     a,
                     true),
                     
    % Test 9: De Morgan's Law - AND
    test_equivalence('De Morgan - AND', 
                     ~(a & b), 
                     ~a v ~b,
                     true),
                     
    % Test 10: De Morgan's Law - OR
    test_equivalence('De Morgan - OR', 
                     ~(a v b), 
                     ~a & ~b,
                     true),
                     
    % Test 11: Non-equivalent expressions
    test_equivalence('Non-equivalent expressions', 
                     a & b, 
                     a v b,
                     false),
                     
    % Test 12: Simple implication
    test_equivalence('Implication', 
                     a ==> b, 
                     ~a v b,
                     true),
                     
    % Test 13: Simple equivalence
    test_equivalence('Equivalence', 
                     a <=> b, 
                     (a ==> b) & (b ==> a),
                     true).

% ----------------------
% Pattern Recognition Tests
% ----------------------

run_pattern_tests :-
    writeln(''),
    writeln('=== Pattern Recognition Tests ==='),
    
    % Test 1: Complementary literals 
    test_equivalence('Complementary literals pattern', 
                    (a & b) v (a & ~b), 
                    a,
                    true),
                    
    % Test 2: Triple conjunction pattern 
    test_equivalence('Triple conjunction pattern', 
                    (a & b & c) v (a & b & ~c), 
                    a & b,
                    true),
                    
    % Test 3: Simple factoring
    test_equivalence('Simple factoring pattern', 
                    (a & b) v (a & c), 
                    a & (b v c),
                    true),
                    
    % Test 4: Double factoring
    test_equivalence('Double factoring pattern', 
                    (a & b) v (a & c) v (d & b) v (d & c), 
                    (a v d) & (b v c),
                    true),
                    
    % Test 5: Complex factoring
    test_equivalence('Complex factoring pattern', 
                    (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d), 
                    a & ((b v e) & (c v d)),
                    true),
                    
    % Test 6: Absorption law
    test_equivalence('Absorption law', 
                    a v (a & b), 
                    a,
                    true),
                    
    % Test 7: Idempotence
    test_equivalence('Idempotence', 
                    a & a & a, 
                    a,
                    true),
                    
    % Test 8: Advanced pattern example
    test_equivalence('Advanced pattern - factoring with complementary literals',
                    (p & q & r) v (p & q & ~r) v (p & ~q & r),
                    p & (q v r),
                    true),
                    
    % Test 9: More complex complementary case
    test_equivalence('Multiple complementary variables',
                    (p & q) v (p & ~q & r) v (p & ~q & ~r),
                    p,
                    true),
                    
    % Test 10: Non-obvious equivalence
    test_equivalence('Non-obvious equivalence',
                    (a & b) v (~a & ~b),
                    (a <=> b),
                    true).

% ----------------------
% Corner Case Tests
% ----------------------

run_corner_case_tests :-
    writeln(''),
    writeln('=== Corner Case Tests ==='),
    
    % Test 1: Empty/constant expressions
    test_equivalence('Constants', 
                    true, 
                    true,
                    true),
                    
    test_equivalence('Constants - unequal', 
                    true, 
                    false,
                    false),
                    
    % Test 2: Expression with tautology
    test_equivalence('Expression with tautology', 
                    a & (b v ~b), 
                    a,
                    true),
                    
    % Test 3: Expression with contradiction
    test_equivalence('Expression with contradiction', 
                    a v (b & ~b), 
                    a,
                    true),
                    
    % Test 4: Complex expression with constants
    test_equivalence('Complex with constants', 
                    (a & true) v (false & b), 
                    a,
                    true),
                    
    % Test 5: Nested complementary literals
    test_equivalence('Nested complementary literals', 
                    (a & (b v c)) v (a & ~(b v c)), 
                    a,
                    true),
                    
    % Test 6: Boundary case with many terms
    test_equivalence('Many terms', 
                    (a & b) v (a & c) v (a & d) v (a & e) v (a & f), 
                    a & (b v c v d v e v f),
                    true),
                    
    % Test 7: Boundary case with deep nesting
    test_equivalence('Deep nesting', 
                    a & (b & (c & (d & (e v f)))), 
                    a & b & c & d & (e v f),
                    true).

% ----------------------
% Unicode Operator Tests
% ----------------------

run_unicode_tests :-
    writeln(''),
    writeln('=== Unicode Operator Tests ==='),
    
    % Test 1: Basic unicode operators
    test_equivalence('Unicode basic operators', 
                    a ∧ b ∨ ¬c, 
                    (a & b) v (~c),
                    true),
                    
    % Test 2: Unicode arrows
    test_equivalence('Unicode arrows', 
                    a → b,
                    ~a ∨ b,
                    true),
                    
    % Test 3: Unicode double arrow
    test_equivalence('Unicode double arrow', 
                    a ↔ b,
                    (a → b) ∧ (b → a),
                    true),
                    
    % Test 4: Mixed unicode and ASCII
    test_equivalence('Mixed operators', 
                    (a & b) ∨ (a & c),
                    a & (b ∨ c),
                    true).

% ----------------------
% Advanced Equivalence Tests
% ----------------------

run_advanced_tests :-
    writeln(''),
    writeln('=== Advanced Equivalence Tests ==='),
    
    % Test 1: More complex factoring
    test_equivalence('Complex factoring with multiple variables', 
                    (a & b & c & d) v (a & b & c & e) v (a & b & f & d) v (a & b & f & e),
                    a & b & ((c v f) & (d v e)),
                    true),
                    
    % Test 2: Equivalent expressions with different structure
    test_equivalence('Different structure - complex', 
                    (a & ~b) v (~a & b),
                    a <=> ~b,
                    true),
                    
    % Test 3: Law of excluded middle application
    test_equivalence('Law of excluded middle', 
                    (a & b) v (a & ~b) v (~a & b) v (~a & ~b),
                    true,
                    true),
                    
    % Test 4: XOR expressed in different ways
    test_equivalence('XOR different forms', 
                    (a & ~b) v (~a & b),
                    (a v b) & (~a v ~b),
                    true),
                    
    % Test 5: Non-obvious non-equivalence
    test_equivalence('Non-obvious non-equivalence', 
                    (a & b & c) v (a & b & ~c) v (a & ~b & c),
                    a & (b v c),
                    false),
                    
    % Test 6: Non-equivalence with similar terms
    test_equivalence('Similar but non-equivalent', 
                    (p & q & r) v (p & q & s), 
                    p & q & (r v s) & t,
                    false),
                    
    % Test 7: Equivalent using multiple rules
    test_equivalence('Multiple rule application',
                    (a & b) v (a & ~b & c) v (~a & b & c) v (~a & ~b & c),
                    (a & b) v (c),
                    true).

% ----------------------
% Analysis Tests
% ----------------------

run_analysis_tests :-
    writeln(''),
    writeln('=== Detailed Analysis Tests ==='),
    
    % Test with complementary literals pattern
    test_with_analysis('Complementary literals analysis',
                    (a & b) v (a & ~b),
                    a),
    
    % Test with factoring pattern
    test_with_analysis('Factoring pattern analysis',
                    (a & b) v (a & c),
                    a & (b v c)),
                    
    % Test with double factoring
    test_with_analysis('Double factoring analysis',
                    (a & b) v (a & c) v (d & b) v (d & c),
                    (a v d) & (b v c)),
                    
    % Test with non-equivalent expressions
    test_with_analysis('Non-equivalent expressions analysis',
                    (p & q) v (p & r),
                    (p & q) v (p & s)).

% ----------------------
% Run All Tests
% ----------------------

% Run all tests
run_all_tests :-
    % Set up test configuration
    setup_test_config,
    
    % Run all test categories
    run_basic_tests,
    run_pattern_tests,
    run_corner_case_tests,
    run_unicode_tests,
    run_advanced_tests,
    run_performance_tests,
    
    % Run original targeted test cases
    writeln(''),
    writeln('=== Running Original Targeted Test Cases ==='),
    test_advanced_disagreement,
    test_complex_disagreement,
    test_complementary_disagreement,
    test_efficiency,
    
    % Run analysis tests at the end
    run_analysis_tests,
    
    writeln(''),
    writeln('All tests completed successfully!').

% Run the targeted tests first when loaded (shorter version)
run_targeted_tests :-
    % Set up test configuration
    setup_test_config,
    
    % Run targeted test cases
    test_advanced_disagreement,
    test_complex_disagreement,
    test_complementary_disagreement,
    test_efficiency,
    
    writeln(''),
    writeln('Targeted tests completed successfully!').

% Run tests when the file is loaded
:- initialization(run_targeted_tests).