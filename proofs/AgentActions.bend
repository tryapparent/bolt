# Proofs of the agent action boundary.
import Base
import ../src/agent/cli.bend as Cli
import ../laws/AgentActions.bend as Laws

def Laws.empty_is_not_action(_w):
  {==}

def Laws.no_empty_operands(_name, _json):
  {==}

def Laws.unavailable_is_explicit(_action, _args, _source):
  {==}

def Laws.recognized_action(name, args, h):
  e = Equal.sym(Bool, Cli.action(name), True{}, h)
  %e : {Cli.recognize.at(_, name, args)
    == Some{Cli.Request{name, Cli.operands(args), Cli.json(args)}} : Maybe<&2, Cli.Request>}
  {==}

def Laws.run_checks_request(_r):
  {==}

def Laws.envelope_fields(_action, _text, _payload, _ok):
  {==}
