# Proof actions

Build this fork from source and put the official Bend 2 checker on PATH.
See [trusted profiles](../lsp/README.md#trusted-compiler-profiles) for projects
that need different compilers or library stores.

| Command | Result |
| --- | --- |
| `bolt prove [PATH...] [--jobs N]` | Verify proofs in parallel with cgroup-aware memory sizing, `NODE_OPTIONS`/`BOLT_HEAP_MIB` propagation, and automatic OOM backoff. Walks `.` by default. |
| `bolt find QUERY [PATH...]` | Laws matching a conclusion or quantified signature. Searches the current directory by default. |
| `bolt explain FILE` | Focused type differences followed by the checker report. |
| `bolt goal FILE [HOLE]` | Named holes, expected types, local context, definitions and lines. |
| `bolt suggest FILE [HOLE]` | Substitutions that passed a fresh check of the complete file and its imports. |

Add `--json` after the command for one JSON object on stdout. Its fields are
`version` (1), `command`, `ok`, `text` and `data`. An exit of 0 means the
action ran. A diagnostic or an empty result can be a successful response.
A failed read or initial launch exits 1. Invalid operand counts exit 2.
Check `data.solutions` for actual suggestions. An empty array gives no proof.

Try this in a file named `identity.bend`.

```bend
import Base

law same:
  for n: Nat
  {n == n : Nat}

def same(n):
  ?step
```

```sh
bolt prove --json
bolt find '{x == x : Nat}' identity.bend --json
bolt goal identity.bend step
bolt suggest identity.bend step --json
bolt explain identity.bend
```

The example suggests `{==}`. Nothing is applied. Change the right side to
`0n` and the same substitution fails. Select a hole with or without the
leading question mark. Without a selector, goal lists discoverable holes
and suggest tries the first one. Use distinct names. Bend stops at the first
error, so discovery masks earlier named holes with `?TODO` in private copies
for up to 32 checks. An unrelated error may hide later goals. Bend's special
`?TODO` marker does not itself supply a named goal.

Suggestions try reflexivity and up to 12 context names against the original
source. A repeated target, remaining holes, unsafe code, or a failed checker
prevents certification. Verification uses `--check-only` and requires both exit
success and `ALL PROOFS CHECK`. It does not invoke the separate kernel verdict.
See [matching limits](../tools/README.md) and [explanation fields](../../docs/explain-renderer.md).

The server accepts `bolt/find` with `query` over open documents. The requests
`bolt/explain`, `bolt/goal` and `bolt/suggest` take `textDocument.uri` and an
optional `hole`. They return the same envelope as the CLI using the editor's
synchronized text. The VS Code extension displays `text` in its output channel.
