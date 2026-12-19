% espresso_pla.pl - Run the Berkeley Espresso C program on a PyroLogi expression
%
% The C bridge used by espresso_prolog.pl's c_bridge and batch_bridge
% implementations:
%   1. collect the expression's variables (atoms other than true/false),
%   2. write the ON-set of its truth table as a PLA file (type fd: rows not
%      listed are in the OFF-set),
%   3. run core/bridges/espresso_c_bridge.sh (or .bat on Windows), which runs
%      `espresso` on that file,
%   4. read the minimized cover back as an OR of AND-terms.
%
% Variable names go in the PLA's .ilb line by position only; the PLA itself
% holds just 0/1/- columns, so any atom works as a variable name.

:- encoding(utf8).

:- module(espresso_pla, [
    espresso_minimize/2,        % espresso_minimize(+Expr, -Result)
    espresso_minimize/3,        % espresso_minimize(+Expr, -Result, +Options)
    expr_variables/2,           % expr_variables(+Expr, -SortedAtoms)
    expr_to_pla/3,              % expr_to_pla(+Expr, +Vars, -PlaText)
    pla_to_expr/3,              % pla_to_expr(+PlaText, +Vars, -Expr)
    eval_expr/3,                % eval_expr(+Expr, +Env, -Bool)
    set_espresso_c_bridge/1,    % set_espresso_c_bridge(+ScriptPath)
    espresso_c_bridge/1,        % espresso_c_bridge(-ScriptPath)
    espresso_available/0,
    cli_minimize/0             % used by espresso_c_bridge.sh
]).

:- use_module('../boolean_operators.pl').
:- use_module(library(process)).
:- use_module(library(readutil)).
:- use_module(library(lists)).
:- use_module(library(apply)).

:- dynamic bridge_script/1.

% Directory of this file, kept at load time
:- prolog_load_context(directory, Dir),
   asserta(espresso_pla_dir(Dir)).

%% espresso_c_bridge(-Script)
%  The bridge script: the one set with set_espresso_c_bridge/1, else
%  core/bridges/espresso_c_bridge.sh (.bat on Windows) in this repository.
espresso_c_bridge(Script) :-
    bridge_script(Script), !.
espresso_c_bridge(Script) :-
    espresso_pla_dir(Dir),
    (   current_prolog_flag(windows, true)
    ->  Name = 'espresso_c_bridge.bat'
    ;   Name = 'espresso_c_bridge.sh'
    ),
    atomic_list_concat([Dir, '/../../bridges/', Name], Path0),
    absolute_file_name(Path0, Script).

set_espresso_c_bridge(Script) :-
    must_be(atom, Script),
    retractall(bridge_script(_)),
    assertz(bridge_script(Script)).

%% espresso_available
%  True if the espresso program can be found (ESPRESSO or PATH).
espresso_available :-
    espresso_program(_).

espresso_program(Program) :-
    getenv('ESPRESSO', Program), Program \== '', !,
    exists_file(Program).
espresso_program(Program) :-
    absolute_file_name(path(espresso), Program,
                       [access(execute), file_errors(fail)]), !.
espresso_program(Program) :-
    absolute_file_name(path('espresso.exe'), Program,
                       [access(execute), file_errors(fail)]).

%% espresso_minimize(+Expr, -Result)
espresso_minimize(Expr, Result) :-
    espresso_minimize(Expr, Result, []).

%% espresso_minimize(+Expr, -Result, +Options)
%  Options: max_vars(N) (default 16), the most variables to enumerate.
espresso_minimize(Expr, Result, Options) :-
    option_value(max_vars(MaxVars), Options, 16),
    expr_variables(Expr, Vars),
    length(Vars, N),
    (   N > MaxVars
    ->  domain_error(at_most_variables(MaxVars), Expr)
    ;   true
    ),
    (   N =:= 0
    ->  eval_expr(Expr, [], Bool),
        Result = Bool
    ;   expr_to_pla(Expr, Vars, PlaIn, OnCount),
        (   OnCount =:= 0
        ->  Result = false              % espresso rejects an empty cover
        ;   OnCount =:= 1 << N
        ->  Result = true
        ;   run_bridge(PlaIn, PlaOut),
            pla_to_expr(PlaOut, Vars, Result)
        )
    ).

option_value(Opt, Options, Default) :-
    arg(1, Opt, Value),
    functor(Opt, Name, 1),
    functor(Find, Name, 1),
    (   memberchk(Find, Options)
    ->  arg(1, Find, Value)
    ;   Value = Default
    ).

% ----------------------------------------------------------------------
% Variables and evaluation
% ----------------------------------------------------------------------

