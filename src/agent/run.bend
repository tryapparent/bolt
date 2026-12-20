# agent/run: the CPU-only CLI adapter for the pure shared engine.
import Base
import ./cli.bend as Cli
import ./engine.bend as Engine
import ../stop.bend as Stop

# Print an engine answer, selecting its text or JSON envelope.
def output(as_json: Bool, +name: String, +a: Engine.Answer) -> IO(Unit):
  match as_json:
    case True{}:
      IO.print(Engine.envelope(name, a))
    case False{}:
      Engine.Answer{text, _payload, _ok} = a
      IO.print(text)

# Exit according to the answer after printing it.
def finish(json: Bool, name: String, a: Engine.Answer) -> IO(Unit):
  Engine.Answer{+text, +payload, +ok} = a
  do IO<Unit>:
    output(json, name, Engine.Answer{text, payload, ok})
    Stop.leave(Bool.pick(U32, ok, 0, 1))

# Run one action; malformed invocations also use the JSON envelope when asked.
def run.at(valid: Bool, r: Cli.Request) -> IO(Unit):
  match valid:
    case True{}:
      Cli.Request{+name, args, json} = r
      finish(json, name, Engine.unavailable(name, args, None{}))
    case False{}:
      Cli.Request{name, _args, json} = r
      do IO<Unit>:
        output(json, name, Engine.Answer{"Invalid arguments; expected find QUERY [PATH...], explain FILE, goal FILE [HOLE], or suggest FILE [HOLE].", "null", False{}})
        Stop.leave(2)

# Run a recognized request.
def run(+r: Cli.Request) -> IO(Unit):
  run.at(Cli.valid(r), r)
