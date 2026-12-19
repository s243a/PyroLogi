# Hybrid Boolean Expression Simplifier

A powerful hybrid Boolean expression simplification system that combines rule-based simplification, truth tables, and the Espresso algorithm to efficiently minimize Boolean expressions of any complexity.

## Features

- **Hybrid Simplification Strategy**: Automatically selects the best approach based on expression complexity
- **Multiple Engines**: Support for rule-based simplification, truth tables, and three Espresso implementations (Prolog, Python, C)
- **Automatic Engine Detection**: Detects available Espresso engines and selects the best one
- **Configurable System**: Fully customizable with options for strategy selection and engine preferences
- **Performance Optimization**: Balances simplification quality with performance
- **Comprehensive Test Suite**: Includes tests and benchmarks for all components

## Overview

This system addresses the limitations of purely rule-based approaches to Boolean expression simplification by integrating multiple simplification strategies:

1. **Rule-Based Simplification**: Fast, symbolic approach using algebraic laws
2. **Truth Table Method**: Optimal for small expressions (≤6 variables)
3. **Espresso Algorithm**: Near-optimal minimization for complex expressions

The system automatically selects the appropriate strategy based on expression characteristics, with fallbacks to ensure robust operation regardless of available components.

## Components

- `hybrid_boolean_simplifier.pl`: Main hybrid simplification system
- `espresso_prolog.pl`: Pure Prolog implementation of Espresso algorithm
- `core/espresso_python.py`: Python bridge to PyEDA's Espresso implementation
  (`python core/espresso_python.py '(a & b) v (a & ~b)'` prints `a`)
- `core/prolog/algorithms/espresso_pla.pl` + `core/bridges/espresso_c_bridge.sh`
  (`.bat` on Windows): bridge to the Berkeley Espresso C program, used by
  `set_espresso_implementation(c_bridge)`. The expression's truth table goes
  to espresso as a PLA file (up to 16 variables by default), and the
  minimized cover comes back as a sum of products; incomplete or malformed
  output is an error, never a smaller function. If espresso is missing,
  `c_bridge` reports it instead of falling back to the pure-Prolog version. The script also works on
  its own: `core/bridges/espresso_c_bridge.sh '(a & b) v (a & ~b)'`.
  `espresso` must be on PATH, or set `ESPRESSO=/path/to/espresso`; one way to
  get it is to build https://github.com/classabbyamp/espresso-logic
  (`cd espresso-src && make`).
- `test_hybrid_simplifier.pl`: Comprehensive test suite
- `example_usage.pl`: Example integration with your system

## Installation

### Prerequisites

- SWI-Prolog 8.0 or higher

Optional (for enhanced functionality):
- Python 3.6+ with PyEDA (`pip install pyeda`)
- Berkeley Espresso (C implementation)

### Setup

1. Clone the repository:
```
git clone https://github.com/yourusername/hybrid-boolean-simplifier.git
cd hybrid-boolean-simplifier
```

2. Load the modules in SWI-Prolog:
```prolog
?- [hybrid_boolean_simplifier, espresso_prolog].
```

3. Initialize the system:
```prolog
?- initialize_engines.
```

## Usage

### Basic Usage

```prolog
% Load modules
:- use_module(hybrid_boolean_simplifier).
:- use_module(espresso_prolog).

% Simplify an expression
?- simplify_hybrid((a and b) or (a and not(b)), Result).
Result = a.

% Configure the system
?- configure_hybrid([rule_based_first(true), espresso_enabled(true)]).
```

### Choosing a Strategy

The system automatically selects the appropriate strategy, but you can influence selection through configuration:

```prolog
% Configure to prefer rule-based simplification
?- configure_hybrid([rule_based_first(true)]).

% Configure to use truth tables for small expressions
?- configure_hybrid([use_truth_tables_for_small(true), max_variables_for_truth_table(6)]).

% Configure to use Espresso for complex expressions
?- configure_hybrid([espresso_enabled(true), preferred_engines([prolog, python, c])]).
```

### Example Expressions

```prolog
% Simple expression (factoring)
?- simplify_hybrid((a and b) or (a and not(b)), Result).
Result = a.

% Medium complexity (distributive law)
?- simplify_hybrid((a and b) or (a and c), Result).
Result = a and (b or c).

% Complex expression (4-bit magnitude comparator)
?- simplify_hybrid(
    (a3 and not(b3)) or
    (a3 and b3 and a2 and not(b2)) or
    (a3 and b3 and a2 and b2 and a1 and not(b1)) or
    (a3 and b3 and a2 and b2 and a1 and b1 and a0 and not(b0)),
    Result).
```

## Integration with Your System

See `example_usage.pl` for a detailed example of integrating the hybrid simplifier with your own Boolean logic system.

Key integration points:
1. Load the modules
2. Initialize the engines
3. Configure the system based on your needs
4. Use `simplify_hybrid/2` as your main simplification predicate

```prolog
% Basic integration example
simplify_expression(Expr, Result) :-
    simplify_hybrid(Expr, Result).
```

## Performance Considerations

Performance varies based on expression complexity:

- **Simple expressions** (≤3 variables): Rule-based is fastest (~0.001s)
- **Small expressions** (4-6 variables): Truth table approach provides optimal results (~0.01s)
- **Medium expressions** (7-15 variables): Hybrid approach balances quality and performance (~0.1s)
- **Complex expressions** (>15 variables): Espresso algorithm handles cases that would otherwise be intractable

## Testing

Run the comprehensive test suite:

```prolog
?- [test_hybrid_simplifier].
?- run_all_tests.
```

Run benchmarks:

```prolog
?- run_benchmark.
```

Test specific problematic expressions:

```prolog
?- test_problematic_expressions.
```

## How It Works

### Strategy Selection

The system selects a simplification strategy based on:

1. Expression complexity (variables, terms)
2. Available engines
3. Configuration settings

For optimal results, the system typically:
- Uses rule-based simplification first for all expressions
- Applies truth tables for expressions with ≤6 variables
- Uses Espresso for complex expressions or when other methods fail

### Espresso Algorithm

Espresso is a heuristic logic minimizer that efficiently produces near-optimal results. The implementation follows these key steps:

1. **Expand**: Make each cube as large as possible without covering OFF-set points
2. **Irredundant**: Remove redundant cubes while maintaining full coverage
3. **Reduce**: Make each cube as small as possible while maintaining coverage
4. **Iterate**: Repeat until convergence or iteration limit

## Credits

- Original Espresso algorithm: Robert K. Brayton et al., University of California, Berkeley
- This implementation developed by [Your Name/Organization]

## License

[Your License]