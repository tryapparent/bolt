# Proof suggestions

`suggest.run(path, source, hole, check)` tries `{==}` for the unique adjacent
named hole `?name`, where `hole` is `name` without the question mark. It
returns human-readable text and a JSON object with `path`, `hole`, and a
`solutions` array. The search is deliberately incomplete: a missing, repeated,
or unsupported hole, or a rejected candidate, yields an empty array.
Comments and string literals are not holes. The input file is never changed.

The caller must supply `check : String -> IO(Bool)`. It receives the entire
source with the hole replaced and must check an isolated copy without running
its main function. Return `True` only after a trusted compiler verifies the
complete file and its imports, with no unsafe code or unresolved proof, and
return `False` on process or verification failure. The suggestion engine
cannot establish these properties on behalf of the checker. The affine
callback permits one check per invocation; the present search tests only
reflexivity.
# Proof search

`find-engine.bend` indexes law declarations from caller-supplied source texts.
`Source{path, text}` lets an editor include an unsaved buffer; `index` builds
entries and `search` accepts a conclusion or a complete quantified law. Each
entry retains the law name, zero-based line, full signature and the source's
imports. The signature is an example of how the law is written, including
its hypotheses. The disk adapter `find.bend` exposes `run(query, paths)` and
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
