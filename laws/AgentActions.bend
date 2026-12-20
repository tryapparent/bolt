# The agent actions recognize their names, require an operand, and return an
# explicit unavailable answer until an engine implementation is connected.
import Base
import ../src/agent/cli.bend as Cli
import ../src/agent/engine.bend as Engine
import ../src/agent/run.bend as Run
import ezjson@1.5.0.0/main.bend as Json
import ezjson@1.5.0.0/src/value.bend as J

# LAW: an empty action name is not an agent command.
law empty_is_not_action:
  for _w: String
  {Cli.action("") == False{} : Bool}

# LAW: no invocation without operands is valid.
law no_empty_operands:
  for name: String
  for json: Bool
  {Cli.valid(Cli.Request{name, [], json}) == False{} : Bool}

# LAW: the placeholder never claims success, for any request or source.
law unavailable_is_explicit:
  for action: String
  for args: List<&2, String>
  for source: Maybe<&2, String>
  {Engine.unavailable(action, args, source) == Engine.Answer{"This action is not available in this build.", "null", False{}} : Engine.Answer}

# LAW: every recognized command preserves its name and reads its arguments.
law recognized_action:
  for +name: String
  for +args: List<&2, String>
  for h: {Cli.action(name) == True{} : Bool}
  {Cli.recognize(name <> args) == Some{Cli.Request{name, Cli.operands(args), Cli.json(args)}} : Maybe<&2, Cli.Request>}

# LAW: the command runner validates the request before dispatching it.
law run_checks_request:
  for +r: Cli.Request
  {Run.run(r) == Run.run.at(Cli.valid(r), r) : IO(Unit)}

# LAW: the response envelope contains a version, action, success flag,
# human text and parsed payload; a malformed payload becomes null.
law envelope_fields:
  for +action: String
  for +text: String
  for +payload: String
  for +ok: Bool
  {Engine.envelope(action, Engine.Answer{text, payload, ok}) == Json.print(Json.obj([
    ("version", J.JNum{"1"}), ("command", J.JStr{action}), ("ok", J.JBool{ok}),
    ("text", J.JStr{text}), ("data", Maybe.default(&2, J.Json, Json.parse(payload), J.JNull{}))])) : String}
