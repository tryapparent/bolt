# Agent actions

`bolt find QUERY [PATH...]`, `bolt explain FILE`, `bolt goal FILE [HOLE]`,
and `bolt suggest FILE [HOLE]` accept `--json` after the command. These
commands currently report that their engines are unavailable, and exit 1.
Malformed argument counts exit 2. They never claim an unavailable result is
successful.

With `--json`, stdout contains one JSON object with `version` (the number 1),
`command`, `ok` (boolean), `text` (human-readable explanation), and `data`
(the engine's JSON value, or null). Normal output is human-readable text.
Engine implementations return `Engine.Answer{text, payload, ok}`; `payload`
is a serialized JSON value. The envelope uses null if it cannot parse that
value. The pure `Engine.unavailable(action, args, source)` is the replacement
point; `source` can carry an editor's unsaved document. An engine must not
assume that document text is saved on disk.

The extension sends `bolt/explain`, `bolt/goal`, or `bolt/suggest` requests
with LSP `textDocument.uri` and `position`. The server should resolve the URI
against its synchronized document and pass that text to the shared engine.
It should return the envelope fields as a JSON object; the extension displays
`text` in the Bend proof actions output channel. These requests require the
server-side implementation; until it is connected an older server reports a
request error.
