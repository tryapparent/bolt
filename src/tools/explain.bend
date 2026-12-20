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

# Format a focused pair for a person.
def detail.pair(pair: String & String) -> String:
  (x, y) = pair
  "Difference (textual):\n  expected: " ++ shown(x) ++ "\n  observed: " ++ shown(y) ++ "\n"

# Explain only when the checker supplied both sides.
def detail(e: Maybe<&2, String>, o: Maybe<&2, String>) -> String:
  match e o:
    case Some{a} Some{b}:
      detail.pair(focus(a, b))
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
def focus_json.pair(pair: String & String) -> J.Json:
  (x, y) = pair
  Json.obj([("expected", J.JStr{x}), ("observed", J.JStr{y})])

# Focus fields are null for errors without both type fields.
def focus_json(e: Maybe<&2, String>, o: Maybe<&2, String>) -> J.Json:
  match e o:
    case Some{a} Some{b}:
      focus_json.pair(focus(a, b))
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
