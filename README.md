# PyroLogi: Symbolic Logic System

A powerful symbolic logic system with knowledge representation capabilities, providing tools for Boolean expression manipulation, simplification, knowledge modeling, and contextual reasoning.

## Features

- **Advanced Boolean Logic**
  - Symbolic representation of Boolean expressions
  - Hybrid simplification engine with multiple strategies
  - Variable substitution and evaluation
  - Support for factoring and complex expressions

- **Knowledge Representation**
  - Taxonomic relationships (is-a hierarchy)
  - Default reasoning with exceptions
  - Attribute inheritance with constraints
  - Maybe type for uncertainty handling

- **Contextual Reasoning**
  - Context-based knowledge organization
  - Microtheories for isolated reasoning spaces
  - Domain and range constraints
  - RDF integration for semantic web data

- **Dual-Language Support**
  - Prolog core for powerful logical reasoning
  - Python wrapper for easy integration
  - Clean, readable syntax in both languages

## Requirements

- SWI-Prolog 8.0+
- Python 3.6+ (for Python interface)
- PySwip (Python SWI-Prolog bridge)

## Installation

1. Clone this repository:
   ```
   git clone https://github.com/s243a/PyroLogi.git
   cd PyroLogi
   ```

2. Install PySwip:
   ```
   pip install pyswip
   ```

3. Make sure SWI-Prolog is installed and in your system's PATH.

## Usage

### Prolog Interface

Load the system:
```prolog
?- [init].
```

Try an expression (operators: `~` not, `&` and, `v` or, `==>` implies, `<=>` iff):
```prolog
?- simplify((a & b) v (a & ~b), Result).
Result = a.

?- simplify_hybrid((a & b & c) v (a & b & ~c), Result).
Result = a&b.
```

Substitute values for variables. `multi_subst/3` only substitutes;
`process/3` substitutes and then simplifies:
```prolog
?- multi_subst(a & b, [a=true, b=false], Result).
Result = true&false.

?- process(a & b, [a=true, b=false], Result).
Result = false.
```

Call `simplify/2` and `simplify_hybrid/2` from one thread at a time: the
rule-based simplifier keeps global state and is not thread-safe (see
`tests/KNOWN_FAILURES.md`).

`tests/prolog/test_quickstart.pl` runs every example in this section.

### Python Interface

```python
# Run from the repository root (needs pyswip).
from core.symbolic_logic import V, simplify, process

# Create variables
a = V("a")
b = V("b")

# Create an expression: (a & b) | (a & ~b)
expr = (a & b) | (a & ~b)
print(f"Expression: {expr}")

# Simplify
simple = simplify(expr)
print(f"Simplified: {simple}")  # Output: a

# Process (substitute and simplify)
result = process(expr, {"a": True, "b": False})
print(f"Processed: {result}")  # Output: True
```

## Core Components

- **Boolean Logic Engine**
  - `boolean_logic.pl`: Core rule-based simplification
  - `hybrid_boolean_simplifier.pl`: Multi-strategy simplification
  - `espresso_prolog.pl`: Espresso algorithm implementation

- **Knowledge Representation**
  - `knowledge_rep.pl`: Taxonomy and default reasoning
  - `maybe.pl`: Uncertainty handling with Maybe type, and open-world
    quantifiers over a finite domain (`forall_kb_maybe/4`, `exists_kb_maybe/4`)
  - `contextual_relations.pl`: Context-based reasoning

- **Python Integration**
  - `symbolic_logic.py`: Python wrapper and class definitions
  - `python_bridge.pl`: Prolog side of the wrapper (substitution, constant
    folding, finite-domain quantifiers); tests in `tests/test_python_bridge.py`

## Help System

PyroLogi includes a built-in help system. After `[init].`, from the Prolog
console:

```prolog
?- pyrologi_help.                    % General help
?- pyrologi_help(hybrid_simplifier). % Module-specific help
?- pyrologi_help(tests).             % Test-related help
?- pyrologi_help(search(espresso)).  % Search the help topics
```

PyroLogi leaves SWI-Prolog's own `help/0` and `help/1` alone, so `help.`
and `help(append/3)` still show SWI-Prolog's help.

## Extending the System

The system is designed to be modular and extensible:

- Add new logical operators by extending the Prolog predicates and Python classes
- Create new knowledge representation components that leverage the existing system
- Integrate with external tools and data sources

See the roadmap in `docs/roadmap.md` for planned extensions.

## Testing

Run the test suite:

```prolog
?- [tests('test_knowledge_rep')].   % runs on load
?- [tests('test_maybe')], run_tests.
?- [tests('test_quantifiers_open_world')], run_tests.
?- [tests('test_quickstart')], run_tests.
?- [tests('test_soft_verdict')], run_tests.
```

Check test status and plans in `tests/TEST_PLAN.md`.

## Contributing

Contributions are welcome! Please see our contribution guidelines and project roles document for more information on how to participate.

## License

This project is licensed under the MIT License - see the LICENSE file for details.

```
MIT License

Copyright (c) 2025 John Creighton (s243a)

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Acknowledgements

See `ACKNOWLEDGEMENTS.md` for a list of contributors and inspirations for this project.

## Archive

Older versions, prototypes and debug scripts from the June 2025
experimental folder are not in this repository. They are kept in a
private archive and may be brought in later.
