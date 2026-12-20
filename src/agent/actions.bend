# CPU-only proof actions shared by stdio and the command line.
import Base
import ./engine.bend as E
import ../tools/find.bend as Find
import ../tools/find-engine.bend as Index
import ../lsp/proto.bend as Proto
import ../tools/explain.bend as Explain
import ../tools/goal.bend as Goal
import ../tools/suggest.bend as Suggest
import ../syntax/lex.bend as Lex
import ../lsp/checker/overlay.bend as Overlay
import ../lsp/checker/snapshot.bend as Snapshot
import ../lsp/checker/service.bend as Bend
import ../lsp/docs.bend as Docs
import ezjson@1.5.0.0/main.bend as Json
import ezjson@1.5.0.0/src/value.bend as J

# Each probe sees this exact version of the entry and its dependencies.
type Input is Data:
  Input{path: String, source: String, docs: List<&2, Docs.Doc>}

# Convert a renderer result into the shared wire contract.
def answer(pair: String & String) -> E.Answer:
  (text, json) = pair
  E.Answer{text, json, True{}}

# Require both exit success and the positive proof verdict.
def valid(r: Bend.RunResult) -> Bool:
  Bend.RunResult{ok, text, _tag} = r
  Snapshot.verified(ok, text)

# Only a unique substitution in the original source may be certified.
def attempt(~host: Bend.Host, s: Suggest.Scan, path: String, docs: List<&2, Docs.Doc>) -> IO(Bool):
  match s:
    case Suggest.Scan{1n+0n, parts}:
      do IO<Bool>:
        r : Bend.RunResult <- Overlay.run(~host, path, String.join(List.reverse(&2, String, parts), ""), docs)
        return valid(r)
    case _other:
      IO.pure(Bool, False{})

# Verify each expression independently. Keep the successful ones only.
def candidates(~host: Bend.Host, xs: List<&2, String>, +input: Input, +hole: String) -> IO(List<&2, String>):
  match xs:
    case Nil{}:
      IO.pure(List<&2, String>, [])
    case Con{+x, rest}:
      Input{path, source, docs} = input
      do IO<List<&2, String>>:
        scan : Suggest.Scan = Suggest.scan(Lex.tokens(source), hole, x, Suggest.State{False{}, 0n, []})
        ok : Bool <- attempt(~host, scan, path, docs)
        more : List<&2, String> <- candidates(~host, rest, input, hole)
        return Suggest.accepted(ok, x, more)

# Name before the first colon of a context entry.
def locals.one(parts: List<&2, String>, rest: List<&2, String>) -> List<&2, String>:
  match parts:
    case Con{name, Con{_ty, _tail}}:
      String.trim(name) <> rest
    case _other:
      rest

# Local hypotheses and variables are small candidate expressions.
def locals(lines: List<&2, String>) -> List<&2, String>:
  match lines:
    case Nil{}:
      []
    case Con{h, t}:
      locals.one(String.split(h, ':'), locals(t))

# A goal provides names only. Every solution still requires a full check.
def suggest(~host: Bend.Host, +input: Input, gs: List<&2, Goal.Goal>, want: String) -> IO(E.Answer):
  Input{+path, _src, _docs} = input
  match gs:
    case Nil{}:
      IO.pure(E.Answer, answer(Suggest.report(path, want, [])))
    case Con{Goal.Goal{+hole, _expected, ctx, _place, _line}, _rest}:
      do IO<E.Answer>:
        terms : List<&2, String> = "{==}" <> List.take(&2, String, locals(String.lines(ctx)), 12n)
        xs : List<&2, String> <- candidates(~host, terms, input, hole)
        return answer(Suggest.report(path, hole, xs))

def probe.more.scan(
  scan: Suggest.Scan,
  g: Goal.Goal,
  keep: Bool,
  go: String -> IO(List<&2, Goal.Goal>)
) -> IO(List<&2, Goal.Goal>):
  match scan:
    case Suggest.Scan{0n, _parts}:
      IO.pure(List<&2, Goal.Goal>, Bool.pick(List<&2, Goal.Goal>, keep, [g], []))
    case Suggest.Scan{1n+_n, parts}:
      do IO<List<&2, Goal.Goal>>:
        +gs : List<&2, Goal.Goal> <- go(String.join(List.reverse(&2, String, parts), ""))
        return Bool.pick(List<&2, Goal.Goal>, keep, g <> gs, gs)