%% expr_variables(+Expr, -Vars)
%  Sorted atoms of Expr, not counting the constants true and false.
expr_variables(Expr, Vars) :-
    phrase(vars(Expr), Vs0),
    sort(Vs0, Vars).

vars(X) --> { var(X) }, !, { instantiation_error(X) }.
vars(true) --> !.
vars(false) --> !.
vars(X) --> { atom(X) }, !, [X].
vars(X) --> { connective(X, Args) }, !, vars_list(Args).
vars(X) --> { domain_error(boolean_expression, X) }.

vars_list([]) --> [].
vars_list([X|Xs]) --> vars(X), vars_list(Xs).

connective(~X, [X]).
connective(X & Y, [X, Y]).
connective(X v Y, [X, Y]).
connective(X ==> Y, [X, Y]).
connective(X <=> Y, [X, Y]).
connective('¬'(X), [X]).
connective('∧'(X, Y), [X, Y]).
connective('∨'(X, Y), [X, Y]).
connective('→'(X, Y), [X, Y]).
connective('↔'(X, Y), [X, Y]).

%% eval_expr(+Expr, +Env, -Bool)
%  Env is a list of Var-true/false. Bool is true or false.
eval_expr(true, _, V) :- !, V = true.
eval_expr(false, _, V) :- !, V = false.
eval_expr(X, Env, V) :- atom(X), !,
    (   memberchk(X-V0, Env)
    ->  V = V0
    ;   existence_error(variable_value, X)
    ).
eval_expr(~X, E, V) :- !, eval_expr(X, E, A), not_b(A, V).
eval_expr('¬'(X), E, V) :- !, eval_expr(X, E, A), not_b(A, V).
eval_expr(X & Y, E, V) :- !, eval2(X, Y, E, A, B), and_b(A, B, V).
eval_expr('∧'(X, Y), E, V) :- !, eval2(X, Y, E, A, B), and_b(A, B, V).
eval_expr(X v Y, E, V) :- !, eval2(X, Y, E, A, B), or_b(A, B, V).
eval_expr('∨'(X, Y), E, V) :- !, eval2(X, Y, E, A, B), or_b(A, B, V).
eval_expr(X ==> Y, E, V) :- !, eval2(X, Y, E, A, B), not_b(A, NA), or_b(NA, B, V).
eval_expr('→'(X, Y), E, V) :- !, eval2(X, Y, E, A, B), not_b(A, NA), or_b(NA, B, V).
eval_expr(X <=> Y, E, V) :- !, eval2(X, Y, E, A, B), (A == B -> V = true ; V = false).
eval_expr('↔'(X, Y), E, V) :- !, eval2(X, Y, E, A, B), (A == B -> V = true ; V = false).
eval_expr(X, _, _) :- domain_error(boolean_expression, X).

eval2(X, Y, E, A, B) :- eval_expr(X, E, A), eval_expr(Y, E, B).
not_b(true, false).
not_b(false, true).
% Steadfast: a bound third argument is compared, not used to pick a clause
and_b(A, B, V) :- ( A == true, B == true -> V = true ; V = false ).
or_b(A, B, V)  :- ( A == false, B == false -> V = false ; V = true ).

% ----------------------------------------------------------------------
% PLA text
% ----------------------------------------------------------------------

%% expr_to_pla(+Expr, +Vars, -Text)
%  ON-set of Expr's truth table over Vars, as PLA text (type fd).
expr_to_pla(Expr, Vars, Text) :-
    expr_to_pla(Expr, Vars, Text, _).

expr_to_pla(Expr, Vars, Text, P) :-
    length(Vars, N),
    findall(Row,
            ( assignment(Vars, Env, Bits),
              eval_expr(Expr, Env, Value),
              Value == true,
              atomic_list_concat(Bits, BitsAtom),
              format(atom(Row), '~w 1~n', [BitsAtom]) ),
            Rows),
    length(Rows, P),
    labels(Vars, Labels),
    with_output_to(string(Text),
        ( format('.i ~d~n.o 1~n.ilb ~w~n.ob f~n.type fd~n.p ~d~n', [N, Labels, P]),
          forall(member(R, Rows), write(R)),
          format('.e~n') )).

assignment([], [], []).
assignment([V|Vs], [V-B|Env], [Bit|Bits]) :-
    member(B-Bit, [false-'0', true-'1']),
    assignment(Vs, Env, Bits).

% .ilb names are informative only (we map columns by position), so names
% espresso couldn't read (spaces) are replaced by x1, x2, ...
labels(Vars, Labels) :-
    length(Vars, N),
    numlist(1, N, Is),
    maplist(label, Vars, Is, Ls),
    atomic_list_concat(Ls, ' ', Labels).

