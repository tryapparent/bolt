# agent/cli: pure recognition and validation for agent-facing commands.
import Base
import ../lazy/lazy.bend as Lazy

# A recognized invocation, with its operands and output format.
type Request is Data:
  Request{action: String, args: List<&2, String>, json: Bool}

# Whether a word names an agent-facing action.
def action(+s: String) -> Bool:
  Bool.or(String.eq(s, "find"), Bool.or(String.eq(s, "explain"),
    Bool.or(String.eq(s, "goal"), String.eq(s, "suggest"))))

# Remove --json, preserving the order of every operand.
def operands(xs: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      Nil{}
    case Con{+h, t}:
      +rest = operands(t)
      Bool.pick(List<&2, String>, String.eq(h, "--json"), rest, h <> rest)

# Whether the invocation requests JSON output.
def json(xs: List<&2, String>) -> Bool:
  match xs:
    case Nil{}:
      False{}
    case Con{h, t}:
      Lazy.or_else(String.eq(h, "--json"), _u => json(t))

# Recognize a command only in the first position.
def recognize.at(yes: Bool, name: String, +xs: List<&2, String>) -> Maybe<&2, Request>:
  match yes:
    case True{}:
      Some{Request{name, operands(xs), json(xs)}}
    case False{}:
      None{}

# A request, or none when the existing CLI owns the line.
def recognize(xs: List<&2, String>) -> Maybe<&2, Request>:
  match xs:
    case Nil{}:
      None{}
    case Con{+h, t}:
      recognize.at(action(h), h, t)

# Find accepts arbitrary paths; proof actions accept at most one hole.
def valid.extra(+name: String, xs: List<&2, String>) -> Bool:
  match xs:
    case Nil{}:
      Bool.not(String.eq(name, "explain"))
    case Con{_h, _t}:
      String.eq(name, "find")

# The remaining operands accepted for each action.
def valid.rest(+name: String, xs: List<&2, String>) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case Con{_h, rest}:
      valid.extra(name, rest)

# Accepted operand counts: find needs a query, explain one file, goal and
# suggest one file and an optional hole.
def valid.at(+name: String, xs: List<&2, String>) -> Bool:
  match xs:
    case Nil{}:
      False{}
    case Con{_first, rest}:
      valid.rest(name, rest)

# Whether an invocation has the required operands.
def valid(r: Request) -> Bool:
  Request{name, xs, _json} = r
  valid.at(name, xs)
