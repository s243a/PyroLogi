% disagreement_set_test.pl - Test the disagreement set handling directly
% This isolates the issue by testing how disagreement_set_equivalent works

% Load required modules
:- ensure_loaded('../../core/prolog/algorithms/disagreement_equivalence').
:- set_verbose_output(true).  % Enable verbose output for debugging

% Test function for direct disagreement set testing
test_disagreement_set :-
    writeln('=== DIRECT DISAGREEMENT SET TESTING ==='),
    
    % Create a disagreement set manually for p&r vs p&s
    DisagreementSet = [p&r-left, p&s-right],
    writeln('Testing disagreement set:'),
    writeln('  Left term: p&r'),
    writeln('  Right term: p&s'),
    writeln('These expressions should NOT be equivalent.'),
    
    % Test the disagreement_set_equivalent predicate directly
    writeln('Calling disagreement_set_equivalent directly:'),
    (catch(
        (disagreement_set_equivalent(DisagreementSet, Result) ->
            writeln('  Result found'),
            (Result == true ->
                writeln('  RESULT: EQUIVALENT (THIS IS WRONG!)')
            ;
                writeln('  RESULT: NOT EQUIVALENT (CORRECT)')
            )
        ;
            writeln('  Predicate failed - could not determine')
        ),
        Error,
        format('  ERROR: ~w~n', [Error])
    )).

% Test with fixed disagreement set handling
test_fixed_implementation :-
    writeln(''),
    writeln('=== TESTING FIXED IMPLEMENTATION ==='),
    writeln('Using direct truth table comparison as a sanity check:'),
    
    % Direct truth table test - bypassing disagreement machinery
    (truth_table_equivalent(p&r, p&s) ->
        writeln('Truth table says: EQUIVALENT (WRONG)')
    ;
        writeln('Truth table says: NOT EQUIVALENT (CORRECT)')
    ),
    
    % Test with our alternative implementation
    writeln(''),
    writeln('Alternative implementation result:'),
    LeftExpr = p&r,
    RightExpr = p&s,
    (direct_truth_table_check(LeftExpr, RightExpr) ->
        writeln('Alternative says: EQUIVALENT (WRONG)')
    ;  
        writeln('Alternative says: NOT EQUIVALENT (CORRECT)')
    ).

% An alternative direct truth table checking implementation for testing
direct_truth_table_check(LeftExpr, RightExpr) :-
    writeln('  Directly comparing expressions using truth table:'),
    format('  - Left: ~w~n', [LeftExpr]),
    format('  - Right: ~w~n', [RightExpr]),
    
    % Import the truth_table_equivalent if available
    catch(
        (use_module('../../core/prolog/algorithms/truth_table_equivalence', [
            truth_table_equivalent/2
        ]),
        writeln('  Truth table module successfully loaded')),
        Error,
        format('  Error loading truth table module: ~w~n', [Error])
    ),
    
    % Use truth_table_equivalent directly
    catch(
        (truth_table_equivalent(LeftExpr, RightExpr) ->
            writeln('  Truth table evaluation: EQUIVALENT'),
            true  % Return true to indicate equivalence
        ;
            writeln('  Truth table evaluation: NOT EQUIVALENT'),
            fail  % Return false to indicate non-equivalence
        ),
        Error2,
        (format('  Error in truth table evaluation: ~w~n', [Error2]),
         fail)
    ).

% Run tests
:- initialization(test_disagreement_set).
:- initialization(test_fixed_implementation).