% factoring.pl - Advanced Boolean expression factoring module
% Author: Claude
% Date: April 28, 2025

% Operator definitions for readable syntax (same as boolean_logic.pl)
:- op(900, fy, not).    % Negation (highest precedence)
:- op(800, xfy, and).   % Conjunction 
:- op(700, xfy, or).    % Disjunction
:- op(600, xfy, impl).  % Implication
:- op(500, xfy, equiv). % Equivalence (lowest precedence)

% ----------------------
% Main Factoring Interface
% ----------------------

% Factor a Boolean expression using the specified metric
% factor(Expression, Result, Metric)
% Metrics: length, combinatorial, entropy
factor(Expr, Result, Metric) :-
    collect_variables(Expr, Vars),
    (Vars = [] -> 
        % No variables to factor
        Result = Expr
    ;
        % Generate truth table and factor based on metric
        generate_truth_table(Expr, Vars, Table),
        factor_from_table(Table, Vars, Result, Metric)
    ).

% Default to entropy-based factoring if no metric specified
factor(Expr, Result) :-
    factor(Expr, Result, entropy).

% ----------------------
% Variable Collection
% ----------------------

% Collect all unique variables in an expression
collect_variables(Expr, Vars) :-
    collect_variables_acc(Expr, [], VarsList),
    sort(VarsList, Vars).  % Remove duplicates

% Base case: single variable
collect_variables_acc(Var, Acc, [Var|Acc]) :-
    atomic(Var), 
    Var \= true, 
    Var \= false, !.

% Base case: constants
collect_variables_acc(Const, Acc, Acc) :-
    (Const == true; Const == false), !.

% Recursive case: NOT
collect_variables_acc(not X, Acc, Vars) :- !,
    collect_variables_acc(X, Acc, Vars).

% Recursive case: AND
collect_variables_acc(X and Y, Acc, Vars) :- !,
    collect_variables_acc(X, Acc, AccX),
    collect_variables_acc(Y, AccX, Vars).

% Recursive case: OR
collect_variables_acc(X or Y, Acc, Vars) :- !,
    collect_variables_acc(X, Acc, AccX),
    collect_variables_acc(Y, AccX, Vars).

% Recursive case: IMPL
collect_variables_acc(X impl Y, Acc, Vars) :- !,
    collect_variables_acc(X, Acc, AccX),
    collect_variables_acc(Y, AccX, Vars).

% Recursive case: EQUIV
collect_variables_acc(X equiv Y, Acc, Vars) :- !,
    collect_variables_acc(X, Acc, AccX),
    collect_variables_acc(Y, AccX, Vars).

% ----------------------
% Truth Table Generation
% ----------------------

% Generate a truth table for an expression with given variables
% Truth table format: list of Assignments-Result pairs
% where Assignments is a list of Var=Value pairs
generate_truth_table(Expr, Vars, Table) :-
    findall(
        Assignments-Result,
        (
            generate_assignment(Vars, Assignments),
            evaluate_with_assignment(Expr, Assignments, Result)
        ),
        Table
    ).

% Generate all possible variable assignments
generate_assignment([], []).
generate_assignment([Var|Vars], [Var=Value|Rest]) :-
    member(Value, [true, false]),
    generate_assignment(Vars, Rest).

% Evaluate an expression with a given variable assignment
evaluate_with_assignment(Expr, Assignments, Result) :-
    % Substitute all variables with their values
    multi_subst(Expr, Assignments, SubstExpr),
    % Evaluate the resulting expression
    evaluate_boolean(SubstExpr, Result).

% Evaluate a Boolean expression with constants
evaluate_boolean(true, true) :- !.
evaluate_boolean(false, false) :- !.

evaluate_boolean(not X, Result) :- !,
    evaluate_boolean(X, XResult),
    negate_bool(XResult, Result).

evaluate_boolean(X and Y, Result) :- !,
    evaluate_boolean(X, XResult),
    evaluate_boolean(Y, YResult),
    and_bool(XResult, YResult, Result).

evaluate_boolean(X or Y, Result) :- !,
    evaluate_boolean(X, XResult),
    evaluate_boolean(Y, YResult),
    or_bool(XResult, YResult, Result).

