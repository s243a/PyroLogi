% typed_rule_registration.pl - Type-specific rule registration API for boolean_logic.pl

% ----------------------
% Type-Specific Rule Registration
% ----------------------

% Dynamic predicates for different rule types
:- dynamic expansion_rule/3.       % Name, Pattern, Result
:- dynamic factoring_rule/3.       % Name, Pattern, Result
:- dynamic canonicalization_rule/3. % Name, Pattern, Result
:- dynamic normalization_rule/3.    % Name, Pattern, Result
:- dynamic simplification_rule/3.   % Name, Pattern, Result

% Priority for each rule type (can be adjusted)
:- dynamic rule_type_priority/2.    % Type, Priority

% Default priorities (higher is higher priority)
:- assertz(rule_type_priority(expansion, 1)).        % Lowest priority
:- assertz(rule_type_priority(canonicalization, 2)).
:- assertz(rule_type_priority(simplification, 3)).
:- assertz(rule_type_priority(factoring, 4)).        % Highest priority
:- assertz(rule_type_priority(normalization, 2)).

% ----------------------
% Registration API
% ----------------------

% Register an expansion rule (distributive laws, etc.)
register_expansion_rule(Name, Pattern, Result) :-
    % Remove any existing rule with this name
    retractall(expansion_rule(Name, _, _)),
    
    % Add the new rule
    assertz(expansion_rule(Name, Pattern, Result)),
    
    % Log the registration
    format('Registered expansion rule: ~w~n', [Name]).

% Replace all expansion rules
replace_expansion_rules(Rules) :-
    % Clear all existing expansion rules
    retractall(expansion_rule(_, _, _)),
    
    % Add the new rules
    add_rules(Rules, expansion_rule),
    
    % Log the operation
    format('Replaced all expansion rules with ~w new rules~n', [length(Rules)]).

% Register a factoring rule
register_factoring_rule(Name, Pattern, Result) :-
    % Remove any existing rule with this name
    retractall(factoring_rule(Name, _, _)),
    
    % Add the new rule
    assertz(factoring_rule(Name, Pattern, Result)),
    
    % Log the registration
    format('Registered factoring rule: ~w~n', [Name]).

% Replace all factoring rules
replace_factoring_rules(Rules) :-
    % Clear all existing factoring rules
    retractall(factoring_rule(_, _, _)),
    
    % Add the new rules
    add_rules(Rules, factoring_rule),
    
    % Log the operation
    format('Replaced all factoring rules with ~w new rules~n', [length(Rules)]).

% Register a canonicalization rule (SOP, POS, etc.)
register_canonicalization_rule(Name, Pattern, Result) :-
    % Remove any existing rule with this name
    retractall(canonicalization_rule(Name, _, _)),
    
    % Add the new rule
    assertz(canonicalization_rule(Name, Pattern, Result)),
    
    % Log the registration
    format('Registered canonicalization rule: ~w~n', [Name]).

% Replace all canonicalization rules
replace_canonicalization_rules(Rules) :-
    % Clear all existing canonicalization rules
    retractall(canonicalization_rule(_, _, _)),
    
    % Add the new rules
    add_rules(Rules, canonicalization_rule),
    
    % Log the operation
    format('Replaced all canonicalization rules with ~w new rules~n', [length(Rules)]).

% Register a normalization rule (double negation, De Morgan, etc.)
register_normalization_rule(Name, Pattern, Result) :-
    % Remove any existing rule with this name
    retractall(normalization_rule(Name, _, _)),
    
    % Add the new rule
    assertz(normalization_rule(Name, Pattern, Result)),
    
    % Log the registration
    format('Registered normalization rule: ~w~n', [Name]).

% Replace all normalization rules
replace_normalization_rules(Rules) :-
    % Clear all existing normalization rules
    retractall(normalization_rule(_, _, _)),
    
    % Add the new rules
    add_rules(Rules, normalization_rule),
    
    % Log the operation
    format('Replaced all normalization rules with ~w new rules~n', [length(Rules)]).

% Register a general simplification rule
register_simplification_rule(Name, Pattern, Result) :-
    % Remove any existing rule with this name
    retractall(simplification_rule(Name, _, _)),
    
    % Add the new rule
    assertz(simplification_rule(Name, Pattern, Result)),
    
    % Log the registration
    format('Registered simplification rule: ~w~n', [Name]).

% Replace all simplification rules
replace_simplification_rules(Rules) :-
    % Clear all existing simplification rules
    retractall(simplification_rule(_, _, _)),
    
    % Add the new rules
    add_rules(Rules, simplification_rule),
    
    % Log the operation
    format('Replaced all simplification rules with ~w new rules~n', [length(Rules)]).

% Helper to add multiple rules of the same type
add_rules([], _).
add_rules([Name-Pattern-Result|Rest], RuleType) :-
    % Add this rule
    call(RuleType, Name, Pattern, Result),
    
    % Add the rest
    add_rules(Rest, RuleType).

