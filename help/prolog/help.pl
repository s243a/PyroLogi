% help.pl - Help system for PyroLogi
% Provides documentation and assistance for using the PyroLogi system
% Designer: John Creighton (s243a)
% Author: Claude 3.7 Sonnet
% Date: May 6, 2025

% Set encoding to UTF-8
:- encoding(utf8).

% ----------------------
% Help System Utilities
% ----------------------

% Print a header with consistent formatting
print_header(Title) :-
    writeln(''),
    writeln('═════════════════════════════════════════'),
    format('  ~w~n', [Title]),
    writeln('═════════════════════════════════════════'),
    writeln('').

% Print a list of topics
print_topics([]) :- !.
print_topics([Topic|Rest]) :-
    format('  - ~w~n', [Topic]),
    print_topics(Rest).

% Define help topics for searching
:- dynamic help_topic/2.
help_topic(boolean_logic, 'Boolean logic simplification rules laws algebraic').
help_topic(hybrid_boolean_simplifier, 'Hybrid simplification Espresso truth table complex factoring').
help_topic(espresso_prolog, 'Espresso algorithm logic minimization cube cover').
help_topic(knowledge_rep, 'Knowledge representation taxonomy hierarchy is-a typically exceptions').
help_topic(symbolic_logic, 'Python interface symbolic variables expressions operations').
help_topic(contextual_relations, 'Context contextual relationships domains constraints').
help_topic(predicates, 'Main predicates functions operations procedures').
help_topic(examples, 'Examples usage demonstrations how-to tutorials').
help_topic(tests, 'Tests testing verification benchmarks evaluation').
help_topic(modules, 'Modules components parts structure organization').

% ----------------------
% Help System Core
% ----------------------

% Main help predicate with no arguments shows general help
pyrologi_help :-
    print_header('PyroLogi Symbolic Logic System'),
    writeln('A powerful symbolic logic system with knowledge representation capabilities.'),
    writeln(''),
    writeln('Available help topics:'),
    writeln('  help.                    - Show this general help'),
    writeln('  help(modules).           - List all available modules'),
    writeln('  help(module_name).       - Show help for a specific module'),
    writeln('  help(predicates).        - List main predicates'),
    writeln('  help(examples).          - Show usage examples'),
    writeln('  help(tests).             - Show available tests'),
    writeln('  help(search(keyword)).   - Search help topics'),
    writeln('pyrologi_help/0,1 take the same topics.'),
    writeln(''),
    writeln('Getting started:'),
    writeln('  1. [init] loads the core; load other modules with ensure_loaded(core(module_name)).'),
    writeln('  2. Try simplify((a & b) v (a & ~b), Result).'),
    writeln('     Operators: ~ not, & and, v or, ==> implies, <=> iff.'),
    writeln('  3. Run tests using [tests(test_name)].'),
    writeln(''),
    writeln('help(Topic) for any other topic goes to SWI-Prolog\'s help, for example'),
    writeln('help(append/3). For SWI-Prolog\'s own page on a topic PyroLogi also uses,'),
    writeln('call prolog_help:help(Topic).'),
    writeln('For more information, visit: https://github.com/s243a/PyroLogi').

% Help with modules argument lists all modules
pyrologi_help(modules) :-
    print_header('Available Modules'),
    writeln('Core modules:'),
    writeln('  boolean_logic           - Core Boolean simplification'),
    writeln('  hybrid_boolean_simplifier - Advanced hybrid simplification'),
    writeln('  espresso_prolog         - Espresso algorithm implementation'),
    writeln('  knowledge_rep           - Knowledge representation system'),
    writeln('  symbolic_logic          - Python interface for symbolic manipulation'),
    writeln('  contextual_relations    - Context-based reasoning'),
    writeln('  integration             - Integration between components'),
    writeln(''),
    writeln('Utility modules:'),
    writeln('  util                    - General utility predicates'),
    writeln('  maybe                   - Maybe type for uncertainty handling'),
    writeln('  boolean_logic_logging   - Logging utilities for debugging'),
    writeln(''),
    writeln('Additional modules:'),
    writeln('  microtheory             - Microtheory implementation'),
    writeln(''),
    writeln('Use help(module_name) for more information on a specific module.').

