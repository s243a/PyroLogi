% rule_registration.pl - Extension mechanism for boolean_logic.pl

% ----------------------
% Extension Mechanism for Boolean Logic
% ----------------------

% Dynamic predicates for extension rules
:- dynamic extension_rule/3.  % Name, Pattern, Result
:- dynamic rule_priority/2.   % Name, Priority (1-10, higher is higher priority)

% Default rule priority
rule_priority(default, 5).

% Register a new simplification rule
register_rule(Name, Pattern, Result) :-
    % Remove any existing rule with this name
    retractall(extension_rule(Name, _, _)),
    
    % Add the new rule
    assertz(extension_rule(Name, Pattern, Result)),
    
    % Set default priority if not already defined
    (rule_priority(Name, _) -> true ; assertz(rule_priority(Name, 5))),
    
    % Log the registration
    format('Registered rule: ~w~n', [Name]).

% Register a rule with a specific priority
register_rule(Name, Pattern, Result, Priority) :-
    % Register the rule
    register_rule(Name, Pattern, Result),
    
    % Set the priority
    retractall(rule_priority(Name, _)),
    assertz(rule_priority(Name, Priority)).

% List all registered rules
list_rules :-
    findall(Name-Priority-Pattern-Result, 
            (extension_rule(Name, Pattern, Result), 
             rule_priority(Name, Priority)),
            Rules),
    
    % Sort by priority (highest first)
    sort(2, @>=, Rules, SortedRules),
    
    % Display rules
    format('Registered rules (sorted by priority):~n'),
    format('~|~t~w~15+~|~t~w~10+~|~t~w~30+~|~t~w~30+~n', ['Name', 'Priority', 'Pattern', 'Result']),
    format('~|~`-~65+~n'),
    print_rules(SortedRules).

% Helper to print rules in a table
print_rules([]) :- !.
print_rules([Name-Priority-Pattern-Result|Rest]) :-
    format('~|~t~w~15+~|~t~w~10+~|~t~w~30+~|~t~w~30+~n', 
           [Name, Priority, Pattern, Result]),
    print_rules(Rest).

% Remove a specific rule
remove_rule(Name) :-
    retractall(extension_rule(Name, _, _)),
    retractall(rule_priority(Name, _)),
    format('Removed rule: ~w~n', [Name]).

% Remove all extension rules
clear_rules :-
    retractall(extension_rule(_, _, _)),
    % Keep priorities for future rule registrations
    format('Cleared all extension rules~n').

% ----------------------
% Integration with boolean_logic.pl
% ----------------------

% This predicate should be called from boolean_logic.pl's tactical_simplify
apply_extension_rules(Expr, Result) :-
    % Find applicable rules, sorted by priority
    findall(Priority-Name-Pattern-Body,
            (extension_rule(Name, Pattern, Body),
             rule_priority(Name, Priority),
             % Check if pattern unifies with expression
             Pattern = Expr),
            MatchingRules),
    
    % Sort by priority (highest first)
    sort(1, @>=, MatchingRules, SortedRules),
    
    % Try rules in priority order
    (SortedRules = [_-Name-_-Result|_] ->
        % Log which rule was applied
        format('Applied extension rule: ~w~n', [Name])
    ;
        % No matching rule
        fail
    ).

% ----------------------
% Example Usage
% ----------------------

% Example rules to register
:- dynamic setup_example_rules/0.
setup_example_rules :-
    register_rule('XOR Simplification', 
                 (X and not(Y)) or (not(X) and Y),
                 (X xor Y),
                 8),
                 
    register_rule('Special Factoring', 
                 (A and B) or (A and C) or (D and B) or (D and C),
                 (A or D) and (B or C),
                 9),
                 
    register_rule('Common Factor', 
                 (A and B and C) or (A and B and not(C)),
                 A and B,
                 7).

% Uncomment to load example rules automatically
% :- initialization(setup_example_rules).