% load_path.pl - Path configuration for PyroLogi

% Define file search paths
:- multifile user:file_search_path/2.
:- dynamic user:file_search_path/2.

% Define project root path based on the current directory
:- prolog_load_context(directory, Dir),
   (   file_search_path(project_root, _)
   ->  true  % Already defined
   ;   assertz(user:file_search_path(project_root, Dir))
   ).

% Define component directories
:- file_search_path(project_root, Root),
   % Directories with prolog subdirectories
   atom_concat(Root, '/core/prolog', CoreDir),
   atom_concat(Root, '/storage/prolog', StorageDir),
   atom_concat(Root, '/security/prolog', SecurityDir),
   atom_concat(Root, '/tests/prolog', TestsDir),
   
   % Plugin directory doesn't have a prolog subdirectory already
   atom_concat(Root, '/plugins', PluginsDir),
   
   % Ensure no duplicates
   retractall(user:file_search_path(core, _)),
   retractall(user:file_search_path(storage, _)),
   retractall(user:file_search_path(security, _)),
   retractall(user:file_search_path(plugins, _)),
   retractall(user:file_search_path(tests, _)),
   
   % Define paths
   assertz(user:file_search_path(core, CoreDir)),
   assertz(user:file_search_path(storage, StorageDir)),
   assertz(user:file_search_path(security, SecurityDir)),
   assertz(user:file_search_path(plugins, PluginsDir)),
   assertz(user:file_search_path(tests, TestsDir)),
   
   % For backward compatibility
   assertz(user:file_search_path(prolog_dir, CoreDir)).

% Print the defined paths
print_paths :-
    findall(Path-Dir, user:file_search_path(Path, Dir), Paths),
    format('Defined paths:~n'),
    maplist(print_path, Paths).

print_path(Path-Dir) :-
    format('~w: ~w~n', [Path, Dir]).

% Success message
:- writeln('PyroLogi paths initialized.').