% Help for specific modules
pyrologi_help(boolean_logic) :-
    print_header('Boolean Logic Module'),
    writeln('Core module for Boolean expression representation and simplification.'),
    writeln(''),
    writeln('Main predicates:'),
    writeln('  simplify/2              - Simplify Boolean expressions using rule-based approach'),
    writeln(''),
    writeln('From python_bridge.pl (init loads multi_subst/3 and process/3):'),
    writeln('  multi_subst/3           - Substitute variables, without simplifying'),
    writeln('  process/3               - Substitute variables and simplify'),
    writeln('  python_bridge:subst/4   - Substitute one variable'),
    writeln(''),
    writeln('Example usage:'),
    writeln('  simplify((a & b) v (a & ~b), Result).            % Result = a'),
    writeln('  multi_subst(a & b, [a=true, b=false], Result).   % Result = true&false'),
    writeln('  process(a & b, [a=true, b=false], Result).       % Result = false'),
    writeln(''),
    writeln('See also: help(hybrid_boolean_simplifier), help(espresso_prolog).').

pyrologi_help(hybrid_boolean_simplifier) :-
    print_header('Hybrid Boolean Simplifier'),
    writeln('Advanced Boolean expression simplification system combining multiple approaches.'),
    writeln(''),
    writeln('Main predicates:'),
    writeln('  simplify_hybrid/2       - Simplify expressions using the best approach'),
    writeln('  configure_hybrid/1      - Configure the hybrid system (options not given keep defaults)'),
    writeln('  set_espresso_c_bridge/1 - Set path to C bridge script'),
    writeln(''),
    writeln('Example usage:'),
    writeln('  simplify_hybrid((a & b) v (a & ~b), Result).     % Result = a'),
    writeln('  configure_hybrid([rule_based_first(false)]).     % go straight to Espresso'),
    writeln(''),
    writeln('See also: help(boolean_logic), help(espresso_prolog).').

pyrologi_help(espresso_prolog) :-
    print_header('Espresso Algorithm (Prolog)'),
    writeln('Prolog implementation of the Espresso logic minimization algorithm.'),
    writeln(''),
    writeln('Main predicates:'),
    writeln('  minimize/2              - Minimize to a sum of products (OR of ANDs)'),
    writeln('  set_espresso_implementation/1 - prolog (default) or c_bridge'),
    writeln('  trace_espresso/1        - Enable/disable tracing'),
    writeln(''),
    writeln('The prolog implementation is in espresso_cubes.pl (expand,'),
    writeln('irredundant, reduce and last gasp on cube covers).'),
    writeln(''),
    writeln('Example usage:'),
    writeln('  minimize((a & b) v (a & ~b), Result).    % Result = a'),
    writeln('  trace_espresso(true).'),
    writeln(''),
    writeln('See also: help(hybrid_boolean_simplifier).').

pyrologi_help(knowledge_rep) :-
    print_header('Knowledge Representation'),
    writeln('System for representing and reasoning about knowledge.'),
    writeln(''),
    writeln('Main predicates:'),
    writeln('  is_a/2                  - Taxonomic relationship'),
    writeln('  assert_is_a/2           - Assert taxonomic relationship'),
    writeln('  assert_typically/1      - Assert typical case'),
    writeln('  assert_exception/1      - Assert exception to typical case'),
    writeln('  typically/1             - Check if something is typically true'),
    writeln(''),
    writeln('Example usage:'),
    writeln('  assert_is_a(eagle, bird).'),
    writeln('  assert_typically(can_fly(bird)).'),
    writeln('  assert_exception(can_fly(penguin)).'),
    writeln('  typically_can_fly(eagle).'),
    writeln(''),
    writeln('See also: help(contextual_relations).').

