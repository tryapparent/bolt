# explain: pure, CPU/GPU-safe rendering of Bend checker reports. The report
# format and the lexer's interpretation of printed terms are trusted at the
# same boundary as lsp/report. A token difference is a textual focus, not a
# claim about the checker's unification or the cause of the error.
import Base
import ../lsp/report.bend as Rep
import ../lazy/lazy.bend as Lazy
import ../syntax/lex.bend as Lex
import ezjson@1.5.0.0/main.bend as Json
import ezjson@1.5.0.0/src/value.bend as J

# The text of a token.
def token_text(t: Lex.Tok) -> String:
  Lex.Tok{_kind, text, _line, _col} = t
  text

# Remove a common token prefix; once a token differs, retain both tails.
def trim(a: List<&2, Lex.Tok>, b: List<&2, Lex.Tok>) -> List<&2, Lex.Tok> & List<&2, Lex.Tok>:
  match a b:
    case Con{+ah, +at} Con{+bh, +bt}:
      Lazy.stop(List<&2, Lex.Tok> & List<&2, Lex.Tok>, Bool.not(String.eq(token_text(ah), token_text(bh))),
        (ah <> at, bh <> bt), _u => trim(at, bt))
    case xs ys:
      (xs, ys)

# Restore the suffix-trimmed spans to their original order.
def focus.finish(pair: List<&2, Lex.Tok> & List<&2, Lex.Tok>) -> String & String:
  (ar, br) = pair
  (Lex.text(List.reverse(&2, Lex.Tok, ar)), Lex.text(List.reverse(&2, Lex.Tok, br)))

# Trim the common suffix by comparing the reversed token sequences.
def focus.suffix(pair: List<&2, Lex.Tok> & List<&2, Lex.Tok>) -> String & String:
  (a, b) = pair
  focus.finish(trim(List.reverse(&2, Lex.Tok, a), List.reverse(&2, Lex.Tok, b)))

# Remove common prefix and suffix tokens, leaving a focused textual span.
def focus(expected: String, observed: String) -> String & String:
  focus.suffix(trim(Lex.tokens(expected), Lex.tokens(observed)))

# Find one named checker field before Context, if present.
def field(lines: List<&2, String>, +prefix: String) -> Maybe<&2, String>:
  match lines:
    case Nil{}:
      None{}
    case Con{+h, t}:
      Lazy.stop(Maybe<&2, String>, String.eq(h, "Context:"), None{}, _u =>
        Lazy.stop(Maybe<&2, String>, String.starts_with(h, prefix),
          Some{String.trim(String.drop(h, String.length(prefix)))},
          _v => field(t, prefix)))

# A parsed report item, retaining the complete checker message and position.
type Item is Data:
  Item{place: String, line: U32, message: String, expected: Maybe<&2, String>, observed: Maybe<&2, String>}

# Read both fields only from the same error.
def item(r: Rep.Raw) -> Item:
  Rep.Raw{place, line, +body} = r
  +ls = String.lines(body)
  Item{place, line, body, field(ls, "expected :"), field(ls, "observed :")}

# Convert every checker error, in order.
def items(rs: List<&2, Rep.Raw>) -> List<&2, Item>:
  match rs:
    case Nil{}:
      []
    case Con{r, t}:
      item(r) <> items(t)

# Display an empty focused span as an insertion or deletion.
def shown(+s: String) -> String:
  Bool.pick(String, String.is_empty(s), "(empty)", s)

# A one-based argument path through shared type applications and tuples.
def position.step(token: String, stack: List<&2, U32>) -> List<&2, U32>:
  match token stack:
    case "<" xs:
      1 <> xs
    case "(" xs:
      1 <> xs
    case "[" xs:
      1 <> xs
    case "," Con{n, xs}:
      (n + 1 : U32) <> xs
    case ">" Con{_n, xs}:
      xs
    case ")" Con{_n, xs}:
      xs
    case "]" Con{_n, xs}:
      xs
    case _ xs:
      xs

# The argument stack, literal mode, and whether the previous char could start an arrow.
type PathState is Data:
  PathState{stack: List<&2, U32>, mode: Lex.Mode, arrow: Bool}

