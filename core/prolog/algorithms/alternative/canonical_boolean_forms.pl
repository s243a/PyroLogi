% canonical_boolean_forms_fixed.pl - True canonical form for boolean expressions
% Author: Claude
% Date: May 19, 2025
%
% This module builds on the DNF implementation to create a true canonical form
% by expanding each term to include all variables (either normal or complemented)
% as required for a proper canonical form in formal logic.

% Enable UTF-8 encoding
:- encoding(utf8).

:- module(canonical_boolean_forms, [
    canonical_semantically_equal/2,
    to_canonical_form/2,
    to_canonical_form/3
]).

:- use_module('../../boolean_operators').

% Import the DNF conversion module
:- ensure_loaded('../../prototyped_code/DNF_boolean_forms_v2').

% ----------------------
% Canonical Form Implementation
% ----------------------

% Main entry point - check if two expressions are semantically equivalent
canonical_semantically_equal(Expr1, Expr2) :-
    % Try direct term comparison first (fastest)
    Expr1 == Expr2, !.

% Convert to true canonical forms and compare
canonical_semantically_equal(Expr1, Expr2) :-
    % First get all variables from both expressions
    extract_all_variables([Expr1, Expr2], AllVars),
    
    % Convert both expressions to canonical form with these variables
    to_canonical_form(Expr1, AllVars, Canon1),
    to_canonical_form(Expr2, AllVars, Canon2),
    
    % Compare the canonical representations
    dnf_semantically_equal(Canon1, Canon2).

% Main function to convert an expression to true canonical form
to_canonical_form(Expr, CanonicalForm) :-
    % Extract all variables from the expression
    extract_all_variables([Expr], Variables),
    
    % Call the implementation with these variables
    to_canonical_form(Expr, Variables, CanonicalForm).

% Convert expression to canonical form using a specific set of variables
to_canonical_form(Expr, Variables, CanonicalForm) :-
    % First convert to DNF form
    to_dnf(Expr, DNFForm),
    
    % Now expand each term to include all variables
    expand_to_canonical(DNFForm, Variables, CanonicalForm).

% Convert an expression to canonical form with a specified set of variables,
% regardless of whether those variables appear in the expression or not
canonical_form_with_vars(Expr, SpecifiedVars, CanonicalForm) :-
    % First, get the variables from the expression
    extract_all_variables([Expr], ExprVars),
    
    % Create a unified variable set - the union of expression variables and specified variables
    union(ExprVars, SpecifiedVars, AllVars),
    
    % Convert to canonical form with this complete variable set
    to_canonical_form(Expr, AllVars, CanonicalForm).

% ----------------------
% Term Expansion to Canonical Form
% ----------------------

% Expand a DNF expression to canonical form with all variables
expand_to_canonical(Expr, Variables, Canonical) :-
    % Handle constants
    Expr == true ->
        % True is equivalent to disjunction of all possible minterms
        generate_all_minterms(Variables, Canonical), !
    ;
    Expr == false ->
        % False remains false in canonical form
        Canonical = false, !
    ;
    
    % Handle atomic variables
    atomic(Expr) ->
        % A single variable X becomes a disjunction of all minterms containing X
        expand_atomic_to_canonical(Expr, Variables, Canonical), !
    ;
    
    % Handle negated variables
    Expr = ~X, atomic(X) ->
        % A negated variable ~X becomes a disjunction of all minterms containing ~X
        expand_atomic_to_canonical(Expr, Variables, Canonical), !
    ;
    
    % Handle disjunctions (OR expressions)
    Expr = (X v Y) ->
        % Expand each side separately, then combine
        expand_to_canonical(X, Variables, CanonX),
        expand_to_canonical(Y, Variables, CanonY),
        
        % Combine results (may need further normalization)
        (CanonX == false ->
            Canonical = CanonY
        ; CanonY == false ->
            Canonical = CanonX
        ;
            % Combine and simplify
            To_DNF = (CanonX v CanonY),
            to_dnf(To_DNF, Canonical)
        ), !
    ;
    
    % Handle conjunctions (AND expressions) by generating expanded terms
    Expr = (X & Y) ->
        % Get all literals from the conjunction
        extract_and_literals(Expr, Literals),
        
        % Check for complementary literals (term would be false)
        (has_complementary_literals(Literals) ->
            Canonical = false
        ;
            % Generate all expansions to full-variable minterms
            expand_term_to_minterms(Literals, Variables, Canonical)
        ), !
    ;
    
    % Default case - treat as-is and convert directly to DNF
    % This handles complex expressions not in the forms above
    to_dnf(Expr, DNFExpr),
    expand_to_canonical(DNFExpr, Variables, Canonical).

