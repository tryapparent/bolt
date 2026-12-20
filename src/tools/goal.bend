# tools/goal: pure. Read the official checker's named-hole errors; the caller
# owns execution and must pass only output from the corresponding source.
# Bend reports one error at a time and treats ?TODO specially; a caller that
# wants later holes or ?TODO's type must run isolated probes with fresh names.
import Base
import ezjson@1.5.0.0/main.bend as Ezjson
import ezjson@1.5.0.0/src/value.bend as J
import ../lazy/lazy.bend as Lazy
import ../lsp/report.bend as Rep
import ../lsp/checker/names.bend as Names

# A goal retains the checker text verbatim for context, including its type.
type Goal is Data:
  Goal{name: String, expected: String, context: String, place: String, line: U32}

# First line with a given prefix, with that prefix removed.
def field(lines: List<&2, String>, +prefix: String) -> String:
  match lines:
    case Nil{}:
      ""
    case Con{+h, t}:
      Lazy.stop(String, String.starts_with(h, prefix), String.trim(String.drop(h, String.length(prefix))),
        _u => field(t, prefix))

# Everything after Context:, in its original order.
def context(lines: List<&2, String>) -> String:
  match lines:
    case Nil{}:
      ""
    case Con{h, +t}:
      Lazy.stop(String, String.eq(h, "Context:"), String.join(t, "\n"), _u => context(t))

def goal.at(ok: Bool, observed: String, expected: String, ctx: String, place: String, line: U32) -> Maybe<&2, Goal>:
  match ok:
    case True{}:
      Some{Goal{String.drop(observed, 1n), expected, ctx, place, line}}
    case False{}:
      None{}

# A checker report is a goal only when it observes a named hole in this file.
def goal(raw: Rep.Raw, +names: Maybe<&2, List<&2, String>>) -> Maybe<&2, Goal>:
  Rep.Raw{+place, +line, body} = raw
  +lines = String.lines(body)
  +observed = field(lines, "observed :")
  goal.at(Bool.and(Rep.mine(names, place), String.starts_with(observed, "?")), observed,
    field(lines, "expected :"), context(lines), place, line)

# Empty selection means all goals; names may be supplied with or without ?.
def selected(+name: String, +want: String) -> Bool:
  Bool.or(String.is_empty(want), Bool.or(String.eq(name, want), String.eq("?" ++ name, want)))

# Retain a selected goal, if this is one.
def collect.one(g: Maybe<&2, Goal>, +rest: List<&2, Goal>, want: String) -> List<&2, Goal>:
  match g:
    case None{}:
      rest
    case Some{+v}:
      Goal{+name, _expected, _ctx, _place, _line} = v
      Bool.pick(List<&2, Goal>, selected(name, want), v <> rest, rest)

# Read each checker error in order.
def collect(rs: List<&2, Rep.Raw>, +names: Maybe<&2, List<&2, String>>, +want: String) -> List<&2, Goal>:
  match rs:
    case Nil{}:
      []
    case Con{r, t}:
      collect.one(goal(r, names), collect(t, names, want), want)

# The named goals actually present in this raw report.
def goals(source: String, raw: String, want: String) -> List<&2, Goal>:
  collect(Rep.finish(Rep.run(String.lines(raw), Rep.St{False{}, False{}, [], 0, "", []})), Names.of(Some{source}), want)

# One goal in the stable JSON payload; line is the checker's 1-based line,
# zero if unavailable. Context remains the checker's own text.
def json.goal(g: Goal) -> J.Json:
  Goal{name, expected, ctx, place, line} = g
  Ezjson.obj([("name", J.JStr{name}), ("expected", J.JStr{expected}), ("context", J.JStr{ctx}),
    ("definition", J.JStr{place}), ("line", J.JNum{U32.show(line)})])

# Goals as JSON values.
def json.go(gs: List<&2, Goal>) -> List<&2, J.Json>:
  match gs:
    case Nil{}:
      []
    case Con{g, t}:
      json.goal(g) <> json.go(t)

# One human-readable goal.
def text.goal(g: Goal) -> String:
  Goal{name, expected, ctx, place, line} = g
  "?" ++ name ++ " (" ++ place ++ ":" ++ U32.show(line) ++ ")\nexpected : " ++ expected ++ "\nContext:\n" ++ ctx

# Goals as human-readable paragraphs.
def text.go(gs: List<&2, Goal>) -> List<&2, String>:
  match gs:
    case Nil{}:
      []
    case Con{g, t}:
      text.goal(g) <> text.go(t)

# The human text and a valid JSON payload. An empty array says only that this
# report contains no selected goals, not that the source has no other holes.
def render(path: String, source: String, raw: String, hole: String) -> String & String:
  +gs = goals(source, raw, hole)
  (String.join(text.go(gs), "\n\n"), Ezjson.print(Ezjson.obj([("path", J.JStr{path}), ("goals", Ezjson.arr(json.go(gs)))])))
