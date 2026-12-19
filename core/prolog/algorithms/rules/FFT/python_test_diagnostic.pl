% python_test_diagnostic.pl - Understanding Janus Python object handling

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

% Diagnostic: What happens when we create numpy arrays?
diagnose_numpy_arrays :-
    format('=== Diagnosing Numpy Array Behavior ===~n'),
    setup_numpy,
    
    % Test 1: Create array and inspect
    format('~nTest 1: Creating numpy array...~n'),
    py_call(numpy:array([1,2,3]), Arr1),
    format('  py_call returned: ~w~n', [Arr1]),
    format('  Type check: ~w~n', [is_list(Arr1)]),
    
    % Test 2: What if we store it as a Python variable?
    format('~nTest 2: Storing in Python namespace...~n'),
    py_call(numpy:array([1,2,3]), _),
    py_call(globals()['__builtins__']['_'], LastResult),
    format('  Last result via globals: ~w~n', [LastResult]),
    
    % Test 3: Can we keep it as a reference?
    format('~nTest 3: Type of numpy array...~n'),
    py_call(type(numpy:array([1,2,3])), ArrType),
    format('  Type: ~w~n', [ArrType]),
    
    % Test 4: What about assignment?
    format('~nTest 4: Python assignment...~n'),
    py_call(exec("test_arr = np.array([1,2,3])"), _),
    py_call(test_arr, TestArr),
    format('  test_arr: ~w~n', [TestArr]),
    py_call(type(test_arr), TestArrType),
    format('  type(test_arr): ~w~n', [TestArrType]).

% Guard predicate to check if we got a Prolog list of Python objects
is_python_object_list([H|_]) :-
    atom(H),
    atom_chars(H, Chars),
    append(['<', 'p', 'y', '_'|_], _, Chars).

% Diagnostic: Understanding the conversion issue
diagnose_conversion_issue :-
    format('~n=== Diagnosing Conversion Issue ===~n'),
    setup_numpy,
    
    % Create arrays
    format('~nCreating arrays...~n'),
    py_call(numpy:array([1,0,1]), Arr1),
    py_call(numpy:array([1,1]), Arr2),
    
    % Check what we got
    format('Arr1: ~w~n', [Arr1]),
    format('Arr2: ~w~n', [Arr2]),
    
    % Test if they're Prolog lists of Python objects
    (is_python_object_list(Arr1) ->
        format('✓ Arr1 is a Prolog list of Python objects~n')
    ;   format('✗ Arr1 is something else~n')
    ),
    
    % Try operations
    format('~nTrying numpy operations...~n'),
    
    % This will fail because Arr1 is a Prolog list
    format('Test 1: numpy:convolve on auto-converted arrays...~n'),
    catch(
        py_call(numpy:convolve(Arr1, Arr2), Conv1),
        Error1,
        format('  Error (expected): ~w~n', [Error1])
    ),
    
    % This should work - passing original lists
    format('~nTest 2: numpy:convolve on original lists...~n'),
    catch(
        (py_call(numpy:convolve([1,0,1], [1,1]), Conv2),
         format('  Conv2: ~w~n', [Conv2])),
        Error2,
        format('  Error: ~w~n', [Error2])
    ).

% Explore Python object methods
explore_python_object_methods :-
    format('~n=== Exploring Python Object Methods ===~n'),
    setup_numpy,
    
    % Create a Python list (not numpy array)
    format('~nTest 1: Python list object...~n'),
    py_call(list([1,2,3]), PyList),
    format('  PyList: ~w~n', [PyList]),
    
    % Try list methods
    py_call(PyList:append(4), _),
    format('  After append(4): ~w~n', [PyList]),
    
    % Create numpy array differently
    format('~nTest 2: Numpy array via Python variable...~n'),
    py_call(exec("arr = np.array([1,2,3])"), _),
    py_call(arr, ArrRef),
    format('  arr reference: ~w~n', [ArrRef]),
    
    % Can we call methods on it?
    catch(
        (py_call(arr:tolist(), AsList),
         format('  arr.tolist(): ~w~n', [AsList])),
        Error,
        format('  Error calling tolist: ~w~n', [Error])
    ).

% Test different approaches to array operations
test_array_operation_approaches :-
    format('~n=== Testing Array Operation Approaches ===~n'),
    setup_numpy,
    
    % Approach 1: Direct on lists
    format('~nApproach 1: Direct operations on lists...~n'),
    py_call(numpy:convolve([1,0,1], [1,1]), Conv1),
    format('  Result: ~w~n', [Conv1]),
    format('  Is list: ~w~n', [is_list(Conv1)]),
    
    % Approach 2: Store in Python and operate
    format('~nApproach 2: Store in Python variables...~n'),
    py_call(exec("
a1 = np.array([1,0,1])
a2 = np.array([1,1])
conv = np.convolve(a1, a2)
"), _),
    py_call(conv, ConvRef),
    format('  conv reference: ~w~n', [ConvRef]),
    
    % Can we work with conv?
    catch(
        (py_call(conv:tolist(), ConvList),
         format('  conv.tolist(): ~w~n', [ConvList])),
        Error2,
        format('  Error: ~w~n', [Error2])
    ),
    
    % Approach 3: Return only lists
    format('~nApproach 3: Always convert to list in Python...~n'),
    py_call(numpy:convolve([1,0,1], [1,1]):tolist(), Conv3),
    format('  Result: ~w~n', [Conv3]),
    format('  Is proper list: ~w~n', [is_list(Conv3), Conv3 = [_|_]]).

% Helper to safely operate on numpy results
numpy_safe_operation(NumpyResult, Operation, Result) :-
    % Check if it's already a Prolog list of Python objects
    (is_python_object_list(NumpyResult) ->
        format('  Warning: Got Prolog list of Python objects~n'),
        % Need to handle differently
        fail
    ;   % It's a Python object reference - we can call methods
        py_call(NumpyResult:Operation, Result)
    ).

% Test the safe operation approach
test_safe_operations :-
    format('~n=== Testing Safe Operations ===~n'),
    setup_numpy,
    
    % Get a numpy array result
    py_call(numpy:array([1,2,3]), Arr),
    
    % Try safe operation
    format('Attempting safe tolist()...~n'),
    (numpy_safe_operation(Arr, tolist(), List) ->
        format('  Success: ~w~n', [List])
    ;   format('  Failed - probably got auto-converted list~n')
    ).

% Main diagnostic runner
run_diagnostics :-
    diagnose_numpy_arrays,
    diagnose_conversion_issue,
    explore_python_object_methods,
    test_array_operation_approaches,
    test_safe_operations.

% Simple working approach based on understanding
numpy_convolve_working(Coeffs1, Coeffs2, Result) :-
    setup_numpy,
    % Key insight: pass lists directly, don't store intermediate numpy arrays
    py_call(numpy:mod(numpy:convolve(Coeffs1, Coeffs2), 2):tolist(), Result).

% Test our understanding
test_understanding :-
    format('~n=== Testing Our Understanding ===~n'),
    
    format('Key insights:~n'),
    format('1. numpy:array returns a Prolog list of Python object refs~n'),
    format('2. We cannot call Python methods on Prolog lists~n'),
    format('3. We should either:~n'),
    format('   a) Chain operations before array becomes Prolog list~n'),
    format('   b) Store array in Python namespace and reference it~n'),
    format('   c) Work with lists directly when possible~n'),
    
    format('~nTesting working approach...~n'),
    numpy_convolve_working([1,0,1], [1,1], Result),
    format('Result: ~w~n', [Result]).

% Initialization
:- initialization(setup_winpython_env).