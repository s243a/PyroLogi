/*  pearltrees.pl - import policy and queries for Pearltrees RDF exports

    The policy lists the exact predicate IRIs the importer keeps.  Account
    fields (e-mail, its hash, IP address, nickname and account links) are
    dropped before anything is saved.  Any other predicate makes the
    import fail, so a change in the export format is noticed.
*/

:- module(pearltrees,
          [ pearltrees_policy/1,          % -Policy
            pearltrees_import/3,          % +File, +Graph, -Report
            pearltrees_tree/2,            % ?Graph, ?Tree
            pearltrees_parent/3,          % ?Graph, ?Item, ?Tree
            pearltrees_title/3            % ?Graph, ?Resource, ?Title
          ]).

:- use_module(library(semweb/rdf_db)).
:- use_module('../../../storage/prolog/rdf_store').

pt(Local, IRI) :- atom_concat('http://www.pearltrees.com/rdf/0.1/#', Local, IRI).
dc(Local, IRI) :- atom_concat('http://purl.org/dc/elements/1.1/', Local, IRI).

kept('http://www.w3.org/1999/02/22-rdf-syntax-ns#type').
kept('http://www.w3.org/2000/01/rdf-schema#seeAlso').
kept(IRI) :- member(L, [title, creator, date, description, identifier]), dc(L, IRI).
kept(IRI) :- member(L, [treeId, assoId, lastUpdate, parentTree, parentPearl,
                        posOrder, leftPos, rightPos, inTreeSinceDate,
                        noteText, privacy, rootTree]),
             pt(L, IRI).

dropped('http://xmlns.com/foaf/0.1/mbox').
dropped('http://xmlns.com/foaf/0.1/mbox_sha1sum').
dropped('http://xmlns.com/foaf/0.1/nick').
dropped('http://rdfs.org/sioc/ns#ip_address').
dropped('http://rdfs.org/sioc/ns#account_of').
dropped('http://rdfs.org/sioc/ns#UserAccount').

pearltrees_policy([allow(Allow), drop(Drop)]) :-
    findall(I, kept(I), Allow),
    findall(I, dropped(I), Drop).

%!  pearltrees_import(+File, +Graph, -Report) is det.

pearltrees_import(File, Graph, Report) :-
    pearltrees_policy(Policy),
    rdf_store_import(File, Graph, Policy, Report).

pearltrees_tree(Graph, Tree) :-
    pt('Tree', Class),
    rdf(Tree, 'http://www.w3.org/1999/02/22-rdf-syntax-ns#type', Class, Graph).

pearltrees_parent(Graph, Item, Tree) :-
    pt(parentTree, P),
    rdf(Item, P, Tree, Graph).

pearltrees_title(Graph, Resource, Title) :-
    dc(title, P),
    rdf(Resource, P, literal(L), Graph),
    literal_text(L, Title).

literal_text(type(_, V), V) :- !.
literal_text(lang(_, V), V) :- !.
literal_text(V, V).
