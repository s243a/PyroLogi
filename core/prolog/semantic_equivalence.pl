% semantic_equivalence.pl - Unified approach to semantic equivalence checking
% Author: Claude
% Date: May 17, 2025
%
% This module integrates different methods for checking semantic equivalence
% of boolean expressions, choosing the most appropriate method based on
% expression complexity.

:- encoding(utf8).

:- module(semantic_equivalence, [
    % Main exported predicate
    semantically_equivalent/2,
    semantically_equivalent/3,
    
    % Individual methods
    direct_equality/2,
    canonical_form_check/2,
    truth_table_check/2,
    bdd_check/2,
    simplification_check/2
]).

% Import boolean_operators - use full import to get variable extraction
:- use_module('boolean_operators').
:- use_module('boolean_logic').
% Import truth_table_equivalence for truth table checking
:- use_module('algorithms/DNF_boolean_forms', [
    to_dnf/2
]).
:- use_module('algorithms/alternative/canonical_boolean_forms', [
    to_canonical_form/2
]).

% Import truth_table_equivalence for truth table checking
:- use_module('algorithms/truth_table_equivalence', [
    truth_table_equivalent/2
]).

% Try to import BDD equivalence if available
:- catch(
    use_module('prototyped_code/bdd_equivalence', [bdd_equivalent/2]),
    _,
    (dynamic(bdd_equivalent/2), assertz((bdd_equivalent(_, _) :- fail)))  % Create stub if not available
).

% Main predicate for checking semantic equivalence
semantically_equivalent(Expr1, Expr2) :-
    % Try methods in order of efficiency
    (direct_equality(Expr1, Expr2) -> 
        true
    ; canonical_form_check(Expr1, Expr2) ->
        true
    ; expression_complexity(Expr1, Expr2, Complexity),
      Complexity =< 10,  % Only use truth table for manageable expressions
      truth_table_check(Expr1, Expr2) ->
        true
    ; bdd_available,
      bdd_check(Expr1, Expr2) ->
        true
    ;
        % All methods failed to prove equivalence
        false
    ).

% Version that reports which method succeeded
semantically_equivalent(Expr1, Expr2, Method) :-
    % Try methods in order of efficiency
    (direct_equality(Expr1, Expr2) -> 
        Method = direct_equality
    ; canonical_form_check(Expr1, Expr2) ->
        Method = canonical_form
    ; expression_complexity(Expr1, Expr2, Complexity),
      Complexity =< 10,
      truth_table_check(Expr1, Expr2) ->
        Method = truth_table
    ; bdd_available,
      bdd_check(Expr1, Expr2) ->
        Method = bdd
    ;
        % All methods failed to prove equivalence
        fail
    ).

% Check direct equality
direct_equality(X, Y) :- X == Y.

% Check using canonical forms
canonical_form_check(X, Y) :-
    catch(
        (to_canonical_form(X, CX),
         to_canonical_form(Y, CY),
         CX == CY),
        _,
        fail  % Fail safely if any errors occur
    ).

% Check using truth tables (with complexity limit)
truth_table_check(X, Y) :-
    % Check if complexity is reasonable
    expression_complexity(X, Y, Complexity),
    Complexity =< 10,  % Only proceed if 10 or fewer variables
    
    % Use truth_table_equivalent from the imported module
    catch(
        truth_table_equivalent(X, Y),
        _,
        fail  % Fail safely if any errors occur
    ).

% Check using BDD if available
bdd_check(X, Y) :-
    bdd_available,
    catch(
        bdd_equivalent(X, Y),
        _,
        fail  % Fail safely if any errors occur
    ).

% Check if BDD method is available
bdd_available :-
    current_predicate(bdd_equivalent/2).

simplification_check(X, Y) :-
    % Check if simplify predicate is available
    current_predicate(boolean_logic:simplify/2),
    catch(
        (call(boolean_logic:simplify, X, SX),
         call(boolean_logic:simplify, Y, SY),
         SX == SY),
        _,
        fail  % Fail safely if any errors occur
    ).

% ----------------------
% Main Entry Point
% ----------------------

% Main entry point that automatically selects the best method
semantically_equivalent(Expr1, Expr2) :-
    % Start with direct equivalence check
    (Expr1 == Expr2 -> 
        true
    ;
        % Try the different methods in order of efficiency
        (try_canonical_form(Expr1, Expr2) ->
            true
        ; try_truth_table(Expr1, Expr2) ->
            true
        ; try_simplification(Expr1, Expr2) ->
            true
        ;
            % All methods failed to prove equivalence
            false
        )
    ).