# Read one unquoted character, treating -> and => as ordinary term text.
def position.outside(token: String, arrow: Bool, stack: List<&2, U32>) -> PathState:
  match token arrow:
    case "\"" _:
      PathState{stack, Lex.InStr{}, False{}}
    case "'" _:
      PathState{stack, Lex.InChar{}, False{}}
    case "-" _:
      PathState{stack, Lex.Fresh{}, True{}}
    case "=" _:
      PathState{stack, Lex.Fresh{}, True{}}
    case ">" True{}:
      PathState{stack, Lex.Fresh{}, False{}}
    case other _:
      PathState{position.step(other, stack), Lex.Fresh{}, False{}}

def position.read(mode: Lex.Mode, c: Char, arrow: Bool, stack: List<&2, U32>) -> PathState:
  match mode:
    case Lex.Fresh{}:
      position.outside(SCon{c, ""}, arrow, stack)
    case literal:
      PathState{stack, Lex.after(literal, Lex.classify(c)), False{}}

def position.go(a: List<&2, Char>, b: List<&2, Char>, +st: PathState) -> List<&2, U32>:
  match a b:
    case Con{+h, t} Con{k, u}:
      PathState{+stack, mode, arrow} = st
      Lazy.stop(List<&2, U32>, Bool.not(Char.is_eq(h, k)), stack,
        _v => position.go(t, u, position.read(mode, h, arrow, stack)))
    case _ _:
      PathState{stack, _mode, _arrow} = st
      stack

def position.show(xs: List<&2, U32>) -> List<&2, String>:
  match xs:
    case Nil{}:
      []
    case Con{n, t}:
      U32.show(n) <> position.show(t)

# Nested argument numbers leading to the first difference, outermost first.
def position(a: String, b: String) -> String:
  path = position.go(String.to_list(a), String.to_list(b), PathState{[], Lex.Fresh{}, False{}})
  String.join(position.show(List.reverse(&2, U32, path)), ".")

# Format a focused pair for a person.
def detail.pair(+at: String, pair: String & String) -> String:
  (x, y) = pair
  Bool.pick(String, String.is_empty(at), "Difference", "Difference at argument " ++ at) ++ ":\n  expected: " ++ shown(x) ++ "\n  observed: " ++ shown(y) ++ "\n"

# Explain only when the checker supplied both sides.
def detail(e: Maybe<&2, String>, o: Maybe<&2, String>) -> String:
  match e o:
    case Some{+a} Some{+b}:
      detail.pair(position(a, b), focus(a, b))
    case _ _:
      ""

# Human-readable summaries for all parsed errors.
def summaries(xs: List<&2, Item>) -> String:
  match xs:
    case Nil{}:
      ""
    case Con{Item{_place, _line, _message, e, o}, t}:
      detail(e, o) ++ summaries(t)

# An optional string in the JSON schema.
def optional(s: Maybe<&2, String>) -> J.Json:
  match s:
    case None{}:
      J.JNull{}
    case Some{x}:
      J.JStr{x}

# Serialize the focused pair.
def focus_json.pair(at: String, pair: String & String) -> J.Json:
  (x, y) = pair
  Json.obj([("argumentPath", J.JStr{at}), ("expected", J.JStr{x}), ("observed", J.JStr{y})])

# Focus fields are null for errors without both type fields.
def focus_json(e: Maybe<&2, String>, o: Maybe<&2, String>) -> J.Json:
  match e o:
    case Some{+a} Some{+b}:
      focus_json.pair(position(a, b), focus(a, b))
    case _ _:
      J.JNull{}

# A JSON error, with the original checker message and its location.
def item_json(i: Item) -> J.Json:
  Item{place, line, message, +e, +o} = i
  Json.obj([("place", J.JStr{place}), ("line", J.JNum{U32.show(line)}), ("message", J.JStr{message}),
    ("expected", optional(e)), ("observed", optional(o)), ("focus", focus_json(e, o))])

# JSON errors in report order.
def items_json(xs: List<&2, Item>) -> List<&2, J.Json>:
  match xs:
    case Nil{}:
      []
    case Con{h, t}:
      item_json(h) <> items_json(t)

# The raw checker text is always retained, including an unrecognized report.
def render(+raw: String) -> String & String:
  +es = items(Rep.finish(Rep.run(String.lines(raw), Rep.St{False{}, False{}, [], 0, "", []})))
  (summaries(es) ++ raw, Json.print(Json.obj([("raw", J.JStr{raw}), ("errors", Json.arr(items_json(es)))])))
