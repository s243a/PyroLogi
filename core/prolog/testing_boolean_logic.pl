% testing_boolean_logic.pl - Updated test cases for boolean_logic.pl
% Author: Claude (Updated Version)
% Date: April 30, 2025

% Load the shared logging module
:- ensure_loaded(boolean_logic_logging).

% A set of test cases for boolean logic simplification
% Load this file after loading boolean_logic.pl and boolean_logic_logging.pl

% ----------------------
% Test cases
% ----------------------

% Run all tests
test_all :-
    % Initialize logging
    init_log_file,
    enable_file_logging,
    
    % Configure tracing
    setup_boolean_tracing,
    
    log_message('========================================'),
    log_message('RUNNING ALL BOOLEAN SIMPLIFICATION TESTS'),
    log_message('========================================'),
    test_basic_laws,
    test_factoring,
    test_complement,
    test_distributive,
    test_demorgan,
    test_complex,
    log_message('========================================'),
    log_message('ALL TESTS COMPLETE'),
    log_message('========================================').

% Test basic laws (identity, domination, idempotent)
test_basic_laws :-
    log_message('\n--- TESTING BASIC LAWS ---'),
    
    % Identity laws
    test_case('Identity (AND-TRUE)', a and true, a),
    test_case('Identity (TRUE-AND)', true and a, a),
    test_case('Identity (OR-FALSE)', a or false, a),
    test_case('Identity (FALSE-OR)', false or a, a),
    
    % Domination laws
    test_case('Domination (AND-FALSE)', a and false, false),
    test_case('Domination (FALSE-AND)', false and a, false),
    test_case('Domination (OR-TRUE)', a or true, true),
    test_case('Domination (TRUE-OR)', true or a, true),
    
    % Idempotent laws
    test_case('Idempotent (AND)', a and a, a),
    test_case('Idempotent (OR)', a or a, a).

% Test factoring 
test_factoring :-
    log_message('\n--- TESTING FACTORING ---'),
    
    % Common factor left side
    test_case('Factor (left side)', a and b or a and c, a and (b or c)),
    
    % Common factor right side
    test_case('Factor (right side)', a and c or b and c, (a or b) and c),
    
    % Nested factoring - only test if others pass
    test_case('Nested factoring', 
              (a and b) or (a and c) or (d and b) or (d and c),
              (a or d) and (b or c)).

% Test complement rules
test_complement :-
    log_message('\n--- TESTING COMPLEMENT RULES ---'),
    
    % Basic complement
    test_case('Complement (AND)', a and not(a), false),
    test_case('Complement (OR)', a or not(a), true),
    
    % Nested complement
    test_case('Nested complement', a and (b or not(b)), a),
    test_case('Double negation', not(not(a)), a).

% Test distributive laws
test_distributive :-
    log_message('\n--- TESTING DISTRIBUTIVE LAWS ---'),
    
    % OR distributes over AND
    test_case('Distributive (OR over AND)', 
              a or (b and c), 
              (a or b) and (a or c)),
    
    % AND distributes over OR
    test_case('Distributive (AND over OR)', 
              a and (b or c), 
              (a and b) or (a and c)).

% Test De Morgan's laws
test_demorgan :-
    log_message('\n--- TESTING DE MORGAN\'S LAWS ---'),
    
    % NOT over AND
    test_case('De Morgan (NOT-AND)', 
              not(a and b), 
              not(a) or not(b)),
    
    % NOT over OR
    test_case('De Morgan (NOT-OR)', 
              not(a or b), 
              not(a) and not(b)),
              
    % Complex De Morgan's case - added explicit test
    test_case('De Morgan (Complex)', 
              not((a and b) or (c and d)), 
              (not(a) or not(b)) and (not(c) or not(d))).

% Test complex expressions
test_complex :-
    log_message('\n--- TESTING COMPLEX EXPRESSIONS ---'),
    
    % Our original test case
    test_case('Original test case', 
              (a and b) or (a and not(b)), 
              a),
    
    % More complex case with multiple variables
    test_case('Complex case 1',
              (a and b and c) or (a and b and not(c)),
              a and b),
              
    % Complex case with multiple common factors
    test_case('Complex case 2',
              (a and b and c) or (a and b and d) or (a and e and c) or (a and e and d),
              a and ((b and c) or (b and d) or (e and c) or (e and d))),
              
    % Complex case with De Morgan's law
    test_case('Complex case 3',
              not((a and b) or (c and d)),
              (not(a) or not(b)) and (not(c) or not(d))).

% ----------------------
% Term Comparison (Structural)
% ----------------------

