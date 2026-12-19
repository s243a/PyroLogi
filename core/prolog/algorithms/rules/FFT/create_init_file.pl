% Create __init__.py file in the same directory as fft_boolean.py
create_init_file :-
    py_call(os:getcwd(), CWD),
    atom_concat(CWD, '\\__init__.py', InitFile),
    format('Creating __init__.py at: ~w~n', [InitFile]),
    
    % Create empty __init__.py file
    open(InitFile, write, Stream),
    close(Stream),
    
    format('✓ Created empty __init__.py file~n').

% Test module import after creating __init__.py
test_after_init :-
    create_init_file,
    format('Testing module import after creating __init__.py...~n'),
    
    catch(
        py_call(fft_boolean:multiply_polynomials([1,0], [0,1]), Result),
        Error,
        (format('✗ Still failed: ~w~n', [Error]), fail)
    ),
    format('✓ Module import successful: ~w~n', [Result]).