% Generate all possible minterms for a set of variables (true representation)
% This creates the disjunction of all possible combinations (2^n terms)
generate_all_minterms(Variables, Minterms) :-
    % Generate all possible truth assignments
    generate_all_assignments(Variables, Assignments),
    
    % Convert each assignment to a minterm
    maplist(assignment_to_minterm, Assignments, MintermsList),
    
    % Combine into a disjunction
    build_disjunction(MintermsList, Minterms).

% Generate all possible truth assignments for a set of variables
generate_all_assignments([], [[]]).
generate_all_assignments([Var|Rest], Assignments) :-
    generate_all_assignments(Rest, RestAssignments),
    % For each assignment in RestAssignments, create two new assignments:
    % one with Var=true and one with Var=false
    findall([Var-true|RestAssign], member(RestAssign, RestAssignments), TrueAssigns),
    findall([Var-false|RestAssign], member(RestAssign, RestAssignments), FalseAssigns),
    append(TrueAssigns, FalseAssigns, Assignments).

% Convert an assignment to a minterm (a conjunction of literals based on assignment)
assignment_to_minterm(Assignment, Minterm) :-
    % Convert each variable assignment to a literal
    maplist(assignment_to_literal, Assignment, Literals),
    % Build a conjunction from the literals
    build_conjunction(Literals, Minterm).

% Convert a single variable assignment to a literal
assignment_to_literal(Var-true, Var).
assignment_to_literal(Var-false, ~Var).

% Build a conjunction from a list of literals
build_conjunction([], true).
build_conjunction([Lit], Lit).
build_conjunction([Lit|Rest], Lit & RestConj) :-
    build_conjunction(Rest, RestConj).

% Build a disjunction from a list of terms
build_disjunction([], false).
build_disjunction([Term], Term).
build_disjunction([Term|Rest], Term v RestDisj) :-
    build_disjunction(Rest, RestDisj).

% Expand a single atomic variable to canonical form
expand_atomic_to_canonical(Var, Variables, Canonical) :-
    % Get all the possible minterms containing Var
    findall(Minterm,
            (generate_assignment(Variables, Assignment),
             % Make sure Var is true in this assignment
             (Var = ~NegVar ->
                memberchk(NegVar-false, Assignment)
             ;
                memberchk(Var-true, Assignment)
             ),
             assignment_to_minterm(Assignment, Minterm)),
            Minterms),
    
    % Combine into a disjunction
    build_disjunction(Minterms, Canonical).

% Generate a single assignment for a set of variables
generate_assignment(Variables, Assignment) :-
    maplist(variable_assignment, Variables, Assignment).

% Assign true or false to a variable
variable_assignment(Var, Var-Value) :-
    member(Value, [true, false]).

% Expand a term (a conjunction of literals) to a set of complete minterms
expand_term_to_minterms(Literals, Variables, Canonical) :-
    % Create an initial partial assignment from the given literals
    literals_to_partial_assignment(Literals, PartialAssignment),
    
    % Complete the assignment with all possible values for missing variables
    complete_assignments(Variables, PartialAssignment, CompleteAssignments),
    
    % Convert each complete assignment to a minterm
    maplist(assignment_to_minterm, CompleteAssignments, Minterms),
    
    % Combine into a disjunction and normalize
    build_disjunction(Minterms, DisjuncExpr),
    to_dnf(DisjuncExpr, Canonical).

% Convert a list of literals to a partial assignment
literals_to_partial_assignment([], []).
literals_to_partial_assignment([Lit|Rest], [Var-Value|RestAssign]) :-
    (Lit = ~Var ->
        % Negated variable
        Value = false
    ;
        % Positive variable
        Var = Lit,
        Value = true
    ),
    literals_to_partial_assignment(Rest, RestAssign).

