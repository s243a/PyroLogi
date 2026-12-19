% python_test_fixed_context.pl - Fixed version with proper context handling

:- encoding(utf8).

:- use_module(library(janus)).

% Setup WinPython environment
setup_winpython_env :-
    py_add_lib_dir('C:/WPy64-31050/python-3.10.5.amd64/lib/site-packages').

% Setup numpy
setup_numpy :-
    setup_winpython_env,
    catch(
        (py_call(numpy:'__version__', Version),
         format('✓ Using numpy version: ~w~n', [Version])),
        Error,
        format('✗ Numpy not available: ~w~n', [Error])
    ).

% Working numpy convolution - this one works!
numpy_convolve_mod2(Coeffs1, Coeffs2, Result) :-
    % Import the module 
    py_call(importlib:import_module('dict_wrapper'), DictWrapperModule),
    
    % Reload the module to pick up any recent changes
    py_call(importlib:reload(DictWrapperModule), ReloadedModule),
    format("Reloaded Module: ~w~n",[ReloadedModule]),
    
    % Create a Python script that does everything
    format(string(PyScript), "
import numpy as np
arr1 = np.array(~w)
arr2 = np.array(~w)
conv = np.convolve(arr1, arr2)
mod = np.mod(conv, 2)
result = mod.tolist()
", [Coeffs1, Coeffs2]),
    
    % Execute the script
    py_call(ReloadedModule:wrapped_exec(PyScript),  Results),
    format('Results: ~w~n', [Results]),
    
    % Extract the computed result
    py_call(Results:get('result'), Result),
    format('Result: ~w~n', [Result]).

% Fixed version that keeps numpy in scope
numpy_convolve_mod2_func_fixed(Coeffs1, Coeffs2, Result) :-
    py_call(importlib:import_module('dict_wrapper'), DictWrapperModule),
    format('DictWrapperModule: ~w~n', [DictWrapperModule]),
    py_call(importlib:reload(DictWrapperModule), ReloadedModule),

    % Key fix: Pass the arrays directly to wrapped_exec
    format(string(PyScript), "
import numpy as np

# Define function that works on lists
def conv_mod2(a, b):
    return np.mod(np.convolve(a, b), 2).tolist()

# Call it directly with the provided lists
result = conv_mod2(~w, ~w)
", [Coeffs1, Coeffs2]),

    py_call(ReloadedModule:wrapped_exec(PyScript), Results),
    format('Results: ~w~n', [Results]),
    
    % Extract the result
    py_call(Results:get('result'), Result),
    format('Result: ~w~n', [Result]).

% Alternative: Use wrapped_exec_with_globals to keep numpy available
numpy_convolve_mod2_func_global(Coeffs1, Coeffs2, Result) :-
    py_call(importlib:import_module('dict_wrapper'), DictWrapperModule),
    py_call(importlib:reload(DictWrapperModule), ReloadedModule),
    
    % First ensure numpy is in globals
    py_call(exec("import numpy as np"), _),
    
    % Now define function with access to global numpy
    format(string(PyScript), "
def conv_mod2_global(a, b):
    return np.mod(np.convolve(a, b), 2).tolist()
    
# Store the function
conv_mod2_func = conv_mod2_global
", []),

    py_call(ReloadedModule:wrapped_exec_with_globals(PyScript, true), Results),
    py_call(Results:get('conv_mod2_func'), ConvFunc),
    
    % Now call it with our coefficients
    py_call(ReloadedModule:call_function(ConvFunc, Coeffs1, Coeffs2), Result),
    format('Result: ~w~n', [Result]).

% Diagnostic: What happens with array conversion?
diagnose_array_conversion :-
    format('=== Diagnosing Array Conversion ===~n'),
    setup_numpy,
    
    % Test 1: Direct numpy array creation
    format('Test 1: Direct numpy array...~n'),
    py_call(numpy:array([1,2,3]), Arr),
    format('  Arr = ~w~n', [Arr]),
    format('  Is it a list? ~w~n', [is_list(Arr)]),
    
    % Test 2: What if we keep it in Python?
    format('Test 2: Array in Python namespace...~n'),
    py_call(exec("test_arr = np.array([1,2,3])"), _),
    py_call(test_arr, TestArr),
    format('  test_arr = ~w~n', [TestArr]),
    
    % Test 3: Can we prevent conversion?
    format('Test 3: Working with Python references...~n'),
    py_call(importlib:import_module('dict_wrapper'), DW),
    py_call(DW:wrapped_exec("
import numpy as np
arr = np.array([1,2,3])
arr_type = type(arr)
arr_as_list = arr.tolist()
"), Results),
    py_call(Results:get('arr'), PyArr),
    py_call(Results:get('arr_type'), PyArrType),
    py_call(Results:get('arr_as_list'), PyArrList),
    format('  arr from wrapped_exec = ~w~n', [PyArr]),
    format('  arr_type = ~w~n', [PyArrType]),
    format('  arr_as_list = ~w~n', [PyArrList]).

% Test to understand the conversion pattern
test_conversion_pattern :-
    format('=== Testing Conversion Pattern ===~n'),
    setup_numpy,
    
    % When does conversion happen?
    format('Test 1: Direct py_call with numpy...~n'),
    py_call(numpy:array([1,2,3]), DirectArr),
    format('  Result: ~w (converted to Prolog list of py refs)~n', [DirectArr]),
    
    format('Test 2: Chained operations...~n'),
    py_call(numpy:array([1,2,3]):tolist(), ChainedList),
    format('  Result: ~w (proper Prolog list)~n', [ChainedList]),
    
    format('Test 3: Store in Python, access later...~n'),
    py_call(exec("stored_arr = np.array([1,2,3])"), _),
    py_call(stored_arr, StoredArr),
    py_call(stored_arr:tolist(), StoredList),
    format('  stored_arr: ~w~n', [StoredArr]),
    format('  stored_arr.tolist(): ~w~n', [StoredList]).

% Simple test focusing on what works
simple_test_working :-
    format('=== Simple Working Test ===~n'),
    
    Coeffs1 = [1,0,1],
    Coeffs2 = [1,1],
    
    format('Test 1: Working convolution (all in one script)...~n'),
    numpy_convolve_mod2(Coeffs1, Coeffs2, Result1),
    format('  ✓ Result: ~w~n', [Result1]),
    
    format('Test 2: Fixed function version...~n'),
    numpy_convolve_mod2_func_fixed(Coeffs1, Coeffs2, Result2),
    format('  ✓ Result: ~w~n', [Result2]),
    
    format('Test 3: Global function version...~n'),
    (catch(
        (numpy_convolve_mod2_func_global(Coeffs1, Coeffs2, Result3),
         format('  ✓ Result: ~w~n', [Result3])),
        Error3,
        format('  Error: ~w~n', [Error3])
    ) -> true ; true).

% Run diagnostics
run_diagnostics :-
    diagnose_array_conversion,
    nl,
    test_conversion_pattern,
    nl,
    simple_test_working.

% Initialization
:- initialization(setup_winpython_env).