# A first match ends discovery before scanning or checking another snapshot.
def probe.more(
  first: Bool,
  keep: Bool,
  +g: Goal.Goal,
  source: String,
  go: String -> IO(List<&2, Goal.Goal>)
) -> IO(List<&2, Goal.Goal>):
  match first keep:
    case True{} True{}:
      IO.pure(List<&2, Goal.Goal>, [g])
    case _first +selected:
      Goal.Goal{name, _ty, _ctx, _place, _line} = g
      scan = Suggest.scan(Lex.tokens(source), name, "?TODO", Suggest.State{False{}, 0n, []})
      probe.more.scan(scan, g, selected, go)

# The compiler stops at the first type error. Mask each earlier named hole
# with the official TODO syntax for discovery only, never for certification.
def probe.next(
  gs: List<&2, Goal.Goal>,
  source: String,
  first: Bool,
  want: String,
  go: String -> IO(List<&2, Goal.Goal>)
) -> IO(List<&2, Goal.Goal>):
  match gs:
    case Nil{}:
      IO.pure(List<&2, Goal.Goal>, [])
    case Con{+g, _rest}:
      Goal.Goal{name, _ty, _ctx, _place, _line} = g
      probe.more(first, Goal.selected(name, want), g, source, go)

# Parse only this file's goals.
def goals(r: Bend.RunResult, source: String) -> List<&2, Goal.Goal>:
  Bend.RunResult{_ok, raw, _tag} = r
  Goal.goals(source, raw, "")

# Bound the number of compiler processes for incomplete files.
def probe(
  ~host: Bend.Host,
  fuel: Nat,
  +path: String,
  +source: String,
  +docs: List<&2, Docs.Doc>,
  +first: Bool,
  +want: String
) -> IO(List<&2, Goal.Goal>):
  match fuel:
    case 0n:
      IO.pure(List<&2, Goal.Goal>, [])
    case 1n+f:
      do IO<List<&2, Goal.Goal>>:
        r : Bend.RunResult <- Overlay.run(~host, path, source, docs)
        probe.next(goals(r, source), source, first, want, s => probe(~host, f, path, s, docs, first, want))

# Emit all selected goals as one response.
def report(path: String, +gs: List<&2, Goal.Goal>) -> E.Answer:
  empty = List.is_empty(&2, Goal.Goal, gs)
  E.Answer{Bool.pick(String, empty, "No matching goal reported.", String.join(Goal.text.go(gs), "\n\n")),
    Json.print(Json.obj([("path", J.JStr{path}), ("goals", Json.arr(Goal.json.go(gs)))])), True{}}

# A failed launch is distinct from a checker rejection.
def explain(r: Bend.RunResult) -> E.Answer:
  match r:
    case Bend.RunResult{_ok, raw, 'x'}:
      E.Answer{"Checker unavailable. " ++ raw, "null", False{}}
    case Bend.RunResult{_ok, raw, 's'}:
      E.Answer{"Checker interrupted. " ++ raw, "null", False{}}
    case Bend.RunResult{_ok, raw, _tag}:
      answer(Explain.render(raw))

# Render goals or check candidates against the original buffer.
def render(~host: Bend.Host, name: String, input: Input, gs: List<&2, Goal.Goal>, hole: String) -> IO(E.Answer):
  match name:
    case "goal":
      Input{path, _source, _docs} = input
      IO.pure(E.Answer, report(path, gs))
    case _suggest:
      suggest(~host, input, gs, hole)

# Only an unfiltered goal request needs to collect further matches.
def probe.first(name: String, hole: String) -> Bool:
  match name:
    case "goal":
      Bool.not(String.is_empty(hole))
    case _suggest:
      True{}

# Mask only for goal discovery. Verification always sees the unmasked input.
def discover(
  ~host: Bend.Host,
  +input: Input,
  +name: String,
  +hole: String,
  +r: Bend.RunResult
) -> IO(E.Answer):
  Input{+path, +source, docs} = input
  do IO<E.Answer>:
    +first : Bool = probe.first(name, hole)
    gs : List<&2, Goal.Goal> <- probe.next(goals(r, source), source, first, hole,
      s => probe(~host, 31n, path, s, docs, first, hole))
    render(~host, name, input, gs, hole)