% Main entry point with method reporting
semantically_equivalent(Expr1, Expr2, Method) :-
    % Start with direct equivalence check
    (Expr1 == Expr2 -> 
        Method = direct_equality
    ;
        % Try canonical form if available
        (try_canonical_form(Expr1, Expr2) ->
            Method = canonical_form
        ; try_truth_table(Expr1, Expr2) ->
            Method = truth_table
        ; try_simplification(Expr1, Expr2) ->
            Method = simplification
        ;
            % All methods failed to prove equivalence
            fail
        )
    ).

% ----------------------
% Method-Specific Checks
% ----------------------

% Try canonical form method (from boolean_operators)
try_canonical_form(Expr1, Expr2) :-
    % Check if canonical form function is available
    current_predicate(to_canonical_form/2),
    
    % Try to normalize both expressions
    catch(
        (to_canonical_form(Expr1, Canon1),
         to_canonical_form(Expr2, Canon2),
         Canon1 == Canon2),  % Check if canonical forms are equal
        _,
        fail  % Any exception means failure
    ).

% Try truth table method (limited to 10 variables)
try_truth_table(Expr1, Expr2) :-
    % Count variables
    extract_all_variables([Expr1, Expr2], Variables),
    length(Variables, NumVars),
    
    % Only use for reasonable number of variables
    NumVars =< 10,
    
    % Call truth table checker
    catch(
        truth_table_equivalent(Expr1, Expr2),
        _,
        fail  % Any exception means failure
    ).

% Try simplification method if available
try_simplification(Expr1, Expr2) :-
    % Check if simplify predicate is available
    current_predicate(simplify/2),
    
    % Try to simplify both expressions
    catch(
        (simplify(Expr1, Simplified1),
         simplify(Expr2, Simplified2),
         Simplified1 == Simplified2),  % Direct equality after simplification
        _,
        fail  % Any exception means failure
    ).

% ----------------------
% Performance and Analysis
% ----------------------

% Compare all equivalence methods and their performance
benchmark_all_methods(Expr1, Expr2) :-
    % Header
    format('Benchmarking semantic equivalence methods:~n'),
    format('Expression 1: ~w~n', [Expr1]),
    format('Expression 2: ~w~n', [Expr2]),
    format('~n'),
    
    % Count variables for info
    extract_all_variables([Expr1, Expr2], Variables),
    length(Variables, NumVars),
    format('Number of variables: ~w~n', [NumVars]),
    format('~n'),
    
    % Test individual methods
    benchmark_method('Direct equality', direct_equality(Expr1, Expr2)),
    benchmark_method('Canonical form', canonical_form_check(Expr1, Expr2)),
    benchmark_method('Truth table', truth_table_check(Expr1, Expr2)),
    benchmark_method('Simplification', simplification_check(Expr1, Expr2)),
    
    % Test the combined approach (should choose the fastest successful method)
    benchmark_method('Combined (unified)', semantically_equivalent(Expr1, Expr2, _Method)).

% Helper predicates for individual methods
direct_equality(X, Y) :- X == Y.

canonical_form_check(X, Y) :-
    current_predicate(to_canonical_form/2),
    to_canonical_form(X, CX),
    to_canonical_form(Y, CY),
    CX == CY.

truth_table_check(X, Y) :-
    extract_all_variables([X, Y], Vars),
    length(Vars, NumVars),
    NumVars =< 12,  % Only attempt for reasonable size
    truth_table_equivalent(X, Y).

% Benchmark a specific method
benchmark_method(Name, Goal) :-
    format('Testing method: ~w~n', [Name]),
    
    % Measure time
    get_time(Start),
    
    % Try the method
    (catch(
        call(Goal),
        Error,
        (format('  Error: ~w~n', [Error]), fail)
    ) ->
        Result = 'equivalent'
    ;
        Result = 'not equivalent'
    ),
    
    % Calculate time
    get_time(End),
    ElapsedMs is (End - Start) * 1000,
    
    % Print results
    format('  Result: ~w~n', [Result]),
    format('  Time: ~3f ms~n', [ElapsedMs]),
    format('~n').

% ----------------------
% Test Cases
% ----------------------