evaluate_boolean(X impl Y, Result) :- !,
    evaluate_boolean(X, XResult),
    evaluate_boolean(Y, YResult),
    impl_bool(XResult, YResult, Result).

evaluate_boolean(X equiv Y, Result) :- !,
    evaluate_boolean(X, XResult),
    evaluate_boolean(Y, YResult),
    equiv_bool(XResult, YResult, Result).

% Basic Boolean operations
negate_bool(true, false).
negate_bool(false, true).

and_bool(true, true, true).
and_bool(_, _, false).

or_bool(false, false, false).
or_bool(_, _, true).

impl_bool(true, false, false).
impl_bool(_, _, true).

equiv_bool(X, X, true).
equiv_bool(_, _, false).

% ----------------------
% Factoring Algorithms
% ----------------------

% Main factoring dispatch based on metric
factor_from_table(Table, Vars, Result, Metric) :-
    % Filter to keep only true outputs
    filter_true_outputs(Table, TrueTable),
    (TrueTable = [] -> 
        % Expression is always false
        Result = false
    ; 
        length(Table, TableSize),
        length(TrueTable, TrueSize),
        (TrueSize =:= TableSize -> 
            % Expression is always true
            Result = true
        ;
            % Determine next variable to factor on based on metric
            select_best_variable(Vars, Table, Metric, BestVar),
            % Factor using Shannon expansion with the best variable
            shannon_factor(Table, Vars, BestVar, Result)
        )
    ).

% Filter truth table to keep only rows with true output
filter_true_outputs(Table, TrueTable) :-
    include(has_true_output, Table, TrueTable).

has_true_output(_-true).

% ----------------------
% Variable Selection Metrics
% ----------------------

% Select the best variable for factoring based on the chosen metric
select_best_variable(Vars, Table, Metric, BestVar) :-
    % Score each variable according to the metric
    maplist(score_variable(Table, Metric), Vars, ScoredVars),
    % Find the variable with the best score
    keysort(ScoredVars, [Score-BestVar|_]),
    % For some metrics, we want the lowest score; for others, highest
    (Metric = entropy -> true ; reverse(ScoredVars, [Score-BestVar|_])).

% Score a variable based on the specified metric
score_variable(Table, Metric, Var, Score-Var) :-
    % Partition table based on variable value
    partition_by_variable(Table, Var, TrueTable, FalseTable),
    % Calculate score based on chosen metric
    calculate_score(Metric, TrueTable, FalseTable, Table, Score).

% Partition truth table by variable value
partition_by_variable(Table, Var, TrueTable, FalseTable) :-
    include(variable_is_true(Var), Table, TrueTable),
    include(variable_is_false(Var), Table, FalseTable).

variable_is_true(Var, Assignments-_) :-
    member(Var=true, Assignments).

variable_is_false(Var, Assignments-_) :-
    member(Var=false, Assignments).

% ----------------------
% Scoring Metrics
% ----------------------

% 1. Length-based metric: Minimize the sum of resulting expression lengths
calculate_score(length, TrueTable, FalseTable, _, Score) :-
    estimate_expression_size(TrueTable, TrueSize),
    estimate_expression_size(FalseTable, FalseSize),
    Score is TrueSize + FalseSize.

% 2. Combinatorial-based metric: Balance the number of terms
calculate_score(combinatorial, TrueTable, FalseTable, _, Score) :-
    length(TrueTable, TrueSize),
    length(FalseTable, FalseSize),
    Score is abs(TrueSize - FalseSize).

% 3. Entropy-based metric: Maximize information gain
calculate_score(entropy, TrueTable, FalseTable, FullTable, Score) :-
    % Calculate entropy of current table
    calculate_entropy(FullTable, FullEntropy),
    
    % Calculate entropy of true and false partitions
    length(FullTable, FullSize),
    length(TrueTable, TrueSize),
    length(FalseTable, FalseSize),
    
    calculate_entropy(TrueTable, TrueEntropy),
    calculate_entropy(FalseTable, FalseEntropy),
    
    % Weighted entropy of partitions
    TrueWeight is TrueSize / FullSize,
    FalseWeight is FalseSize / FullSize,
    WeightedEntropy is (TrueWeight * TrueEntropy) + (FalseWeight * FalseEntropy),
    
    % Information gain (higher is better)
    Score is FullEntropy - WeightedEntropy.

