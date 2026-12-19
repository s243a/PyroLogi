% init.pl - Combined direct loading and path setup

% Define file search paths
:- multifile user:file_search_path/2.
:- dynamic user:file_search_path/2.

% Define print_path predicate first
print_path(Path-Dir) :-
    format('  ~w: ~w~n', [Path, Dir]).

% Set up path aliases based on the init.pl location
setup_paths :-
    prolog_load_context(directory, InitDir),
    atom_concat(InitDir, '/core/prolog', CorePath),
    atom_concat(InitDir, '/core/prolog/algorithms', AlgorithmsPath),
    atom_concat(InitDir, '/core/prolog/algorithms/rules', RulePath),    
    atom_concat(InitDir, '/storage/prolog', StoragePath),
    atom_concat(InitDir, '/security/prolog', SecurityPath),
    atom_concat(InitDir, '/plugins', PluginsPath),
    atom_concat(InitDir, '/tests/prolog', TestsPath),
    atom_concat(InitDir, '/help/prolog', HelpPath),
    atom_concat(InitDir, '/core/prolog/prototyped_code', ProtoPath),
   
    % Define path aliases
    assert(user:file_search_path(core, CorePath)),
    assert(user:file_search_path(algo, AlgorithmsPath)),
    assert(user:file_search_path(rules, RulePath)),    
    assert(user:file_search_path(storage, StoragePath)),
    assert(user:file_search_path(security, SecurityPath)), 
    assert(user:file_search_path(plugins, PluginsPath)),
    assert(user:file_search_path(tests, TestsPath)),
    assert(user:file_search_path(help, HelpPath)),
    assert(user:file_search_path(proto, ProtoPath)),
   
    % For backward compatibility
    assert(user:file_search_path(prolog_dir, CorePath)).

% Call the setup_paths predicate during initialization
:- setup_paths.

% Load core files directly - without leading slash
:- ensure_loaded('core/prolog/boolean_logic.pl').
:- ensure_loaded('core/prolog/knowledge_rep.pl').
:- ensure_loaded('core/prolog/contextual_relations.pl').
:- ensure_loaded('core/prolog/utils/util.pl').

% Optional modules (commented out for testing)
% :- ensure_loaded('core/prolog/micro_theorms.pl').

% Load the help system
:- ensure_loaded(help('help')).

% Print initialization message
:- writeln('PyroLogi core modules loaded.').

% Print path information
print_paths :-
    writeln('Path aliases defined:'),
    findall(Path-Dir, user:file_search_path(Path, Dir), Paths),
    maplist(print_path, Paths).

:- print_paths.

% Print helpful message about help system
:- writeln('Help system loaded. Type "help." for assistance.').