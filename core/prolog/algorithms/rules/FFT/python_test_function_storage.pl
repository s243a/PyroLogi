% python_test_function_storage.pl - Proper function storage patterns

:- encoding(utf8).

:- use_module(library(janus)).

% Setup WinPython environment
setup_winpython_env :-
    py_add_lib_dir('C:/WPy64-31050/python-3.10.5.amd64/lib/site-packages').

% Pattern 1: Store functions in Python globals
store_function_in_globals :-
    % Ensure numpy is imported globally
    py_call(exec("import numpy as np"), _),
    
    % Define function in global namespace
    py_call(exec("
def conv_mod2(a, b):
    '''Function stored in globals with access to np'''
    return np.mod(np.convolve(a, b), 2).tolist()
"), _),
    
    format('Function stored in Python globals~n').

% Use the globally stored function
use_global_function(Coeffs1, Coeffs2, Result) :-
    % Function already has access to numpy through globals
    py_call(conv_mod2(Coeffs1, Coeffs2), Result).

% Pattern 2: Create a closure that captures numpy
create_closure_function :-
    py_call(exec("
import numpy as np

def make_conv_mod2():
    '''Factory that creates a closure capturing np'''
    import numpy as np_local
    
    def conv_mod2(a, b):
        return np_local.mod(np_local.convolve(a, b), 2).tolist()
    
    return conv_mod2

# Create the closure
conv_mod2_closure = make_conv_mod2()
"), _),
    
    format('Closure function created~n').

% Use the closure
use_closure_function(Coeffs1, Coeffs2, Result) :-
    py_call(conv_mod2_closure(Coeffs1, Coeffs2), Result).

% Pattern 3: Store function in a Python module/class
create_function_module :-
    py_call(exec("
import numpy as np

class FunctionStore:
    '''Class to store functions with their dependencies'''
    
    @staticmethod
    def conv_mod2(a, b):
        return np.mod(np.convolve(a, b), 2).tolist()
    
    @staticmethod
    def fft_multiply(a, b):
        # Would implement FFT multiplication here
        pass

# Create instance
func_store = FunctionStore()
"), _),
    
    format('Function module created~n').

% Use function from module
use_module_function(Coeffs1, Coeffs2, Result) :-
    py_call(func_store:conv_mod2(Coeffs1, Coeffs2), Result).

% Pattern 4: Prolog template pattern (as you suggested)
% This is explicit about being a template, not storing a function
numpy_op_template(Operation, Coeffs1, Coeffs2, Result) :-
    py_call(importlib:import_module('dict_wrapper'), DW),
    
    % Build script based on operation
    format(string(PyScript), "
import numpy as np
result = np.~w(np.array(~w), np.array(~w)).tolist()
", [Operation, Coeffs1, Coeffs2]),
    
    py_call(DW:wrapped_exec(PyScript), Results),
    py_call(Results:get('result'), Result).

% Specific operations using the template
numpy_convolve_template(Coeffs1, Coeffs2, Result) :-
    numpy_op_template('convolve', Coeffs1, Coeffs2, Result).

numpy_multiply_template(Coeffs1, Coeffs2, Result) :-
    numpy_op_template('multiply', Coeffs1, Coeffs2, Result).

% Pattern 5: Store Python lambdas (if they work with Janus)
create_lambda_functions :-
    py_call(exec("
import numpy as np

# Lambdas that capture numpy
conv_lambda = lambda a, b: np.mod(np.convolve(a, b), 2).tolist()
mult_lambda = lambda a, b: np.multiply(a, b).tolist()
"), _),
    
    format('Lambda functions created~n').

% Test what actually works
test_function_patterns :-
    format('=== Testing Function Storage Patterns ===~n'),
    
    Coeffs1 = [1,0,1],
    Coeffs2 = [1,1],
    
    % Test 1: Global function
    format('~nTest 1: Global function...~n'),
    (catch(
        (store_function_in_globals,
         use_global_function(Coeffs1, Coeffs2, Result1),
         format('  ✓ Result: ~w~n', [Result1])),
        Error1,
        format('  ✗ Error: ~w~n', [Error1])
    ) -> true ; true),
    
    % Test 2: Closure
    format('~nTest 2: Closure function...~n'),
    (catch(
        (create_closure_function,
         use_closure_function(Coeffs1, Coeffs2, Result2),
         format('  ✓ Result: ~w~n', [Result2])),
        Error2,
        format('  ✗ Error: ~w~n', [Error2])
    ) -> true ; true),
    
    % Test 3: Module/class
    format('~nTest 3: Module/class function...~n'),
    (catch(
        (create_function_module,
         use_module_function(Coeffs1, Coeffs2, Result3),
         format('  ✓ Result: ~w~n', [Result3])),
        Error3,
        format('  ✗ Error: ~w~n', [Error3])
    ) -> true ; true),
    
    % Test 4: Template pattern
    format('~nTest 4: Template pattern...~n'),
    (catch(
        (numpy_convolve_template(Coeffs1, Coeffs2, Result4),
         format('  ✓ Result: ~w~n', [Result4])),
        Error4,
        format('  ✗ Error: ~w~n', [Error4])
    ) -> true ; true),
    
    % Test 5: Lambdas
    format('~nTest 5: Lambda functions...~n'),
    (catch(
        (create_lambda_functions,
         py_call(conv_lambda(Coeffs1, Coeffs2), Result5),
         format('  ✓ Result: ~w~n', [Result5])),
        Error5,
        format('  ✗ Error: ~w~n', [Error5])
    ) -> true ; true).

% For sparse tensor work: Pattern to maintain tensor objects
sparse_tensor_pattern :-
    format('~n=== Sparse Tensor Pattern ===~n'),
    
    % Create a persistent tensor store
    py_call(exec("
import numpy as np
from scipy import sparse

class TensorStore:
    '''Store sparse tensors as Python objects'''
    def __init__(self):
        self.tensors = {}
    
    def create_sparse(self, name, data, shape):
        '''Create and store a sparse tensor'''
        # This would create actual sparse tensor
        # For now, just store dense array
        self.tensors[name] = np.array(data).reshape(shape)
        return f'Created tensor {name}'
    
    def contract(self, name1, name2, axes):
        '''Contract two stored tensors'''
        t1 = self.tensors[name1]
        t2 = self.tensors[name2]
        # Would do actual tensor contraction here
        result = np.tensordot(t1, t2, axes)
        return result.tolist()
    
    def get_tensor(self, name):
        '''Get tensor without conversion'''
        return self.tensors[name]

# Global tensor store
tensor_store = TensorStore()
"), _),
    
    % Example usage
    py_call(tensor_store:create_sparse('t1', [1,2,3,4], [2,2]), Msg1),
    format('  ~w~n', [Msg1]),
    
    py_call(tensor_store:create_sparse('t2', [5,6,7,8], [2,2]), Msg2),
    format('  ~w~n', [Msg2]),
    
    % Tensors stay as Python objects until we need results
    py_call(tensor_store:get_tensor('t1'), T1Ref),
    format('  Tensor t1 reference: ~w~n', [T1Ref]).

% Run all tests
run_tests :-
    test_function_patterns,
    sparse_tensor_pattern.

% Initialization
:- initialization(setup_winpython_env).