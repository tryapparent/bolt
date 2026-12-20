# Checker explanations

`src/tools/explain.bend` exports the pure `render(raw: String) -> String & String`.
The first result is a human-readable report; the second is a JSON object. The
caller supplies the complete combined text from the official Bend checker. The
renderer does not run the checker or decide whether a check succeeded.

The JSON object contains `raw`, the exact supplied string, and `errors`, an
ordered array of checker errors. Each error contains `place` (Bend's location
name or an empty string), `line` (the marked one-based line or zero), `message`
(the existing report parser's message), `expected`, `observed`, and `focus`.
The two type fields are strings or null. When both are present, `focus` is an
record with `expected`, `observed` and `argumentPath`. Otherwise it is null.
The path tracks one-based argument positions in shared nested delimiters.
For example, `2.1` identifies the first argument inside the second argument.
An empty string means there is no shared argument group. An
empty focus string means one side has no tokens at that point. The text output
shows `(empty)` for that case and appends the original report unchanged.

The focus removes common leading and trailing lexer tokens. It is a syntactic
comparison of the printed types and can include more
than one differing subterm. The original complete types and report remain
available for context. Unrecognized or incomplete diagnostics have no invented
explanation; their original text is retained. The renderer shares the report
parser's trusted assumption about Bend's output format and the lexer's limits.
