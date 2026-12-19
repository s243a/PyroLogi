% python_test_importlib_pattern.pl - Functions that import their own dependencies

:- encoding(utf8).

:- use_module(library(janus)).

% Setup WinPython environment
setup_winpython_env :-
    py_add_lib_dir('C:/WPy64-31050/python-3.10.5.amd64/lib/site-packages').

% Pattern: Self-importing function
create_self_importing_function :-
    py_call(importlib:import_module('dict_wrapper'), DW),
    
    % Function imports what it needs when called
    py_call(DW:wrapped_exec("
def conv_mod2(a, b):
    '''Function that imports its own dependencies'''
    import numpy as np
    return np.mod(np.convolve(a, b), 2).tolist()

def fft_multiply(a, b):
    '''Another self-importing function'''
    import numpy as np
    # Calculate sizes
    len_a, len_b = len(a), len(b)
    result_len = len_a + len_b - 1
    
    # Find next power of 2
    n = 1
    while n < result_len:
        n *= 2
    
    # Pad arrays
    padded_a = a + [0] * (n - len_a)
    padded_b = b + [0] * (n - len_b)
    
    # Convert to numpy and do FFT
    arr_a = np.array(padded_a, dtype=complex)
    arr_b = np.array(padded_b, dtype=complex)
    
    fft_a = np.fft.fft(arr_a)
    fft_b = np.fft.fft(arr_b)
    
    product = fft_a * fft_b
    inverse = np.fft.ifft(product)
    
    # Convert back
    real = np.real(inverse)
    rounded = np.round(real).astype(int)
    mod = np.mod(rounded, 2)
    
    return mod[:result_len].tolist()

# Store functions for later use
functions = {
    'conv_mod2': conv_mod2,
    'fft_multiply': fft_multiply
}
"), Results),
    
    % Extract the functions dictionary
    py_call(Results:get('functions'), Functions),
    
    % Store in global namespace for easy access
    py_call(exec("stored_functions = functions"), Results:dict),
    
    format('Self-importing functions created and stored~n').

% Use the stored self-importing function
use_self_importing_function(FuncName, Coeffs1, Coeffs2, Result) :-
    py_call(stored_functions[FuncName](Coeffs1, Coeffs2), Result).

% Even simpler: Direct definition in global namespace
create_simple_self_importing :-
    py_call(exec("
def simple_conv_mod2(a, b):
    import numpy as np
    return np.mod(np.convolve(a, b), 2).tolist()
"), _),
    format('Simple self-importing function created~n').

% Test the pattern
test_self_importing :-
    format('=== Testing Self-Importing Functions ===~n'),
    
    Coeffs1 = [1,0,1],
    Coeffs2 = [1,1],
    
    % Test 1: Functions from wrapped_exec
    format('~nTest 1: Self-importing from wrapped_exec...~n'),
    (catch(
        (create_self_importing_function,
         use_self_importing_function('conv_mod2', Coeffs1, Coeffs2, Result1),
         format('  ✓ conv_mod2 result: ~w~n', [Result1]),
         use_self_importing_function('fft_multiply', Coeffs1, Coeffs2, Result2),
         format('  ✓ fft_multiply result: ~w~n', [Result2])),
        Error1,
        format('  ✗ Error: ~w~n', [Error1])
    ) -> true ; true),
    
    % Test 2: Simple global function
    format('~nTest 2: Simple self-importing in global...~n'),
    (catch(
        (create_simple_self_importing,
         py_call(simple_conv_mod2(Coeffs1, Coeffs2), Result3),
         format('  ✓ Result: ~w~n', [Result3])),
        Error2,
        format('  ✗ Error: ~w~n', [Error2])
    ) -> true ; true).

% For sparse tensors: self-importing tensor operations
create_tensor_operations :-
    py_call(exec("
def create_sparse_tensor(data, shape):
    '''Create sparse tensor with lazy imports'''
    import scipy.sparse as sp
    import numpy as np
    
    # Convert data to numpy array and reshape
    arr = np.array(data).reshape(shape)
    # Convert to sparse (CSR format for example)
    return sp.csr_matrix(arr)

def sparse_tensor_contract(tensor1_data, tensor1_shape, tensor2_data, tensor2_shape, axes):
    '''Contract sparse tensors'''
    import numpy as np
    import scipy.sparse as sp
    
    # For demonstration, using dense operations
    # In practice, would use sparse-specific algorithms
    t1 = np.array(tensor1_data).reshape(tensor1_shape)
    t2 = np.array(tensor2_data).reshape(tensor2_shape)
    
    result = np.tensordot(t1, t2, axes)
    return result.tolist()

def sparse_multiply_elementwise(data1, data2):
    '''Elementwise multiplication with sparse arrays'''
    import numpy as np
    import scipy.sparse as sp
    
    # This would use sparse operations in practice
    arr1 = np.array(data1)
    arr2 = np.array(data2)
    
    result = arr1 * arr2
    return result.tolist()
"), _),
    format('Tensor operations with self-importing created~n').

% Test tensor operations
test_tensor_operations :-
    format('~n=== Testing Tensor Operations ===~n'),
    
    (catch(
        (create_tensor_operations,
         py_call(sparse_multiply_elementwise([1,0,1], [1,1,0]), Result),
         format('  Sparse multiply result: ~w~n', [Result])),
        Error,
        format('  Error: ~w~n', [Error])
    ) -> true ; true).

% Timing comparison: import once vs import per call
test_import_timing :-
    format('~n=== Import Timing Test ===~n'),
    
    % Version 1: Import inside function
    py_call(exec("
def conv_with_import(a, b):
    import numpy as np
    return np.mod(np.convolve(a, b), 2).tolist()
"), _),
    
    % Version 2: Import outside function
    py_call(exec("
import numpy as np

def conv_without_import(a, b):
    return np.mod(np.convolve(a, b), 2).tolist()
"), _),
    
    % Time both (would need proper timing predicates)
    format('Both functions created - in practice would time them~n'),
    format('Import overhead is typically negligible for sparse operations~n').

% Main test runner
run_all_tests :-
    test_self_importing,
    test_tensor_operations,
    test_import_timing.

% Initialization
:- initialization(setup_winpython_env).