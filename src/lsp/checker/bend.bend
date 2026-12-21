# checker/bend: an effect (CPU event loop only): the diagnostics of the file
# at a path. It runs `bend` on the file and reads its report. Which runs it
# makes is argv.bend's, and what its output answers is answer.bend's, both
# pure; this file only performs them. `service` hands it to the server,
# which takes the checker as a service and never imports this file, so its
# proofs reach no foreign code. Trusted, not proved: the tag exec puts first
# is honest about how bend went.
import Base
import ./service.bend as Service
import ./answer.bend as S
import ./argv.bend as Argv
import ../report.bend as Rep
import ./names.bend as Names
import ../files/disk.bend as Disk
import ../path.bend as Path
import ./profile.bend as Profile
import ./budget.bend as Budget
import ./mem.bend as Mem

# how `bend <path> <flag>` went, one tag char, then everything it printed.
# The flag is argv.bend's, `--check-only`: it checks, and never runs main.
# The tag is `0` on success, `r` on nonzero exit, `s` on signal, and
# `x` when it could not be run: no pipe, no fork, or an exit with 127, the
# code a failed exec exits with (as a shell does for a command it cannot
# find). `heap` is the computed MiB cap ("-" inherits the process setting).
def bendcheck.exec(path: String, flag: String, compiler: String, lib: String, heap: String) -> IO(String):
  import "./exec.c"
  import "./exec.js"

# Execute the actual input with the profile selected for the original path
# and the computed per-lane heap budget.
def run.profile(p: Profile.Profile, input: String, heap_mib: U32) -> IO(Service.RunResult):
  Profile.Profile{_root, compiler, lib} = p
  do IO<Service.RunResult>:
    raw : String <- bendcheck.exec(input, "--check-only", compiler, lib, Budget.heap_arg(heap_mib))
    return Service.result(raw)

# A missing explicitly configured profile file fails closed.
def run.config(
  text: Maybe<&2, String>,
  original: String,
  input: String,
  heap_mib: U32
) -> IO(Service.RunResult):
  match text:
    case None{}:
      IO.pure(Service.RunResult, Service.RunResult{False{}, "Cannot read BOLT_PROFILES", 'x'})
    case Some{t}:
      run.profile(Profile.choose(t, original), input, heap_mib)

# Select a trusted profile, or preserve process defaults if none was configured.
def run.env(
  env: Result<&1, &1, U32 & String, String>,
  original: String,
  input: String,
  heap_mib: U32
) -> IO(Service.RunResult):
  match env:
    case Fail{_e}:
      run.profile(Profile.default(), input, heap_mib)
    case Done{file}:
      do IO<Service.RunResult>:
        text : Maybe<&2, String> <- Disk.read(file)
        run.config(text, original, input, heap_mib)

# Run the compiler's checker with an explicit MiB heap budget.
def run_with(+original: String, input: String, heap_mib: U32) -> IO(Service.RunResult):  # noqa: L001 checker effect
  do IO<Service.RunResult>:
    cwd : String <- Disk.cwd(Unit{})
    env : Result<&1, &1, U32 & String, String> <- IO.get_env("BOLT_PROFILES")
    absolute : String = Bool.pick(String, String.starts_with(original, "/"),
      Path.join("/", original), Path.join(cwd, original))
    run.env(env, absolute, input, heap_mib)

# Run only the compiler's checker, probing host memory for a safe heap cap.
# Selection uses original, never input.
def run(+original: String, input: String) -> IO(Service.RunResult):  # noqa: L001 checker effect
  do IO<Service.RunResult>:
    probe : Budget.Probe <- Mem.probe()
    run_with(original, input, Budget.single_heap_mib(probe))

# Keep the existing status-tagged API for the diagnostic parser.
def launch(r: Argv.Run) -> IO(String):  # noqa: L001 checker effect
  Argv.Run{+path, _flag} = r
  do IO<String>:
    got : Service.RunResult <- run(path, path)
    return Service.tagged(got)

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
