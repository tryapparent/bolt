# Effectful adapter for find-engine. Directory listings and reads are trusted;
# the search itself is pure and can also consume unsaved editor sources.
import Base
import ezjson@1.5.0.0/main.bend as Json
import ezjson@1.5.0.0/src/value.bend as J
import ../lsp/checker/service.bend as Bend
import ./find-engine.bend as Engine

# A directory's entries as paths, including marked subdirectories.
def paths(names: List<&2, String>, +dir: String) -> List<&2, String>:
  match names:
    case Nil{}:
      []
    case Con{+n, t}:
      +rest = paths(t, dir)
      Bool.pick(List<&2, String>, Bool.or(String.ends_with(n, ".bend"),
        Bool.and(String.ends_with(n, "/"), Bool.not(String.starts_with(n, ".")))), (dir ++ "/" ++ n) <> rest, rest)

# Read failures are retained so an empty result never conceals a missing file.
type Loaded is Data:
  Loaded{sources: List<&2, Engine.Source>, errors: List<&2, String>}

# Add one successful file to the loaded result.
def loaded.ok(path: String, text: String, result: Loaded) -> Loaded:
  Loaded{sources, errors} = result
  Loaded{Engine.Source{path, text} <> sources, errors}

# Add one read failure to the loaded result.
def loaded.error(path: String, result: Loaded) -> Loaded:
  Loaded{sources, errors} = result
  Loaded{sources, path <> errors}

# Add one file read to the loaded result.
def loaded.file(m: Maybe<&2, String>, path: String, result: Loaded) -> Loaded:
  match m:
    case None{}:
      loaded.error(path, result)
    case Some{text}:
      loaded.ok(path, text, result)

# A directory expands into its queue; a file is read once.
def load.path(
  ~host: Bend.Host,
  dir: Bool,
  +p: String,
  t: List<&2, String>,
  acc: Loaded,
  rest: List<&2, String> -> Loaded -> IO(Loaded)
) -> IO(Loaded):
  match dir:
    case True{}:
      do IO<Loaded>:
        names : List<&2, String> <- Bend.entries(host, p)
        rest(List.append(&2, String, paths(names, p), t), acc)
    case False{}:
      do IO<Loaded>:
        text : Maybe<&2, String> <- Bend.read(host, p)
        rest(t, loaded.file(text, p, acc))

# Walk a bounded queue. Each consumed path spends fuel, including directories.
def load(~host: Bend.Host, fuel: Nat, queue: List<&2, String>, acc: Loaded) -> IO(Loaded):
  match fuel queue:
    case 0n Nil{}:
      IO.pure(Loaded, acc)
    case 0n Con{_p, _t}:
      IO.pure(Loaded, loaded.error("directory walk limit reached", acc))
    case 1n+_f Nil{}:
      IO.pure(Loaded, acc)
    case 1n+f Con{+p, t}:
      do IO<Loaded>:
        dir : Bool <- Bend.is_dir(host, p)
        load.path(~host, dir, p, t, acc, q => a => load(~host, f, q, a))

# Strings as JSON array elements.
def strings(xs: List<&2, String>) -> List<&2, J.Json>:
  match xs:
    case Nil{}:
      []
    case Con{h, t}:
      J.JStr{h} <> strings(t)

# One match includes its original signature as a usable example.
def json.entry(e: Engine.Entry) -> J.Json:
  Engine.Entry{p, l, n, s, imps} = e
  Json.obj([("path", J.JStr{p}), ("line", J.JNum{U32.show(l)}), ("column", J.JNum{"0"}),
    ("name", J.JStr{n}), ("signature", J.JStr{s}), ("imports", Json.arr(strings(imps)))])

# JSON values for each match.
def json.entries(es: List<&2, Engine.Entry>) -> List<&2, J.Json>:
  match es:
    case Nil{}:
      []
    case Con{h, t}:
      json.entry(h) <> json.entries(t)

# A human-readable result with one-based source lines.
def text.entries(es: List<&2, Engine.Entry>) -> List<&2, String>:
  match es:
    case Nil{}:
      []
    case Con{Engine.Entry{p, l, n, s, imps}, t}:
      (p ++ ":" ++ U32.show((l + 1 : U32)) ++ ":1: " ++ n ++ "\n" ++
        String.join(imps, "\n") ++ "\n" ++ s) <> text.entries(t)

# The editor may call this pure formatter with its own source snapshots.
def render(query: String, result: Loaded) -> String & String:
  Loaded{sources, +errors} = result
  +hits = Engine.search(Engine.index(sources), query)
  (String.join(List.append(&2, String, text.entries(hits), errors), "\n"),
    Json.print(Json.obj([("matches", Json.arr(json.entries(hits))), ("errors", Json.arr(strings(errors)))])))

# Default scope is the current directory.
def default.paths(paths: List<&2, String>) -> List<&2, String>:
  match paths:
    case Nil{}:
      ["."]
    case other:
      other

# Run against explicit files or directories. An empty path list searches '.'.
def run(~host: Bend.Host, query: String, paths: List<&2, String>) -> IO(String & String):
  do IO<String & String>:
    result : Loaded <- load(~host, 100000n, default.paths(paths), Loaded{[], []})
    return render(query, result)
