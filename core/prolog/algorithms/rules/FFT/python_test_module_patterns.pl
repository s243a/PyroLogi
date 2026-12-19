% python_test_module_patterns.pl - Demonstrating when self-importing is needed


:- encoding(utf8).

:- use_module(library(janus)).

% Setup WinPython environment
setup_winpython_env :-
    py_add_lib_dir('C:/WPy64-31050/python-3.10.5.amd64/lib/site-packages').

% Pattern 1: Using functions through their module (normal imports)
use_through_module :-
    format('=== Pattern 1: Functions via Module ===~n'),
    
    % Import module with normal imports
    py_call(importlib:import_module('polynomial_ops'), PolyMod),
    
    % Functions work fine because they're called in module context
    py_call(PolyMod:conv_mod2([1,0,1], [1,1]), Result),
    format('Result via module: ~w~n', [Result]).

% Pattern 2: Extracting functions as standalone objects
extract_functions :-
    py_call(importlib:import_module('dict_wrapper'), DictWrapperModule),
    format('DictWrapperModule: ~w~n', [DictWrapperModule]),
    py_call(importlib:reload(DictWrapperModule), ReloadedModule),
    
    format('~n=== Pattern 2: Extracted Functions ===~n'),
    
    % Import module with self-importing functions
    py_call(importlib:import_module('exportable_functions'), ExpMod),
    
    py_call(ExpMod:'EXPORTABLE', EXPORTABLE),
    format('EXPORTABLE: ~w~n', [EXPORTABLE]),
    % Extract a function
    ConvFunc = EXPORTABLE.conv_mod2,
    format('Extracted function: ~w~n', [ConvFunc]),
    
    % Store it in Python globals
    %NS = py{'conv_func':ConvFunc},
    %format('NS: ~w~n', [NS]),
    py_call(dict_wrapper:wrapped_call(func=ConvFunc),Extracted_Conv),
    format('extracted_conv: ~w~n', [Extracted_Conv]),
    % Now we can use it independently of the module
    py_call(dict_wrapper:call_function(Extracted_Conv,[1,0,1], [1,1]), Result),
    format('Result via extracted function: ~w~n', [Result]).

% Pattern 3: Creating configured functions
create_configured_function :-
    py_call(importlib:import_module('dict_wrapper'), DictWrapperModule),
    format('DictWrapperModule: ~w~n', [DictWrapperModule]),
    py_call(importlib:reload(DictWrapperModule), ReloadedModule),
    format('~n=== Pattern 3: Configured Functions ===~n'),
    
    py_call(importlib:import_module('exportable_functions'), ExpMod),
    format('ExpMod: ~w~n', [ExpMod]),    
    % Create a configured contractor
    py_call(dict(some_option=true), Config),
    format('Config: ~w~n', [Config]),      
   
    py_call(ExpMod:create_sparse_contractor(preprocess_config=Config), Contractor),
    format('Contractor: ~w~n', [Contractor]),     
    % Store it for later use
    NS=py{contractor:Contractor},
    format('NS: ~w~n', [NS]),   
    py_call(dict_wrapper:wrapped_exec("my_contractor = contractor",NS), NS_wrapped),
    format('NS_wrapped: ~w~n', [NS_wrapped]),    
    % Use it
    py_call(NS_wrapped:get('my_contractor'), My_Contractor),
    format('My_Contractor: ~w~n', [My_Contractor]), 
    py_call(dict_wrapper:call_in_namespace(My_Contractor,args=[[1,2,3,4], [2,2], [5,6,7,8], [2,2], 1]), Result),
    format('Contraction result: ~w~n', [Result]).

% Example: Store functions in Prolog for later use
:- dynamic stored_function/2.

