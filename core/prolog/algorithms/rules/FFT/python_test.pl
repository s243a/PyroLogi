% python_test_working_final.pl - Working version with proper syntax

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

% Helper to find next power of 2
next_power_of_2(N, PowerOf2) :-
    next_power_of_2(N, 1, PowerOf2).

next_power_of_2(N, Acc, Acc) :-
    Acc >= N, !.
next_power_of_2(N, Acc, Result) :-
    NewAcc is Acc * 2,
    next_power_of_2(N, NewAcc, Result).

% Working numpy convolution - use intermediate Python variables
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



% Alternative: Use a Python function
    
numpy_convolve_mod2_func(Coeffs1, Coeffs2, Result) :-
    py_call(importlib:import_module('dict_wrapper'), DictWrapperModule),
    format('DictWrapperModule: ~w~n', [DictWrapperModule]),
    py_call(importlib:reload(DictWrapperModule), ReloadedModule),

    format(string(PyScript), "
import numpy as np
def conv_mod2(a, b):
    return np.mod(np.convolve(a, b), 2).tolist()
", []),

    py_call(ReloadedModule:wrapped_exec(PyScript), Results),
    format('Results: ~w~n', [Results]),
    py_call(Results:get('conv_mod2'), Conv_mod2),   
    format('Conv_mod2: ~w~n', [Conv_mod2]),
    % Convert Prolog lists to Python arrays and call the extracted function
    py_call(numpy:array(Coeffs1), Arr1),
    format('Arr1: ~w~n', [Arr1]),
    py_call(numpy:array(Coeffs2), Arr2),
    format('Arr2: ~w~n', [Arr2]),
    py_call(ReloadedModule:call_function(Conv_mod2,Arr1, Arr2), Result),  % Use the extracted function
    format('Result: ~w~n', [Result]).



% FFT multiplication using Python function
numpy_fft_multiply(Coeffs1, Coeffs2, Result) :-
    ignore(setup_numpy),
    
    % Calculate sizes in Prolog
    length(Coeffs1, Len1),
    length(Coeffs2, Len2),
    ResultLen is Len1 + Len2 - 1,
    next_power_of_2(ResultLen, N),
    
    % Pad lists
    PadLen1 is N - Len1,
    PadLen2 is N - Len2,
    length(Zeros1, PadLen1),
    length(Zeros2, PadLen2),
    maplist(=(0), Zeros1),
    maplist(=(0), Zeros2),
    append(Coeffs1, Zeros1, Padded1),
    append(Coeffs2, Zeros2, Padded2),
    
    % Define FFT function if needed
    py_call(exec("
if 'fft_multiply' not in globals():
    def fft_multiply(c1, c2, result_len):
        import numpy as np
        # Convert to complex arrays
        a1 = np.array(c1, dtype=complex)
        a2 = np.array(c2, dtype=complex)
        # FFT
        fft1 = np.fft.fft(a1)
        fft2 = np.fft.fft(a2)
        # Multiply
        product = fft1 * fft2
        # Inverse FFT
        inv = np.fft.ifft(product)
        # Convert to int mod 2
        real = np.real(inv)
        rounded = np.round(real).astype(int)
        mod = np.mod(rounded, 2)
        # Return trimmed result
        return mod[:result_len].tolist()
"), _),
    
    % Call the function
    py_call(fft_multiply(Padded1, Padded2, ResultLen), Result).

% Simplest working approach
simple_multiply(Coeffs1, Coeffs2, Result) :-
    ignore(setup_numpy),
    numpy_convolve_mod2_func(Coeffs1, Coeffs2, Result).

% Direct polynomial multiplication (fallback)
poly_multiply_direct([], _, [0]) :- !.
poly_multiply_direct(_, [], [0]) :- !.
poly_multiply_direct(Poly1, Poly2, Result) :-
    poly_multiply_accumulate(Poly1, Poly2, 0, [], Result).

poly_multiply_accumulate([], _, _, Acc, Result) :-
    (Acc = [] -> Result = [0] ; Result = Acc).
poly_multiply_accumulate([H1|T1], Poly2, Shift, Acc, Result) :-
    multiply_and_shift(Poly2, H1, Shift, Partial),
    add_polynomials_mod2(Acc, Partial, NewAcc),
    NextShift is Shift + 1,
    poly_multiply_accumulate(T1, Poly2, NextShift, NewAcc, Result).

multiply_and_shift(Poly, Scalar, Shift, Result) :-
    maplist(multiply_mod2(Scalar), Poly, Multiplied),
    length(Zeros, Shift),
    maplist(=(0), Zeros),
    append(Zeros, Multiplied, Result).

multiply_mod2(A, B, R) :-
    R is (A * B) mod 2.

add_polynomials_mod2([], P2, P2) :- !.
add_polynomials_mod2(P1, [], P1) :- !.
add_polynomials_mod2([H1|T1], [H2|T2], [R|RT]) :-
    R is (H1 + H2) mod 2,
    add_polynomials_mod2(T1, T2, RT).

% Simple test
simple_test :-
    format('=== Simple Test ===~n'),
    
    % Test numpy
    format('Test 1: Numpy availability...~n'),
    (catch(
        setup_numpy,
        Error,
        format('  ✗ Setup error: ~w~n', [Error])
    ) -> true ; true),
    
    % Test polynomial multiplication
    Coeffs1 = [1,0,1],
    Coeffs2 = [1,1],
    
    format('Test 2: Convolution (exec)...~n'),
    (catch(
        (numpy_convolve_mod2(Coeffs1, Coeffs2, ConvResult),
         format('  ✓ Result: ~w~n', [ConvResult])),
        ConvError,
        format('  ✗ Error: ~w~n', [ConvError])
    ) -> true ; true),
    
    format('Test 3: Convolution (function)...~n'),
    (catch(
        (numpy_convolve_mod2_func(Coeffs1, Coeffs2, ConvResult2),
         format('  ✓ Result: ~w~n', [ConvResult2])),
        ConvError2,
        format('  ✗ Error: ~w~n', [ConvError2])
    ) -> true ; true),
    
    format('Test 4: FFT...~n'),
    (catch(
        (numpy_fft_multiply(Coeffs1, Coeffs2, FFTResult),
         format('  ✓ Result: ~w~n', [FFTResult])),
        FFTError,
        format('  ✗ Error: ~w~n', [FFTError])
    ) -> true ; true),
    
    format('Test 5: Simple multiply...~n'),
    (catch(
        (simple_multiply(Coeffs1, Coeffs2, SimpleResult),
         format('  ✓ Result: ~w~n', [SimpleResult])),
        SimpleError,
        format('  ✗ Error: ~w~n', [SimpleError])
    ) -> true ; true),
    
    format('Test 6: Direct...~n'),
    poly_multiply_direct(Coeffs1, Coeffs2, DirectResult),
    format('  ✓ Result: ~w~n', [DirectResult]).

% Working polynomial multiplication for Reed-Muller
reed_muller_poly_multiply(Coeffs1, Coeffs2, Result) :-
    % Try numpy convolution first, fall back to direct
    (catch(
        (setup_numpy,
         simple_multiply(Coeffs1, Coeffs2, Result)),
        _,
        poly_multiply_direct(Coeffs1, Coeffs2, Result)
    ) -> true ; poly_multiply_direct(Coeffs1, Coeffs2, Result)).

% Test what really works
test_basic_operations :-
    format('=== Testing Basic Operations ===~n'),
    setup_numpy,
    
    % Test 1: Direct array creation and conversion
    format('Test 1: Direct array to list...~n'),
    py_call(numpy:array([1,2,3]):tolist(), List1),
    format('  Result: ~w~n', [List1]),
    
    % Test 2: Using exec
    format('Test 2: Using exec...~n'),
    py_call(exec("test_var = [4,5,6]"), _),
    py_call(test_var, TestVar),
    format('  Result: ~w~n', [TestVar]),
    
    % Test 3: Function definition and call
    format('Test 3: Function call...~n'),
    py_call(exec("def double(x): return [i*2 for i in x]"), _),
    py_call(double([1,2,3]), Doubled),
    format('  Result: ~w~n', [Doubled]).

simple_dict_test :-
    py_call(dict(), Results),
    format("Results: ~w~n",[Results]),
    py_call(dict('result'=1), UpdatedResults),
    format("Updated Results: ~w~n",[UpdatedResults]),
    UpdatedResults.get('result') = Result1,
    format("Result1: ~w~n",[Result1]).   

dict_test :-
    % Import the module containing our wrapper class
    py_call(importlib:import_module('dict_wrapper'), DictWrapperModule),
    format("DictWrapperModule: ~w~n",[DictWrapperModule]),
    
    % Create our initial dictionary wrapped in the custom class
    py_call(DictWrapperModule:mkDictWrapper(result=1), WrappedDict),
    format("Wrapped Dict: ~w~n",[WrappedDict]),
    
    % Get a value using the wrapper's get method
    py_call(WrappedDict:get('result'), Result1),
    format("Result1: ~w~n",[Result1]),
    
    % Create the update dictionary separately first
    py_call(dict(bla=2), UpdateDict),
    
    % Now we can mutate it using the separately created dictionary
    py_call(WrappedDict:update(UpdateDict), _),
    
    % Verify the mutation worked
    py_call(WrappedDict:get('bla'), Result2),
    format("Result2: ~w~n",[Result2]),
    format("Final Wrapped Dict: ~w~n", [WrappedDict]).

exec_test :-
    % Import the module 
    py_call(importlib:import_module('dict_wrapper'), DictWrapperModule),
    
    % Reload the module to pick up any recent changes
    py_call(importlib:reload(DictWrapperModule), ReloadedModule),
    format("Reloaded Module: ~w~n",[ReloadedModule]),

    % Create a simple Python script
    format(string(PyScript), "
result = 1
", []),

    % Execute the script within Results
    format('About to call exec with: ~w~n', [PyScript]),
    py_call(ReloadedModule:wrapped_exec(PyScript), Results),
    format('Results: ~w~n', [Results]),

    % Extract the computed result
    py_call(Results:get('result'), Result),
    format('Result: ~w~n', [Result]).


    

% Test all
test_all :-
    simple_test,
    nl,
    test_basic_operations.

% Initialization
:- initialization(setup_winpython_env).