% sat_equivalence.pl - Check boolean expression equivalence using SAT solvers
% Author: Claude
% Date: May 15, 2025

% A prototype for small formulas: CNF conversion distributes OR over AND,
% which can grow exponentially, so it isn't wired into the default
% equivalence checks. Load it explicitly:
%   ?- use_module(core/prolog/prototyped_code/sat_equivalence).

% Enable UTF-8 encoding
:- encoding(utf8).

:- module(sat_equivalence, [
    sat_equivalent/2,         % sat_equivalent(+Expr1, +Expr2)
    sat_solver/1,             % sat_solver(+Expr): Expr is satisfiable
    sat_equivalence_demo/0
]).

% Import boolean_operators for operator definitions, but not semantic equivalence
:- use_module('../boolean_operators.pl', [
    % Import operator declarations
    op(300, fy, ~),
    op(400, xfy, &),
    op(500, xfy, 'v'),
    op(600, xfy, ==>),
    op(650, xfy, <=>),
    op(300, fy, '¬'),
    op(400, xfy, '∧'),
    op(500, xfy, '∨'),
    op(600, xfy, '→'),
    op(650, xfy, '↔'),
    
    % Import helper predicates for expressions
    extract_literals/2
]).

% ----------------------
% SAT-based Equivalence Checking
% ----------------------

% Main entry point - check if two boolean expressions are equivalent using SAT solving
sat_equivalent(Expr1, Expr2) :-
    % Create XOR expression to check if Expr1 and Expr2 can ever differ
    create_xor_expr(Expr1, Expr2, XorExpr),
    
    % Two expressions are equivalent if their XOR is unsatisfiable
    \+ sat_solver(XorExpr).

% Create XOR expression: (Expr1 & ~Expr2) v (~Expr1 & Expr2)
create_xor_expr(Expr1, Expr2, XorExpr) :-
    XorExpr = ((Expr1 & ~Expr2) v (~Expr1 & Expr2)).

% ----------------------
% SAT Solver Implementation
% ----------------------

% Main SAT solver - check if expression is satisfiable
sat_solver(Expr) :-
    % Convert to CNF (Conjunctive Normal Form)
    to_cnf(Expr, CNF),
    
    % Find all variables
    find_variables(Expr, Variables),
    
    % Try to find a satisfying assignment
    solve_cnf(CNF, Variables, _Assignment).

% ----------------------
% CNF Conversion
% ----------------------

% Convert expression to Conjunctive Normal Form (CNF)
to_cnf(Expr, CNF) :-
    % Step 1: Normalize operators
    normalize_operators(Expr, NormExpr),
    
    % Step 2: Push negations inward
    push_negations_inward(NormExpr, NegPushed),
    
    % Step 3: Convert to CNF
    convert_to_cnf(NegPushed, CNF).

% Normalize operators - convert Unicode operators, implications, etc.
normalize_operators(Expr, Normalized) :-
    % Handle atomic expressions
    atomic(Expr) ->
        Normalized = Expr, !
    ;
    
    % Handle constants
    Expr = true ->
        Normalized = true, !
    ;
    Expr = false ->
        Normalized = false, !
    ;
    
    % Convert Unicode operators to ASCII
    Expr = ¬X ->
        normalize_operators(~X, Normalized), !
    ;
    Expr = (X ∧ Y) ->
        normalize_operators(X & Y, Normalized), !
    ;
    Expr = (X ∨ Y) ->
        normalize_operators(X v Y, Normalized), !
    ;
    
    % Convert implications and equivalences to basic operations
    Expr = (X ==> Y) ->
        normalize_operators(~X v Y, Normalized), !
    ;
    Expr = (X → Y) ->
        normalize_operators(~X v Y, Normalized), !
    ;
    Expr = (X <=> Y) ->
        normalize_operators((~X v Y) & (~Y v X), Normalized), !
    ;
    Expr = (X ↔ Y) ->
        normalize_operators((~X v Y) & (~Y v X), Normalized), !
    ;
    
    % Recursively normalize operands
    Expr = ~X ->
        normalize_operators(X, NormX),
        Normalized = ~NormX, !
    ;
    Expr = (X & Y) ->
        normalize_operators(X, NormX),
        normalize_operators(Y, NormY),
        Normalized = (NormX & NormY), !
    ;
    Expr = (X v Y) ->
        normalize_operators(X, NormX),
        normalize_operators(Y, NormY),
        Normalized = (NormX v NormY), !
    ;
    
    % Default case
    Normalized = Expr.

