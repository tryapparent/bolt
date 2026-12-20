# checker/bend: an effect (CPU event loop only): the diagnostics of the file
# at a path. It runs `bend` on the file and reads its report. Which runs it
# makes is argv.bend's, and what its output answers is answer.bend's, both
# pure; this file only performs them. `service` hands it to the server,
# which takes the checker as a service and never imports this file, so its
# proofs reach no foreign code. Trusted, not proved: the tag exec puts first
# is honest about how bend went.
import Base
import ./answer.bend as S
import ./argv.bend as Argv
import ../report.bend as Rep
import ./names.bend as Names
import ../files/disk.bend as Disk
import ../path.bend as Path
import ./profile.bend as Profile

# how `bend <path> <flag>` went, one tag char, then everything it printed.
# The flag is argv.bend's, `--check-only`: it checks, and never runs main.
# The tag is `0` on success, `r` on nonzero exit, `s` on signal, and
# `x` when it could not be run: no pipe, no fork, or an exit with 127, the
# code a failed exec exits with (as a shell does for a command it cannot
# find)
def bendcheck.exec(path: String, flag: String, compiler: String, lib: String) -> IO(String):
  import "./exec.c"
  import "./exec.js"

# The raw compiler output and whether it exited successfully. A failed launch,
# signal, or nonzero exit is never a successful check.
type RunResult is Data:  # noqa: L001 checker effect result
  RunResult{ok: Bool, output: String, tag: Char}

# Decode the effect's status byte without changing the compiler output.
def result(text: String) -> RunResult:  # noqa: L001 checker effect
  match text:
    case SNil{}:
      RunResult{False{}, "", 'x'}
    case SCon{+c, rest}:
      RunResult{Char.is_eq(c, '0'), rest, c}

# Execute the actual input with the profile selected for the original path.
def run.profile(p: Profile.Profile, input: String) -> IO(RunResult):
  Profile.Profile{_root, compiler, lib} = p
  do IO<RunResult>:
    raw : String <- bendcheck.exec(input, "--check-only", compiler, lib)
    return result(raw)

# A missing explicitly configured profile file fails closed.
def run.config(text: Maybe<&2, String>, original: String, input: String) -> IO(RunResult):
  match text:
    case None{}:
      IO.pure(RunResult, RunResult{False{}, "Cannot read BOLT_PROFILES", 'x'})
    case Some{t}:
      run.profile(Profile.choose(t, original), input)

# Select a trusted profile, or preserve process defaults if none was configured.
def run.env(
  env: Result<&1, &1, U32 & String, String>,
  original: String,
  input: String
) -> IO(RunResult):
  match env:
    case Fail{_e}:
      run.profile(Profile.default(), input)
    case Done{file}:
      do IO<RunResult>:
        text : Maybe<&2, String> <- Disk.read(file)
        run.config(text, original, input)

# Run only the compiler's checker. Selection uses original, never input.
def run(+original: String, input: String) -> IO(RunResult):  # noqa: L001 checker effect
  do IO<RunResult>:
    cwd : String <- Disk.cwd(Unit{})
    env : Result<&1, &1, U32 & String, String> <- IO.get_env("BOLT_PROFILES")
    absolute : String = Bool.pick(String, String.starts_with(original, "/"),
      Path.join("/", original), Path.join(cwd, original))
    run.env(env, absolute, input)

# Encode the result for the existing diagnostic parser.
def tagged(got: RunResult) -> String:  # noqa: L001 checker effect
  RunResult{_ok, output, +tag} = got
  SCon{Bool.pick(Char, Char.is_eq(tag, '0'), 'r', tag), output}

# Keep the existing status-tagged API for the diagnostic parser.
def launch(r: Argv.Run) -> IO(String):  # noqa: L001 checker effect
  Argv.Run{+path, _flag} = r
  do IO<String>:
    got : RunResult <- run(path, path)
    return tagged(got)

# the first report, settled by the run that follows it (a LAWS.bend's
# PROOF.bend), when argv.bend gives one
def settle(mr: Maybe<&2, Argv.Run>, +ds: List<&2, Rep.Diag>) -> IO(S.Answer):  # noqa: L001 checker effect
  match mr:
    case None{}:
      IO.pure(S.Answer, S.Checked{ds})
    case Some{r}:
      do IO<S.Answer>:
        text : String <- launch(r)
        return S.proved(S.answer(None{}, text), ds)

# the diagnostics of a run, settled by the run that follows it
def checked(+ds: List<&2, Rep.Diag>, +path: String) -> IO(S.Answer):  # noqa: L001 checker effect
  settle(Argv.followup(ds, path), ds)

# a run's answer: its diagnostics settled when bend ran, else no check
def settled(a: S.Answer, +path: String) -> IO(S.Answer):  # noqa: L001 checker effect
  match a:
    case S.Checked{ds}:
      checked(ds, path)
    case S.Unrun{}:
      IO.pure(S.Answer, S.Unrun{})

# bend's report on the file, its errors placed by the names of the file's
# items (read from the file bend read; unknown when it cannot be read)
def check(+path: String) -> IO(S.Answer):  # noqa: L001 checker effect
  do IO<S.Answer>:
    text : String <- launch(Argv.run_of(path))
    src : Maybe<&2, String> <- Disk.read(path)
    settled(S.answer(Names.of(src), text), path)

# the checker as a service (answer.bend's Checker)
def service() -> S.Checker:  # noqa: L001 checker effect
  S.Checker{p => check(p)}
