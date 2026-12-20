# CPU-only effects. Mirror the local import closure under a private root.
# The compiler resolves symlinks before imports, so each module needs a copy.
import Base
import ../../lazy/lazy.bend as Lazy
import ./bend.bend as Bend
import ./snapshot.bend as S
import ./answer.bend as C
import ./names.bend as Names
import ./argv.bend as Argv
import ../docs.bend as Docs
import ../files/disk.bend as Disk
import ../path.bend as Path
import ../report.bend as Rep
import ../../syntax/outline.bend as Outline
import ../../rules/imports.bend as Imports

# Empty root allocates, empty path removes, otherwise create a new file.
def bolt.snapshot(root: String, path: String, text: String) -> IO(String):
  import "./private.c"
  import "./private.js"

# Read from disk only for a document absent from the editor.
def read.at(m: Maybe<&2, String>, path: String) -> IO(Maybe<&2, String>):
  match m:
    case None{}:
      Disk.read(path)
    case Some{t}:
      IO.pure(Maybe<&2, String>, Some{t})

# The synchronized source of an absolute path.
def read(docs: List<&2, Docs.Doc>, +path: String) -> IO(Maybe<&2, String>):
  read.at(S.lookup(docs, path), path)

# Missing files stay missing so the checker can diagnose the import.
def copy.one(root: String, +path: String, m: Maybe<&2, String>) -> IO(Bool & List<&2, String>):
  match m:
    case None{}:
      IO.pure(Bool & List<&2, String>, (True{}, []))
    case Some{+text}:
      do IO<Bool & List<&2, String>>:
        status : String <- bolt.snapshot(root, path, text)
        return (String.eq(status, "ok"), S.deps(Outline.items(text), Path.dir(path)))

def copy.next(
  pair: Bool & List<&2, String>,
  rest: List<&2, String>,
  go: List<&2, String> -> IO(Bool)
) -> IO(Bool):
  (ok, deps) = pair
  match ok:
    case True{}:
      go(List.append(&2, String, deps, rest))
    case False{}:
      IO.pure(Bool, False{})

def copy.visit(
  seen: Bool,
  root: String,
  docs: List<&2, Docs.Doc>,
  +path: String,
  rest: List<&2, String>,
  go: List<&2, String> -> IO(Bool)
) -> IO(Bool):
  match seen:
    case True{}:
      go(rest)
    case False{}:
      do IO<Bool>:
        m : Maybe<&2, String> <- read(docs, path)
        pair : Bool & List<&2, String> <- copy.one(root, path, m)
        copy.next(pair, rest, go)

# Visit each module once, including cycles. Exhaustion fails closed.
def copy(
  fuel: Nat,
  todo: List<&2, String>,
  +seen: List<&2, String>,
  +root: String,
  +docs: List<&2, Docs.Doc>
) -> IO(Bool):
  match fuel todo:
    case _ Nil{}:
      IO.pure(Bool, True{})
    case 0n _:
      IO.pure(Bool, False{})
    case 1n+f Con{+p, rest}:
      copy.visit(Imports.has(seen, p), root, docs, p, rest, xs => copy(f, xs, p <> seen, root, docs))

# Strip the private prefix in compiler locations and missing-file messages.
def clean.go(s: String, +root: String, acc: String) -> String:
  match s:
    case SNil{}:
      String.reverse(acc)
    case SCon{+h, +t}:
      +next = {SCon{h, acc} : String}
      clean.go(t, root, Lazy.stop(String, Bool.not(String.starts_with(next, root)), next,
        _u => String.drop(next, String.length(root))))

# Restore the original reported locations.
def clean(r: Bend.RunResult, root: String) -> Bend.RunResult:
  Bend.RunResult{ok, text, tag} = r
  Bend.RunResult{ok, clean.go(text, String.reverse(root), ""), tag}

def run.ready(ok: Bool, +path: String, root: String) -> IO(Bend.RunResult):
  match ok:
    case False{}:
      IO.pure(Bend.RunResult, Bend.RunResult{False{}, "Cannot prepare isolated check", 'x'})
    case True{}:
      Bend.run(path, root ++ path)

def run.copy(text: Maybe<&2, String>, +root: String, +path: String, docs: List<&2, Docs.Doc>) -> IO(Bool):
  match text:
    case None{}:
      copy(100000n, [path], [], root, docs)
    case Some{source}:
      do IO<Bool>:
        first : Bool & List<&2, String> <- copy.one(root, path, Some{source})
        copy.next(first, [], xs => copy(100000n, xs, [path], root, docs))

def run.start(
  empty: Bool,
  +root: String,
  +path: String,
  text: Maybe<&2, String>,
  docs: List<&2, Docs.Doc>
) -> IO(Bend.RunResult):
  match empty:
    case True{}:
      run.ready(False{}, path, root)
    case False{}:
      do IO<Bend.RunResult>:
        ok : Bool <- run.copy(text, root, path, docs)
        r : Bend.RunResult <- run.ready(ok, path, root)
        _removed : String <- bolt.snapshot(root, "", "")
        return clean(r, root)

# Check a replacement without mutating editor or disk state.
def run(+path: String, text: String, docs: List<&2, Docs.Doc>) -> IO(Bend.RunResult):
  do IO<Bend.RunResult>:
    +root : String <- bolt.snapshot("", "", "")
    run.start(String.is_empty(root), root, path, Some{text}, docs)

# Resolve a companion proof against the same buffers.
def settle(
  m: Maybe<&2, Argv.Run>,
  ds: List<&2, Rep.Diag>,
  +docs: List<&2, Docs.Doc>
) -> IO(C.Answer):
  match m:
    case None{}:
      IO.pure(C.Answer, C.Checked{ds})
    case Some{Argv.Run{+p, _flag}}:
      do IO<C.Answer>:
        +root : String <- bolt.snapshot("", "", "")
        r : Bend.RunResult <- run.start(String.is_empty(root), root, p, None{}, docs)
        return C.proved(C.answer(None{}, Bend.tagged(r)), ds)

# Report failed launches separately from clean checks.
def diagnostics(+r: Bend.RunResult, text: String) -> List<&2, Rep.Diag>:
  match r:
    case Bend.RunResult{_ok, raw, 'x'}:
      [Rep.Diag{0, "Checker unavailable. " ++ raw}]
    case Bend.RunResult{_ok, _raw, 's'}:
      [Rep.Diag{0, "Checker interrupted."}]
    case other:
      C.errors(C.answer(Names.of(Some{text}), Bend.tagged(other)))

# The proof beside a laws file must also see every synchronized buffer.
def check(+path: String, +text: String, +docs: List<&2, Docs.Doc>) -> IO(C.Answer):
  do IO<C.Answer>:
    r : Bend.RunResult <- run(path, text, docs)
    +ds : List<&2, Rep.Diag> = diagnostics(r, text)
    settle(Argv.followup(ds, path), ds, docs)
