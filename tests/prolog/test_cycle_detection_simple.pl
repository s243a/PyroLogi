% test_cycle_detection_simple.pl - the cycle detector in
% core/prolog/prototyped_code/cycle_detection_simple.pl
%
% Run from the repository root:
%   swipl -g run_tests -t halt tests/prolog/test_cycle_detection_simple.pl
%
% Its module is named cycle_detection, like core/prolog/utils/
% cycle_detection.pl, so the two can't be loaded together.

:- encoding(utf8).

:- use_module(library(plunit)).
:- use_module('../../core/prolog/boolean_operators').
:- use_module('../../core/prolog/prototyped_code/cycle_detection_simple').

:- begin_tests(cycle_detection_simple).

test(repeat_is_a_cycle, Seen == [false, false, true]) :-
    init_cycle_detector(t1),
    findall(C, ( member(T, [a & b, b v c, a & b]), check_cycle(t1, T, C) ), Seen).

test(separate_detectors, Seen == [false, false]) :-
    init_cycle_detector(t2),
    init_cycle_detector(t3),
    check_cycle(t2, a, C2),
    check_cycle(t3, a, C3),
    Seen = [C2, C3].

test(cleared_detector_forgets, C == false) :-
    init_cycle_detector(t4),
    check_cycle(t4, a, _),
    clear_detector(t4),
    init_cycle_detector(t4),
    check_cycle(t4, a, C).

:- end_tests(cycle_detection_simple).