% Push negations inward using De Morgan's laws
push_negations_inward(Expr, Pushed) :-
    % Handle atomic expressions
    atomic(Expr) ->
        Pushed = Expr, !
    ;
    
    % Handle constants
    Expr = true ->
        Pushed = true, !
    ;
    Expr = false ->
        Pushed = false, !
    ;
    
    % Negated constants
    Expr = ~true ->
        Pushed = false, !
    ;
    Expr = ~false ->
        Pushed = true, !
    ;

    % Double negation
    Expr = ~(~X) ->
        push_negations_inward(X, Pushed), !
    ;
    
    % De Morgan's laws
    Expr = ~(X & Y) ->
        push_negations_inward(~X, PushedX),
        push_negations_inward(~Y, PushedY),
        Pushed = (PushedX v PushedY), !
    ;
    Expr = ~(X v Y) ->
        push_negations_inward(~X, PushedX),
        push_negations_inward(~Y, PushedY),
        Pushed = (PushedX & PushedY), !
    ;
    
    % Handle negation of atomic expressions
    Expr = ~X, atomic(X) ->
        Pushed = Expr, !
    ;
    
    % Recursively handle other negations
    Expr = ~X ->
        push_negations_inward(X, PushedX),
        Pushed = ~PushedX, !
    ;
    
    % Recursively handle AND and OR
    Expr = (X & Y) ->
        push_negations_inward(X, PushedX),
        push_negations_inward(Y, PushedY),
        Pushed = (PushedX & PushedY), !
    ;
    Expr = (X v Y) ->
        push_negations_inward(X, PushedX),
        push_negations_inward(Y, PushedY),
        Pushed = (PushedX v PushedY), !
    ;
    
    % Default case
    Pushed = Expr.

% Convert to CNF (Conjunctive Normal Form): a list of clauses, each a list
% of literals. Expects negations already pushed onto atoms.
convert_to_cnf(Expr, CNF) :-
    (   cnf_literal(Expr) -> CNF = [[Expr]]
    ;   Expr = (X & Y) ->
        convert_to_cnf(X, XClauses),
        convert_to_cnf(Y, YClauses),
        append(XClauses, YClauses, CNF)
    ;   Expr = (X v Y) ->
        % (A1 & A2 ...) v (B1 & B2 ...) = conjunction of every Ai v Bj
        convert_to_cnf(X, XClauses),
        convert_to_cnf(Y, YClauses),
        findall(Clause,
                ( member(CX, XClauses), member(CY, YClauses),
                  append(CX, CY, C0), sort(C0, Clause) ),
                CNF)
    ;   throw(error(invalid_expression(Expr),
                    context(convert_to_cnf/2, 'Expression not in expected form')))
    ).

% A literal: an atom (variable or constant) or a negated atom.
cnf_literal(Expr) :- atomic(Expr), !.
cnf_literal(~A) :- atomic(A).

% ----------------------
% DPLL SAT Solver
% ----------------------

% Main entry point for DPLL SAT solver
solve_cnf(CNF, Variables, Assignment) :-
    % Initialize empty assignment
    solve_cnf_dpll(CNF, Variables, [], Assignment).

% DPLL SAT solver implementation
solve_cnf_dpll(CNF, [], CurrentAssignment, CurrentAssignment) :-
    % All variables assigned, check if CNF is satisfied
    is_cnf_satisfied(CNF, CurrentAssignment).

solve_cnf_dpll(CNF, [Var|RestVars], CurrentAssignment, FinalAssignment) :-
    % Try true, then false. A dead end deeper down backtracks here and
    % tries the other value, so an unsatisfiable answer means none exists.
    member(Value, [true, false]),
    append(CurrentAssignment, [Var=Value], NextAssignment),
    is_cnf_satisfied_partial(CNF, NextAssignment),
    solve_cnf_dpll(CNF, RestVars, NextAssignment, FinalAssignment).

% Check if a CNF formula is satisfied by a complete assignment
is_cnf_satisfied(CNF, Assignment) :-
    % All clauses must be satisfied
    forall(member(Clause, CNF), is_clause_satisfied(Clause, Assignment)).

% Check if a CNF formula is satisfied by a partial assignment
% (or at least not falsified yet)
is_cnf_satisfied_partial(CNF, Assignment) :-
    % All clauses must be satisfied or still satisfiable
    forall(member(Clause, CNF), is_clause_satisfiable(Clause, Assignment)).

% Check if a clause is satisfied by an assignment
is_clause_satisfied(Clause, Assignment) :-
    % A clause is satisfied if at least one literal is true
    member(Literal, Clause),
    is_literal_true(Literal, Assignment).

% Check if a clause is still satisfiable under a partial assignment
is_clause_satisfiable(Clause, Assignment) :-
    % A clause is satisfiable if it's already satisfied or has unassigned literals
    (member(Literal, Clause), is_literal_true(Literal, Assignment)) -> true
    ;
    member(Literal, Clause), \+ is_literal_false(Literal, Assignment).

