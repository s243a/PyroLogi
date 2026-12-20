% test_quickstart.pl - the README's Prolog quickstart and the help system
%
% Run from the repository root:
%   swipl -g run_tests -t halt tests/prolog/test_quickstart.pl
%
% Loads init.pl the way the README does, then runs every `?- Goal.` line of
% the README's "Prolog Interface" section and of pyrologi_help(examples), checking
% each against the answer line under it (`Result = Value.`, `true.` or
% `false.`). A query with no answer line under it only has to succeed.
%
% plunit runs a test body in its own module, so goals go to user: explicitly.

:- encoding(utf8).

:- ensure_loaded('../../init.pl').
:- use_module(library(plunit)).
:- use_module(library(readutil)).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(process)).

:- prolog_load_context(directory, Dir),
   retractall(quickstart_test_dir(_)),
   assertz(quickstart_test_dir(Dir)).

% ----------------------
% Reading examples
% ----------------------

% readme_quickstart_lines(-Lines)
% Lines of README.md from "### Prolog Interface" up to "### Python Interface".
readme_quickstart_lines(Lines) :-
    quickstart_test_dir(Dir),
    atom_concat(Dir, '/../../README.md', Path),
    read_file_to_string(Path, Text, [encoding(utf8)]),
    split_string(Text, "\n", "\r", All),
    append(_, ["### Prolog Interface"|Rest], All), !,
    append(Lines, ["### Python Interface"|_], Rest), !.

% help_example_lines(-Lines)
help_example_lines(Lines) :-
    with_output_to(string(Text), once(user:pyrologi_help(examples))),
    split_string(Text, "\n", "\r", Lines).

% examples(+Lines, -Examples)
% Examples is a list of Query-Answer strings; Answer is "" when the line
% under the query is not an answer.
examples(Lines0, Examples) :-
    maplist(strip, Lines0, Lines1),
    exclude(==(""), Lines1, Lines),
    pair_examples(Lines, Examples).

strip(Line, Stripped) :-
    split_string(Line, "", " \t", [Stripped]).

pair_examples([], []).
pair_examples([Line|Rest], Examples) :-
    (   string_concat("?- ", Query, Line)
    ->  (   Rest = [Next|_], answer_line(Next)
        ->  Examples = [Query-Next|More]
        ;   Examples = [Query-""|More]
        )
    ;   Examples = More
    ),
    pair_examples(Rest, More).

answer_line(Line) :-
    \+ string_concat("?-", _, Line),
    \+ string_concat("```", _, Line),
    \+ string_concat("%", _, Line).

read_text(Text, Term, VarNames) :-
    setup_call_cleanup(
        open_string(Text, In),
        read_term(In, Term, [variable_names(VarNames), module(user)]),
        close(In)).

% ----------------------
% Checking examples
% ----------------------

% example_holds(+Query-Answer)
example_holds(QueryText-AnswerText) :-
    read_text(QueryText, Query, QueryVars),
    (   Query == [init]
    ->  true                            % already loaded above
    ;   AnswerText == ""
    ->  once(user:Query)
    ;   AnswerText == "true."
    ->  once(user:Query)
    ;   AnswerText == "false."
    ->  \+ user:Query
    ;   read_text(AnswerText, (AnswerVar = Expected), [Name=AnswerVar0]),
        AnswerVar == AnswerVar0,
        memberchk(Name=Var, QueryVars),
        once(user:Query),
        (   Var == Expected
        ->  true
        ;   format(user_error, "~s gave ~w = ~q, expected ~q~n",
                   [QueryText, Name, Var, Expected]),
            fail
        )
    ).

failing_examples(Examples, Failing) :-
    exclude([E]>>catch(example_holds(E), _, fail), Examples, Failing).

kb_clear_examples :-
    retractall(user:is_a_fact(eagle, bird)),
    retractall(user:typically_fact(can_fly(bird))).

help_output(Goal, Text) :-
    with_output_to(string(Text), once(user:Goal)).

% ----------------------
% Tests
% ----------------------

:- begin_tests(quickstart_loaded).

test(init_loads_quickstart_predicates) :-
    forall(member(PI, [simplify/2, multi_subst/3, process/3,
                       simplify_hybrid/2, configure_hybrid/1]),
           assertion(current_predicate(user:PI))).

test(readme_examples_found) :-
    readme_quickstart_lines(Lines),
    examples(Lines, Examples),
    length(Examples, N),
    assertion(N >= 5).

test(readme_examples_hold) :-
    readme_quickstart_lines(Lines),
    examples(Lines, Examples),
    failing_examples(Examples, Failing),
    assertion(Failing == []).

test(help_examples_hold,
     [setup(kb_clear_examples), cleanup(kb_clear_examples)]) :-
    help_example_lines(Lines),
    examples(Lines, Examples),
    length(Examples, N),
    assertion(N >= 5),
    failing_examples(Examples, Failing),
    assertion(Failing == []).

% A file that defines its own subst/4 (as older tests did) still loads after
% init.pl: init imports only multi_subst/3 and process/3.
test(own_subst_still_loads) :-
    setup_call_cleanup(
        open_string("subst(x, y, z, w).", In),
        load_files(user:quickstart_own_subst, [stream(In), silent(true)]),
        close(In)),
    assertion(user:subst(x, y, z, w)).