label(Var, I, Label) :-
    (   atom_codes(Var, Cs), Cs = [_|_],
        forall(member(C, Cs), code_type(C, csym))
    ->  Label = Var
    ;   format(atom(Label), 'x~d', [I])
    ).

%% pla_to_expr(+Text, +Vars, -Expr)
%  Read espresso's output cover. Columns map to Vars by position.
%  The text must be a complete single-output PLA for exactly these
%  variables: .i and .o headers that match, only cube lines (0/1/- inputs,
%  output 1) between them and .e, and as many cubes as .p says if it is
%  there. Anything else throws domain_error(espresso_cover, Detail), so
%  empty or cut-off output never reads as a smaller function.
pla_to_expr(Text, Vars, Expr) :-
    length(Vars, N),
    split_string(Text, "\n", " \t\r", Lines),
    read_cover(Lines, N, header{i:none, o:none, p:none}, [], Cubes),
    maplist(cube_term(Vars), Cubes, Terms),
    (   Terms == []
    ->  Expr = false
    ;   memberchk(true, Terms)
    ->  Expr = true
    ;   join(Terms, v, Expr)
    ).

read_cover([], _, _, _, _) :-
    bad_cover("no .e line (output incomplete)").
read_cover([Line|Lines], N, H, Acc, Cubes) :-
    (   Line == ""
    ->  read_cover(Lines, N, H, Acc, Cubes)
    ;   sub_string(Line, 0, 1, _, "#")
    ->  read_cover(Lines, N, H, Acc, Cubes)
    ;   sub_string(Line, 0, 1, _, ".")
    ->  split_string(Line, " \t", " \t", [Key|Args0]),
        exclude(==(""), Args0, Args),
        directive(Key, Args, Line, N, H, H1, Acc, Lines, Cubes)
    ;   H.i == none
    ->  bad_cover(format("cube before .i: ~s", [Line]))
    ;   cube_line(Line, N, Bits)
    ->  read_cover(Lines, N, H, [Bits|Acc], Cubes)
    ;   bad_cover(format("not a cube for ~d inputs and output 1: ~s", [N, Line]))
    ).

directive(Key, Args, Line, N, H, H1, Acc, Lines, Cubes) :-
    (   Key == ".e" ; Key == ".end" ), !,
    (   Args == [] -> true
    ;   bad_cover(format("arguments after the end marker: ~s", [Line]))
    ),
    (   member(After, Lines), After \== "", \+ sub_string(After, 0, 1, _, "#")
    ->  bad_cover(format("text after the end marker: ~s", [After]))
    ;   true
    ),
    (   H.i == none -> bad_cover("no .i line") ; true ),
    (   H.o == none -> bad_cover("no .o line") ; true ),
    length(Acc, Count),
    (   H.p == none -> true
    ;   H.p =:= Count -> true
    ;   bad_cover(format(".p ~d but ~d cubes", [H.p, Count]))
    ),
    _ = H1, _ = Lines,
    reverse(Acc, Cubes).
directive(".i", [A], Line, N, H, H1, Acc, Lines, Cubes) :- !,
    (   number_string(N, A) -> true
    ;   bad_cover(format("expected .i ~d, got ~s", [N, Line]))
    ),
    H1 = H.put(i, N),
    read_cover(Lines, N, H1, Acc, Cubes).
directive(".o", [A], Line, N, H, H1, Acc, Lines, Cubes) :- !,
    (   A == "1" -> true
    ;   bad_cover(format("expected .o 1, got ~s", [Line]))
    ),
    H1 = H.put(o, 1),
    read_cover(Lines, N, H1, Acc, Cubes).
directive(".p", [A], Line, N, H, H1, Acc, Lines, Cubes) :- !,
    (   number_string(P, A), integer(P), P >= 0 -> true
    ;   bad_cover(format("bad .p line: ~s", [Line]))
    ),
    H1 = H.put(p, P),
    read_cover(Lines, N, H1, Acc, Cubes).
% Only what espresso writes for the PLA espresso_pla sends: names, and the
% f/fd output types. Directives that change what the cubes mean (.phase,
% .pair, .symbolic, other .type values, ...) are rejected, not ignored.
directive(".type", [T], Line, N, H, H, Acc, Lines, Cubes) :- !,
    (   memberchk(T, ["f", "fd"])
    ->  read_cover(Lines, N, H, Acc, Cubes)
    ;   bad_cover(format("unsupported output type: ~s", [Line]))
    ).
