% python_test.pl - Simple Python integration test

:- encoding(utf8).

:- use_module(library(janus)).

% Test basic Python integration
test_python_basics :-
    format('=== Python Integration Test ===~n'),
    
    % Test 1: Get Python working directory
    format('1. Testing Python working directory...~n'),
    catch(
        (py_call(os:getcwd(), CWD),
         format('   Python working directory: ~w~n', [CWD])),
        Error1,
        format('   ERROR: ~w~n', [Error1])
    ),
    
    % Test 2: Get Python module search path
    format('2. Testing Python sys.path...~n'),
    catch(
        (py_call(sys:path, Path),
         format('   Python sys.path: ~w~n', [Path])),
        Error2,
        format('   ERROR: ~w~n', [Error2])
    ),
    
    % Test 3: Get Prolog working directory for comparison
    format('3. Testing Prolog working directory...~n'),
    working_directory(PrologCWD, PrologCWD),
    format('   Prolog working directory: ~w~n', [PrologCWD]),
    
    % Test 4: Check if directories match
    format('4. Comparing directories...~n'),
    py_call(os:getcwd(), PythonCWD),
    (PrologCWD = PythonCWD ->
        format('   ✓ Directories match~n')
    ;   format('   ✗ Directory mismatch:~n'),
        format('     Prolog: ~w~n', [PrologCWD]),
        format('     Python: ~w~n', [PythonCWD])
    ).

% Test if we can import and use a simple Python module
test_python_import :-
    format('~n=== Python Import Test ===~n'),
    
    % Test importing standard library modules
    format('1. Testing os module import...~n'),
    catch(
        py_call(os:name, OSName),
        ImportError1,
        (format('   Import failed: ~w~n', [ImportError1]), fail)
    ),
    format('   ✓ os.name = ~w~n', [OSName]),
    
    % Test importing sys module
    format('2. Testing sys module import...~n'),
    catch(
        py_call(sys:version_info, Version),
        ImportError2,
        (format('   Import failed: ~w~n', [ImportError2]), fail)
    ),
    format('   ✓ Python version: ~w~n', [Version]).

% Run all tests
run_all_tests :-
    format('=== Python Integration Tests with Verification ===~n'),
    
    % Store found Python paths for later use
    retractall(found_python_path(_, _)),
    
    % Run basic tests
    run_basic_tests,
    
    % Find and test Python executables
    find_and_test_python_executables,
    
    % Report summary ONCE
    report_python_summary,
    
    format('~n=== All Tests Complete ===~n').

% Helper predicates
run_basic_tests :-
    format('~n--- Running Basic Tests ---~n'),
    TestList = [
        (test_python_basics, 'Basic Python Integration'),
        (test_python_import, 'Python Import Test'),
        (test_python_path_resolution, 'Python Path Resolution'),
        (test_direct_python_command, 'Direct Python Command')
    ],
    
    member((Test, Description), TestList),
    format('Testing ~w...~n', [Description]),
    catch(
        (call(Test), format('  ✓ PASSED~n')),
        Error,
        format('  ✗ FAILED: ~w~n', [Error])
    ),
    fail.
run_basic_tests.

find_and_test_python_executables :-
    format('~n--- Finding Python Executables ---~n'),
    
    % Try method 1: Search for executable
    (catch(
        find_actual_python_executable(Path1),
        _,
        fail
    ) ->
        format('Method 1 - Found via search: ~w~n', [Path1]),
        assertz(found_python_path(search, Path1)),
        test_python_executable(Path1, 'search method')
    ;   format('Method 1 - Search method failed~n')
    ),
    
    % Try method 2: Which command
    (catch(
        find_python_with_which(Path2),
        _,
        fail
    ) ->
        format('Method 2 - Found via which: ~w~n', [Path2]),
        assertz(found_python_path(which, Path2)),
        test_python_executable(Path2, 'which method')
    ;   format('Method 2 - Which method failed~n')
    ).

test_python_executable(PythonPath, Method) :-
    format('  Testing Python found via ~w...~n', [Method]),
    catch(
        test_found_python(PythonPath),
        Error,
        format('  ✗ Python test failed: ~w~n', [Error])
    ).

report_python_summary :-
    format('~n--- Python Executable Summary ---~n'),
    (found_python_path(Method, Path) ->
        format('Found via ~w: ~w~n', [Method, Path]),
        fail
    ;   format('No Python executables found~n')
    ).

% Dynamic predicate to store found paths
:- dynamic(found_python_path/2).


% Auto-run tests when file is loaded

% Test current path resolution
test_python_path_resolution :-
    format('=== Testing Python Path Resolution ===~n'),
    
    % Test what path(python3) resolves to
    format('1. Testing path(python3)...~n'),
    catch(
        absolute_file_name(path(python3), Python3Path),
        Error1,
        (format('   path(python3) failed: ~w~n', [Error1]), fail)
    ),
    format('   path(python3) resolves to: ~w~n', [Python3Path]),
    
    % Test if that path exists
    (exists_file(Python3Path) ->
        format('   ✓ File exists~n')
    ;   format('   ✗ File does not exist~n')
    ),
    
    % Test what path(python) resolves to
    format('2. Testing path(python)...~n'),
    catch(
        absolute_file_name(path(python), PythonPath),
        Error2,
        (format('   path(python) failed: ~w~n', [Error2]), fail)
    ),
    format('   path(python) resolves to: ~w~n', [PythonPath]),
    
    % Test if that path exists
    (exists_file(PythonPath) ->
        format('   ✓ File exists~n')
    ;   format('   ✗ File does not exist~n')
    ).