# Branch on the computed flag before inspecting the result. Matching a
# string literal together with a record expands the fallback for every char.
def dispatch.result(
  ~host: Bend.Host,
  explain_only: Bool,
  name: String,
  input: Input,
  hole: String,
  r: Bend.RunResult
) -> IO(E.Answer):
  match explain_only:
    case True{}:
      IO.pure(E.Answer, explain(r))
    case False{}:
      match r:
        case Bend.RunResult{_ok, raw, 'x'}:
          IO.pure(E.Answer, E.Answer{"Checker unavailable. " ++ raw, "null", False{}})
        case Bend.RunResult{_ok, raw, 's'}:
          IO.pure(E.Answer, E.Answer{"Checker interrupted. " ++ raw, "null", False{}})
        case result:
          discover(~host, input, name, hole, result)

# Every proof action starts with the synchronized file.
def dispatch(~host: Bend.Host, +input: Input, +name: String, hole: String) -> IO(E.Answer):
  Input{path, source, docs} = input
  do IO<E.Answer>:
    r : Bend.RunResult <- Overlay.run(~host, path, source, docs)
    dispatch.result(~host, String.eq(name, "explain"), name, input, hole, r)

# Accept either spelling of the selector.
def bare(name: String) -> String:
  match name:
    case SCon{'?', rest}:
      rest
    case other:
      other

def file.read(
  ~host: Bend.Host,
  m: Maybe<&2, String>,
  name: String,
  path: String,
  hole: String,
  docs: List<&2, Docs.Doc>
) -> IO(E.Answer):
  match m:
    case None{}:
      IO.pure(E.Answer, E.Answer{"Cannot read " ++ path, "null", False{}})
    case Some{text}:
      dispatch(~host, Input{path, text, docs}, name, bare(hole))

# Resolve relative CLI paths before comparing with editor URIs.
def file(~host: Bend.Host, name: String, path: String, hole: String, +docs: List<&2, Docs.Doc>) -> IO(E.Answer):
  do IO<E.Answer>:
    +cwd : String <- Bend.cwd(host)
    +p : String = Snapshot.absolute(cwd, path)
    m : Maybe<&2, String> <- Overlay.read(~host, docs, cwd, p)
    file.read(~host, m, name, p, hole, docs)

# Search the synchronized texts of open documents, including new files.
def sources(docs: List<&2, Docs.Doc>) -> List<&2, Index.Source>:
  match docs:
    case Nil{}:
      []
    case Con{Docs.Doc{uri, text, _errors, _marks}, rest}:
      Index.Source{Proto.path(uri), text} <> sources(rest)

# The LSP response body uses the CLI envelope.
def editor(~host: Bend.Host, +name: String, path: String, arg: String, docs: List<&2, Docs.Doc>) -> IO(String):
  match name:
    case "find":
      IO.pure(String, E.envelope("find", answer(Find.render(arg, Find.Loaded{sources(docs), []}))))
    case +action:
      do IO<String>:
        a : E.Answer <- file(~host, action, path, arg, docs)
        return E.envelope(action, a)

def found.pair(pair: String & String, errors: List<&2, String>) -> E.Answer:
  (t, j) = pair
  E.Answer{t, j, List.is_empty(&2, String, errors)}

# Keep partial matches but signal a failed read to scripts.
def found(query: String, +loaded: Find.Loaded) -> E.Answer:
  Find.Loaded{_sources, errors} = loaded
  found.pair(Find.render(query, loaded), errors)

# CLI arguments have already passed arity validation.
def run.args(~host: Bend.Host, args: List<&2, String>, name: String) -> IO(E.Answer):
  match args name:
    case Con{query, paths} "find":
      do IO<E.Answer>:
        loaded : Find.Loaded <- Find.load(~host, 100000n, Find.default.paths(paths), Find.Loaded{[], []})
        return found(query, loaded)
    case Con{path, Con{hole, _rest}} action:
      file(~host, action, path, hole, [])
    case Con{path, Nil{}} action:
      file(~host, action, path, "", [])
    case Nil{} _:
      IO.pure(E.Answer, E.Answer{"Missing argument", "null", False{}})

# All hosts reject a missing operand before interpreting the command.
def run(~host: Bend.Host, name: String, args: List<&2, String>) -> IO(E.Answer):
  run.args(~host, args, name)
