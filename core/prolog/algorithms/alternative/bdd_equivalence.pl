% bdd_equivalence.pl - Check boolean expression equivalence using Binary Decision Diagrams
% Author: Claude
% Date: May 15, 2025

% Enable UTF-8 encoding
:- encoding(utf8).

% Import boolean_operators for operator definitions, but not semantic equivalence
:- use_module('../../boolean_operators.pl', [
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
% BDD Node Representation and Operations
% ----------------------

% Define dynamic predicates for BDD management
:- dynamic bdd_node/4.   % bdd_node(ID, Var, ThenID, ElseID)
:- dynamic bdd_cache/4.  % bdd_cache(Op, LeftID, RightID, ResultID)
:- dynamic next_node_id/1.  % next_node_id(ID)
:- dynamic var_order/1.  % var_order(OrderedVars)

% Constants for terminal nodes
:- initialization((
    assert(bdd_node(0, terminal, 0, 0)),  % False terminal
    assert(bdd_node(1, terminal, 1, 1)),  % True terminal
    assert(next_node_id(2))
)).

% Initialize a new BDD with a specific variable ordering
init_bdd(Variables) :-
    % Clear any existing BDD
    retractall(bdd_node(ID, _, _, _)),
    retractall(bdd_cache(_, _, _, _)),
    
    % Reset node ID counter
    retractall(next_node_id(_)),
    assert(next_node_id(2)),
    
    % Set up terminal nodes
    assert(bdd_node(0, terminal, 0, 0)),  % False terminal
    assert(bdd_node(1, terminal, 1, 1)),  % True terminal
    
    % Set variable ordering
    retractall(var_order(_)),
    assert(var_order(Variables)).

% Get a new unique node ID
get_next_node_id(ID) :-
    next_node_id(ID),
    NextID is ID + 1,
    retractall(next_node_id(_)),
    assert(next_node_id(NextID)).

% Make a BDD node (with reduction)
make_node(Var, ThenID, ElseID, NodeID) :-
    % If Then and Else are the same, return that directly
    (ThenID == ElseID ->
        NodeID = ThenID
    ;
        % Check if this node already exists
        (bdd_node(ExistingID, Var, ThenID, ElseID) ->
            NodeID = ExistingID
        ;
            % Create a new node
            get_next_node_id(NewID),
            assert(bdd_node(NewID, Var, ThenID, ElseID)),
            NodeID = NewID
        )
    ).

% ----------------------
% BDD Construction from Boolean Expressions
% ----------------------

% Build a BDD for a boolean expression
build_bdd(Expr, BDD_ID) :-
    % Check if variable ordering is set
    (var_order(Variables) ->
        true
    ;
        % If no ordering set, extract variables and set default ordering
        find_variables(Expr, Vars),
        sort(Vars, SortedVars),
        init_bdd(SortedVars)
    ),
    
    % Build the BDD recursively
    var_order(VarOrder),
    build_bdd_rec(Expr, VarOrder, BDD_ID).

% Recursive BDD construction
build_bdd_rec(Expr, [], BDD_ID) :-
    % Base case: No more variables, evaluate the expression
    evaluate_constant_expr(Expr, Value),
    (Value ->
        BDD_ID = 1  % True terminal
    ;
        BDD_ID = 0  % False terminal
    ).

build_bdd_rec(Expr, [Var|RestVars], BDD_ID) :-
    % Check if expression contains the variable
    (contains_variable(Expr, Var) ->
        % Build cofactors
        substitute(Expr, Var, true, ThenExpr),
        substitute(Expr, Var, false, ElseExpr),
        
        % Build BDDs for cofactors
        build_bdd_rec(ThenExpr, RestVars, ThenID),
        build_bdd_rec(ElseExpr, RestVars, ElseID),
        
        % Create the node
        make_node(Var, ThenID, ElseID, BDD_ID)
    ;
        % Variable not in expression, skip it
        build_bdd_rec(Expr, RestVars, BDD_ID)
    ).

% Check if an expression contains a variable
contains_variable(Expr, Var) :-
    find_variables(Expr, Vars),
    memberchk(Var, Vars).

% Substitute a value for a variable in an expression
substitute(Expr, Var, Value, Result) :-
    % Handle atomic expressions
    atomic(Expr) ->
        (Expr == Var ->
            Result = Value
        ;
            Result = Expr
        )
    ;
    
    % Handle negation
    Expr = ~SubExpr ->
        substitute(SubExpr, Var, Value, SubResult),
        Result = ~SubResult
    ;
    Expr = ¬SubExpr ->  % Unicode version
        substitute(SubExpr, Var, Value, SubResult),
        Result = ~SubResult
    ;
    
    % Handle binary operators
    Expr =.. [Op, Left, Right] ->
        substitute(Left, Var, Value, LeftResult),
        substitute(Right, Var, Value, RightResult),
        Result =.. [Op, LeftResult, RightResult]
    ;
    
    % Default case
    Result = Expr.

% Evaluate an expression with no variables
evaluate_constant_expr(Expr, Value) :-
    % Handle constants
    Expr == true ->
        Value = true
    ;
    Expr == false ->
        Value = false
    ;
    
    % Handle negation
    Expr = ~SubExpr ->
        evaluate_constant_expr(SubExpr, SubValue),
        negate_value(SubValue, Value)
    ;
    Expr = ¬SubExpr ->  % Unicode version
        evaluate_constant_expr(SubExpr, SubValue),
        negate_value(SubValue, Value)
    ;
    
    % Handle conjunction
    (Expr = (Left & Right) ; Expr = (Left ∧ Right)) ->
        evaluate_constant_expr(Left, LeftValue),
        evaluate_constant_expr(Right, RightValue),
        and_values(LeftValue, RightValue, Value)
    ;
    
    % Handle disjunction
    (Expr = (Left v Right) ; Expr = (Left ∨ Right)) ->
        evaluate_constant_expr(Left, LeftValue),
        evaluate_constant_expr(Right, RightValue),
        or_values(LeftValue, RightValue, Value)
    ;
    
    % Handle implication
    (Expr = (Left ==> Right) ; Expr = (Left → Right)) ->
        evaluate_constant_expr(Left, LeftValue),
        evaluate_constant_expr(Right, RightValue),
        implication_values(LeftValue, RightValue, Value)
    ;
    
    % Handle equivalence
    (Expr = (Left <=> Right) ; Expr = (Left ↔ Right)) ->
        evaluate_constant_expr(Left, LeftValue),
        evaluate_constant_expr(Right, RightValue),
        equivalence_values(LeftValue, RightValue, Value)
    ;
    
    % Default case (variables) - should not happen if all variables have been substituted
    throw(error(unevaluated_variable(Expr), 
               context(evaluate_constant_expr/2, 'Found variable when expecting constant'))).

% ----------------------
% BDD Equivalence Checking
% ----------------------

% Main entry point - checks if two boolean expressions are equivalent using BDDs
bdd_equivalent(Expr1, Expr2) :-
    % Find all variables
    find_variables(Expr1, Vars1),
    find_variables(Expr2, Vars2),
    append(Vars1, Vars2, AllVars),
    sort(AllVars, Variables),
    
    % Initialize BDD with the combined variable ordering
    init_bdd(Variables),
    
    % Build BDDs for both expressions
    build_bdd(Expr1, BDD_ID1),
    build_bdd(Expr2, BDD_ID2),
    
    % Two expressions are equivalent if they have the same BDD
    BDD_ID1 == BDD_ID2.

% ----------------------
% BDD Operations
% ----------------------

% Apply a binary operation to two BDDs
apply_op(Op, BDD_ID1, BDD_ID2, Result_ID) :-
    % Check cache first
    (bdd_cache(Op, BDD_ID1, BDD_ID2, CachedResult) ->
        Result_ID = CachedResult
    ;
        % Handle terminal cases
        (BDD_ID1 == 0 ->
            % Node1 is False terminal
            apply_op_false_terminal(Op, BDD_ID2, Result_ID)
        ; BDD_ID1 == 1 ->
            % Node1 is True terminal
            apply_op_true_terminal(Op, BDD_ID2, Result_ID)
        ; BDD_ID2 == 0 ->
            % Node2 is False terminal
            apply_op_terminal_false(Op, BDD_ID1, Result_ID)
        ; BDD_ID2 == 1 ->
            % Node2 is True terminal
            apply_op_terminal_true(Op, BDD_ID1, Result_ID)
        ;
            % Both are non-terminal nodes
            bdd_node(BDD_ID1, Var1, Then1, Else1),
            bdd_node(BDD_ID2, Var2, Then2, Else2),
            
            % Determine which variable comes first in the ordering
            var_order(VarOrder),
            var_precedes(VarOrder, Var1, Var2, FirstVar, SecondVar),
            
            % Apply the operation recursively based on variable ordering
            (FirstVar == Var1 ->
                (SecondVar == Var2 ->
                    % Same variable
                    apply_op(Op, Then1, Then2, ResultThen),
                    apply_op(Op, Else1, Else2, ResultElse),
                    make_node(Var1, ResultThen, ResultElse, Result_ID)
                ;
                    % Var1 comes first
                    apply_op(Op, Then1, BDD_ID2, ResultThen),
                    apply_op(Op, Else1, BDD_ID2, ResultElse),
                    make_node(Var1, ResultThen, ResultElse, Result_ID)
                )
            ;
                % Var2 comes first
                apply_op(Op, BDD_ID1, Then2, ResultThen),
                apply_op(Op, BDD_ID1, Else2, ResultElse),
                make_node(Var2, ResultThen, ResultElse, Result_ID)
            )
        ),
        
        % Cache the result
        assert(bdd_cache(Op, BDD_ID1, BDD_ID2, Result_ID))
    ).

% Terminal node handling for binary operations
apply_op_false_terminal(and, _, 0) :- !.  % false AND anything = false
apply_op_false_terminal(or, BDD_ID, BDD_ID) :- !.  % false OR x = x
apply_op_false_terminal(xor, BDD_ID, BDD_ID) :- !.  % false XOR x = x
apply_op_false_terminal(implies, _, 1) :- !.  % false IMPLIES anything = true
apply_op_false_terminal(equiv, BDD_ID, NegID) :- !, 
    apply_op(not, BDD_ID, NegID).  % false EQUIV x = NOT x

apply_op_true_terminal(and, BDD_ID, BDD_ID) :- !.  % true AND x = x
apply_op_true_terminal(or, _, 1) :- !.  % true OR anything = true
apply_op_true_terminal(xor, BDD_ID, NegID) :- !, 
    apply_op(not, BDD_ID, NegID).  % true XOR x = NOT x
apply_op_true_terminal(implies, BDD_ID, BDD_ID) :- !.  % true IMPLIES x = x
apply_op_true_terminal(equiv, BDD_ID, BDD_ID) :- !.  % true EQUIV x = x

apply_op_terminal_false(and, _, 0) :- !.  % x AND false = false
apply_op_terminal_false(or, BDD_ID, BDD_ID) :- !.  % x OR false = x
apply_op_terminal_false(xor, BDD_ID, BDD_ID) :- !.  % x XOR false = x
apply_op_terminal_false(implies, BDD_ID, NegID) :- !, 
    apply_op(not, BDD_ID, NegID).  % x IMPLIES false = NOT x
apply_op_terminal_false(equiv, BDD_ID, NegID) :- !, 
    apply_op(not, BDD_ID, NegID).  % x EQUIV false = NOT x

apply_op_terminal_true(and, BDD_ID, BDD_ID) :- !.  % x AND true = x
apply_op_terminal_true(or, _, 1) :- !.  % x OR true = true
apply_op_terminal_true(xor, BDD_ID, NegID) :- !, 
    apply_op(not, BDD_ID, NegID).  % x XOR true = NOT x
apply_op_terminal_true(implies, _, 1) :- !.  % x IMPLIES true = true
apply_op_terminal_true(equiv, BDD_ID, BDD_ID) :- !.  % x EQUIV true = x

% Unary NOT operation
apply_op(not, BDD_ID, Result_ID) :-
    % Check cache first
    (bdd_cache(not, BDD_ID, 0, CachedResult) ->
        Result_ID = CachedResult
    ;
        % Handle terminal cases
        (BDD_ID == 0 ->
            Result_ID = 1  % NOT false = true
        ; BDD_ID == 1 ->
            Result_ID = 0  % NOT true = false
        ;
            % Non-terminal node
            bdd_node(BDD_ID, Var, Then, Else),
            
            % Apply NOT to both branches
            apply_op(not, Then, NotThen),
            apply_op(not, Else, NotElse),
            
            % Create the new node
            make_node(Var, NotThen, NotElse, Result_ID)
        ),
        
        % Cache the result
        assert(bdd_cache(not, BDD_ID, 0, Result_ID))
    ).

% Determine which variable precedes the other in the ordering
var_precedes(VarOrder, Var1, Var2, FirstVar, SecondVar) :-
    % Handle terminal node cases
    Var1 == terminal ->
        FirstVar = Var2, SecondVar = Var1, !
    ;
    Var2 == terminal ->
        FirstVar = Var1, SecondVar = Var2, !
    ;
    
    % Both are variables, check the ordering
    nth0(Idx1, VarOrder, Var1),
    nth0(Idx2, VarOrder, Var2),
    (Idx1 =< Idx2 ->
        FirstVar = Var1, SecondVar = Var2
    ;
        FirstVar = Var2, SecondVar = Var1
    ).

% ----------------------
% BDD Visualization
% ----------------------

% Display a BDD in text format
display_bdd(BDD_ID) :-
    format('Binary Decision Diagram (ID: ~w):~n', [BDD_ID]),
    display_bdd_node(BDD_ID, 0).

% Display a node and its children with indentation
display_bdd_node(0, Indent) :-
    indent(Indent),
    writeln('0 (false terminal)').
display_bdd_node(1, Indent) :-
    indent(Indent),
    writeln('1 (true terminal)').
display_bdd_node(BDD_ID, Indent) :-
    bdd_node(BDD_ID, Var, Then, Else),
    indent(Indent),
    format('Node ~w: Variable ~w~n', [BDD_ID, Var]),
    NextIndent is Indent + 2,
    indent(NextIndent),
    format('Then (~w = true) -> ', [Var]),
    display_bdd_node(Then, NextIndent + 2),
    indent(NextIndent),
    format('Else (~w = false) -> ', [Var]),
    display_bdd_node(Else, NextIndent + 2).

% Helper for indentation
indent(N) :-
    N > 0,
    write(' '),
    N1 is N - 1,
    indent(N1).
indent(0).

% Create a dot format representation for Graphviz visualization
bdd_to_dot(BDD_ID, Filename) :-
    open(Filename, write, Stream),
    write(Stream, 'digraph BDD {\n'),
    write(Stream, '  // Terminal nodes\n'),
    write(Stream, '  0 [shape=box, label="0", style=filled, fillcolor=lightgray];\n'),
    write(Stream, '  1 [shape=box, label="1", style=filled, fillcolor=lightgray];\n'),
    write(Stream, '\n  // Variable nodes\n'),
    
    % Collect all nodes
    findall(node(ID, Var, Then, Else), 
            (bdd_node(ID, Var, Then, Else), ID > 1),  % Skip terminals
            Nodes),
    
    % Write node definitions
    maplist(write_node_def(Stream), Nodes),
    
    write(Stream, '\n  // Edges\n'),
    
    % Write edges
    maplist(write_node_edges(Stream), Nodes),
    
    write(Stream, '}\n'),
    close(Stream).

% Write node definition to dot file
write_node_def(Stream, node(ID, Var, _, _)) :-
    format(Stream, '  ~w [label="~w"];\n', [ID, Var]).

% Write node edges to dot file
write_node_edges(Stream, node(ID, _, Then, Else)) :-
    format(Stream, '  ~w -> ~w [style=solid, label="1"];\n', [ID, Then]),
    format(Stream, '  ~w -> ~w [style=dashed, label="0"];\n', [ID, Else]).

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

% Logic operations on truth values
negate_value(true, false).
negate_value(false, true).

and_values(true, true, true).
and_values(_, _, false).

or_values(false, false, false).
or_values(_, _, true).

implication_values(true, false, false).
implication_values(_, _, true).

equivalence_values(X, X, true).
equivalence_values(_, _, false).

% ----------------------
% Variable Ordering Heuristics
% ----------------------

% Generate a variable ordering using a simple heuristic 
% (variables that appear more frequently come first)
generate_variable_ordering(Expr, Ordering) :-
    % Find all variables
    find_variables(Expr, AllVars),
    
    % Count occurrences of each variable
    count_variable_occurrences(Expr, AllVars, Counts),
    
    % Sort variables by frequency (descending)
    keysort(Counts, SortedCounts),
    reverse(SortedCounts, ReversedCounts),
    
    % Extract variables in order
    pairs_values(ReversedCounts, Ordering).

% Count occurrences of variables in an expression
count_variable_occurrences(Expr, Variables, Counts) :-
    maplist(count_variable(Expr), Variables, Counts).

% Count occurrences of a variable in an expression
count_variable(Expr, Var, Count-Var) :-
    count_variable_recursive(Expr, Var, 0, Count).

count_variable_recursive(Expr, Var, Acc, Count) :-
    % Handle atomic expressions
    atomic(Expr) ->
        (Expr == Var ->
            Count is Acc + 1
        ;
            Count = Acc
        )
    ;
    
    % Handle negation
    Expr = ~SubExpr ->
        count_variable_recursive(SubExpr, Var, Acc, Count)
    ;
    Expr = ¬SubExpr ->  % Unicode version
        count_variable_recursive(SubExpr, Var, Acc, Count)
    ;
    
    % Handle binary operators
    Expr =.. [_, Left, Right] ->
        count_variable_recursive(Left, Var, Acc, LeftCount),
        count_variable_recursive(Right, Var, LeftCount, Count)
    ;
    
    % Default case
    Count = Acc.

% ----------------------
% Performance Measurement
% ----------------------

% Measure time to check equivalence
benchmark_bdd_equivalence(Expr1, Expr2) :-
    % Measure time
    get_time(Start),
    
    % Run the check
    (catch(
        bdd_equivalent(Expr1, Expr2),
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
    
    % Calculate BDD statistics
    next_node_id(NodeCount),
    ActualNodeCount is NodeCount - 2,  % Subtract terminal nodes
    
    % Print results
    format('Benchmark results:~n'),
    format('  Expression 1: ~w~n', [Expr1]),
    format('  Expression 2: ~w~n', [Expr2]),
    format('  Result: ~w~n', [Result]),
    format('  BDD nodes created: ~w~n', [ActualNodeCount]),
    format('  Time: ~3f ms~n', [ElapsedMs]).

% ----------------------
% Test Cases
% ----------------------

% Test the BDD equivalence checker
run_tests :-
    writeln('=== Testing BDD Equivalence Checker ==='),
    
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
        bdd_equivalent(Expr1, Expr2),
        Error,
        (format('Error: ~w~n', [Error]), fail)
    ) ->
        writeln('✓ Equivalent')
    ;
        writeln('✗ Not equivalent')
    ).

% Run tests when loaded
:- initialization(run_tests).