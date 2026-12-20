# lsp

A language server for Bend, written in Bend: the real checker's errors on open,
change and save, and hover, go-to-definition, document symbols and completion as you type.

```
bend main.bend -o bin/bolt.bin   # from the repo root; clang 14 is enough
bolt lsp                              # speaks LSP on stdio, on the cores
bolt +RTS --gpu on -RTS lsp           # the same, on the device
```

It is one command of [bolt](../)'s binary (`lsp/run.bend` is its
entry). `bolt lsp` with no runtime `--gpu` is `--gpu off`: a native binary
takes the device when its runtime options ask and one is present, and a
language server stays on the cores unless they say `--gpu on` or a size
(`--gpu 4GB`). Since bend 2.0.38 runtime options go between `+RTS` and
`-RTS` (or in the environment's `BENDRTS`), and a bare `--gpu` is an
unknown option to bolt. With none given, `bolt lsp` starts itself again
with `+RTS --gpu off -RTS` in front (`checker/exec.c`). The runtime takes
the bracket out of the line, so `IO.args()` still reads just
`lsp`. It ships native only: the JS lane overflows its stack on a large
message. Idle it costs no CPU.

## How it is wired

`server.bend` is the loop. Two of the things outside the process are
records the loop takes as parameters: `LAWS.bend` quantifies over every
`Files`, and `tests/checker.bend` drives the loop over the `script`
transport:

| record | real | fake |
|--------|------|------|
| `transport/` — one message body in, one out | `stdio`: Content-Length framing over bytes | `script`: a list of bodies in; every body sent is printed |
| `files/` — a file's text by path; where Base lives; the working directory | `disk` | any `Files` record |

The checker, a path's diagnostics, is passed in too, as `checker/answer.bend`'s
`Checker` record. The disk service checks files by path. The live service
mirrors the local import closure under a private temporary directory and runs
`bend <path> --check-only` using the original path's trusted profile.
The loop never imports it, so `LAWS.bend`'s proofs load no foreign code (bend
2.0.32's verdict fails a proof that does, imports included).

The pure parts: `frame.bend` (framing, UTF-8 both ways — Content-Length counts
bytes and a read may end inside a char, so the transport reads bytes and
decodes itself; the length is kept as its decimal digits, so
`laws/LspFramesCountBytes.bend` proves it over every body: the count is the body's UTF-8 bytes, every
proper prefix of a message waits, and a message cuts back to its body),
`report.bend` (the checker's text to diagnostics),
`proto.bend` (the JSON the server sends; URI to path), `docs.bend` (the open
documents, the loop's state), `path.bend`, and `nav.bend`: a use is answered
as [syntax](../syntax/)'s binder resolves it (`laws/BinderResolvesInnermostFirst.bend`): a binder of the
document, else an item of the document (`def Lib.f` wins over the import
`Lib`), else `rest` in the file behind the import `Alias` of `Alias.rest`,
else Base (`laws/LspNavigationUsesBinder.bend`). Items come from [syntax](../syntax/)'s outline,
so navigation works in files that do not check, and sees unsaved edits.

## What the checker gives

- `bend <path> --check-only` checks the file and its imports and never runs
  `main`. The server must not execute the file being edited. Which runs the
  checker makes is data (`checker/argv.bend`), so
  `laws/LspCheckerNeverRunsMain.bend` proves every one carries `--check-only`;
  that bend honours the flag is trusted (`src/lsp/report.bend`), and `tests/checker.bend` runs a live `bend --check-only`.
- The report is text for people, parsed from bend's output
  (trusted in `src/lsp/report.bend`): an update that changes the format breaks it.
- A `LAWS.bend` alone always has open laws, since `PROOF.bend` beside it fills
  them: its TODOs are reported only while that `PROOF.bend` does not check clean.
- One error per run, a line and no columns: a diagnostic covers its line. An
  error inside an import lands on line 0, naming where it is.
- The live service checks full-document changes synchronously. Open buffers
  override disk in the local import graph. Named packages and Base use the
  configured library and compiler. On each event the server rechecks the
  other open documents and republishes changed errors, including on close.
  This can be slow with many open files. The snapshot follows lexical local
  imports and does not emulate symlink aliases or unsaved package-store edits.
  Normal completion removes the private copies.

[bolt](../)'s findings ride along, source `bolt(group:slug)` and code the
stable id (`bolt(style:wrap)`, `S003`),
each at the level the nearest `bolt.bend` gives its rule: errors as severity
1, warnings as 2, off ones dropped. The linter is pure, so it runs on the
text the editor shows: findings follow every edit, and each publish carries
the checker's current errors together with the linter's findings. The bolt.bend
candidates are the CLI's for the same path and working directory, so the
findings are exactly what `bolt <path>` grades for that file and text
(`laws/LspDiagnosticsMatchCli.bend`). What open, change, save and close
publish is decided by server.bend's `pub.*`, pure over the checker's errors and
the texts the files hold, and `laws/LspPublishesOnDocumentEvents.bend` states it.

Positions follow LSP 3.17's `positionEncoding`: initialize answers `utf-32`
when the client offers it and `utf-16` otherwise, and `enc.bend` converts
every character offset read or sent between bolt's code-point columns and
the negotiated encoding (a char past U+FFFF is two UTF-16 units). On a line
with no such char the two agree (`laws/LspUnitsMatchCharsBelowAstral.bend`), so a document
with none converts as utf-32 and never looks a line up.

Completion offers what could finish the name being typed: `Alias.pre` from the
file behind the alias; anything else from the document, its aliases and (once
a char is typed) Base. The server filters by prefix and each candidate replaces
the whole typed name, dots included, as the editor's own word stops at a dot.

A name that a binder of the document binds (a parameter, a let, a pattern, a
field, ..) resolves to that binder first ([syntax](../syntax/)'s bind): hover
shows the declaration or the line that bound it, definition lands exactly on
the binder, completion offers the visible names first. An item's own name (a
def, a law, a type) is that binder too, and its hover is the outline item:
the signature, then the comment above it, the same text a use of the name
gets. A proof `def Alias.law` hovers as the law in the file behind `Alias`,
which is where that comment is written. The server knows
binding sites, not types: a parameter has its annotation, a pattern binder has
its pattern.

References and rename work within a document: a binder's every use, or an
item's declaration and its uses in the file. Only a name bound in the
document renames (a Base name, or one behind an alias, is refused with a
message); uses of the item from other files through an alias are not touched.
Semantic tokens (`semantic.bend`) classify every name by what it refers to,
so a parameter stays a parameter at each use and a constructor of the file
is one wherever it appears; a name from elsewhere is read by its shape
(`Bool.pick` a function, `U32` a type, `Nil{` a constructor). Comments,
strings and numbers are left to the editor's grammar.

Not yet: exact ranges for top-level items (an item is its line), rename
across files, percent-encoded URIs when matching open documents.

### Trusted compiler profiles

By default the checker runs `bend` from `PATH` and inherits `BEND_LIB`. To
select a compiler and dependency store per project or lane, set
`BOLT_PROFILES` in the environment that starts bolt to a trusted UTF-8 file.
Each line (LF or CRLF) contains three tab-separated fields, an absolute project directory,
an absolute compiler executable, and an absolute `BEND_LIB` directory. A `-` in the
compiler or library field inherits that process default. For example (the
separators below are tabs):

```text
/work/example	/opt/bend-stable/bin/bend	/opt/bend-stable/lib
/work/example/next	/opt/bend-next/bin/bend	/opt/bend-next/lib
```

The longest matching directory wins, on a whole path-component boundary;
equal roots use the first row. Roots must be absolute, normalized, and have
no trailing slash except `/`. Paths are matched lexically, without resolving
symlinks. Invalid rows are ignored; an explicitly configured file that cannot
be read prevents the checker from running. Unmatched paths use the defaults.
Each library directory is an ordinary Bend library store, including its
`names/` entries and hash directories; bolt does not alter it. Separate
compiler installations supply their own Base versions. Bolt passes the
compiler path as a literal executable, never as a shell command, and does not
read compiler commands from repository settings. The profile file is trusted:
any executable named there runs with the bolt process's privileges. Protect the
file and set the environment only to a file you trust.

The internal `checker/bend.bend` `run(original, input)` API selects by the
original path and checks the input path with `--check-only`; it returns the
raw compiler output, an exit-success boolean, and a status tag. This allows a
temporary overlay to use the original file's profile. Nonzero exit, signal,
spawn failure, or an unreadable profile file never counts as success. The
disk-only service continues to use the same path for both.