% Find the actual Python executable using 'where' command (Windows)
find_actual_python_executable(PythonPath) :-
    format('=== Finding Actual Python Executable ===~n'),
    
    % Use 'where' command to find python.exe
    format('1. Searching for python.exe...~n'),
    catch(
        process_create(path(where), ['python.exe'], 
                       [stdout(pipe(Stream1)), stderr(null)]),
        _Error1,
        fail
    ),
    read_string(Stream1, _, WhereOutput),
    close(Stream1),
    
    % Parse the first line (first found executable)
    split_string(WhereOutput, '\n', ' \t\r', Lines),
    (Lines = [FirstLine|_] ->
        atom_string(PythonPath, FirstLine),
        format('   Found: ~w~n', [PythonPath])
    ;   format('   No python.exe found in PATH~n'),
        fail
    ).

% Alternative: Use 'which' command (if available)
find_python_with_which(PythonPath) :-
    format('2. Trying with which command...~n'),
    catch(
        process_create(path(which), ['python'], 
                       [stdout(pipe(Stream)), stderr(null)]),
        _Error,
        fail
    ),
    read_string(Stream, _, WhichOutput),
    close(Stream),
    atom_string(PythonPath, WhichOutput).

% Test Python version using found executable
% Fix the test_found_python predicate to show output properly
% Fix the output formatting in test_found_python
test_found_python(PythonPath) :-
    format('=== Testing Found Python ===~n'),
    format('Testing Python at: ~w~n', [PythonPath]),
    
    % Test version
    catch(
        process_create(PythonPath, ['--version'], 
                       [stdout(pipe(Stream)), stderr(pipe(ErrStream))]),
        ProcessError,
        (format('   Process creation failed: ~w~n', [ProcessError]), fail)
    ),
    read_string(Stream, _, VersionOut),
    read_string(ErrStream, _, VersionErr),
    close(Stream),
    close(ErrStream),
    
    % Version output
    (VersionOut \= '' ->
        format('   Python version (stdout): ~w~n', [VersionOut])
    ; VersionErr \= '' ->
        format('   Python version (stderr): ~w~n', [VersionErr])
    ; format('   No version output~n')
    ),
    
    % Test basic functionality - fix the missing output
    format('   Testing basic Python execution...~n'),
    catch(
        process_create(PythonPath, ['-c', 'print("Hello from detected Python!")'], 
                       [stdout(pipe(Stream2)), stderr(pipe(ErrStream2))]),
        ProcessError2,
        (format('   Basic test failed: ~w~n', [ProcessError2]), fail)
    ),
    read_string(Stream2, _, HelloOutput),
    read_string(ErrStream2, _, HelloError),
    close(Stream2),
    close(ErrStream2),
    
    % Fix: Actually show the output
    (HelloOutput \= '' ->
        format('   ✓ Output: ~w~n', [HelloOutput])
    ; HelloError \= '' ->
        format('   ✗ Error: ~w~n', [HelloError])
    ; format('   ✗ No output from basic test~n')
    ).




% Fix the direct Python command test
test_direct_python_command :-
    format('=== Testing Direct Python Command ===~n'),
    
    % Test if 'python' works directly
    format('Testing direct python command...~n'),
    catch(
        process_create(python, ['--version'], 
                       [stdout(pipe(Stream)), stderr(pipe(ErrStream))]),
        ProcessError,
        (format('   Direct python command failed: ~w~n', [ProcessError]), 
         format('   This is expected if python is not in PATH~n'),
         fail)
    ),
    read_string(Stream, _, VersionOut),
    read_string(ErrStream, _, VersionErr),
    close(Stream),
    close(ErrStream),
    
    format('   Version output: ~w~n', [VersionOut]),
    (VersionErr \= '' ->
        format('   Version error: ~w~n', [VersionErr])
    ; true
    ),
    
    % If direct command works, indicate success
    (VersionOut \= '' ; VersionErr \= '') ->
    format('   ✓ Direct python command works~n')
    ;   format('   ✗ Direct python command failed (expected)~n').

% Fix the main test runner to ensure it returns true
run_all_tests :-
    format('=== Python Integration Tests with Verification ===~n'),
    
    % Store found Python paths for later use
    retractall(found_python_path(_, _)),
    
    % Run basic tests
    run_basic_tests,
    
    % Find and test Python executables
    find_and_test_python_executables,
    
    % Report summary
    report_python_summary,
    
    format('~n=== All Tests Complete ===~n').

% Make sure run_basic_tests always succeeds
run_basic_tests :-
    format('~n--- Running Basic Tests ---~n'),
    TestList = [
        (test_python_basics, 'Basic Python Integration'),
        (test_python_import, 'Python Import Test'),
        (test_python_path_resolution, 'Python Path Resolution'),
        (test_direct_python_command, 'Direct Python Command')
    ],
    
    forall(
        member((Test, Description), TestList),
        (format('Testing ~w...~n', [Description]),
         catch(
             (call(Test), format('  ✓ PASSED~n')),
             Error,
             format('  ✗ FAILED: ~w~n', [Error])
         ))
    ).

% Fix the executable finding to ensure it always succeeds
find_and_test_python_executables :-
    format('~n--- Finding Python Executables ---~n'),
    
    % Try method 1: Search for executable
    (catch(
        find_actual_python_executable(Path1),
        Error1,
        (format('Method 1 - Search failed: ~w~n', [Error1]), fail)
    ) ->
        format('Method 1 - Found via search: ~w~n', [Path1]),
        assertz(found_python_path(search, Path1)),
        catch(
            test_python_executable(Path1, 'search method'),
            TestError1,
            format('  Testing failed: ~w~n', [TestError1])
        )
    ;   format('Method 1 - Search method failed~n')
    ),
    
    % Try method 2: Which command
    (catch(
        find_python_with_which(Path2),
        Error2,
        (format('Method 2 - Which failed: ~w~n', [Error2]), fail)
    ) ->
        format('Method 2 - Found via which: ~w~n', [Path2]),
        assertz(found_python_path(which, Path2)),
        catch(
            test_python_executable(Path2, 'which method'),
            TestError2,
            format('  Testing failed: ~w~n', [TestError2])
        )
    ;   format('Method 2 - Which method failed~n')
    ).