% Calculate entropy of a truth table partition
calculate_entropy(Table, Entropy) :-
    length(Table, Total),
    (Total =:= 0 -> 
        Entropy = 0
    ;
        % Count true outputs
        include(has_true_output, Table, TrueOutputs),
        length(TrueOutputs, TrueCount),
        
        % Calculate probabilities
        PTrueOutput is TrueCount / Total,
        PFalseOutput is 1 - PTrueOutput,
        
        % Calculate entropy: -p₁log₂(p₁) - p₂log₂(p₂)
        calculate_term_entropy(PTrueOutput, ETrueOutput),
        calculate_term_entropy(PFalseOutput, EFalseOutput),
        Entropy is ETrueOutput + EFalseOutput
    ).

% Calculate -p*log₂(p) with handling for p=0
calculate_term_entropy(0, 0) :- !.
calculate_term_entropy(1, 0) :- !.
calculate_term_entropy(P, E) :-
    E is -P * log(P) / log(2).

% Estimate expression size from truth table
% Simple heuristic: count number of true outputs
estimate_expression_size(Table, Size) :-
    include(has_true_output, Table, TrueOutputs),
    length(TrueOutputs, TrueCount),
    (TrueCount =:= 0 -> 
        Size = 1  % Constant false
    ; 
        % Rough estimate based on DNF size
        Size is max(1, TrueCount * 2)
    ).

% ----------------------
% Shannon Decomposition
% ----------------------

% Factor using Shannon expansion: f = (x ∧ f|x=1) ∨ (¬x ∧ f|x=0)
shannon_factor(Table, Vars, Var, Result) :-
    % Remove the chosen variable from the list
    select(Var, Vars, RemainingVars),
    
    % Partition the table based on the variable
    partition_by_variable(Table, Var, TrueTable, FalseTable),
    
    % Recursively factor each partition
    simplify_table_partition(TrueTable, RemainingVars, TrueExpr, entropy),
    simplify_table_partition(FalseTable, RemainingVars, FalseExpr, entropy),
    
    % Optimize the resulting expression
    optimize_factored_expr(Var, TrueExpr, FalseExpr, Result).

% Simplify a table partition
simplify_table_partition(Table, Vars, Result, Metric) :-
    (Table = [] -> 
        % Empty table means constant false
        Result = false
    ;
        % Check if all outputs are true
        \+ (member(Assignments-Output, Table), Output \= true),
        !,
        % All true means constant true
        Result = true
    ;
        % More complex case: recursive factoring
        factor_from_table(Table, Vars, Result, Metric)
    ).

% Optimize the Shannon expansion result
optimize_factored_expr(Var, TrueExpr, FalseExpr, Result) :-
    % Case: one branch is empty
    (TrueExpr == false -> 
        % f = ¬x ∧ f|x=0
        Result = not Var and FalseExpr
    ; FalseExpr == false ->
        % f = x ∧ f|x=1
        Result = Var and TrueExpr
    ; TrueExpr == true, FalseExpr == true ->
        % Both branches are true
        Result = true
    ; TrueExpr == true ->
        % f = x ∨ (¬x ∧ f|x=0) = x ∨ f|x=0
        Result = Var or FalseExpr
    ; FalseExpr == true ->
        % f = (x ∧ f|x=1) ∨ ¬x = ¬x ∨ f|x=1
        Result = not Var or TrueExpr
    ; TrueExpr == FalseExpr ->
        % Same expression in both branches
        Result = TrueExpr
    ;
        % Standard Shannon expansion
        Result = (Var and TrueExpr) or (not Var and FalseExpr)
    ).

% ----------------------
% Integration with Main System
% ----------------------

% Interface to boolean_logic.pl
% factor_simplify(Expr, Result)
% Simplify using optimal factoring approach
factor_simplify(Expr, Result) :-
    % First apply standard simplification
    simplify(Expr, Simplified),
    % Then factor the simplified expression
    factor(Simplified, Result, entropy).