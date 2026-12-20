# PyroLogi Test Plan

This document outlines the testing strategy and checklist for the PyroLogi system components.

## Test Categories

- **Unit Tests**: Testing individual predicates and functions
- **Integration Tests**: Testing interaction between modules
- **System Tests**: Testing end-to-end workflows
- **Performance Tests**: Testing system under load and for optimization
- **Regression Tests**: Ensuring previous bugs don't reappear

## Test Environment

- SWI-Prolog (Version 8.0+)
- Python 3.6+ (for Python interface tests)
- Optional: C Espresso (for hybrid simplifier C bridge tests)

## Test Status Legend

- ✅ - Fully tested 
- 🟡 - Partially tested
- 🔴 - Not tested
- 🔵 - In progress
- ⚪ - Not applicable

## Core Components Test Status

### Boolean Logic System

| Component                  | Unit Tests | Integration Tests | Notes                                     |
|----------------------------|------------|-------------------|-------------------------------------------|
| Basic Operators            | ✅         | ✅                | All basic operators covered               |
| Identity Laws              | ✅         | ✅                | Both conjunction and disjunction          |
| Complementation Laws       | ✅         | ✅                |                                           |
| Idempotent Laws           | ✅         | ✅                | Both AND and OR                           |
| Distributive Laws          | ✅         | ✅                |                                           |
| De Morgan's Laws           | ✅         | ✅                | Both forms                                |
| Factoring                  | 🟡         | 🟡                | Complex factoring needs more tests        |
| Variable Substitution      | ✅         | ✅                |                                           |
| Edge Cases                 | 🟡         | 🟡                | Need more exhaustive edge cases           |
| Quantifiers                | 🟡         | 🟡                | Need more comprehensive tests             |

### Hybrid Boolean Simplifier

| Component                  | Unit Tests | Integration Tests | Notes                                     |
|----------------------------|------------|-------------------|-------------------------------------------|
| Rule-Based Simplification  | ✅         | ✅                | Leverages boolean_logic tests             |
| Truth Table Approach       | 🟡         | 🟡                | Add more complex expressions              |
| Espresso Prolog Engine     | 🟡         | 🟡                | Need comprehensive test suite             |
| Espresso Python Bridge     | 🟢         | 🟢                | tests/test_espresso_bridges.py            |
| Espresso C Bridge          | 🟢         | 🟢                | tests/prolog/test_espresso_c_bridge.pl    |
| Engine Selection Logic     | 🟡         | 🟡                | Test with mock engines                    |
| Configuration Options      | 🟡         | 🟡                | Test all configuration combinations       |
| Problem Cases              | ✅         | ✅                | All specified problem cases covered       |

### Knowledge Representation

| Component                  | Unit Tests | Integration Tests | Notes                                     |
|----------------------------|------------|-------------------|-------------------------------------------|
| Taxonomy (is_a)            | ✅         | ✅                |                                           |
| Typical Reasoning          | ✅         | ✅                |                                           |
| Exception Handling         | ✅         | ✅                |                                           |
| Attribute Inheritance      | ✅         | ✅                |                                           |
| Maybe Type                 | ✅         | ✅                |                                           |
| Presumption Mechanism      | 🟡         | 🟡                | Need more complex scenarios               |

### Contextual Relations

| Component                  | Unit Tests | Integration Tests | Notes                                     |
|----------------------------|------------|-------------------|-------------------------------------------|
| Context Membership         | ✅         | ✅                |                                           |
| Contextual Relations       | ✅         | 🟡                | Need tests with more complex hierarchies  |
| Domain & Range             | 🟡         | 🟡                | Add more comprehensive tests              |
| Context Utilities          | 🟡         | 🟡                |                                           |

### Microtheories

| Component                  | Unit Tests | Integration Tests | Notes                                     |
|----------------------------|------------|-------------------|-------------------------------------------|
| Microtheory Definition     | 🟡         | 🔴                | Base cases tested                         |
| Microtheory Hierarchy      | 🔴         | 🔴                | Need to implement tests                   |
| MT Inheritance             | 🔴         | 🔴                | Need to implement tests                   |
| Assertion Management       | 🔴         | 🔴                | Need to implement tests                   |

### Predicate Logic & Quantifiers