% Check if a literal is true under an assignment
is_literal_true(true, _) :- !.  % Constants
is_literal_true(Literal, Assignment) :-
    (Literal = ~Var ->
        % Negated variable
        memberchk(Var=false, Assignment)
    ;
        % Positive variable
        memberchk(Literal=true, Assignment)
    ).

% Check if a literal is false under an assignment
is_literal_false(false, _) :- !.  % Constants
is_literal_false(Literal, Assignment) :-
    (Literal = ~Var ->
        % Negated variable
        memberchk(Var=true, Assignment)
    ;
        % Positive variable
        memberchk(Literal=false, Assignment)
    ).

% ----------------------
% Enhanced DPLL with Unit Propagation and Pure Literal Elimination
% ----------------------

% Improved DPLL solver with optimizations
solve_cnf_enhanced(CNF, Variables, Assignment) :-
    % Initialize empty assignment
    solve_dpll_enhanced(CNF, Variables, [], Assignment).

solve_dpll_enhanced(CNF, Vars, CurrentAssignment, FinalAssignment) :-
    % Apply unit propagation
    unit_propagation(CNF, CurrentAssignment, UnitPropAssignment),
    
    % Apply pure literal elimination
    pure_literal_elimination(CNF, Vars, UnitPropAssignment, PureAssignment),
    
    % Get unassigned variables
    get_unassigned_vars(Vars, PureAssignment, UnassignedVars),
    
    % Check if all variables are assigned
    (UnassignedVars = [] ->
        % All variables assigned, check if CNF is satisfied
        is_cnf_satisfied(CNF, PureAssignment),
        FinalAssignment = PureAssignment
    ;
        % Choose the next variable to assign
        select_variable(UnassignedVars, Var),
        
        % Try assigning true first (using restart for backtracking)
        (append(PureAssignment, [Var=true], TrueAssignment),
         is_cnf_satisfied_partial(CNF, TrueAssignment),
         solve_dpll_enhanced(CNF, Vars, TrueAssignment, FinalAssignment)
        ;
        % If true assignment fails, try false
        append(PureAssignment, [Var=false], FalseAssignment),
        is_cnf_satisfied_partial(CNF, FalseAssignment),
        solve_dpll_enhanced(CNF, Vars, FalseAssignment, FinalAssignment)
        )
    ).

% Unit propagation - assign values for clauses with only one literal
unit_propagation(CNF, Assignment, NewAssignment) :-
    % Find unit clauses
    findall(Unit,
            (member(Clause, CNF),
             is_unit_clause(Clause, Assignment, Unit)),
            UnitLiterals),
    
    % If no unit clauses found, return current assignment
    (UnitLiterals = [] ->
        NewAssignment = Assignment
    ;
        % Convert unit literals to assignments
        literals_to_assignments(UnitLiterals, UnitAssignments),
        
        % Add to current assignment
        append(Assignment, UnitAssignments, CombinedAssignment),
        
        % Remove duplicates and check for conflicts
        sort(CombinedAssignment, SortedAssignment),
        \+ has_conflicting_assignments(SortedAssignment),
        
        % Continue unit propagation with updated assignment
        unit_propagation(CNF, SortedAssignment, NewAssignment)
    ).

% Check if a clause is a unit clause under current assignment
is_unit_clause(Clause, Assignment, UnitLiteral) :-
    % Find unassigned literals in the clause
    findall(Literal,
            (member(Literal, Clause),
             \+ is_literal_assigned(Literal, Assignment)),
            UnassignedLiterals),
    
    % Exactly one unassigned literal, all others are false
    UnassignedLiterals = [UnitLiteral],
    forall((member(Literal, Clause), Literal \= UnitLiteral),
           is_literal_false(Literal, Assignment)).

% Check if a literal is already assigned
is_literal_assigned(Literal, Assignment) :-
    is_literal_true(Literal, Assignment) ; is_literal_false(Literal, Assignment).

% Convert literals to assignments
literals_to_assignments([], []).
literals_to_assignments([Literal|Rest], [Var=Value|RestAssignments]) :-
    literal_to_assignment(Literal, Var, Value),
    literals_to_assignments(Rest, RestAssignments).

% Convert a literal to a variable assignment
literal_to_assignment(~Var, Var, false) :- !.
literal_to_assignment(Var, Var, true).

% Check for conflicting assignments
has_conflicting_assignments(Assignment) :-
    member(Var=Value1, Assignment),
    member(Var=Value2, Assignment),
    Value1 \= Value2.

