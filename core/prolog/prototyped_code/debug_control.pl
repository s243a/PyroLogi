:- module(debug_control, [
    enable_debug/0,
    disable_debug/0,
    debug_print/1,
    debug_print/2,
    is_debug_enabled/0,
    with_debug/1,
    without_debug/1
]).

% Debug state
:- dynamic debug_enabled/0.

% Enable debugging
enable_debug :-
    (debug_enabled -> true ; assertz(debug_enabled)),
    format('Debug output enabled~n').

% Disable debugging
disable_debug :-
    retractall(debug_enabled),
    format('Debug output disabled~n').

% Check if debug is enabled
is_debug_enabled :-
    debug_enabled.

% Debug print predicate (single argument)
debug_print(Message) :-
    (debug_enabled ->
        format('DEBUG: ~w~n', [Message])
    ; true).

% Debug print with format and arguments
debug_print(Format, Args) :-
    (debug_enabled ->
        format('DEBUG: ', []),
        format(Format, Args),
        nl
    ; true).

% Execute goal with debug temporarily enabled
with_debug(Goal) :-
    (debug_enabled ->
        call(Goal)
    ;
        assertz(debug_enabled),
        call(Goal),
        retractall(debug_enabled)
    ).

% Execute goal with debug temporarily disabled
without_debug(Goal) :-
    (debug_enabled ->
        retractall(debug_enabled),
        call(Goal),
        assertz(debug_enabled)
    ;
        call(Goal)
    ).
