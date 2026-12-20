# RDF storage

`storage/prolog/rdf_store.pl` keeps RDF graphs on disk with SWI-Prolog's
`library(semweb/rdf_persistency)`. No database driver is needed.

```prolog
?- use_module('storage/prolog/rdf_store').
?- use_module('plugins/pearltrees/prolog/pearltrees').
?- rdf_store_open('data/store', [import_root('data/imports')]).
?- pearltrees_import('data/imports/export.rdf', my_trees, Report).
Report = [kept(215789), dropped([...])].
?- aggregate_all(count, pearltrees_tree(my_trees, _), N).
?- rdf_store_close.
```

- **One owner:** SWI locks the store directory, so one process owns it.
  Restarting reads the whole store back into memory.
- **Staged imports:** a file must be inside `import_root`, not a symlink,
  and within `max_bytes` (default 64 MB). It is parsed into a staging graph
  that is never saved. Any parser error or warning, an unexpected
  predicate, a malformed term, or more than `max_triples` (default
  2,000,000) or `max_literal_length` (default 100,000) stops the import,
  and the target graph and the files on disk stay as they were.
- **Policies:** an import names the exact predicate IRIs it keeps
  (`allow`) and drops (`drop`). Anything else makes it fail.
- **Quiet:** reports and errors give counts and predicate IRIs only, never
  subjects or literal values. Parser messages raised during an import are
  counted, not printed.

The Pearltrees policy (`plugins/pearltrees/prolog/pearltrees.pl`) drops the
account fields of an export (e-mail, its hash, IP address, nickname and
account links) before anything is saved.

Tests: `swipl -g run_tests -t halt tests/prolog/test_rdf_store.pl` (18 tests,
made-up data only).

Not ported yet from the archive: the Python wrappers, contexts and
microtheories over RDF entities, and the Pearltrees tree-context queries.
