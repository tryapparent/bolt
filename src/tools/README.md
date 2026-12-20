# Proof suggestions

The [shared action runner](../agent/README.md) uses the lossless lexer to
replace a unique named hole for each candidate. Comments and string literals
stay intact. The pure filter keeps only terms accepted by a fresh isolated
compiler run. The single-candidate `Suggest.run` adapter takes an affine
callback for hosts that only try reflexivity.

# Proof search

`find-engine.bend` indexes law declarations from caller-supplied source texts.
`Source{path, text}` lets an editor include an unsaved buffer; `index` builds
entries and `search` accepts a conclusion or a complete quantified law. Each
entry retains the law name, zero-based line, full signature and the source's
imports. The signature is an example of how the law is written, including
its hypotheses. The disk adapter `find.bend` exposes `run(~host, query, paths)` and
returns human text and a JSON object with `matches` and `errors`. JSON lines
and columns are zero-based; human-readable locations are one-based.

For example, given this public synthetic source:

```bend
import Base
law add_zero:
  for n: Nat
  {Nat.add(n, 0n) == n : Nat}
```

A search for `{Nat.add(x, 0n) == x : Nat}` matches, as does a complete
query `for x: Nat\n  {Nat.add(x, 0n) == x : Nat}` (with an actual newline).
A query with inconsistent uses of `x`, or with a different hypothesis, does
not match. A full query compares every binder and hypothesis in order; a
conclusion-only query reports the law's hypotheses without filtering by them.

This is lexical structural matching, not unification, type checking, theorem
proving, import resolution, or semantic equivalence. Quantified variable names
can be consistently renamed to distinct unqualified identifiers, but cannot
stand for arbitrary expressions. The outline and lexer are trusted to read
Bend syntax. In particular, complex nested binders and multiline binder
headers may not be represented accurately. Directory traversal skips hidden
subdirectories, reads `.bend` files, and is bounded to 100,000 paths; explicit
file paths are read regardless of extension. Directory enumeration uses the
existing disk service, which cannot report unreadable directories separately
from empty ones.
