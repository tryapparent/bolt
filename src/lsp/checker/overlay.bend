# CPU-only effects. Mirror the local import closure under a private root.
# The compiler resolves symlinks before imports, so each module needs a copy.
import Base
import ../../lazy/lazy.bend as Lazy
import ./service.bend as Bend
import ./snapshot.bend as S
import ./answer.bend as C
import ./names.bend as Names
import ./argv.bend as Argv
import ../docs.bend as Docs
import ../path.bend as Path
import ../report.bend as Rep
import ../../syntax/outline.bend as Outline
import ../../rules/imports.bend as Imports

# Read from disk only for a document absent from the editor.
def read.at(~host: Bend.Host, m: Maybe<&2, String>, path: String) -> IO(Maybe<&2, String>):
  match m:
    case None{}:
      Bend.read(host, path)
    case Some{t}:
      IO.pure(Maybe<&2, String>, Some{t})

# The synchronized source of an absolute path.
def read(~host: Bend.Host, docs: List<&2, Docs.Doc>, cwd: String, +path: String) -> IO(Maybe<&2, String>):
  read.at(~host, S.lookup_at(docs, cwd, path), path)

# Missing files stay missing so the checker can diagnose the import.
def copy.one(~host: Bend.Host, root: String, +path: String, m: Maybe<&2, String>) -> IO(Bool & List<&2, String>):
  match m:
    case None{}:
      IO.pure(Bool & List<&2, String>, (True{}, []))
    case Some{+text}:
      do IO<Bool & List<&2, String>>:
        status : String <- Bend.store(host, root, path, text)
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
  ~host: Bend.Host,
  seen: Bool,
  root: String,
  docs: List<&2, Docs.Doc>,
  cwd: String,
  +path: String,
  rest: List<&2, String>,
  go: List<&2, String> -> IO(Bool)
) -> IO(Bool):
  match seen:
    case True{}:
      go(rest)
    case False{}:
      do IO<Bool>:
        m : Maybe<&2, String> <- read(~host, docs, cwd, path)
        pair : Bool & List<&2, String> <- copy.one(~host, root, path, m)
        copy.next(pair, rest, go)

# Visit each module once, including cycles. Exhaustion fails closed.
def copy(
  ~host: Bend.Host,
  fuel: Nat,
  todo: List<&2, String>,
  +seen: List<&2, String>,
  +root: String,
  +docs: List<&2, Docs.Doc>,
  +cwd: String
) -> IO(Bool):
  match fuel todo:
    case _ Nil{}:
      IO.pure(Bool, True{})
    case 0n _:
      IO.pure(Bool, False{})
    case 1n+f Con{+p, rest}:
      copy.visit(~host, Imports.has(seen, p), root, docs, cwd, p, rest,
        xs => copy(~host, f, xs, p <> seen, root, docs, cwd))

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

def run.ready(~host: Bend.Host, ok: Bool, +path: String, root: String) -> IO(Bend.RunResult):
  match ok:
    case False{}:
      IO.pure(Bend.RunResult, Bend.RunResult{False{}, "Cannot prepare isolated check", 'x'})
    case True{}:
      Bend.run(host, path, root ++ path)

def run.copy(
  ~host: Bend.Host,
  text: Maybe<&2, String>,
  +root: String,
  +path: String,
  docs: List<&2, Docs.Doc>,
  cwd: String
) -> IO(Bool):
  match text:
    case None{}:
      copy(~host, 100000n, [path], [], root, docs, cwd)
    case Some{source}:
      do IO<Bool>:
        first : Bool & List<&2, String> <- copy.one(~host, root, path, Some{source})
        copy.next(first, [], xs => copy(~host, 100000n, xs, [path], root, docs, cwd))

def run.isolated(
  ~host: Bend.Host,
  empty: Bool,
  +root: String,
  +path: String,
  text: Maybe<&2, String>,
  docs: List<&2, Docs.Doc>,
  cwd: String
) -> IO(Bend.RunResult):
  match empty:
    case True{}:
      run.ready(~host, False{}, path, root)
    case False{}:
      do IO<Bend.RunResult>:
        ok : Bool <- run.copy(~host, text, root, path, docs, cwd)
        r : Bend.RunResult <- run.ready(~host, ok, path, root)
        _removed : String <- Bend.store(host, root, "", "")
        return clean(r, root)

def run.start(
  ~host: Bend.Host,
  empty: Bool,
  root: String,
  path: String,
  text: Maybe<&2, String>,
  docs: List<&2, Docs.Doc>
) -> IO(Bend.RunResult):
  do IO<Bend.RunResult>:
    +cwd : String <- Bend.cwd(host)
    run.isolated(~host, empty, root, S.absolute(cwd, path), text, docs, cwd)

def run.in(~host: Bend.Host, cwd: String, path: String, text: String, docs: List<&2, Docs.Doc>) -> IO(Bend.RunResult):
  do IO<Bend.RunResult>:
    +root : String <- Bend.store(host, "", "", "")
    run.isolated(~host, String.is_empty(root), root, path, Some{text}, docs, cwd)

# Check a replacement without mutating editor or disk state.
def run(~host: Bend.Host, path: String, text: String, docs: List<&2, Docs.Doc>) -> IO(Bend.RunResult):
  do IO<Bend.RunResult>:
    +cwd : String <- Bend.cwd(host)
    run.in(~host, cwd, S.absolute(cwd, path), text, docs)

# Clear the first report only when the companion's proof verdict is confirmed.
def settle.result(r: Bend.RunResult, ds: List<&2, Rep.Diag>) -> C.Answer:
  Bend.RunResult{ok, output, _tag} = r
  C.Checked{Bool.pick(List<&2, Rep.Diag>, S.verified(ok, output), [], ds)}

# Resolve a companion proof against the same buffers.
def settle(
  ~host: Bend.Host,
  m: Maybe<&2, Argv.Run>,
  ds: List<&2, Rep.Diag>,
  +docs: List<&2, Docs.Doc>
) -> IO(C.Answer):
  match m:
    case None{}:
      IO.pure(C.Answer, C.Checked{ds})
    case Some{Argv.Run{+p, _flag}}:
      do IO<C.Answer>:
        +root : String <- Bend.store(host, "", "", "")
        r : Bend.RunResult <- run.start(~host, String.is_empty(root), root, p, None{}, docs)
        return settle.result(r, ds)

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
def check(~host: Bend.Host, path: String, +text: String, +docs: List<&2, Docs.Doc>) -> IO(C.Answer):
  do IO<C.Answer>:
    +cwd : String <- Bend.cwd(host)
    +p : String = S.absolute(cwd, path)
    r : Bend.RunResult <- run.in(~host, cwd, p, text, docs)
    +ds : List<&2, Rep.Diag> = diagnostics(r, text)
    settle(~host, Argv.followup(ds, p), ds, docs)
