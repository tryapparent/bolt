# The action boundary with no disk or compiler available. No rejected or
# missing input can certify a substitution. OS operations are trusted.
import Base
import ../src/agent/actions.bend as Actions
import ../src/agent/engine.bend as E
import ../src/lsp/checker/service.bend as S
import ../src/lsp/checker/overlay.bend as Overlay
import ../src/lsp/report.bend as Rep
import ../src/lsp/docs.bend as Docs
import ../src/tools/suggest.bend as Suggest

# A host that cannot read or execute anything.
def offline() -> S.Host:
  S.Host{_p => IO.pure(Maybe<&2, String>, None{}), _u => IO.pure(String, "/"),
    _p => IO.pure(Bool, False{}), _p => IO.pure(List<&2, String>, []),
    _r => _p => _t => IO.pure(String, ""),
    _p => _i => IO.pure(S.RunResult, S.RunResult{False{}, "", 'x'})}

# Empty command arguments produce a structured failure without consulting the host.
law no_arguments:
  for name: String
  {Actions.run(~offline(), name, []) == IO.pure(E.Answer, E.Answer{"Missing argument", "null", False{}}) : IO(E.Answer)}

# A missing hole never yields a successful candidate, irrespective of context.
law no_target:
  for parts: List<&2, String>
  for path: String
  for docs: List<&2, Docs.Doc>
  {Actions.attempt(~offline(), Suggest.Scan{0n, parts}, path, docs) == IO.pure(Bool, False{}) : IO(Bool)}

# A nonzero process exit cannot certify even a plausible report.
law failed_exit:
  for text: String
  {Actions.valid(S.result(SCon{'r', text})) == False{} : Bool}

# A terminated checker is always visible to editors.
law interrupted:
  for text: String
  for source: String
  {Overlay.diagnostics(S.RunResult{False{}, text, 's'}, source) ==
    [Rep.Diag{0, "Checker interrupted."}] : List<&2, Rep.Diag>}