% Run tests to verify the unified approach
run_test_cases :-
    writeln('=== Testing Unified Semantic Equivalence Checker ==='),
    
    % Test case 1: Simple equivalence (commutative property)
    test_equivalence('Commutativity',
                    a & b,
                    b & a),
    
    % Test case 2: De Morgan's law
    test_equivalence('De Morgan\'s law',
                    ~(a & b),
                    ~a v ~b),
    
    % Test case 3: Distributive property
    test_equivalence('Distributive property',
                    a & (b v c),
                    (a & b) v (a & c)),
    
    % Test case 4: Double factoring (complex case)
    test_equivalence('Double factoring',
                    (a & b) v (a & c) v (d & b) v (d & c),
                    (a v d) & (b v c)),
    
    % Test case 5: Non-equivalent expressions
    test_non_equivalent('Non-equivalent expressions',
                    a & b,
                    a v b),
    
    % Test case 6: Complementary literals
    test_equivalence('Complementary literals',
                    (a & b) v (a & ~b),
                    a),
    
    % Test case 7: Complex factoring
    test_equivalence('Complex factoring',
                    (a & b & c) v (a & b & d) v (a & e & c) v (a & e & d),
                    a & ((b v e) & (c v d))),

    % Test case 8: Implications and equivalences
    test_equivalence('Implication',
                     p ==> q,
                     ~p v q),
                     
    test_equivalence('Equivalence',
                     p <=> q,
                     (p ==> q) & (q ==> p)),
                     
    % Test case 9: Unicode operators (if available)
    catch(
        test_equivalence('Unicode operators',
                         p → q,
                         ~p ∨ q),
        _,
        writeln('Unicode operators not supported in this environment')
    ),
    
    % Test with method reporting
    test_with_method('Method reporting',
                    (a & b) v (a & c),
                    a & (b v c)),
    
    writeln('All tests completed.').

% Helper to test a specific equivalence case
test_equivalence(Name, Expr1, Expr2) :-
    format('~w: ', [Name]),
    
    % Check equivalence
    (catch(
        semantically_equivalent(Expr1, Expr2),
        Error,
        (format('Error: ~w~n', [Error]), fail)
    ) ->
        writeln('✓ Equivalent')
    ;
        writeln('✗ Not equivalent')
    ).

% Helper for tests that should fail - simpler implementation to avoid catch/4 issues
test_non_equivalent(Name, Expr1, Expr2) :-
    format('~w: ', [Name]),
    
    % Check equivalence (expecting failure)
    (semantically_equivalent(Expr1, Expr2) ->
        writeln('✗ Incorrectly reported as equivalent')
    ;
        writeln('✓ Correctly reported as not equivalent')
    ).

% Test with method reporting
test_with_method(Name, Expr1, Expr2) :-
    format('~w: ', [Name]),
    
    % Check equivalence with method reporting
    (catch(
        semantically_equivalent(Expr1, Expr2, Method),
        Error,
        (format('Error: ~w~n', [Error]), fail)
    ) ->
        format('✓ Equivalent (method: ~w)~n', [Method])
    ;
        writeln('✗ Not equivalent')
    ).

% Function to extract variables from expressions
% Included here to use with truth_table_equivalent if module import fails
extract_all_variables(Expressions, UniqueVars) :-
    % Use the truth_table_equivalence module's extract_all_variables if available
    catch(
        truth_table_equivalence:extract_all_variables(Expressions, UniqueVars),
        _,
        % Fallback to local implementation
        (extract_vars(Expressions, [], AllVars),
         sort(AllVars, UniqueVars))
    ).

% Local implementation if module loading fails
extract_vars([], Vars, Vars).
extract_vars([Expr|Rest], Acc, Vars) :-
    extract_vars_from_expr(Expr, ExprVars),
    append(Acc, ExprVars, NewAcc),
    extract_vars(Rest, NewAcc, Vars).

extract_vars_from_expr(Expr, Variables) :-
    extract_vars_from_expr(Expr, [], Variables).

extract_vars_from_expr(Expr, Acc, Variables) :-
    % Handle atomic expressions (variables or constants)
    atomic(Expr) ->
        (memberchk(Expr, [true, false]) ->
            % Constants are not variables
            Variables = Acc
        ;
            % Atomic expression is a variable
            (memberchk(Expr, Acc) ->
                Variables = Acc
            ;
                Variables = [Expr|Acc]
            )
        )
    ;
    
    % Handle negation
    Expr = ~SubExpr ->
        extract_vars_from_expr(SubExpr, Acc, Variables)
    ;
    Expr = ¬SubExpr ->  % Unicode version
        extract_vars_from_expr(SubExpr, Acc, Variables)
    ;
    
    % Handle binary operators (AND, OR, etc.)
    Expr =.. [Op, Left, Right],
    memberchk(Op, ['&', 'v', '∧', '∨', '==>', '<=>', '→', '↔']) ->
        extract_vars_from_expr(Left, Acc, LeftVars),
        extract_vars_from_expr(Right, LeftVars, Variables)
    ;
    
    % Default case
    Variables = Acc.

% Run the tests when the module is loaded
:- initialization(run_test_cases).