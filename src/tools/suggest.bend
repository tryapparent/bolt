# tools/suggest: bounded proof-hole candidates. CPU event loop only.
# The caller supplies an isolated, fail-closed compiler check: True must mean
# the complete substituted source passed a trusted proof check, including its
# imports, without unsafe code, open holes, process failures or execution.
# This module never writes files and cannot itself establish that contract.
import Base
import ../syntax/lex.bend as Lex
import ezjson@1.5.0.0/main.bend as Json
import ezjson@1.5.0.0/src/value.bend as J

# A scan's number of matching holes and source fragments in reverse order.
type Scan is Data:
  Scan{count: Nat, parts: List<&2, String>}

# Whether two adjacent tokens spell the selected named hole.
def is_hole(k: Lex.TokKind, q: String) -> Bool:
  match k:
    case Lex.TOp{}:
      String.eq(q, "?")
    case _:
      False{}

# Select a fragment after a checker verdict; a rejection contributes nothing.
def accepted(ok: Bool, candidate: String, rest: List<&2, String>) -> List<&2, String>:
  match ok:
    case True{}:
      candidate <> rest
    case False{}:
      rest

# The state also holds whether the preceding token was a question mark.
type State is Data:
  State{pending: Bool, count: Nat, parts: List<&2, String>}

# Update the reversed fragments when a name completes a question mark.
def step.hit(parts: List<&2, String>, count: Nat, replacement: String) -> State:
  match parts:
    case Con{_q, tail}:
      State{False{}, 1n+count, replacement <> tail}
    case Nil{}:
      State{False{}, count, []}

# Only name tokens can complete a hole.
def step.name(k: Lex.TokKind) -> Bool:
  match k:
    case Lex.TName{}:
      True{}
    case Lex.TUpper{}:
      True{}
    case _:
      False{}

# Take a hit or append the current token unchanged.
def step.choose(
  hit: Bool,
  k: Lex.TokKind,
  +t: String,
  _name: String,
  replacement: String,
  count: Nat,
  parts: List<&2, String>
) -> State:
  match hit:
    case True{}:
      step.hit(parts, count, replacement)
    case False{}:
      State{is_hole(k, t), count, t <> parts}

# Compute a scan state without inspecting comment or string contents.
def step(st: State, +k: Lex.TokKind, +t: String, +name: String, replacement: String) -> State:
  State{pending, count, parts} = st
  +hit = Bool.and(pending, Bool.and(step.name(k), String.eq(t, name)))
  step.choose(hit, k, t, name, replacement, count, parts)

# Scan once, retaining all original text except selected hole tokens.
def scan(toks: List<&2, Lex.Tok>, +name: String, +replacement: String, st: State) -> Scan:
  match toks:
    case Nil{}:
      State{_pending, count, parts} = st
      Scan{count, parts}
    case Con{Lex.Tok{k, t, _l, _c}, rest}:
      scan(rest, name, replacement, step(st, k, t, name, replacement))

# Only a unique target reaches the injected checker. The checker closure is
# affine, so this API tries one candidate per invocation.
def try_one(s: Scan, check: String -> IO(Bool)) -> IO(List<&2, String>):
  match s:
    case Scan{1n+0n, parts}:
      do IO<List<&2, String>>:
        ok : Bool <- check(String.join(List.reverse(&2, String, parts), ""))
        return accepted(ok, "{==}", [])
    case _:
      IO.pure(List<&2, String>, [])

# JSON array cells for candidate expressions.
def json_items(xs: List<&2, String>) -> J.Json:
  match xs:
    case Nil{}:
      J.JNil{}
    case Con{h, t}:
      J.JCons{J.JStr{h}, json_items(t)}

# A human-readable report and JSON payload for the enclosing command.
def report(path: String, +hole: String, +xs: List<&2, String>) -> String & String:
  (Bool.pick(String, List.is_empty(&2, String, xs), "No verified suggestion.",
    "Suggestions for ?" ++ hole ++ ":\n" ++ String.join(xs, "\n")),
    Json.print(Json.obj([("path", J.JStr{path}), ("hole", J.JStr{hole}),
      ("solutions", J.JArr{json_items(xs)})])))

# Try reflexivity. `hole` is the name without `?`.
def run(path: String, source: String, +hole: String, check: String -> IO(Bool)) -> IO(String & String):
  do IO<String & String>:
    xs : List<&2, String> <- try_one(scan(Lex.tokens(source), hole, "{==}", State{False{}, 0n, []}), check)
    return report(path, hole, xs)