store_python_functions :-
    format('~n=== Storing Functions in Prolog ===~n'),
    
    % Get exportable functions
    py_call(importlib:import_module('exportable_functions'), ExpMod),
    
    % Store conv function
    py_call(ExpMod:'EXPORTABLE', EXPORTABLE),
    format('EXPORTABLE: ~w~n', [EXPORTABLE]),
    % Extract a function
    ConvFunc = EXPORTABLE.'conv_mod2',
    format('ConvFunc: ~w~n', [ConvFunc]),
    assertz(stored_function(conv_mod2, ConvFunc)),
    format('stored_function: ~w~n', [stored_function(_,_)]),
    % Store fft function  
    %py_call(ExpMod:'EXPORTABLE', EXPORTABLE),
    % Extract a function
    FFTFunc = EXPORTABLE.'fft_multiply',
    assertz(stored_function(fft_multiply, FFTFunc)),
    
    format('Functions stored in Prolog database~n').

% Use stored function with argument expansion
use_stored_function(Name, Args, Result) :-
    % Import the module 
    py_call(importlib:import_module('dict_wrapper'), DictWrapperModule),
    
    % Reload the module to pick up any recent changes
    py_call(importlib:reload(DictWrapperModule), ReloadedModule),
    
    stored_function(Name, Func),
    py_call(ReloadedModule:call_with_args(Func, Args), Result).

% Test showing the difference
test_patterns :-
    setup_winpython_env,
    
    % Pattern 1: Module functions (with module-level imports)
    use_through_module,
    
    % Pattern 2: Extracted functions (need self-imports)
    extract_functions,
    
    % Pattern 3: Factory-created functions
    create_configured_function,
    
    % Store and use functions
    store_python_functions,
    format('~nUsing stored function:~n'),
    use_stored_function(conv_mod2, [[1,0,1], [1,1]], Result),
    format('Result: ~w~n', [Result]).

% For comparison: What happens if we extract a non-self-importing function?
test_extraction_failure :-
    format('~n=== Testing Extraction Failure ===~n'),
    
    % Import module with normal imports
    py_call(importlib:import_module('polynomial_ops'), PolyMod),
    
    % Try to extract function (this will get the function object)
    py_call(PolyMod:conv_mod2, ConvFunc),
    format('Extracted non-self-importing function: ~w~n', [ConvFunc]),
    
    % Try to use it standalone - this will fail!
    format('Trying to use extracted function...~n'),
    catch(
        ( % Wrap the goals in parentheses
            py_call(importlib:import_module('dict_wrapper'), DictWrapperModule),
            py_call(importlib:reload(DictWrapperModule), ReloadedModule),
            py_call(ReloadedModule:call_function(ConvFunc,[1,0,1],[1,1]), _Result)
        ),
        Error,
        format('Error (expected): ~w~n', [Error])
    ).