:- end_tests(quickstart_loaded).

:- begin_tests(hybrid_simplifier).

test(complementary_literals) :-
    user:simplify_hybrid((a & b) v (a & ~b), R),
    assertion(R == a).

% Before Dec 2026 simplify_hybrid/2 put its input in the loop memory before
% the rule-based step, which then returned the input unchanged.
test(rule_based_step_runs) :-
    user:simplify_hybrid(a & (b v ~b), R),
    assertion(R == a).

% The loop memory is cleared on every call, so a second call gives the same
% answer as the first.
test(same_answer_twice) :-
    E = (a & b & c) v (a & b & ~c),
    user:simplify_hybrid(E, R1),
    user:simplify_hybrid(E, R2),
    assertion(R1 == R2),
    assertion(R1 == a & b).

% A call puts back the loop memory it found, so a call made inside another
% doesn't reset the outer call's memory.
test(loop_memory_restored,
     [cleanup(user:set_loop_memory([]))]) :-
    user:set_loop_memory([outer_marker]),
    user:simplify_hybrid((a & b) v (a & ~b), R),
    assertion(R == a),
    user:global_visited_exprs(Memory),
    assertion(Memory == [outer_marker]).

% Not tested: calls from several threads at once. The hybrid simplifier's
% loop memory is thread-local, but the rule-based simplify/2 it calls is not
% thread-safe (tests/KNOWN_FAILURES.md).

% Options not given to configure_hybrid/1 keep their defaults; before,
% a partial list removed them and simplify_hybrid/2 failed.
test(partial_configuration,
     [cleanup(user:configure_hybrid([]))]) :-
    user:configure_hybrid([rule_based_first(false)]),
    user:hybrid_config(Config),
    assertion(memberchk(max_memory_entries(1000), Config)),
    assertion(memberchk(rule_based_first(false), Config)),
    user:simplify_hybrid((a & b) v (a & ~b), R),
    assertion(R == a).

test(default_configuration) :-
    user:configure_hybrid([]),
    user:hybrid_config(Config),
    user:hybrid_default_config(Defaults),
    assertion(msort(Config) == msort(Defaults)).

:- end_tests(hybrid_simplifier).

:- begin_tests(help).

test(general_page) :-
    help_output(pyrologi_help, Text),
    assertion(sub_string(Text, _, _, _, "PyroLogi Symbolic Logic System")).

test(topic_page) :-
    help_output(pyrologi_help(tests), Text),
    assertion(sub_string(Text, _, _, _, "Test Suite")).

test(short_name) :-
    help_output(pyrologi_help(hybrid_simplifier), Text),
    assertion(sub_string(Text, _, _, _, "Hybrid Boolean Simplifier")).

test(search_ignores_case) :-
    help_output(pyrologi_help(search('ESPRESSO')), Text),
    assertion(sub_string(Text, _, _, _, "espresso_prolog")).

% pyrologi_help/0,1 leave no choice point behind, so backtracking into them
% doesn't print the "Unknown Help Topic" page.
test(deterministic) :-
    with_output_to(string(_), findall(x, user:pyrologi_help(modules), Xs)),
    assertion(Xs == [x]),
    with_output_to(string(_), findall(x, user:pyrologi_help(hybrid), Ys)),
    assertion(Ys == [x]),
    with_output_to(string(_), findall(x, user:pyrologi_help, Zs)),
    assertion(Zs == [x]).

test(unknown_topic) :-
    help_output(pyrologi_help(no_such_topic), Text),
    assertion(sub_string(Text, _, _, _, "Unknown Help Topic")).

% PyroLogi doesn't define help/0 or help/1, so SWI-Prolog's stay.
test(swi_help_not_redefined) :-
    forall(member(Head, [help, help(_)]),
           ( predicate_property(user:Head, file(File))
           ->  assertion(\+ sub_atom(File, _, _, 0, 'help/prolog/help.pl'))
           ;   true
           )),
    help_output(help(append/3), Text),
    assertion(\+ sub_string(Text, _, _, _, "PyroLogi")),
    assertion(sub_string(Text, _, _, _, "append(")).

% Same in a fresh SWI-Prolog, whether SWI's help is used before or after
% init.pl loads.
test(swi_help_either_load_order) :-
    quickstart_test_dir(Dir),
    atom_concat(Dir, '/../../init.pl', Init),
    format(atom(Load), "consult('~w')", [Init]),
    Check = "with_output_to(string(S), help(append/3)), sub_string(S, _, _, _, \"append(\"), \\+ sub_string(S, _, _, _, \"PyroLogi\"), with_output_to(string(T), help), \\+ sub_string(T, _, _, _, \"PyroLogi\")",
    swipl_ok([Load, Check]),
    swipl_ok([Check, Load, Check]).

:- end_tests(help).

swipl_ok(Goals) :-
    current_prolog_flag(executable, Swipl),
    findall(Arg, (member(G, Goals), member(Arg, ['-g', G])), GoalArgs),
    append(['-q'|GoalArgs], ['-t', halt], Args),
    process_create(Swipl, Args,
                   [stdout(null), stderr(null), process(Pid)]),
    process_wait(Pid, Status),
    assertion(Status == exit(0)).