directive(Key, _, Line, N, H, H, Acc, Lines, Cubes) :-
    (   memberchk(Key, [".ilb", ".ob"])
    ->  read_cover(Lines, N, H, Acc, Cubes)
    ;   bad_cover(format("unsupported directive: ~s", [Line]))
    ).

bad_cover(format(Fmt, Args)) :- !,
    format(string(Msg), Fmt, Args),
    domain_error(espresso_cover, Msg).
bad_cover(Msg) :-
    domain_error(espresso_cover, Msg).

cube_line(Line, N, Bits) :-
    split_string(Line, " \t", " \t", Parts0),
    exclude(==(""), Parts0, Parts),
    (   Parts = [In, Out]
    ->  true
    ;   Parts = [InOut], string_length(InOut, L), L =:= N + 1,
        sub_string(InOut, 0, N, 1, In), sub_string(InOut, N, 1, 0, Out)
    ),
    Out == "1",
    string_chars(In, Bits),
    length(Bits, N),
    forall(member(C, Bits), memberchk(C, ['0', '1', '-'])).

cube_term(Vars, Bits, Term) :-
    foldl(literal, Bits, Vars, [], RevLits),
    reverse(RevLits, Lits),
    (   Lits == []
    ->  Term = true
    ;   join(Lits, &, Term)
    ).

literal('1', V, Acc, [V|Acc]) :- !.
literal('0', V, Acc, [~V|Acc]) :- !.
literal('-', _, Acc, Acc) :- !.
literal(C, _, _, _) :- domain_error(pla_cube_character, C).

join([X], _, X) :- !.
join([X|Xs], Op, T) :- join(Xs, Op, T0), T =.. [Op, X, T0].

% ----------------------------------------------------------------------
% Running the bridge script
% ----------------------------------------------------------------------

run_bridge(PlaIn, PlaOut) :-
    (   espresso_available
    ->  true
    ;   existence_error(program, espresso)
    ),
    espresso_c_bridge(Script),
    (   exists_file(Script)
    ->  true
    ;   existence_error(file, Script)
    ),
    setup_call_cleanup(
        tmp_file_stream(text, InFile, S),
        ( write(S, PlaIn), close(S),
          bridge_command(Script, InFile, Exe, Args),
          % stderr goes to a file, so a chatty bridge can't block on a full
          % stderr pipe while we read stdout to the end
          tmp_file_stream(text, ErrFile, ErrS),
          call_cleanup(
              ( setup_call_cleanup(
                    process_create(Exe, Args,
                                   [stdout(pipe(Out)), stderr(stream(ErrS)),
                                    process(Pid)]),
                    ( read_string(Out, _, PlaOut),
                      process_wait(Pid, Status) ),
                    close(Out)),
                close(ErrS),
                read_file_to_string(ErrFile, ErrText, []),
                check_status(Status, ErrText) ),
              ( close(ErrS, [force(true)]), delete_tmp(ErrFile) )) ),
        delete_tmp(InFile)).

bridge_command(Script, InFile, Exe, Args) :-
    (   current_prolog_flag(windows, true)
    ->  Exe = path(cmd), Args = ['/c', Script, '--pla', InFile]
    ;   Exe = path(bash), Args = [Script, '--pla', InFile]
    ).

check_status(exit(0), _) :- !.
check_status(Status, ErrText) :-
    espresso_c_bridge(Script),
    split_string(ErrText, "", " \t\r\n", [Msg0]),
    string_length(Msg0, Len),               % keep the end of a long log
    (   Len > 2000
    ->  Start is Len - 2000, sub_string(Msg0, Start, 2000, 0, Msg)
    ;   Msg = Msg0
    ),
    throw(error(process_error(Script, Status), context(espresso_minimize/2, Msg))).

delete_tmp(File) :-
    catch(delete_file(File), _, true).

% ----------------------------------------------------------------------
% Command line (espresso_c_bridge.sh 'EXPR')
% ----------------------------------------------------------------------

%% cli_minimize
%  Minimize the expression given as the first command-line argument and
%  print the result. Exits 1 with a message on any error.
cli_minimize :-
    current_prolog_flag(argv, Argv),
    (   Argv = [Text|_]
    ->  true
    ;   format(user_error, "Error: no expression given~n", []), halt(2)
    ),
    catch(( term_string(Expr, Text,
                        [module(boolean_operators), variable_names(Vs)]),
            (   Vs == []
            ->  true
            ;   domain_error(expression_without_prolog_variables, Text)
            ),
            espresso_minimize(Expr, Result),
            write_term(Result, [quoted(true), module(boolean_operators),
                                spacing(next_argument)]),
            nl ),
          E,
          ( print_message(error, E), halt(1) )).
