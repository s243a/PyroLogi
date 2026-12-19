% minimal_test.pl - Absolute minimal Python test
:- use_module(library(janus)).

simple_test :-
    format('Testing basic Python call...~n'),
    py_call(print('Hello from Python!'), _),
    format('Python call successful!~n').

directory_test :-
    format('Python working directory: '),
    py_call(os:getcwd(), Dir),
    format('~w~n', [Dir]).

path_test :-
    format('Python sys.path:~n'),
    py_call(sys:path, Path),
    member(P, Path),
    format('  ~w~n', [P]),
    fail.
path_test.

% Run tests
:- simple_test.
:- directory_test.
:- path_test.