% ----------------------
% Rule Inspection
% ----------------------

% List all rules of a specific type
list_rules(Type) :-
    % Get the appropriate functor
    rule_type_functor(Type, Functor),
    
    % Find all rules of this type
    findall(Name-Pattern-Result, 
            call(Functor, Name, Pattern, Result),
            Rules),
    
    % Display rules
    format('~w rules:~n', [Type]),
    format('~|~t~w~20+~|~t~w~30+~|~t~w~30+~n', ['Name', 'Pattern', 'Result']),
    format('~|~`-~80+~n'),
    print_rules(Rules).

% List all registered rules
list_all_rules :-
    % Get all rule types
    findall(Type, rule_type_priority(Type, _), Types),
    
    % Sort by priority
    sort_rule_types(Types, SortedTypes),
    
    % List rules for each type
    maplist(list_rules, SortedTypes).

% Helper to map rule type to functor
rule_type_functor(expansion, expansion_rule).
rule_type_functor(factoring, factoring_rule).
rule_type_functor(canonicalization, canonicalization_rule).
rule_type_functor(normalization, normalization_rule).
rule_type_functor(simplification, simplification_rule).

% Helper to sort rule types by priority
sort_rule_types(Types, SortedTypes) :-
    % Create pairs with priorities
    findall(Priority-Type, 
            (member(Type, Types), rule_type_priority(Type, Priority)),
            TypePriorities),
    
    % Sort by priority (descending)
    sort(1, @>=, TypePriorities, SortedPriorities),
    
    % Extract types only
    pairs_values(SortedPriorities, SortedTypes).

% Helper to print rules in a table
print_rules([]) :- !.
print_rules([Name-Pattern-Result|Rest]) :-
    format('~|~t~w~20+~|~t~w~30+~|~t~w~30+~n', 
           [Name, Pattern, Result]),
    print_rules(Rest).

% ----------------------
% Integration with boolean_logic.pl
% ----------------------

% Apply rules of a specific type
apply_typed_rules(Type, Expr, Result) :-
    % Get the appropriate functor
    rule_type_functor(Type, Functor),
    
    % Find applicable rules
    findall(Name-Pattern-Body,
            call(Functor, Name, Pattern, Body),
            MatchingRules),
    
    % Try to apply a rule
    (member(Name-Pattern-Result, MatchingRules),
     Pattern = Expr ->
        % Log which rule was applied
        format('Applied ~w rule: ~w~n', [Type, Name])
    ;
        % No matching rule
        fail
    ).

% Apply all extension rules in priority order
apply_all_extension_rules(Expr, Result) :-
    % Get all rule types
    findall(Type, rule_type_priority(Type, _), Types),
    
    % Sort by priority
    sort_rule_types(Types, SortedTypes),
    
    % Try to apply rules in order of type priority
    (member(Type, SortedTypes),
     apply_typed_rules(Type, Expr, Result) ->
        true  % Success - rule applied
    ;
        fail  % No rule applies
    ).

% ----------------------
% Example Rules
% ----------------------

% Example expansion rules
example_expansion_rules([
    'Distributive AND over OR'-
    (X and (Y or Z))-
    ((X and Y) or (X and Z)),
    
    'Distributive OR over AND'-
    (X or (Y and Z))-
    ((X or Y) and (X or Z))
]).

% Example factoring rules
example_factoring_rules([
    'Common Factor Left'-
    ((X and Y) or (X and Z))-
    (X and (Y or Z)),
    
    'Common Factor Right'-
    ((X and Z) or (Y and Z))-
    ((X or Y) and Z),
    
    'Complex Factoring'-
    ((A and B) or (A and C) or (D and B) or (D and C))-
    ((A or D) and (B or C))
]).

% Example normalization rules
example_normalization_rules([
    'Double Negation'-
    (not(not(X)))-
    X,
    
    'De Morgan AND'-
    (not(X and Y))-
    (not(X) or not(Y)),
    
    'De Morgan OR'-
    (not(X or Y))-
    (not(X) and not(Y))
]).

% Example canonicalization rules
example_canonicalization_rules([
    'Implication to OR'-
    (X impl Y)-
    (not(X) or Y),
    
    'Equivalence to AND/OR'-
    (X equiv Y)-
    ((X and Y) or (not(X) and not(Y)))
]).

% Load example rules
load_example_rules :-
    % Load expansion rules
    example_expansion_rules(ExpRules),
    replace_expansion_rules(ExpRules),
    
    % Load factoring rules
    example_factoring_rules(FactRules),
    replace_factoring_rules(FactRules),
    
    % Load normalization rules
    example_normalization_rules(NormRules),
    replace_normalization_rules(NormRules),
    
    % Load canonicalization rules
    example_canonicalization_rules(CanonRules),
    replace_canonicalization_rules(CanonRules),
    
    % Show loaded rules
    list_all_rules.

% Uncomment to load example rules automatically
% :- initialization(load_example_rules).