% Fix test_python_executable to handle errors gracefully
test_python_executable(PythonPath, Method) :-
    format('  Testing Python found via ~w...~n', [Method]),
    catch(
        test_found_python(PythonPath),
        Error,
        format('  ✗ Python test failed: ~w~n', [Error])
    ).

% Fix report_python_summary to always succeed
% Fix duplicate summary by removing one call
report_python_summary :-
    format('~n--- Python Executable Summary ---~n'),
    (found_python_path(_, _) ->
        forall(
            found_python_path(Method, Path),
            format('Found via ~w: ~w~n', [Method, Path])
        )
    ;   format('No Python executables found~n')
    ).


% Test FFT module import using the detected Python
test_fft_module_import :-
    format('~n=== Testing FFT Module Import ===~n'),
    
    % Get the detected Python executable
    (found_python_path(search, PythonPath) ->
        format('Using Python: ~w~n', [PythonPath])
    ;   format('No Python executable found~n'), fail
    ),
    
    % Test basic module import
    format('Testing fft_boolean module import...~n'),
    catch(
        process_create(PythonPath,
                       ['-c', 'from fft_boolean import multiply_polynomials; print("Module imported successfully")'],
                       [stdout(pipe(OutStream)), stderr(pipe(ErrStream))]),
        ProcessError,
        (format('Process creation failed: ~w~n', [ProcessError]), fail)
    ),
    
    read_string(OutStream, _, StdOut),
    read_string(ErrStream, _, StdErr),
    close(OutStream),
    close(ErrStream),
    
    format('Import stdout: ~w~n', [StdOut]),
    (StdErr \= '' ->
        format('Import stderr: ~w~n', [StdErr])
    ; true
    ),
    
    % Test actual function call
    (StdOut \= '', StdErr = '' ->
        format('✓ Module import successful, testing function...~n'),
        test_fft_function_call(PythonPath)
    ;   format('✗ Module import failed~n')
    ).

% Test actual FFT function call
test_fft_function_call(PythonPath) :-
    format('Testing FFT function call...~n'),
    
    PythonScript = 'from fft_boolean import multiply_polynomials; result = multiply_polynomials([1,0,1], [1,1]); print(f"Result: {result}")',
    
    catch(
        process_create(PythonPath,
                       ['-c', PythonScript],
                       [stdout(pipe(OutStream)), stderr(pipe(ErrStream))]),
        ProcessError,
        (format('Function test process creation failed: ~w~n', [ProcessError]), fail)
    ),
    
    read_string(OutStream, _, FuncStdOut),
    read_string(ErrStream, _, FuncStdErr),
    close(OutStream),
    close(ErrStream),
    
    format('Function stdout: ~w~n', [FuncStdOut]),
    (FuncStdErr \= '' ->
        format('Function stderr: ~w~n', [FuncStdErr])
    ; true
    ),
    
    (FuncStdOut \= '', FuncStdErr = '' ->
        format('✓ FFT function call successful~n')
    ;   format('✗ FFT function call failed~n')
    ).

% Fixed FFT module import test with better error handling
test_fft_module_import :-
    format('~n=== Testing FFT Module Import ===~n'),
    
    % Get the detected Python executable
    (found_python_path(search, PythonPath) ->
        format('Using Python: ~w~n', [PythonPath])
    ;   format('No Python executable found~n'), fail
    ),
    
    % First check if fft_boolean.py exists
    format('Checking if fft_boolean.py exists...~n'),
    py_call(os:getcwd(), PythonCWD),
    atom_concat(PythonCWD, '\\fft_boolean.py', FFTFile),
    (py_call('os.path.exists'(FFTFile), true) ->
        format('✓ fft_boolean.py found at: ~w~n', [FFTFile])
    ;   format('✗ fft_boolean.py NOT found at: ~w~n', [FFTFile]),
        format('Creating fft_boolean.py...~n'),
        create_fft_boolean_module
    ),
    
    % Test basic module import with better error handling
    format('Testing fft_boolean module import...~n'),
    catch(
        (process_create(PythonPath,
                       ['-c', 'from fft_boolean import multiply_polynomials; print("Module imported successfully")'],
                       [stdout(pipe(OutStream)), stderr(pipe(ErrStream)), process(PID)]),
         process_wait(PID, Status)),
        ProcessError,
        (format('Process creation failed: ~w~n', [ProcessError]), fail)
    ),
    
    % Read output with proper error handling
    catch(read_string(OutStream, _, StdOut), _, (StdOut = '')),
    catch(read_string(ErrStream, _, StdErr), _, (StdErr = '')),
    catch(close(OutStream), _, true),
    catch(close(ErrStream), _, true),
    
    format('Import stdout: ~w~n', [StdOut]),
    format('Import stderr: ~w~n', [StdErr]),
    format('Process status: ~w~n', [Status]),
    
    % Test actual function call if import succeeded
    (Status = exit(0) ->
        format('✓ Module import successful, testing function...~n'),
        test_fft_function_call(PythonPath)
    ;   format('✗ Module import failed with status: ~w~n', [Status]),
        format('   This likely means fft_boolean.py has errors or missing dependencies~n')
    ).

