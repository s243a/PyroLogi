% boolean_logic_logging.pl - Logging utilities for boolean logic testing
% Author: Claude
% Date: April 30, 2025

% Make predicates dynamic so they can be modified at runtime
:- dynamic log_to_file/1, log_filename/1, show_trace/1.

% Default configuration
log_to_file(false).
log_filename('boolean_logic_tests.log').
show_trace(true).  % Set to false to disable tracing during tests

% Logging predicate that writes to console and/or file
log_message(Message) :-
    write(Message), nl,  % Always write to console
    log_to_file(true),   % If file logging is enabled
    log_filename(Filename),
    catch(
        (open(Filename, append, Stream),
         write(Stream, Message), nl(Stream),
         close(Stream)),
        Error,
        (write('Error writing to log file: '), write(Error), nl)
    ),
    !.
log_message(Message) :-
    % If file logging is disabled, we've already written to console
    !.

% Enable logging to file
enable_file_logging :-
    retractall(log_to_file(_)),
    assertz(log_to_file(true)),
    log_filename(Filename),
    format('Logging enabled to file: ~w~n', [Filename]).

% Disable trace output during tests
disable_trace :-
    retractall(show_trace(_)),
    assertz(show_trace(false)),
    write('Trace output disabled'), nl.

% Enable trace output during tests
enable_trace :-
    retractall(show_trace(_)),
    assertz(show_trace(true)),
    write('Trace output enabled'), nl.

% Disable logging to file
disable_file_logging :-
    retractall(log_to_file(_)),
    assertz(log_to_file(false)),
    write('Logging to file disabled'), nl.

% Initialize log file (clears previous content)
init_log_file :-
    log_filename(Filename),
    catch(
        (open(Filename, write, Stream),
         write(Stream, 'Boolean Logic Test Log\n'),
         write(Stream, '=====================\n\n'),
         get_time(Timestamp),
         format_time(Stream, 'Test started: %Y-%m-%d %H:%M:%S\n\n', Timestamp),
         close(Stream),
         format('Log file initialized: ~w~n', [Filename])),
        Error,
        (write('Error initializing log file: '), write(Error), nl)
    ).

% Change log file name
set_log_filename(NewFilename) :-
    retractall(log_filename(_)),
    assertz(log_filename(NewFilename)),
    format('Log filename set to: ~w~n', [NewFilename]).

% Concatenate a string and a term (handles formatting better)
concat(Prefix, Term) :-
    term_string(Term, TermStr),
    string_concat(Prefix, TermStr, Result),
    Result.

% Set up tracing for boolean_logic - used by testing modules
setup_boolean_tracing :-
    % This requires boolean_logic to be loaded and have trace_enabled/1
    (current_predicate(trace_enabled/1) ->
        retractall(trace_enabled(_)),  % Clear any previous setting
        (show_trace(true) -> 
            assertz(trace_enabled(true))
        ; 
            assertz(trace_enabled(false))
        )
    ;
        writeln('Warning: trace_enabled/1 not found - boolean_logic.pl may not be loaded')
    ).