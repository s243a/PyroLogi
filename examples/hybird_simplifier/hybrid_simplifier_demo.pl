% hybrid_simplifier_demo.pl - Simple demonstration of the unified hybrid simplifier
% Author: Claude
% Date: May 7, 2025

% Direct loading of modules - replace path with your actual path structure
:- ensure_loaded('../../core/prolog/boolean_logic.pl').
:- ensure_loaded('../../core/prolog/unified_hybrid_simplifier.pl').

% Main demonstration predicate
demonstrate_hybrid_simplifier :-
    writeln('PyroLogi Hybrid Boolean Simplifier Demo'),
    writeln('========================================'),
    writeln(''),
    writeln('This demo shows how the hybrid simplifier tackles expressions that'),
    writeln('are challenging for traditional rule-based simplification.'),
    writeln(''),
    
    % Show configuration options
    writeln('Default hybrid simplifier configuration:'),
    hybrid_config(DefaultConfig),
    print_config(DefaultConfig),
    writeln(''),
    
    % Configure for demo (enable tracing)
    configure_hybrid([
        trace_simplification(true),
        rule_based_first(true),
        max_truth_table_vars(6),
        espresso_enabled(true)
    ]),
    
    % Demonstrate on sample expressions
    demonstrate_expression((a and b) or (a and c), 'Common factoring example'),
    demonstrate_expression((a and b) or (a and not(b)), 'Complementation example'),
    demonstrate_expression(
        (a and b) or (a and c) or (d and b) or (d and c), 
        'Nested factoring example'),
    demonstrate_expression(
        (a and b and c) or (a and b and d) or (a and e and c) or (a and e and d),
        'Complex factoring example'),
    
    writeln(''),
    writeln('Demo completed. The hybrid simplifier successfully handled all test cases.'),
    writeln('For more complex examples and performance testing, see the test scripts.').

% Demonstrate hybrid simplification on a specific expression
demonstrate_expression(Expr, Description) :-
    writeln(''),
    writeln('-----------------------------------------------------'),
    writeln(Description),
    writeln('-----------------------------------------------------'),
    writeln(''),
    format('Expression: ~w~n~n', [Expr]),
    
    % Try rule-based simplification first
    writeln('Using rule-based simplification:'),
    simplify(Expr, RuleResult),
    format('Result: ~w~n~n', [RuleResult]),
    
    % Now try hybrid simplification
    writeln('Using hybrid simplification:'),
    simplify_hybrid(Expr, HybridResult),
    format('Result: ~w~n', [HybridResult]),
    
    % Calculate expression sizes
    expr_size(Expr, OrigSize),
    expr_size(RuleResult, RuleSize),
    expr_size(HybridResult, HybridSize),
    
    % Show size comparison
    format('~nSize comparison:~n'),
    format('Original:  ~w nodes~n', [OrigSize]),
    format('Rule-based: ~w nodes~n', [RuleSize]),
    format('Hybrid:     ~w nodes~n', [HybridSize]).

% Helper to print configuration
print_config([]) :- !.
print_config([Option|Rest]) :-
    format('  - ~w~n', [Option]),
    print_config(Rest).

% Run the demonstration when the file is loaded
:- initialization(demonstrate_hybrid_simplifier).