test_exec_namespace_issue :-
    format('~n=== Testing exec() Namespace Issue ===~n'),
    
    % Import dict_wrapper for wrapped_exec
    py_call(importlib:import_module('dict_wrapper'), DW),
    
    % Define a function via exec without numpy in namespace
    py_call(DW:wrapped_exec("
def test_conv(a, b):
    return np.mod(np.convolve(a, b), 2).tolist()
"), Results1),
    
    % Extract the function
    py_call(Results1:get('test_conv'), TestConv),
    format('Extracted function from exec: ~w~n', [TestConv]),
    
    % Now try to use it - this should fail
    format('Trying to call function (should fail)...~n'),
    catch(
        py_call(DW:call_function(TestConv, [1,0,1], [1,1]), _Result),
        Error,
        format('Error (expected): ~w~n', [Error])
    ),
    
    % Now with numpy imported in the exec
    % Second test with proper catch block
    py_call(DW:wrapped_exec("
import numpy as np

def test_conv2(a, b):
    return np.mod(np.convolve(a, b), 2).tolist()
"), Results2),

    py_call(Results2:get('test_conv2'), TestConv2),
    format('~nWith import in exec namespace:~n'),
    catch(
        py_call(DW:call_function(TestConv2, [1,0,1], [1,1]), _Result2),
        Error2,
        format('Error (also expected): ~w~n', [Error2])
    ).

% Run all tests

test_module_namespace_modification :-
    setup_winpython_env,
    py_call(importlib:import_module('dict_wrapper'), DictWrapperModule),
    py_call(importlib:reload(DictWrapperModule), DW),
    format('~n=== Testing Module Namespace Modification ===~n'),
    
    % Create a new module dynamically
    %NS=py({}),
    py_call(DW:wrapped_exec("
import types
import sys
dynamic_module = types.ModuleType('dynamic_module')
dynamic_module.test_value = 42
"), NS_Wrapped),
    
    % Get the dynamic module from namespace
    format('NS2: ~w~n', [NS_Wrapped]),
    py_call(NS_Wrapped:get('dynamic_module'), DynamicModule),
    format('DynamicModule: ~w~n', [DynamicModule]),
    py_call(NS_Wrapped:get('sys'), SysModule),
    format('SysModule: ~w~n', [SysModule]),
    
    %py_call(DW:func, context, func_name=None),
    py_call(NS_Wrapped:set('dict_wrapper',DW),_),

    % Use getattr to access sys.modules, then call __setitem__

    % Get BoundCallable constructor
    py_call(DW:get_class_constructor('BoundCallable'), BoundCallable),
    format('BoundCallable: ~w~n', [BoundCallable]),
    py_call(NS_Wrapped:set('BoundCallable',BoundCallable),_),
    
     % Register module in sys.modules
    py_call(DW:getattr_wrapped(SysModule, 'modules'), SysModules),
    py_call(SysModules:set('dynamic_module', DynamicModule), _),
    
    
    %py_call(DW:set_dict_value(SysModule,'dynamic_module', DynamicModule),Wrapped_Sys),
    %py_call(DW:set_dict_value(SysModule,'dynamic_module', DynamicModule),Wrapped_Sys),

    % Now import it
    py_call(importlib:import_module('dynamic_module'), ImportedMod),
    py_call(ImportedMod:test_value, Value),
    format('Dynamic module value: ~w~n', [Value]),
    
    % Add numpy to it
    py_call(DW:wrapped_exec("
import numpy as np
dynamic_module.np = np
conv_lambda = lambda self, a, b: self.np.mod(self.np.convolve(a, b), 2).tolist()
dynamic_module.conv_mod2 =  BoundCallable(conv_lambda, dynamic_module)

",NS_Wrapped), NS_Updated),
    
    % Use the function
    py_call(DynamicModule:conv_mod2([1,0,1], [1,1]), Result),
    format('Result from dynamic module: ~w~n', [Result]).

test_import_persistence :-
    format('~n=== Testing Import Persistence ===~n'),
    
    % Method 1: Import via py_call - creates persistent module reference
    py_call(importlib:import_module('polynomial_ops'), PolyMod),
    py_call(PolyMod:conv_mod2, Func1),
    format('Func1: ~w~n', [Func1]),
    
    % Get __globals__ and access __name__
    py_call(getattr(Func1, '__globals__'), Globals1),
    %format('Globals1: ~w~n', [Globals1]),
    
    % Access dictionary value using Janus syntax
    ModName1 = Globals1.'__name__',  % Direct attribute access
    format('Function from py_call import - module name: ~w~n', [ModName1]),
    
    % Method 2: Import via exec - temporary namespace
    py_call(importlib:import_module('dict_wrapper'), DictWrapperModule),
    py_call(importlib:reload(DictWrapperModule), DW),
    
    py_call(importlib:import_module('dict_wrapper'), DW),
    py_call(DW:wrapped_exec("
import polynomial_ops
func2 = polynomial_ops.conv_mod2
"), Results),
    
    py_call(Results:get('func2'), Func2),
    py_call(getattr(Func2, '__globals__'), Globals2),
    ModName2 = Globals2.'__name__',
    format('Function from exec import - module name: ~w~n', [ModName2]),
    
    % Method 3: Create function in exec
    py_call(DW:wrapped_exec("
def conv_in_exec(a, b):
    import numpy as np
    return np.mod(np.convolve(a, b), 2).tolist()
"), Results3),
    
    py_call(Results3:get('conv_in_exec'), Func3),
    py_call(getattr(Func3, '__globals__'), Globals3),
    
    py_call(DW:get_dict_value(Globals3,'__name__', false), ModName3),
    (   ModName3 \= false
    ->  ModName3 = Globals3.'__name__'
    ;   ModName3 = 'NOT_FOUND'
    ),
    format('Function created in exec - module name: ~w~n', [ModName3]).

run_tests :-
    test_patterns,
    test_extraction_failure.