| Component                  | Unit Tests | Integration Tests | Notes                                     |
|----------------------------|------------|-------------------|-------------------------------------------|
| Universal Quantifier       | 🟡         | 🟡                | Need more tests with nested quantifiers   |
| Existential Quantifier     | 🟡         | 🟡                | Need more complex test cases              |
| Quantifier Manipulation    | 🔴         | 🔴                | Need tests for moving quantifiers         |
| Quantifier Elimination     | 🔴         | 🔴                | Need tests for eliminating quantifiers    |
| Prenex Normal Form         | 🔴         | 🔴                | Need tests for conversion to prenex form  |
| Skolemization              | 🔴         | 🔴                | Need tests for skolemization              |

### RDF Processing

| Component                  | Unit Tests | Integration Tests | Notes                                     |
|----------------------------|------------|-------------------|-------------------------------------------|
| RDF Parsing                | 🟡         | 🟡                |                                           |
| Triple Storage             | 🟡         | 🟡                | Need resilience tests                     |
| Query System               | 🟡         | 🟡                | Test complex query patterns               |
| Context Mapping            | 🔴         | 🔴                | Need to implement tests                   |

### Python Interface

| Component                  | Unit Tests | Integration Tests | Notes                                     |
|----------------------------|------------|-------------------|-------------------------------------------|
| Boolean Logic Interface    | ✅         | ✅                |                                           |
| Knowledge Interface        | ✅         | ✅                |                                           |
| Hybrid Simplifier          | 🔴         | 🔴                | Need tests after Python integration       |
| Error Handling             | 🟡         | 🟡                | Need more comprehensive error tests       |

## Specific Test Cases

### Boolean Logic Problem Cases

1. ✅ Nested factoring: `(a and b) or (a and c) or (d and b) or (d and c)` → `(a or d) and (b or c)`
2. ✅ Factoring common terms: `(a and b and c) or (a and b and not(c))` → `a and b`
3. ✅ Complex factoring: `(a and b and c) or (a and b and d) or (a and e and c) or (a and e and d)` → `a and ((b or e) and (c or d))`

### Knowledge Representation Cases

1. ✅ Taxonomic inheritance: `eagle` inherits from `bird` inherits from `animal`
2. ✅ Default with exceptions: Birds can fly, but penguins cannot
3. 🟡 Complex inheritance with multiple exceptions and attribute overrides

### Contextual Cases

1. ✅ Basic context membership
2. 🟡 Contextual inheritance
3. 🔴 Cross-context reasoning with constraints

## Performance Testing

| Test                       | Status | Performance Target | Current Result | Notes                   |
|----------------------------|--------|-------------------|----------------|-------------------------|
| Large Expression Simplify  | 🔴     | < 1 second        | -              | Need to implement       |
| Complex Knowledge Query    | 🔴     | < 100ms           | -              | Need to implement       |
| RDF Bulk Import            | 🔴     | > 1000 triples/s  | -              | Need to implement       |
| Memory Usage               | 🔴     | < 500MB           | -              | Need to implement       |

## Regression Test Suite

| Bug ID | Description                     | Test Case                       | Status | Notes                   |
|--------|---------------------------------|---------------------------------|--------|-------------------------|
| BUG-01 | Complex De Morgan's law failure | not((a and b) or (c and d))     | ✅     | Fixed in hybrid simplifier |
| BUG-02 | Term canonicalization issue     | Various term comparison tests   | ✅     | Fixed in boolean_logic |

## Test Plan Tasks

1. [x] Implement missing tests for Espresso Python Bridge
2. [x] Implement missing tests for Espresso C Bridge
3. [ ] Expand test coverage for microtheories
4. [ ] Implement performance tests
5. [ ] Create automated regression test suite
6. [ ] Document test procedures for all components
7. [ ] Create test report generation system

## Running the Tests

### All Tests

```prolog
?- [tests('run_all_tests')].
```

### Specific Test Suites

```prolog
?- [tests('test_boolean_logic')].
?- run_all_tests.

?- [tests('test_hybrid_simplifier')].
?- run_all_tests.
```

### Performance Tests

```prolog
?- [tests('performance_tests')].
?- run_benchmark.
```

## Test Infrastructure To-Do

- [ ] Set up CI/CD pipeline with GitHub Actions
- [ ] Add code coverage reporting
- [ ] Implement automated regression testing
- [ ] Create test result visualization
- [ ] Add performance trend tracking

---

*This test plan is a living document and will be updated as new components are added and existing components are modified.*