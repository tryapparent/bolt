# A companion check may clear the original diagnostics after the compiler
# confirms its proofs. The host supplies the process status and output.
import Base
import ../src/lsp/checker/answer.bend as C
import ../src/lsp/checker/argv.bend as Argv
import ../src/lsp/checker/overlay.bend as Overlay
import ../src/lsp/checker/service.bend as S
import ../src/lsp/report.bend as Rep

# Supply a companion run outcome without touching the filesystem.
def host(result: S.RunResult) -> S.Host:
  S.Host{_p => IO.pure(Maybe<&2, String>, None{}), _u => IO.pure(String, "/"),
    _p => IO.pure(Bool, False{}), _p => IO.pure(List<&2, String>, []),
    _r => _p => _t => IO.pure(String, "/snapshot"),
    _p => _i => IO.pure(S.RunResult, result)}

# Every unsuccessful run keeps the first report, even when output is missing
# or misleading. This covers launch failures, signals, and nonzero exits.
law failed_run:
  for tag: Char
  for output: String
  for +ds: List<&2, Rep.Diag>
  {Overlay.settle(~host(S.RunResult{False{}, output, tag}), Some{Argv.run_of("/PROOF.bend")}, ds, []) ==
    IO.pure(C.Answer, C.Checked{ds}) : IO(C.Answer)}

# A zero exit with a negative verdict and no parseable errors keeps the report.
law unconfirmed_run:
  for +ds: List<&2, Rep.Diag>
  {Overlay.settle(~host(S.result("0SOME PROOFS FAIL\n")), Some{Argv.run_of("/PROOF.bend")}, ds, []) ==
    IO.pure(C.Answer, C.Checked{ds}) : IO(C.Answer)}

# A successful run with a positive verdict clears the first report.
law confirmed_run:
  for ds: List<&2, Rep.Diag>
  {Overlay.settle(~host(S.result("0ALL PROOFS CHECK\n")), Some{Argv.run_of("/PROOF.bend")}, ds, []) ==
    IO.pure(C.Answer, C.Checked{[]}) : IO(C.Answer)}
