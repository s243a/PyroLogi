% test_expression_complexity.pl - Test file for enhanced complexity analysis
% Author: Claude
% Date: May 17, 2025

% Enable UTF-8 encoding
:- encoding(utf8).

% Import the necessary functions - we'll need all of these
:- use_module('../../core/prolog/boolean_operators', [
    extract_variables/2,
    expression_complexity/2,
    expression_complexity/3,    
    extract_all_variables/2
]).


% ---------------------------------------------------------
% Enhanced Expression Complexity Analysis
% ---------------------------------------------------------

% Helper to flatten nested lists
%flatten_args([], []).
%flatten_args([H|T], Flattened) :-
%    (is_list(H) ->
%        flatten_args(H, FlatH),
%        flatten_args(T, FlatT),
%        append(FlatH, FlatT, Flattened)
%    ;
%        flatten_args(T, FlatT),
%        Flattened = [H|FlatT]
%    ).
%
%
% Helper for varargs implementation
%%expression_complexity_varargs(ArgsAndResult) :-
%    ArgsAndResult =.. [expression_complexity|Args],
%    append(Exprs, [NumVars], Args),
%    flatten_args(Exprs, FlatExprs),
%    extract_all_variables(FlatExprs, Variables),
%    length(Variables, NumVars).
%    

expression_complexity(Expr1, Expr2, Expr3, NumVars) :-
    expression_complexity_varargs(expression_complexity(Expr1, Expr2, Expr3,NumVars)).

% ---------------------------------------------------------
% Test Cases
% ---------------------------------------------------------

run_all_tests :-
    writeln('=== Testing Enhanced Expression Complexity Analysis ==='),
    
    % Test case 1: Single expression (using existing function)
    test_complexity_single(1, 'Single expression', a & b),
    
    % Test case 2: Two expressions
    test_complexity_pair(2, 'Two separate expressions', a & b, c & d),
    
    % Test case 3: List of expressions (using existing function)
    test_complexity_list(3, 'List of expressions', [a & b, c & d, e & f]),
    
    % Test case 4: Mixed arguments (expression and list)
    test_complexity_pair(4, 'Mixed arguments', a & b, [c & d, e & f]),
    
    % Test case 5: Nested lists
    test_complexity_list(5, 'Nested lists', [a & b, [c & d, e & f], g & h]),
    
    % Test case 6: Complex expression (using existing function)
    test_complexity_single(6, 'Complex expression', (a & b) v (c & d) ==> (e <=> f)),
    
    % Test case 7: Meta-predicate for arbitrary arity
    test_meta_predicate,
    
    writeln('All tests completed!').

% Helper to test single expression (using existing function)
test_complexity_single(ID, Description, Expr) :-
    format('Test ~w: ~w~n', [ID, Description]),
    expression_complexity(Expr, NumVars),
    format('  Expression: ~w~n', [Expr]),
    format('  Complexity: ~w variables~n', [NumVars]),
    writeln('').

% Helper to test list of expressions (using existing function for lists)
test_complexity_list(ID, Description, ExprList) :-
    format('Test ~w: ~w~n', [ID, Description]),
    % Flatten the list first to handle nested lists
    expression_complexity(ExprList, NumVars),
    length(Variables, NumVars),
    format('  Expression: ~w~n', [ExprList]),
    format('  Complexity: ~w variables~n', [NumVars]),
    writeln('').

% Helper to test two-argument version
test_complexity_pair(ID, Description, Expr1, Expr2) :-
    format('Test ~w: ~w~n', [ID, Description]),
    expression_complexity(Expr1, Expr2, NumVars),
    format('  Expression 1: ~w~n', [Expr1]),
    format('  Expression 2: ~w~n', [Expr2]),
    format('  Combined complexity: ~w variables~n', [NumVars]),
    writeln('').

% Test the meta-predicate approach
test_meta_predicate :-
    format('Test 7: Meta-predicate for arbitrary arity~n'),
    
    % Define expressions
    Expr1 = a & b,
    Expr2 = c & d,
    Expr3 = e & f,
    Expr4 = g & h,
    
    % Call the meta-predicate
    expression_complexity([Expr1, Expr2, Expr3, Expr4], NumVars),
    
    format('  Expressions: ~w, ~w, ~w, ~w~n', [Expr1, Expr2, Expr3, Expr4]),
    format('  Combined complexity: ~w variables~n', [NumVars]),
    writeln('').

% Run tests when the file is loaded
:- initialization(run_all_tests).