% Complete a partial assignment with all possible combinations for missing variables
complete_assignments([], _, [[]]).
complete_assignments([Var|RestVars], PartialAssign, CompleteAssigns) :-
    % Check if Var is already in the partial assignment
    (member(Var-Value, PartialAssign) ->
        % Var is already assigned, keep that value
        complete_assignments(RestVars, PartialAssign, RestAssigns),
        % Add the existing assignment to all results
        maplist({Var, Value}/[Rest, [Var-Value|Rest]]>>true, RestAssigns, CompleteAssigns)
    ;
        % Var needs both possible values
        complete_assignments(RestVars, PartialAssign, RestAssigns),
        % Create two sets of assignments: one with Var=true and one with Var=false
        maplist({Var}/[Rest, [Var-true|Rest]]>>true, RestAssigns, TrueAssigns),
        maplist({Var}/[Rest, [Var-false|Rest]]>>true, RestAssigns, FalseAssigns),
        append(TrueAssigns, FalseAssigns, CompleteAssigns)
    ).

% ----------------------
% Helper Functions
% ----------------------

% Extract all variables from multiple expressions
extract_all_variables(Expressions, UniqueVars) :-
    % Get variables from each expression
    findall(Var, 
            (member(Expr, Expressions),
             extract_vars_from_expr(Expr, ExprVars),
             member(Var, ExprVars)),
            AllVars),
    
    % Remove duplicates and sort
    sort(AllVars, UniqueVars).

% Extract variables from a single expression
extract_vars_from_expr(Expr, Vars) :-
    % Use the extract_variables from boolean_operators if available
    (current_predicate(boolean_operators:extract_variables/2) ->
        boolean_operators:extract_variables(Expr, Vars)
    ;
        % Fallback implementation if module not available
        extract_vars_fallback(Expr, [], Vars)
    ).

% Fallback variable extraction implementation
extract_vars_fallback(Expr, Acc, Vars) :-
    % Handle atomic expressions
    atomic(Expr) ->
        (memberchk(Expr, [true, false]) ->
            % Constants are not variables
            Vars = Acc
        ;
            % Atomic expression is a variable
            (memberchk(Expr, Acc) ->
                Vars = Acc
            ;
                Vars = [Expr|Acc]
            )
        )
    ;
    
    % Handle negation
    Expr = ~SubExpr ->
        extract_vars_fallback(SubExpr, Acc, Vars)
    ;
    
    % Handle binary operators
    Expr =.. [_Op, Left, Right] ->
        extract_vars_fallback(Left, Acc, LeftVars),
        extract_vars_fallback(Right, LeftVars, Vars)
    ;
    
    % Default case
    Vars = Acc.

% Helper to check for complementary literals
has_complementary_literals(Literals) :-
    member(Literal, Literals),
    (Literal = ~Var ->
        % If Literal is ~Var, check for Var
        member(Var, Literals)
    ;
        % If Literal is Var, check for ~Var
        member(~Literal, Literals)
    ), !.

% ----------------------
% Testing Functions
% ----------------------

% Test the canonical form conversion and semantic equivalence
run_tests :-
    writeln('=== Testing True Canonical Form Conversion ==='),
    
    % Test simple expressions
    test_canonical_form(a, 'Single variable'),
    test_canonical_form(~a, 'Negated variable'),
    test_canonical_form(a & b, 'Conjunction'),
    test_canonical_form(a v b, 'Disjunction'),
    
    % Test canonical form with explicit variable list
    test_canonical_form_with_vars(a, [a, b, c], 'Canonical form with specified variables'),
    test_canonical_form_with_vars(a & b, [a, b, c, d], 'Conjunction with extra variables'),
    test_canonical_form_with_vars(a v b, [a, b, c], 'Disjunction with extra variables'),
    
    % Test equivalence checking using canonical form
    writeln(''),
    writeln('=== Testing Semantic Equivalence with Canonical Form ==='),
    
    % Test for equivalent expressions that need full canonical form
    test_canon_equivalence('Equivalent with missing variables',
                    a & b,
                    a & b & (c v ~c)),
    
    % Test case for different forms of the same expression
    test_canon_equivalence('Different forms',
                    a & (b v ~b),
                    a),
    
    % Test basic equivalence
    test_canon_equivalence('Simple equivalence',
                    a & b,
                    b & a),
    
    % Test non-equivalent expressions
    test_canon_equivalence('Non-equivalent expressions',
                    a & b,
                    a v b),
                    
    % Test non-obvious equivalence that canonical form can detect
    test_canon_equivalence('DNF vs factored form',
                    (a & b) v (a & c),
                    a & (b v c)),
                    
    % Test complex case with multiple variables
    test_canon_equivalence('Complex case with missing variables',
                    (a & b & c) v (a & b & ~c),
                    a & b),
                    
    % Test canonical_form_with_vars specifically
    test_form_with_specific_vars.