% Pure literal elimination
pure_literal_elimination(CNF, Variables, Assignment, NewAssignment) :-
    % Find pure literals
    findall(PureLiteral,
            (member(Var, Variables),
             \+ is_var_assigned(Var, Assignment),
             is_pure_literal(Var, CNF, Assignment, PureLiteral)),
            PureLiterals),
    
    % If no pure literals found, return current assignment
    (PureLiterals = [] ->
        NewAssignment = Assignment
    ;
        % Convert pure literals to assignments
        literals_to_assignments(PureLiterals, PureAssignments),
        
        % Add to current assignment
        append(Assignment, PureAssignments, CombinedAssignment),
        
        % Continue with updated assignment
        pure_literal_elimination(CNF, Variables, CombinedAssignment, NewAssignment)
    ).

% Check if a variable is already assigned
is_var_assigned(Var, Assignment) :-
    memberchk(Var=_, Assignment).

% Check if a variable appears as a pure literal
is_pure_literal(Var, CNF, Assignment, PureLiteral) :-
    % Check if Var appears only positively
    (forall((member(Clause, CNF),
             member(Literal, Clause),
             (Literal = Var ; Literal = ~Var),
             \+ is_clause_satisfied(Clause, Assignment)),
            Literal = Var) ->
        PureLiteral = Var
    ;
    % Check if Var appears only negatively
    (forall((member(Clause, CNF),
             member(Literal, Clause),
             (Literal = Var ; Literal = ~Var),
             \+ is_clause_satisfied(Clause, Assignment)),
            Literal = ~Var) ->
        PureLiteral = ~Var
    ;
        fail
    )).

% Get unassigned variables
get_unassigned_vars(AllVars, Assignment, Unassigned) :-
    findall(Var,
            (member(Var, AllVars),
             \+ memberchk(Var=_, Assignment)),
            Unassigned).

% Select a variable for branching (simple heuristic - first unassigned)
select_variable([Var|_], Var).

% ----------------------
% Utility Functions
% ----------------------

% Find all variables in an expression
find_variables(Expr, Variables) :-
    find_variables(Expr, [], Variables).

find_variables(Expr, Acc, Variables) :-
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
        find_variables(SubExpr, Acc, Variables)
    ;
    Expr = ¬SubExpr ->  % Unicode version
        find_variables(SubExpr, Acc, Variables)
    ;
    
    % Handle binary operators (AND, OR, etc.)
    Expr =.. [Op, Left, Right],
    memberchk(Op, ['&', 'v', '∧', '∨', '==>', '<=>', '→', '↔']) ->
        find_variables(Left, Acc, LeftVars),
        find_variables(Right, LeftVars, Variables)
    ;
    
    % Default case
    Variables = Acc.

% ----------------------
% Performance Measurement
% ----------------------

% Measure time to check equivalence
benchmark_sat_equivalence(Expr1, Expr2) :-
    % Measure time
    get_time(Start),
    
    % Run the check
    (catch(
        sat_equivalent(Expr1, Expr2),
        Error,
        (format('Error: ~w~n', [Error]), fail)
    ) ->
        Result = 'equivalent'
    ;
        Result = 'not equivalent'
    ),
    
    % Calculate elapsed time
    get_time(End),
    ElapsedMs is (End - Start) * 1000,
    
    % Print results
    format('Benchmark results:~n'),
    format('  Expression 1: ~w~n', [Expr1]),
    format('  Expression 2: ~w~n', [Expr2]),
    format('  Result: ~w~n', [Result]),
    format('  Time: ~3f ms~n', [ElapsedMs]).

% ----------------------
% Test Cases
% ----------------------

% Print the checker's answers on a few examples:
%   ?- sat_equivalence_demo.
% The plunit tests are in tests/prolog/test_sat_equivalence.pl.
sat_equivalence_demo :-
    writeln('=== Testing SAT Equivalence Checker ==='),
    
    % Test case 1: Simple equivalence
    test_equivalence('Simple test',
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
    
    % Test case 4: Double factoring
    test_equivalence('Double factoring',
                    (a & b) v (a & c) v (d & b) v (d & c),
                    (a v d) & (b v c)),
    
    % Test case 5: Non-equivalent expressions
    test_equivalence('Non-equivalent expressions',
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
    
    writeln('All tests completed.').

% Helper to test a specific equivalence case
test_equivalence(Name, Expr1, Expr2) :-
    format('~w: ', [Name]),
    
    % Check equivalence
    (catch(
        sat_equivalent(Expr1, Expr2),
        Error,
        (format('Error: ~w~n', [Error]), fail)
    ) ->
        writeln('✓ Equivalent')
    ;
        writeln('✗ Not equivalent')
    ).
