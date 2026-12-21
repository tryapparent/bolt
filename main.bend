# bolt: a linter, checker and language server for Bend 2.
#
# The one binary. Shake parses the line: `check`, or a word that is no
# subcommand, or nothing, lints the files named after it (every `.bend` file
# under the current directory when none are); `format` formats them, or with
# `--check` lists the ones it would; `lsp` serves an editor over stdio (and
# runs Bend's checker on its files); `help` (or `--help`) prints usage;
# `--version` prints the release and the short commit when the build has
# one. Build it native (`bend main.bend -o bin/bolt.bin`). `bolt lsp` runs on
# the cores: with no runtime `--gpu` it is `+RTS --gpu off -RTS lsp`, and
# `+RTS --gpu on -RTS` or `+RTS --gpu 4GB -RTS` asks for the device. Runtime
# options go between `+RTS` and `-RTS` (bend 2.0.38); bolt declares no
# `--gpu` of its own, so `bolt --gpu off` is an unknown option. What the line
# does is Args.out's decision (src/LAWS.bend proves it); this file only does
# it, and LAWS.bend states what src/stop.bend's say and leave do.
# Everything under src/ is internal.
import Base
import ./src/lsp/checker/host.bend as Host
import ./src/args.bend as Args
import ./src/lint.bend as Lint
import ./src/fmt/run.bend as FmtRun
import ./src/lsp/run.bend as Lsp
import ./src/stop.bend as Stop
import ./src/agent/cli.bend as AgentCli
import ./src/agent/run.bend as AgentRun
import ./src/agent/actions.bend as Actions
import ./src/prove/cli.bend as ProveCli
import ./src/prove/run.bend as ProveRun

# what a subcommand runs, over the files after it
def dispatch(cmd: Args.Cmd, paths: List<&2, String>) -> IO(Unit):  # noqa: L001 IO driver
  match cmd:
    case Args.CCheck{}:
      Lint.run(paths)
    case Args.CLsp{}:
      Lsp.run()
    case Args.CFormat{check}:
      FmtRun.run(check, paths)

# what a parsed line does, done
def perform(o: Args.Out) -> IO(Unit):  # noqa: L001 IO driver
  match o:
    case Args.Stop{to, text, code}:
      do IO<Unit>:
        Stop.say(to, text)
        Stop.leave(code)
    case Args.Go{cmd, paths}:
      dispatch(cmd, paths)

# Keep the original Shake parser and add proof actions to top-level help.
def general(av: List<&2, String>) -> IO(Unit):  # noqa: L001 IO driver
  match av:
    case Con{"help", Nil{}}:
      IO.print(Args.help_text([]) ++ "\nProof actions (add --json for structured output):\n" ++
        "  prove [PATH...] [--jobs N]\n  find QUERY [PATH...]\n  explain FILE\n  goal FILE [HOLE]\n  suggest FILE [HOLE]")
    case other:
      perform(Args.out(Args.parse(other)))

# Route the new commands before the original, law-specified Shake parser.
def route(r: Maybe<&2, AgentCli.Request>, av: List<&2, String>) -> IO(Unit):  # noqa: L001 IO driver
  match r:
    case Some{request}:
      AgentRun.live(request, n => args => Actions.run(~Host.new(), n, args))
    case None{}:
      general(Args.line(av))

# Route prove and agent actions before the original, law-specified Shake parser.
def route.prove(p: ProveCli.Parsed, +av: List<&2, String>) -> IO(Unit):
  match p:
    case ProveCli.NotProve{}:
      route(AgentCli.recognize(av), av)
    case other:
      ProveRun.run(other)

def main() -> IO(Unit):  # noqa: L001 IO entry point
  do IO<Unit>:
    +av : List<&2, String> <- Args.argv()
    route.prove(ProveCli.recognize(av), av)