pyrologi_help(symbolic_logic) :-
    print_header('Symbolic Logic (Python Interface)'),
    writeln('Python interface for symbolic logic manipulation.'),
    writeln(''),
    writeln('Main classes:'),
    writeln('  V(name)                 - Variable'),
    writeln('  Not(expr)               - Negation'),
    writeln('  And(left, right)        - Conjunction'),
    writeln('  Or(left, right)         - Disjunction'),
    writeln('  Impl(left, right)       - Implication'),
    writeln('  Equiv(left, right)      - Equivalence'),
    writeln(''),
    writeln('Main functions:'),
    writeln('  simplify(expr)          - Simplify expression'),
    writeln('  substitute(expr, var_dict) - Substitute variables'),
    writeln('  process(expr, var_dict) - Substitute and simplify'),
    writeln(''),
    writeln('Example usage in Python:'),
    writeln('  a = V("a")'),
    writeln('  b = V("b")'),
    writeln('  expr = (a & b) | (a & ~b)'),
    writeln('  result = simplify(expr)'),
    writeln(''),
    writeln('See also: help(boolean_logic), help(hybrid_boolean_simplifier).').

pyrologi_help(contextual_relations) :-
    print_header('Contextual Relations'),
    writeln('System for reasoning with contexts and contextual relationships.'),
    writeln(''),
    writeln('Main predicates:'),
    writeln('  in_context/2            - Check if entity is in context'),
    writeln('  assert_in_context/2     - Assert entity in context'),
    writeln('  contextual_is_a/3       - is_a/2 where both sides share a context'),
    writeln(''),
    writeln('Example usage:'),
    writeln('  assert_is_a(eagle, bird).'),
    writeln('  assert_in_context(eagle, air), assert_in_context(bird, air).'),
    writeln('  in_context(eagle, air).'),
    writeln('  contextual_is_a(eagle, bird, air).'),
    writeln(''),
    writeln('See also: help(knowledge_rep).').

% Help for special topics
pyrologi_help(predicates) :-
    print_header('Main Predicates'),
    writeln('Core functionality predicates:'),
    writeln('  simplify/2              - Rule-based simplification'),
    writeln('  simplify_hybrid/2       - Hybrid simplification approach'),
    writeln('  minimize/2              - Espresso algorithm simplification'),
    writeln(''),
    writeln('Knowledge representation:'),
    writeln('  is_a/2                  - Taxonomic relationship checking'),
    writeln('  typically/1             - Default reasoning with exceptions'),
    writeln('  in_context/2            - Contextual reasoning'),
    writeln(''),
    writeln('Operators:'),
    writeln('  &                       - Logical conjunction'),
    writeln('  v                       - Logical disjunction'),
    writeln('  ~                       - Logical negation'),
    writeln('  ==>                     - Logical implication'),
    writeln('  <=>                     - Logical equivalence'),
    writeln(''),
    writeln('Other key predicates:'),
    writeln('  multi_subst/3           - Multiple variable substitution'),
    writeln('  process/3               - Substitution and simplification'),
    writeln(''),
    writeln('For predicate details, use help(module_name).').

pyrologi_help(examples) :-
    print_header('Usage Examples'),
    writeln('Basic simplification:'),
    writeln('  ?- simplify((a & b) v (a & ~b), Result).'),
    writeln('  Result = a.'),
    writeln(''),
    writeln('Hybrid simplification:'),
    writeln('  ?- simplify_hybrid((a & b & c) v (a & b & ~c), Result).'),
    writeln('  Result = a&b.'),
    writeln(''),
    writeln('Variable substitution (process/3 also simplifies):'),
    writeln('  ?- multi_subst(a & b, [a=true, b=false], Result).'),
    writeln('  Result = true&false.'),
    writeln('  ?- process(a & b, [a=true, b=false], Result).'),
    writeln('  Result = false.'),
    writeln(''),
    writeln('Knowledge representation:'),
    writeln('  ?- assert_is_a(eagle, bird), assert_typically(can_fly(bird)).'),
    writeln('  ?- typically_can_fly(eagle).'),
    writeln('  true.'),
    writeln(''),
    writeln('For more examples, see the examples directory.').

