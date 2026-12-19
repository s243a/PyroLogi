% python_test_modules.pl - Using external Python modules

:- encoding(utf8).

:- use_module(library(janus)).

% Setup WinPython environment
setup_winpython_env :-
    py_add_lib_dir('C:/WPy64-31050/python-3.10.5.amd64/lib/site-packages').

% Import our polynomial operations module
import_polynomial_ops(Module) :-
    py_call(importlib:import_module('polynomial_ops'), Module),
    % Reload to pick up any changes during development
    py_call(importlib:reload(Module), _).

% Simple wrappers for the Python functions
poly_convolve_mod2(Coeffs1, Coeffs2, Result) :-
    import_polynomial_ops(Mod),
    py_call(Mod:conv_mod2(Coeffs1, Coeffs2), Result).

poly_fft_multiply(Coeffs1, Coeffs2, Result) :-
    import_polynomial_ops(Mod),
    py_call(Mod:fft_multiply(Coeffs1, Coeffs2), Result).

poly_elementwise_multiply(Coeffs1, Coeffs2, Result) :-
    import_polynomial_ops(Mod),
    py_call(Mod:elementwise_multiply_mod2(Coeffs1, Coeffs2), Result).

% Sparse tensor operations
get_sparse_ops(SparseOps) :-
    import_polynomial_ops(Mod),
    py_call(Mod:get_sparse_ops(), SparseOps).

create_sparse_tensor(Name, Data, Shape) :-
    get_sparse_ops(Ops),
    py_call(Ops:create_sparse(Name, Data, Shape), Message),
    format('~w~n', [Message]).

get_sparse_tensor(Name, Data) :-
    get_sparse_ops(Ops),
    py_call(Ops:get_tensor(Name), Data).

contract_sparse_tensors(Name1, Name2, Axes, Result) :-
    get_sparse_ops(Ops),
    py_call(Ops:sparse_contract(Name1, Name2, Axes), Result).

% Test the module functions
test_module_functions :-
    format('=== Testing Module Functions ===~n'),
    
    Coeffs1 = [1,0,1],
    Coeffs2 = [1,1],
    
    format('~nTest 1: Convolution mod 2...~n'),
    poly_convolve_mod2(Coeffs1, Coeffs2, ConvResult),
    format('  Result: ~w~n', [ConvResult]),
    
    format('~nTest 2: FFT multiply...~n'),
    poly_fft_multiply(Coeffs1, Coeffs2, FFTResult),
    format('  Result: ~w~n', [FFTResult]),
    
    format('~nTest 3: Elementwise multiply...~n'),
    poly_elementwise_multiply([1,0,1], [1,1,0], ElemResult),
    format('  Result: ~w~n', [ElemResult]).

% Test sparse operations
test_sparse_operations :-
    format('~n=== Testing Sparse Operations ===~n'),
    
    % Create some sparse tensors
    create_sparse_tensor('tensor1', [1,0,0,1], [2,2]),
    create_sparse_tensor('tensor2', [1,1,0,1], [2,2]),
    
    % Get them back
    get_sparse_tensor('tensor1', T1Data),
    format('Tensor 1: ~w~n', [T1Data]),
    
    get_sparse_tensor('tensor2', T2Data),
    format('Tensor 2: ~w~n', [T2Data]),
    
    % Contract them (matrix multiply in this case)
    contract_sparse_tensors('tensor1', 'tensor2', 1, Result),
    format('Contraction result: ~w~n', [Result]).

% Reed-Muller multiplication using the module
reed_muller_multiply(Coeffs1, Coeffs2, Result) :-
    setup_winpython_env,
    poly_convolve_mod2(Coeffs1, Coeffs2, Result).

% For development: ensure module is in Python path
ensure_module_path :-
    % Add current directory to Python path if needed
    py_call(sys:path, Path),
    working_directory(CWD, CWD),
    (member(CWD, Path) -> 
        true 
    ;   py_call(sys:path:insert(0, CWD), _),
        format('Added ~w to Python path~n', [CWD])
    ).

% Run all tests
run_tests :-
    ensure_module_path,
    test_module_functions,
    test_sparse_operations.

% Initialization
:- initialization(setup_winpython_env).