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
