% examples.pl - Examples of using the symbolic logic system
% To use: consult both files
% ?- [boolean_logic, examples].

% Basic simplification examples
example(1, 'Double negation') :-
    writeln('Simplifying: not not a'),
    simplify(not not a, Result),
    writeln('Result: '), writeln(Result).

example(2, 'Identity and domination') :-
    writeln('Simplifying: (a and true) or false'),
    simplify((a and true) or false, Result),
    writeln('Result: '), writeln(Result).

example(3, 'De Morgan''s laws') :-
    writeln('Simplifying: not (a and b)'),
    simplify(not (a and b), Result),
    writeln('Result: '), writeln(Result).

example(4, 'Complementation') :-
    writeln('Simplifying: (a or b) and (not a and not b)'),
    simplify((a or b) and (not a and not b), Result),
    writeln('Result: '), writeln(Result).

example(5, 'Complex simplification') :-
    writeln('Simplifying: (a and b) or (a and (not b))'),
    simplify((a and b) or (a and (not b)), Result),
    writeln('Result: '), writeln(Result).

% Substitution examples
example(6, 'Simple substitution') :-
    writeln('Expression: a and b'),
    writeln('Substituting: a=true'),
    subst(a and b, a, true, Result),
    writeln('Result: '), writeln(Result).

example(7, 'Multi-substitution') :-
    writeln('Expression: (a and b) or (c and not d)'),
    writeln('Substituting: a=true, b=false, c=true, d=false'),
    multi_subst((a and b) or (c and not d), [a=true, b=false, c=true, d=false], Result),
    writeln('Result: '), writeln(Result).

% Process (substitute and simplify) examples
example(8, 'Process (substitute and simplify)') :-
    writeln('Expression: (a and b) or (a and (not b))'),
    writeln('Substituting: a=true, b=false'),
    process((a and b) or (a and (not b)), [a=true, b=false], Result),
    writeln('Result: '), writeln(Result).

% Quantifier examples
example(9, 'Universal quantification') :-
    writeln('Expression: forall x in [true, false]: x or (not x)'),
    forall_in([true, false], x, x or (not x), Result),
    writeln('Result: '), writeln(Result).

example(10, 'Existential quantification') :-
    writeln('Expression: exists x in [true, false]: x and (not x)'),
    exists_in([true, false], x, x and (not x), Result),
    writeln('Result: '), writeln(Result).

% Run all examples
run_examples :-
    writeln('Running symbolic logic examples:'),
    writeln('============================'),
    findall(N, between(1, 10, N), Ns),
    maplist(run_example, Ns).

run_example(N) :-
    nl, write('Example '), write(N), write(': '),
    example(N, Title),
    writeln(Title),
    writeln('----------------------------').

% Usage examples for the REPL
% ?- simplify((a and b) or (a and (not b)), X).
% ?- subst(a and (not b), b, true, X).
% ?- multi_subst(a and b or c, [a=true, b=false], X).
% ?- simplify(X, a), write('Expression that simplifies to a: '), writeln(X).
% ?- process((a and b) or (a and (not b)), [a=true], X).
% ?- forall_in([true, false], x, x or (not x), Result).