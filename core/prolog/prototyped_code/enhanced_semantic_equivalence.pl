% enhanced_semantic_equivalence.pl - Integrated semantic equivalence with disagreement analysis
% Author: Claude
% Date: May 18, 2025
%
% This module integrates the disagreement-based equivalence check into the
% existing semantic equivalence framework to improve handling of complex expressions.

% Enable UTF-8 encoding
:- encoding(utf8).

% Import the base modules
:- use_module('../boolean_operators').
:- use_module('../boolean_logic').
:- use_module('../semantic_equivalence').
:- use_module('../algorithms/alternative/canonical_boolean_forms',
              [canonical_semantically_equal/2, to_canonical_form/2]).
:- use_module('../algorithms/truth_table_equivalence', [truth_table_equivalent/2]).
:- ensure_loaded('../algorithms/disagreement_equivalence').

% Define predicates properly to avoid warnings
:- dynamic enhanced_semantically_equivalent/2.
:- dynamic enhanced_semantically_equivalent/3.
:- dynamic explain_equivalence/2.
:- dynamic test_enhanced_equivalence/2.
:- dynamic test_enhanced_non_equivalence/2.
:- dynamic test_enhanced_equivalence_with_method/2.

% Enhanced version of semantically_equivalent that includes disagreement analysis
enhanced_semantically_equivalent(Expr1, Expr2) :-
    % Try direct term comparison first (fastest)
    Expr1 == Expr2, !.

% Try standard methods from semantically_equivalent
enhanced_semantically_equivalent(Expr1, Expr2) :-
    % First attempt traditional methods
    catch(
        semantically_equivalent(Expr1, Expr2),
        _,  % Ignore any errors
        fail
    ), !.

% Then try disagreement analysis as a fallback
enhanced_semantically_equivalent(Expr1, Expr2) :-
    % Use disagreement analysis
    catch(
        disagreement_semantically_equal(Expr1, Expr2),
        _,  % Ignore any errors
        fail
    ).

% Version that reports which method succeeded
enhanced_semantically_equivalent(Expr1, Expr2, Method) :-
    % Try direct equality
    Expr1 == Expr2, !,
    Method = direct_equality.

enhanced_semantically_equivalent(Expr1, Expr2, Method) :-
    % Try canonical form
    catch(
        (canonical_semantically_equal(Expr1, Expr2), !,
         Method = canonical_form),
        _,
        fail
    ).

enhanced_semantically_equivalent(Expr1, Expr2, Method) :-
    % Try truth table method
    catch(
        (truth_table_equivalent(Expr1, Expr2), !,
         Method = truth_table),
        _,
        fail
    ).

enhanced_semantically_equivalent(Expr1, Expr2, Method) :-
    % Try disagreement analysis
    catch(
        (find_disagreement_set(Expr1, Expr2, DisagreementSet),
         disagreement_set_equivalent(DisagreementSet), !,
         Method = disagreement_analysis),
        _,
        fail
    ).

% Provide a detailed explanation of the equivalence check
explain_equivalence(Expr1, Expr2) :-
    % Display basic information
    format('Equivalence Analysis:~n'),
    format('  Expression 1: ~w~n', [Expr1]),
    format('  Expression 2: ~w~n', [Expr2]),
    format('~n'),
    
    % Try each method in sequence, explaining the process
    (Expr1 == Expr2 ->
        format('✓ Expressions are directly equal (syntactically identical)~n')
    ;
        % Check complexity
        truth_table_equivalence:extract_all_variables([Expr1, Expr2], Variables),
        length(Variables, VarCount),
        format('Expression complexity: ~w variables~n', [VarCount]),
        
        % Try canonical form
        format('Attempting canonical form comparison... '),
        (catch(
            (canonical_semantically_equal(Expr1, Expr2) ->
                format('✓ Equivalent via canonical forms~n'),
                
                % Show canonical forms
                catch(
                    (to_canonical_form(Expr1, Canon1),
                     to_canonical_form(Expr2, Canon2),
                     format('  Canonical form 1: ~w~n', [Canon1]),
                     format('  Canonical form 2: ~w~n', [Canon2])),
                    _,
                    format('  (Error showing canonical forms)~n')
                )
            ;
                format('✗ Not equivalent via canonical forms~n'),
                
                % If canonical form fails, try disagreement analysis
                format('Attempting disagreement analysis...~n'),
                show_disagreement_analysis(Expr1, Expr2)
            ),
            Error,
            format('! Error in canonical form check: ~w~n', [Error])
        ))
    ).

% Print the checker's answers on a few examples:
%   ?- run_enhanced_tests.
% The plunit tests are in tests/prolog/test_enhanced_semantic_equivalence.pl.
run_enhanced_tests :-
    writeln('=== Testing Enhanced Semantic Equivalence ==='),
    
    % Test simple case
    test_enhanced_equivalence('Simple equivalence',
                    a & b,
                    b & a),
    
    % Test De Morgan's law
    test_enhanced_equivalence('De Morgan\'s law',
                    ~(a & b),
                    ~a v ~b),
    
    % Test double factoring (complex case)
    test_enhanced_equivalence('Double factoring',
                    (a & b) v (a & c) v (d & b) v (d & c),
                    (a v d) & (b v c)),
    
    % Test with non-equivalent expressions
    test_enhanced_non_equivalence('Non-equivalent expressions',
                    a & b,
                    a v b),
    
    % Test with method reporting
    test_enhanced_equivalence_with_method('Method reporting',
                    (a & b) v (a & c),
                    a & (b v c)),
    
    % Test detailed explanation
    writeln(''),
    writeln('=== Detailed Explanation Example ==='),
    explain_equivalence(
        (a & b) v (a & c) v (d & b) v (d & c),
        (a v d) & (b v c)
    ).

% Helper to test an expected equivalence
test_enhanced_equivalence(Name, Expr1, Expr2) :-
    format('~w: ', [Name]),
    (enhanced_semantically_equivalent(Expr1, Expr2) ->
        writeln('✓ Equivalent')
    ;
        writeln('✗ Not equivalent (ERROR)')
    ).

% Helper to test an expected non-equivalence
test_enhanced_non_equivalence(Name, Expr1, Expr2) :-
    format('~w: ', [Name]),
    (enhanced_semantically_equivalent(Expr1, Expr2) ->
        writeln('✗ Incorrectly reported as equivalent (ERROR)')
    ;
        writeln('✓ Correctly reported as not equivalent')
    ).

% Test with method reporting
test_enhanced_equivalence_with_method(Name, Expr1, Expr2) :-
    format('~w: ', [Name]),
    (enhanced_semantically_equivalent(Expr1, Expr2, Method) ->
        format('✓ Equivalent using method: ~w~n', [Method])
    ;
        writeln('✗ Not equivalent (ERROR)')
    ).