% Special test for canonical_form_with_vars function
test_form_with_specific_vars :-
    writeln(''),
    writeln('=== Testing canonical_form_with_vars ==='),
    
    % Test expressions with extra specified variables
    Expr1 = a & b,
    Vars = [a, b, x, y, z],
    
    format('Expression: ~w~n', [Expr1]),
    format('Specified variables: ~w~n', [Vars]),
    
    catch(
        (canonical_form_with_vars(Expr1, Vars, Result),
         format('Canonical form: ~w~n', [Result])),
        Error,
        format('ERROR: ~w~n', [Error])
    ),
    
    % Test comparing expressions with different variable sets
    Expr2 = a & b,
    Expr3 = a & b & c,
    
    writeln(''),
    format('Comparing: ~w and ~w~n', [Expr2, Expr3]),
    
    % Extract all variables from each
    extract_all_variables([Expr2], Vars2),
    extract_all_variables([Expr3], Vars3),
    format('Expr2 variables: ~w~n', [Vars2]),
    format('Expr3 variables: ~w~n', [Vars3]),
    
    % Union of variables
    union(Vars2, Vars3, CombinedVars),
    format('Combined variables: ~w~n', [CombinedVars]),
    
    % Get canonical forms with combined variables
    canonical_form_with_vars(Expr2, CombinedVars, Canon2),
    canonical_form_with_vars(Expr3, CombinedVars, Canon3),
    
    format('Canonical form of Expr2: ~w~n', [Canon2]),
    format('Canonical form of Expr3: ~w~n', [Canon3]),
    
    % Compare
    (dnf_semantically_equal(Canon2, Canon3) ->
        writeln('✓ Semantically equivalent with expanded variable set')
    ;
        writeln('✗ Not semantically equivalent with expanded variable set')
    ).

% Test an individual expression's canonical form
test_canonical_form(Expr, Description) :-
    format('Testing ~w: ~w~n', [Description, Expr]),
    
    % Convert to canonical form
    catch(
        (to_canonical_form(Expr, Canon),
         format('  Canonical form: ~w~n', [Canon])),
        Error,
        format('  ERROR: ~w~n', [Error])
    ).

% Test canonical form with explicit variable list
test_canonical_form_with_vars(Expr, Vars, Description) :-
    format('Testing ~w: ~w with variables ~w~n', [Description, Expr, Vars]),
    
    % Convert to canonical form
    catch(
        (to_canonical_form(Expr, Vars, Canon),
         format('  Canonical form: ~w~n', [Canon])),
        Error,
        format('  ERROR: ~w~n', [Error])
    ).

% Test equivalence using canonical form
test_canon_equivalence(Name, Expr1, Expr2) :-
    writeln(''),
    format('Testing: ~w~n', [Name]),
    format('  Expression 1: ~w~n', [Expr1]),
    format('  Expression 2: ~w~n', [Expr2]),
    
    % Extract all variables
    catch(
        (extract_all_variables([Expr1, Expr2], AllVars),
         format('  Variables: ~w~n', [AllVars])),
        Error0,
        format('  ERROR extracting variables: ~w~n', [Error0])
    ),
    
    % Show canonical forms with all variables
    catch(
        (to_canonical_form(Expr1, AllVars, Canon1),
         format('  Canonical form 1: ~w~n', [Canon1])),
        Error1,
        format('  ERROR in canonical form 1: ~w~n', [Error1])
    ),
    
    catch(
        (to_canonical_form(Expr2, AllVars, Canon2),
         format('  Canonical form 2: ~w~n', [Canon2])),
        Error2,
        format('  ERROR in canonical form 2: ~w~n', [Error2])
    ),
    
    % Check semantic equivalence
    (canonical_semantically_equal(Expr1, Expr2) ->
        writeln('  ✓ Semantically equivalent')
    ;
        writeln('  ✗ Not semantically equivalent')
    ).

% Run tests when loaded
:- initialization(run_tests).