% Convert a boolean expression to a canonical form for comparison
to_canonical_form(X, X) :- atomic(X), !.

to_canonical_form(not(X), not(Canon)) :- !,
    to_canonical_form(X, Canon).

to_canonical_form(X and Y, and(A, B)) :- !,
    to_canonical_form(X, X1),
    to_canonical_form(Y, Y1),
    sort_pair(X1, Y1, A, B).

to_canonical_form(X or Y, or(A, B)) :- !,
    to_canonical_form(X, X1),
    to_canonical_form(Y, Y1),
    sort_pair(X1, Y1, A, B).

to_canonical_form(X impl Y, impl(X1, Y1)) :- !,
    to_canonical_form(X, X1),
    to_canonical_form(Y, Y1).

to_canonical_form(X equiv Y, equiv(X1, Y1)) :- !,
    to_canonical_form(X, X1),
    to_canonical_form(Y, Y1).

% Sort a pair of terms to ensure consistent ordering in canonical form
sort_pair(X, Y, X, Y) :-
    term_to_atom(X, AX),
    term_to_atom(Y, AY),
    AX @=< AY, !.
sort_pair(X, Y, Y, X).

% Robust term comparison that handles operator precedence and parentheses
compare_terms(Term1, Term2) :-
    to_canonical_form(Term1, Canon1),
    to_canonical_form(Term2, Canon2),
    Canon1 =@= Canon2.  % Use term variant comparison

% ----------------------
% Test helper functions
% ----------------------

% Test a single case and report result
test_case(Name, Input, Expected) :-
    write('Testing: '), write(Name), write('... '),
    catch(
        (
            simplify(Input, Result),
            % Use tree-based comparison instead of string comparison
            (compare_terms(Result, Expected) ->
                log_message('PASSED'),
                log_message(concat('  Input:    ', Input)),
                log_message(concat('  Expected: ', Expected)),
                log_message(concat('  Result:   ', Result))
            ;
                log_message('FAILED'),
                log_message(concat('  Input:    ', Input)),
                log_message(concat('  Expected: ', Expected)),
                log_message(concat('  Result:   ', Result)),
                % Debug the comparison failure
                log_message('  Canonical forms:'),
                to_canonical_form(Result, ResultCanon),
                to_canonical_form(Expected, ExpectedCanon),
                log_message(concat('    Expected: ', ExpectedCanon)),
                log_message(concat('    Result:   ', ResultCanon))
            )
        ),
        Error,
        (
            log_message('ERROR'),
            log_message(concat('  Error:    ', Error)),
            log_message(concat('  Input:    ', Input)),
            log_message(concat('  Expected: ', Expected))
        )
    ).

% ----------------------
% Individual test cases to run
% ----------------------

test_original :-
    % Set up logging and tracing
    init_log_file,
    enable_file_logging,
    setup_boolean_tracing,
    
    log_message('Testing our original test case:'),
    simplify((a and b) or (a and not(b)), Result),
    log_message('Result:'),
    log_message(Result),
    log_message('Expected: a').

% Specific test for the De Morgan case
test_complex_demorgan :-
    % Set up logging and tracing
    init_log_file,
    enable_file_logging,
    setup_boolean_tracing,
    
    log_message('Testing complex De Morgan case:'),
    Input = not((a and b) or (c and d)),
    Expected = (not(a) or not(b)) and (not(c) or not(d)),
    simplify(Input, Result),
    log_message('Input: not((a and b) or (c and d))'),
    log_message('Result:'),
    log_message(Result),
    log_message('Expected:'),
    log_message(Expected),
    % Show canonical forms
    to_canonical_form(Result, ResultCanon),
    to_canonical_form(Expected, ExpectedCanon),
    log_message('Canonical forms:'),
    log_message(concat('  Expected: ', ExpectedCanon)),
    log_message(concat('  Result:   ', ResultCanon)),
    % Check if they're equal
    (compare_terms(Result, Expected) ->
        log_message('EQUAL according to tree comparison')
    ;
        log_message('DIFFERENT according to tree comparison')
    ).

% ----------------------
% Debug helpers
% ----------------------

% Debug term comparison
debug_term_comparison(Term1, Term2) :-
    write('Comparing: '), write(Term1), write(' and '), writeln(Term2),
    to_canonical_form(Term1, Canon1),
    to_canonical_form(Term2, Canon2),
    write('Canonical 1: '), writeln(Canon1),
    write('Canonical 2: '), writeln(Canon2),
    (Canon1 =@= Canon2 ->
        writeln('Terms are equal')
    ;
        writeln('Terms are different')
    ).