% Create the fft_boolean.py module if it doesn't exist
create_fft_boolean_module :-
    py_call(os:getcwd(), CWD),
    atom_concat(CWD, '\\fft_boolean.py', ModuleFile),
    format('Creating fft_boolean.py at: ~w~n', [ModuleFile]),
    
    open(ModuleFile, write, Stream),
    write(Stream, 
'import numpy as np
from numpy.fft import fft, ifft

def multiply_polynomials(poly1, poly2):
    """Multiply two polynomials using FFT over GF(2)"""
    if not poly1 or not poly2:
        return [0]
    
    # Convert to numerical coefficients
    coeffs1 = [1 if x != 0 else 0 for x in poly1]
    coeffs2 = [1 if x != 0 else 0 for x in poly2]
    
    # Pad to power of 2 for FFT
    n = 1
    while n < len(coeffs1) + len(coeffs2) - 1:
        n *= 2
    
    # Pad with zeros
    padded1 = coeffs1 + [0] * (n - len(coeffs1))
    padded2 = coeffs2 + [0] * (n - len(coeffs2))
    
    # FFT multiplication
    fft1 = fft(padded1)
    fft2 = fft(padded2)
    product_fft = fft1 * fft2
    
    # Inverse FFT and reduce mod 2
    result = ifft(product_fft).real
    result_length = len(coeffs1) + len(coeffs2) - 1
    return [int(round(coeff)) % 2 for coeff in result[:result_length]]

# Test the function
if __name__ == "__main__":
    print("Testing FFT function...")
    result = multiply_polynomials([1, 0, 1], [1, 1])
    print(f"Test result: {result}")
'),
    close(Stream),
    format('✓ Created fft_boolean.py~n').

% Enhanced function call test
test_fft_function_call(PythonPath) :-
    format('Testing FFT function call...~n'),
    
    PythonScript = 'from fft_boolean import multiply_polynomials; result = multiply_polynomials([1,0,1], [1,1]); print(f"Result: {result}")',
    
    catch(
        (process_create(PythonPath,
                       ['-c', PythonScript],
                       [stdout(pipe(OutStream)), stderr(pipe(ErrStream)), process(PID)]),
         process_wait(PID, FuncStatus)),
        ProcessError,
        (format('Function test process creation failed: ~w~n', [ProcessError]), fail)
    ),
    
    catch(read_string(OutStream, _, FuncStdOut), _, (FuncStdOut = '')),
    catch(read_string(ErrStream, _, FuncStdErr), _, (FuncStdErr = '')),
    catch(close(OutStream), _, true),
    catch(close(ErrStream), _, true),
    
    format('Function stdout: ~w~n', [FuncStdOut]),
    format('Function stderr: ~w~n', [FuncStdErr]),
    format('Function status: ~w~n', [FuncStatus]),
    
    (FuncStatus = exit(0) ->
        format('✓ FFT function call successful~n')
    ;   format('✗ FFT function call failed with status: ~w~n', [FuncStatus])
    ).

% Test numpy availability in subprocess
test_numpy_in_subprocess :-
    format('~n=== Testing Numpy in Subprocess ===~n'),
    
    (found_python_path(search, PythonPath) ->
        format('Testing numpy with Python: ~w~n', [PythonPath])
    ;   format('No Python executable found~n'), fail
    ),
    
    catch(
        (process_create(PythonPath,
                       ['-c', 'import numpy; print(f"Numpy version: {numpy.__version__}")'],
                       [stdout(pipe(OutStream)), stderr(pipe(ErrStream)), process(PID)]),
         process_wait(PID, Status)),
        ProcessError,
        (format('Numpy test process creation failed: ~w~n', [ProcessError]), fail)
    ),
    
    catch(read_string(OutStream, _, StdOut), _, (StdOut = '')),
    catch(read_string(ErrStream, _, StdErr), _, (StdErr = '')),
    catch(close(OutStream), _, true),
    catch(close(ErrStream), _, true),
    
    format('Numpy stdout: ~w~n', [StdOut]),
    format('Numpy stderr: ~w~n', [StdErr]),
    format('Numpy status: ~w~n', [Status]),
    
    (Status = exit(0) ->
        format('✓ Numpy is available in subprocess~n')
    ;   format('✗ Numpy is NOT available in subprocess~n')
    ).

% Get WinPython environment variables from current Prolog session
get_winpython_env(EnvVars) :-
    format('=== Reading WinPython Environment from Current Session ===~n'),
    
    % List of WinPython environment variables to capture
    WinPyVars = ['WINPYDIRBASE', 'WINPYDIR', 'PYTHON', 'WINPYVER', 
                 'HOME', 'JUPYTER_DATA_DIR', 'JUPYTER_CONFIG_DIR', 
                 'WINPYARCH', 'PATH', 'PYTHONPATH'],
    
    % Get each environment variable
    findall(Var=Value, 
            (member(Var, WinPyVars),
             getenv(Var, Value),
             format('  ~w = ~w~n', [Var, Value])), 
            EnvVars),
    
    format('Captured ~w environment variables~n', [length(EnvVars)]).

% Test what environment variables are available
show_current_environment :-
    format('=== Current Environment Variables ===~n'),
    
    % Common WinPython variables
    WinPyVars = ['WINPYDIRBASE', 'WINPYDIR', 'PYTHON', 'WINPYVER', 
                 'HOME', 'JUPYTER_DATA_DIR', 'PATH', 'PYTHONPATH'],
    
    forall(member(Var, WinPyVars),
           (getenv(Var, Value) ->
               format('✓ ~w = ~w~n', [Var, Value])
           ;   format('✗ ~w not set~n', [Var])
           )).

% Test Python using inherited WinPython environment
test_python_with_inherited_env :-
    format('~n=== Testing Python with Inherited Environment ===~n'),
    
    % Get the Python executable from environment or found path
    (getenv('PYTHON', PythonPath) ->
        format('Using PYTHON from environment: ~w~n', [PythonPath])
    ; found_python_path(search, PythonPath) ->
        format('Using found Python path: ~w~n', [PythonPath])
    ;   format('No Python executable available~n'), fail
    ),
    
    % Get all current environment variables to pass to subprocess
    get_winpython_env(EnvVars),
    
    % Test basic Python execution
    format('Testing basic Python with inherited environment...~n'),
    catch(
        process_create(PythonPath,
                       ['-c', 'import sys; print("Python executable:", sys.executable)'],
                       [stdout(pipe(OutStream)), stderr(pipe(ErrStream)), 
                        process(PID), env(EnvVars)]),
        ProcessError,
        (format('Process creation failed: ~w~n', [ProcessError]), fail)
    ),
    
    process_wait(PID, Status),
    catch(read_string(OutStream, _, StdOut), _, (StdOut = '')),
    catch(read_string(ErrStream, _, StdErr), _, (StdErr = '')),
    catch(close(OutStream), _, true),
    catch(close(ErrStream), _, true),
    
    format('Basic test stdout: ~w~n', [StdOut]),
    (StdErr \= '' -> format('Basic test stderr: ~w~n', [StdErr]) ; true),
    format('Status: ~w~n', [Status]).

% Test numpy with inherited environment
test_numpy_with_inherited_env :-
    format('~n=== Testing Numpy with Inherited Environment ===~n'),
    
    (getenv('PYTHON', PythonPath) ->
        true
    ; found_python_path(search, PythonPath) ->
        true
    ;   format('No Python executable available~n'), fail
    ),
    
    get_winpython_env(EnvVars),
    
    format('Testing numpy import...~n'),
    catch(
        process_create(PythonPath,
                       ['-c', 'import numpy; print("Numpy version:", numpy.__version__); print("Numpy location:", numpy.__file__)'],
                       [stdout(pipe(OutStream)), stderr(pipe(ErrStream)), 
                        process(PID), env(EnvVars)]),
        ProcessError,
        (format('Numpy test process creation failed: ~w~n', [ProcessError]), fail)
    ),
    
    process_wait(PID, Status),
    catch(read_string(OutStream, _, StdOut), _, (StdOut = '')),
    catch(read_string(ErrStream, _, StdErr), _, (StdErr = '')),
    catch(close(OutStream), _, true),
    catch(close(ErrStream), _, true),
    
    format('Numpy stdout: ~w~n', [StdOut]),
    (StdErr \= '' -> format('Numpy stderr: ~w~n', [StdErr]) ; true),
    format('Numpy status: ~w~n', [Status]),
    
    (Status = exit(0) ->
        format('✓ Numpy working with inherited environment~n')
    ;   format('✗ Numpy failed with inherited environment~n')
    ).

% Test FFT module with inherited environment
test_fft_with_inherited_env :-
    format('~n=== Testing FFT Module with Inherited Environment ===~n'),
    
    (getenv('PYTHON', PythonPath) ->
        true
    ; found_python_path(search, PythonPath) ->
        true
    ;   format('No Python executable available~n'), fail
    ),
    
    get_winpython_env(EnvVars),
    working_directory(CWD, CWD),
    
    % Test FFT module import and function
    format('Testing FFT module...~n'),
    format(atom(FFTScript), 
           'import sys; sys.path.insert(0, "~w"); from fft_boolean import multiply_polynomials; result = multiply_polynomials([1,0,1], [1,1]); print("FFT Result:", result)', 
           [CWD]),
    
    catch(
        process_create(PythonPath,
                       ['-c', FFTScript],
                       [stdout(pipe(OutStream)), stderr(pipe(ErrStream)), 
                        process(PID), env(EnvVars)]),
        ProcessError,
        (format('FFT test process creation failed: ~w~n', [ProcessError]), fail)
    ),
    
    process_wait(PID, Status),
    catch(read_string(OutStream, _, StdOut), _, (StdOut = '')),
    catch(read_string(ErrStream, _, StdErr), _, (StdErr = '')),
    catch(close(OutStream), _, true),
    catch(close(ErrStream), _, true),
    
    format('FFT stdout: ~w~n', [StdOut]),
    (StdErr \= '' -> format('FFT stderr: ~w~n', [StdErr]) ; true),
    format('FFT status: ~w~n', [Status]),
    
    (Status = exit(0) ->
        format('✓ FFT module working with inherited environment~n')
    ;   format('✗ FFT module failed with inherited environment~n')
    ).

% Generic Python subprocess runner with inherited environment
run_python_with_inherited_env(PythonScript, StdOut, StdErr, Status) :-
    (getenv('PYTHON', PythonPath) ->
        true
    ; found_python_path(search, PythonPath) ->
        true
    ;   format('No Python executable available~n'), fail
    ),
    
    get_winpython_env(EnvVars),
    
    catch(
        process_create(PythonPath,
                       ['-c', PythonScript],
                       [stdout(pipe(OutStream)), stderr(pipe(ErrStream)), 
                        process(PID), env(EnvVars)]),
        ProcessError,
        (format('Python subprocess failed: ~w~n', [ProcessError]), fail)
    ),
    
    process_wait(PID, Status),
    catch(read_string(OutStream, _, StdOut), _, (StdOut = '')),
    catch(read_string(ErrStream, _, StdErr), _, (StdErr = '')),
    catch(close(OutStream), _, true),
    catch(close(ErrStream), _, true).

% Test if Janus can access numpy directly
test_janus_numpy :-
    format('=== Testing Numpy via Janus ===~n'),
    
    catch(
        py_call(numpy:__version__, Version),
        Error,
        (format('Janus numpy import failed: ~w~n', [Error]), fail)
    ),
    format('✓ Numpy via Janus: ~w~n', [Version]).

% Create FFT function using Janus
python_fft_multiply_janus(Coeffs1, Coeffs2, Result) :-
    % Ensure numpy is available
    py_call(numpy:fft:fft, _),  % Test if numpy.fft is available
    
    % Convert inputs to numpy arrays
    py_call(numpy:array(Coeffs1), Array1),
    py_call(numpy:array(Coeffs2), Array2),
    
    % Calculate result size and pad
    py_call(len(Array1), Len1),
    py_call(len(Array2), Len2),
    ResultLen is Len1 + Len2 - 1,
    
    % Find next power of 2
    next_power_of_2(ResultLen, N),
    
    % Pad arrays
    py_call(numpy:pad(Array1, (0, N - Len1)), Padded1),
    py_call(numpy:pad(Array2, (0, N - Len2)), Padded2),
    
    % FFT multiplication
    py_call(numpy:fft:fft(Padded1), FFT1),
    py_call(numpy:fft:fft(Padded2), FFT2),
    py_call(FFT1 * FFT2, ProductFFT),
    py_call(numpy:fft:ifft(ProductFFT), InverseFFT),
    
    % Get real part and convert to integers mod 2
    py_call(InverseFFT:real, RealResult),
    py_call(numpy:round(RealResult), RoundedResult),
    py_call(RoundedResult:astype('int'), IntResult),
    py_call(IntResult % 2, ModResult),
    
    % Take only the relevant length
    py_call(ModResult[:ResultLen], FinalResult),
    py_call(FinalResult:tolist(), Result).

% Helper to find next power of 2
next_power_of_2(N, PowerOf2) :-
    next_power_of_2(N, 1, PowerOf2).

next_power_of_2(N, Acc, Acc) :-
    Acc >= N, !.
next_power_of_2(N, Acc, Result) :-
    NewAcc is Acc * 2,
    next_power_of_2(N, NewAcc, Result).

% Test the complete Janus FFT
test_janus_fft :-
    format('=== Testing Complete FFT via Janus ===~n'),
    test_janus_numpy,
    
    % Test FFT multiplication
    format('Testing FFT multiplication: [1,0,1] * [1,1]~n'),
    catch(
        python_fft_multiply_janus([1,0,1], [1,1], Result),
        Error,
        (format('FFT failed: ~w~n', [Error]), fail)
    ),
    format('✓ FFT Result: ~w~n', [Result]).

% Reed-Muller multiplication using Janus (no subprocess issues!)
reed_muller_multiply_janus(BoolFunc1, BoolFunc2, Result) :-
    debug(reed_muller, 'Reed-Muller multiply: ~w * ~w', [BoolFunc1, BoolFunc2]),
    
    % Convert to polynomials
    boolean_to_polynomial(BoolFunc1, Poly1),
    boolean_to_polynomial(BoolFunc2, Poly2),
    debug(reed_muller, 'Polynomials: ~w, ~w', [Poly1, Poly2]),
    
    % Convert to coefficients
    anf_to_coefficients(Poly1, Coeffs1),
    anf_to_coefficients(Poly2, Coeffs2),
    debug(reed_muller, 'Coefficients: ~w, ~w', [Coeffs1, Coeffs2]),
    
    % Try Janus FFT
    (catch(
        python_fft_multiply_janus(Coeffs1, Coeffs2, ProductCoeffs),
        FFTError,
        (debug(reed_muller, 'Janus FFT failed: ~w', [FFTError]), fail)
    ) ->
        debug(reed_muller, 'Janus FFT succeeded: ~w', [ProductCoeffs]),
        coefficients_to_anf(ProductCoeffs, ProductANF),
        polynomial_to_boolean(ProductANF, Result)
    ;   % Fall back to direct polynomial multiplication
        debug(reed_muller, 'Using direct polynomial multiplication fallback', []),
        poly_multiply(Poly1, Poly2, ProductPoly),
        polynomial_to_boolean(ProductPoly, Result)
    ),
    debug(reed_muller, 'Final result: ~w', [Result]).

% Check which Python environment Janus is actually using
diagnose_janus_python :-
    format('=== Janus Python Environment Diagnosis ===~n'),
    
    % Check Python version and executable path
    catch(py_call(sys:version, Version), _, (Version = 'unavailable')),
    catch(py_call(sys:executable, Executable), _, (Executable = 'unavailable')),
    catch(py_call(sys:path, Path), _, (Path = 'unavailable')),
    
    format('Janus Python version: ~w~n', [Version]),
    format('Janus Python executable: ~w~n', [Executable]),
    format('Janus Python path length: ~w~n', [Path]),
    
    % Check if we can see any of the WinPython paths
    (py_call(sys:path, SysPath) ->
        (member('C:\\WPy64-31050\\python-3.10.5.amd64\\lib\\site-packages', SysPath) ->
            format('✓ WinPython site-packages found in Janus sys.path~n')
        ;   format('✗ WinPython site-packages NOT in Janus sys.path~n')
        )
    ;   format('Cannot access Janus sys.path~n')
    ).

% Add WinPython paths to Janus Python
setup_janus_winpython :-
    format('=== Adding WinPython to Janus ===~n'),
    
    % Add WinPython site-packages to Janus sys.path
    WinPySitePackages = 'C:\\WPy64-31050\\python-3.10.5.amd64\\lib\\site-packages',
    
    catch(
        py_call(sys:path:insert(0, WinPySitePackages), _),
        Error1,
        (format('Failed to add site-packages: ~w~n', [Error1]), fail)
    ),
    format('Added WinPython site-packages to Janus~n'),
    
    % Test if numpy is now available
    catch(
        py_call(numpy:__version__, Version),
        Error2,
        (format('Numpy still not available: ~w~n', [Error2]), fail)
    ),
    format('✓ Numpy now available via Janus: ~w~n', [Version]).

% Test FFT with Janus after adding WinPython paths
test_janus_fft_fixed :-
    format('=== Testing FFT with Fixed Janus ===~n'),
    
    % First diagnose the environment
    diagnose_janus_python,
    
    % Try to fix it by adding WinPython
    (catch(setup_janus_winpython, SetupError, 
           (format('Setup failed: ~w~n', [SetupError]), fail)) ->
        format('WinPython successfully added to Janus~n'),
        
        % Now test the FFT
        catch(
            python_fft_multiply_janus([1,0,1], [1,1], Result),
            FFTError,
            (format('FFT failed: ~w~n', [FFTError]), fail)
        ),
        format('✓ FFT Result via Janus: ~w~n', [Result])
    ;   format('Could not add WinPython to Janus, using fallback~n'),
        format('Falling back to direct polynomial multiplication~n')
    ).

% Fixed setup for WinPython in Janus
setup_janus_winpython_fixed :-
    format('=== Adding WinPython to Janus (Fixed) ===~n'),
    
    % Add WinPython site-packages to Janus sys.path  
    WinPySitePackages = 'C:\\WPy64-31050\\python-3.10.5.amd64\\lib\\site-packages',
    
    % Check current sys.path
    py_call(sys:path, CurrentPath),
    format('Current Janus sys.path length: ~w~n', [CurrentPath]),
    
    % Add WinPython to the beginning of sys.path
    py_call(sys:path:insert(0, WinPySitePackages), _),
    format('Added WinPython site-packages: ~w~n', [WinPySitePackages]),
    
    % Verify it was added
    py_call(sys:path, NewPath),
    (member(WinPySitePackages, NewPath) ->
        format('✓ WinPython path successfully added~n')
    ;   format('✗ WinPython path not found in sys.path~n')
    ),
    
    % Test numpy import with proper error handling
    format('Testing numpy import...~n'),
    catch(
        (py_call(numpy, _),  % Just import the module
         py_call(numpy:'__version__', Version),
         format('✓ Numpy available via Janus: ~w~n', [Version])
        ),
        Error,
        (format('✗ Numpy import failed: ~w~n', [Error]),
         format('Checking if numpy is in WinPython site-packages...~n'),
         check_numpy_location)
    ).

% Check if numpy exists in the WinPython directory
check_numpy_location :-
    WinPyNumpy = 'C:\\WPy64-31050\\python-3.10.5.amd64\\lib\\site-packages\\numpy',
    (exists_directory(WinPyNumpy) ->
        format('✓ Numpy directory found at: ~w~n', [WinPyNumpy])
    ;   format('✗ Numpy directory not found at: ~w~n', [WinPyNumpy])
    ).

% Test the complete Janus FFT pipeline
test_janus_fft_complete :-
    format('=== Complete Janus FFT Test ===~n'),
    
    % Set up WinPython in Janus
    setup_janus_winpython_fixed,
    
    % Test if numpy works
    (catch(py_call(numpy:'__version__', _), _, fail) ->
        format('Numpy available, testing FFT...~n'),
        test_numpy_fft_operations
    ;   format('Numpy not available, using pure Prolog fallback...~n'),
        test_pure_prolog_reed_muller
    ).

% Test specific numpy FFT operations
test_numpy_fft_operations :-
    format('Testing numpy FFT operations...~n'),
    
    % Test basic numpy array creation
    catch(
        (py_call(numpy:array([1,0,1]), Array1),
         py_call(numpy:array([1,1]), Array2),
         format('✓ Numpy arrays created~n')),
        ArrayError,
        (format('✗ Array creation failed: ~w~n', [ArrayError]), fail)
    ),
    
    % Test FFT functions
    catch(
        (py_call(numpy:fft:fft([1,0,1,0]), FFTResult),
         format('✓ FFT function works: ~w~n', [FFTResult])),
        FFTError,
        (format('✗ FFT function failed: ~w~n', [FFTError]), fail)
    ).

% Pure Prolog Reed-Muller implementation (fallback)
test_pure_prolog_reed_muller :-
    format('=== Pure Prolog Reed-Muller Implementation ===~n'),
    
    % Test cases
    TestCases = [
        ((a v b), (c v d), 'Basic disjunction multiplication'),
        ((a & b), (c & d), 'Basic conjunction multiplication'),
        ((~ a), b, 'Negation and variable'),
        (a, b, 'Simple variables')
    ],
    
    forall(
        member((Expr1, Expr2, Description), TestCases),
        (format('~w: (~w) * (~w)~n', [Description, Expr1, Expr2]),
         catch(
             (boolean_to_polynomial(Expr1, Poly1),
              boolean_to_polynomial(Expr2, Poly2),
              poly_multiply(Poly1, Poly2, ProductPoly),
              polynomial_to_boolean(ProductPoly, Result),
              format('  Result: ~w~n', [Result])),
             Error,
             format('  Error: ~w~n', [Error])
         ))
    ).

% Use py_add_lib_dir to add WinPython (preferred method)
setup_winpython_with_add_lib_dir :-
    format('=== Using py_add_lib_dir for WinPython ===~n'),
    
    % Add WinPython site-packages using the proper function
    WinPySitePackages = 'C:/WPy64-31050/python-3.10.5.amd64/lib/site-packages',
    py_add_lib_dir(WinPySitePackages),
    format('Added WinPython using py_add_lib_dir: ~w~n', [WinPySitePackages]),
    
    % Check if it was added
    py_lib_dirs(Dirs),
    (member(WinPySitePackages, Dirs) ->
        format('✓ WinPython in py_lib_dirs~n')
    ;   format('✗ WinPython not in py_lib_dirs~n')
    ),
    
    % Test numpy
    catch(
        (py_call(numpy:'__version__', Version),
         format('✓ Numpy works: ~w~n', [Version])),
        Error,
        format('✗ Numpy failed: ~w~n', [Error])
    ).

% Complete test using py_add_lib_dir
test_winpython_integration :-
    format('=== Testing WinPython Integration ===~n'),
    setup_winpython_with_add_lib_dir,
    
    % If numpy works, test FFT, otherwise use pure Prolog
    (catch(py_call(numpy:'__version__', _), _, fail) ->
        format('Proceeding with Janus FFT implementation~n')
    ;   format('Proceeding with pure Prolog implementation~n'),
        test_pure_prolog_reed_muller
    ).

% Complete Janus-based FFT implementation
setup_janus_fft :-
    % Add WinPython to Janus
    py_add_lib_dir('C:/WPy64-31050/python-3.10.5.amd64/lib/site-packages'),
    
    % Verify numpy is available
    py_call(numpy:'__version__', Version),
    format('✓ Using numpy version: ~w~n', [Version]).

% FFT-based polynomial multiplication using Janus
janus_fft_multiply(Coeffs1, Coeffs2, Result) :-
    % Setup if not already done
    ignore(setup_janus_fft),
    
    % Convert to numpy arrays
    py_call(numpy:array(Coeffs1, dtype='complex128'), Array1),
    py_call(numpy:array(Coeffs2, dtype='complex128'), Array2),
    
    % Calculate result size and find next power of 2
    length(Coeffs1, Len1),
    length(Coeffs2, Len2),
    ResultLen is Len1 + Len2 - 1,
    next_power_of_2(ResultLen, N),
    
    % Pad arrays to power of 2
    py_call(numpy:pad(Array1, (0, N - Len1)), Padded1),
    py_call(numpy:pad(Array2, (0, N - Len2)), Padded2),
    
    % FFT multiplication
    py_call(numpy:fft:fft(Padded1), FFT1),
    py_call(numpy:fft:fft(Padded2), FFT2),
    py_call(FFT1 * FFT2, ProductFFT),
    py_call(numpy:fft:ifft(ProductFFT), InverseFFT),
    
    % Convert back to real integers mod 2
    py_call(numpy:real(InverseFFT), RealPart),
    py_call(numpy:round(RealPart), Rounded),
    py_call(Rounded:astype('int'), IntArray),
    py_call(IntArray % 2, ModArray),
    
    % Take only the result length and convert to list
    py_call(ModArray[:ResultLen], TrimmedArray),
    py_call(TrimmedArray:tolist(), Result).

% Helper for next power of 2
next_power_of_2(N, PowerOf2) :-
    next_power_of_2(N, 1, PowerOf2).

next_power_of_2(N, Acc, Acc) :- Acc >= N, !.
next_power_of_2(N, Acc, Result) :-
    NewAcc is Acc * 2,
    next_power_of_2(N, NewAcc, Result).

% Test the working Janus FFT
test_janus_fft_working :-
    format('=== Testing Working Janus FFT ===~n'),
    
    % Test cases
    TestCases = [
        ([1,0,1], [1,1], 'Simple case'),
        ([1,1], [1,1], 'Both same'),
        ([1,0,0,1], [1,1,1], 'Different lengths'),
        ([1], [1,0,1], 'Single coefficient')
    ],
    
    forall(
        member((Coeffs1, Coeffs2, Description), TestCases),
        (format('~w: ~w * ~w~n', [Description, Coeffs1, Coeffs2]),
         catch(
             (janus_fft_multiply(Coeffs1, Coeffs2, Result),
              format('  FFT Result: ~w~n', [Result])),
             Error,
             format('  Error: ~w~n', [Error])
         ))
    ).

% Reed-Muller multiplication using working Janus FFT
reed_muller_multiply_working(BoolFunc1, BoolFunc2, Result) :-
    debug(reed_muller, 'Reed-Muller multiply (Janus): ~w * ~w', [BoolFunc1, BoolFunc2]),
    
    % Convert to polynomials
    boolean_to_polynomial(BoolFunc1, Poly1),
    boolean_to_polynomial(BoolFunc2, Poly2),
    debug(reed_muller, 'Polynomials: ~w, ~w', [Poly1, Poly2]),
    
    % Convert to coefficients
    anf_to_coefficients(Poly1, Coeffs1),
    anf_to_coefficients(Poly2, Coeffs2),
    debug(reed_muller, 'Coefficients: ~w, ~w', [Coeffs1, Coeffs2]),
    
    % Use Janus FFT (which we know works!)
    (catch(
        janus_fft_multiply(Coeffs1, Coeffs2, ProductCoeffs),
        FFTError,
        (debug(reed_muller, 'Janus FFT failed: ~w', [FFTError]), fail)
    ) ->
        debug(reed_muller, 'Janus FFT succeeded: ~w', [ProductCoeffs]),
        coefficients_to_anf(ProductCoeffs, ProductANF),
        polynomial_to_boolean(ProductANF, Result)
    ;   % Fall back to direct polynomial multiplication
        debug(reed_muller, 'Using direct polynomial multiplication fallback', []),
        poly_multiply(Poly1, Poly2, ProductPoly),
        polynomial_to_boolean(ProductPoly, Result)
    ),
    debug(reed_muller, 'Final result: ~w', [Result]).

% Complete test of the working implementation
test_complete_working_fft :-
    format('=== Complete Working FFT Test ===~n'),
    
    % Test basic FFT functionality
    test_janus_fft_working,
    
    % Test Reed-Muller integration
    format('~n--- Testing Reed-Muller Integration ---~n'),
    TestExprs = [
        ((a v b), (c v d)),
        ((a & b), (c & d)),
        ((~ a), b)
    ],
    
    forall(
        member((Expr1, Expr2), TestExprs),
        (format('Reed-Muller: (~w) * (~w)~n', [Expr1, Expr2]),
         catch(
             (reed_muller_multiply_working(Expr1, Expr2, Result),
              format('  Result: ~w~n', [Result])),
             Error,
             format('  Error: ~w~n', [Error])
         ))
    ).



% Complete test with numpy check
run_complete_tests_with_numpy :-
    run_all_tests,
    test_numpy_in_subprocess,
    test_fft_module_import.


% Complete test including FFT
run_complete_tests :-
    run_all_tests,
    test_fft_module_import.

% Complete test using inherited environment
run_inherited_env_tests :-
    format('=== Testing with Inherited WinPython Environment ===~n'),
    show_current_environment,
    test_python_with_inherited_env,
    test_numpy_with_inherited_env,
    test_fft_with_inherited_env,
    format('~n=== Inherited Environment Tests Complete ===~n').


:- initialization(run_all_tests).