pyrologi_help(tests) :-
    print_header('Test Suite'),
    writeln('plunit test files (run with run_tests):'),
    writeln('  test_maybe, test_quantifiers, test_knowledge_inference,'),
    writeln('  test_espresso_prolog, test_quickstart and others in tests/prolog'),
    writeln(''),
    writeln('Running tests:'),
    writeln('  ?- [tests(test_maybe)], run_tests.'),
    writeln('  ?- [tests(test_knowledge_rep)].       % runs its checks on load'),
    writeln(''),
    writeln('Python tests: python -m pytest tests (needs pyswip).'),
    writeln('Known gaps are listed in tests/KNOWN_FAILURES.md.').

% Help search functionality
pyrologi_help(search(Keyword)) :-
    atom(Keyword), !,
    format(atom(Title), 'Search Results for: ~w', [Keyword]),
    print_header(Title),
    downcase_atom(Keyword, Key),
    findall(Topic,
            ( help_topic(Topic, Content),
              downcase_atom(Content, Text),
              sub_atom(Text, _, _, _, Key) ),
            Topics),
    (Topics = [] ->
        format('No help topics found for "~w".~n', [Keyword])
    ;
        writeln('Found in the following topics:'),
        print_topics(Topics),
        writeln(''),
        writeln('Use help(topic) to view full help for a topic.')
    ).

% Fall back for unknown help topics
pyrologi_help(Topic) :-
    \+ pyrologi_help_page(Topic),
    \+ ( nonvar(Topic), Topic = search(K), atom(K) ),
    print_header('Unknown Help Topic'),
    format('Sorry, no help available for "~w".~n', [Topic]),
    writeln(''),
    writeln('Try one of these:'),
    writeln('  help.                   - General help'),
    writeln('  help(modules).          - List all modules'),
    writeln('  help(search(keyword)).  - Search help topics').

% ----------------------
% Initialization
% ----------------------

% ----------------------
% help/0 and help/1
% ----------------------
%
% SWI-Prolog autoloads its own help/0 and help/1 (library(help)). Defining
% them here, in user, makes `help.` show PyroLogi's help. help(Topic) shows
% PyroLogi's page when Topic is one of its topics and passes any other topic
% on to SWI-Prolog's help, so help(append/3) still works.
%
% If help/0 or help/1 was already used before this file is loaded, SWI-Prolog
% has imported its own version and keeps it; pyrologi_help/0,1 always work.

:- use_module(library(help), []).   % load prolog_help without importing

help :-
    once(pyrologi_help).

help(Topic) :-
    pyrologi_help_topic(Topic, PyroTopic), !,
    once(pyrologi_help(PyroTopic)).
help(Topic) :-
    prolog_help:help(Topic).

% pyrologi_help_topic(+Topic, -PyroLogiTopic)
% Topics PyroLogi answers itself, with a few short names.
pyrologi_help_topic(Topic, _) :-
    var(Topic), !, fail.
pyrologi_help_topic(search(Keyword), search(Keyword)) :- !.
pyrologi_help_topic(Topic, PyroTopic) :-
    pyrologi_help_alias(Topic, PyroTopic), !.
pyrologi_help_topic(Topic, Topic) :-
    pyrologi_help_page(Topic).

pyrologi_help_alias(hybrid_simplifier, hybrid_boolean_simplifier).
pyrologi_help_alias(hybrid, hybrid_boolean_simplifier).
pyrologi_help_alias(espresso, espresso_prolog).
pyrologi_help_alias(pyrologi, modules).

pyrologi_help_page(modules).
pyrologi_help_page(boolean_logic).
pyrologi_help_page(hybrid_boolean_simplifier).
pyrologi_help_page(espresso_prolog).
pyrologi_help_page(knowledge_rep).
pyrologi_help_page(symbolic_logic).
pyrologi_help_page(contextual_relations).
pyrologi_help_page(predicates).
pyrologi_help_page(examples).
pyrologi_help_page(tests).

% Add help info when loading
:- format('PyroLogi Help System loaded. Type "help." for assistance.~n', []).