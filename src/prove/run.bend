# prove/run: an effect (CPU event loop only): executes `bolt prove` by
# walking directories, probing host memory/CPUs, dispatching parallel checker
# waves with adaptive heap caps, and backing off concurrency on OOM failures.
import Base
import ./cli.bend as Cli
import ./engine.bend as Prove
import ../agent/engine.bend as E
import ../lsp/checker/budget.bend as Budget
import ../lsp/checker/mem.bend as Mem
import ../lsp/files/disk.bend as Disk
import ../walk/disk.bend as Walk
import ../stop.bend as Stop

# Execute a wave of checker jobs in parallel up to `lanes` workers.
def boltprove.batch(lanes: String, heap: String, spec: String) -> IO(String):
  import "./batch.c"
  import "./batch.js"

# Print an Answer as human text or as the versioned JSON envelope.
def emit(as_json: Bool, +a: E.Answer) -> IO(Unit):  # noqa: L001 IO driver
  match as_json:
    case True{}:
      IO.print(E.envelope("prove", a))
    case False{}:
      E.Answer{text, _payload, _ok} = a
      IO.print(text)

# Skip hidden directories and node_modules during directory discovery.
def walk.skip(+name: String) -> Bool:
  Bool.or(String.starts_with(name, "."), String.eq(name, "node_modules"))

# Strip trailing slash from a directory entry name.
def walk.bare(+name: String) -> String:
  String.take(name, Nat.sub(String.length(name), 1n))

# Expand directory entries into child directories to descend into.
def walk.dirs(entries: List<&2, String>, +dir: String) -> List<&2, String>:
  match entries:
    case Nil{}:
      []
    case Con{+e, rest}:
      +more = walk.dirs(rest, dir)
      +keep = Bool.and(String.ends_with(e, "/"), Bool.not(walk.skip(walk.bare(e))))
      Bool.pick(List<&2, String>, keep, (dir ++ "/" ++ walk.bare(e)) <> more, more)

# Expand directory entries into `.bend` source paths (skipping bolt.bend).
def walk.bends(entries: List<&2, String>, +dir: String) -> List<&2, String>:
  match entries:
    case Nil{}:
      []
    case Con{+e, rest}:
      +more = walk.bends(rest, dir)
      +p = dir ++ "/" ++ e
      +keep = Bool.and(String.ends_with(e, ".bend"), Bool.not(Prove.is_config_file(p)))
      Bool.pick(List<&2, String>, keep, p <> more, more)

# Breadth-first directory walk collecting `.bend` files under a directory.
def walk.dir(fuel: Nat, queue: List<&2, String>, acc: List<&2, String>) -> IO(List<&2, String>):
  match fuel queue:
    case 0n _:
      IO.pure(List<&2, String>, List.reverse(&2, String, acc))
    case _ Nil{}:
      IO.pure(List<&2, String>, List.reverse(&2, String, acc))
    case 1n+f Con{+dir, rest}:
      do IO<List<&2, String>>:
        +es : List<&2, String> <- Walk.entries(dir)
        walk.dir(f, List.append(&2, String, rest, walk.dirs(es, dir)),
          List.append(&2, String, walk.bends(es, dir), acc))

# Keep files whose source contains a top-level law declaration.
def filter_laws.one(m: Maybe<&2, String>, path: String, +more: List<&2, String>) -> List<&2, String>:
  match m:
    case None{}:
      more
    case Some{text}:
      Bool.pick(List<&2, String>, Prove.has_law_decl(text), path <> more, more)

# Read walked files only when no PROOF.bend entrypoint was found.
def filter_laws(paths: List<&2, String>) -> IO(List<&2, String>):  # noqa: L001 IO walk
  match paths:
    case Nil{}:
      IO.pure(List<&2, String>, [])
    case Con{+p, rest}:
      do IO<List<&2, String>>:
        m : Maybe<&2, String> <- Disk.read(p)
        more : List<&2, String> <- filter_laws(rest)
        return filter_laws.one(m, p, more)

# Select PROOF.bend entrypoints immediately, or inspect sources for law decls.
def discover.pick(proofs: List<&2, String>, all_files: List<&2, String>) -> IO(List<&2, String>):
  match proofs:
    case Nil{}:
      do IO<List<&2, String>>:
        laws : List<&2, String> <- filter_laws(all_files)
        return Prove.select_targets([], laws)
    case Con{h, t}:
      IO.pure(List<&2, String>, Prove.select_targets(h <> t, []))

# Discover proof targets under a single directory.
def discover.dir(dir: String) -> IO(List<&2, String>):
  do IO<List<&2, String>>:
    +all_files : List<&2, String> <- walk.dir(100000n, [dir], [])
    discover.pick(Prove.proof_files(all_files), all_files)

# Resolve one user-supplied path (file kept verbatim, directory walked).
def discover.one(is_d: Bool, path: String) -> IO(List<&2, String>):
  match is_d:
    case True{}:
      discover.dir(path)
    case False{}:
      IO.pure(List<&2, String>, [path])

# Resolve every path argument into proof targets.
def discover.many(paths: List<&2, String>) -> IO(List<&2, String>):
  match paths:
    case Nil{}:
      IO.pure(List<&2, String>, [])
    case Con{+p, rest}:
      do IO<List<&2, String>>:
        is_d : Bool <- Walk.is_dir(p)
        here : List<&2, String> <- discover.one(is_d, p)
        more : List<&2, String> <- discover.many(rest)
        return List.append(&2, String, here, more)

# Default empty path list to `.`.
def discover(paths: List<&2, String>) -> IO(List<&2, String>):  # noqa: L001 IO walk
  match paths:
    case Nil{}:
      discover.dir(".")
    case Con{h, t}:
      discover.many(h <> t)

# Running state of the adaptive wave scheduler.
type RunState is Data:  # noqa: L001 IO scheduler state
  RunState{avail_mib: U32, cpus: U32, init_lanes: U32, init_heap: U32,
    cur_lanes: U32, cur_heap: U32, passed: List<&2, String>,
    failed: List<&2, Prove.Failure>, backoffs: List<&2, Prove.BackoffEvent>}

# Apply a newly probed Budget to produce the next backoff wave state.
def waves.backoff.apply(
  b: Budget.Budget,
  a2: U32,
  w_pass: List<&2, String>,
  w_fail: List<&2, Prove.Failure>,
  retry_paths: List<&2, String>,
  next_pending: List<&2, String>,
  st: RunState,
  go: RunState -> List<&2, String> -> IO(Prove.Summary)
) -> IO(Prove.Summary):
  Budget.Budget{+l2, +h2, _bs2} = b
  RunState{avail_mib, cpus, init_lanes, init_heap, cur_lanes, _cur_heap,
    passed, failed, backoffs} = st
  ev = {Prove.BackoffEvent{cur_lanes, l2, a2, h2, U32.from_nat(List.length(&2, String, retry_paths))}
    : Prove.BackoffEvent}
  go(RunState{avail_mib, cpus, init_lanes, init_heap, l2, h2,
    List.append(&2, String, passed, w_pass),
    List.append(&2, Prove.Failure, failed, w_fail),
    List.append(&2, Prove.BackoffEvent, backoffs, [ev])}, next_pending)

# Plan reduced concurrency from a fresh host probe during backoff.
def waves.backoff.probe(
  p: Budget.Probe,
  next_max: U32,
  w_pass: List<&2, String>,
  w_fail: List<&2, Prove.Failure>,
  retry_paths: List<&2, String>,
  +next_pending: List<&2, String>,
  st: RunState,
  go: RunState -> List<&2, String> -> IO(Prove.Summary)
) -> IO(Prove.Summary):
  Budget.Probe{+a2, c2} = p
  rem_n = U32.from_nat(List.length(&2, String, next_pending))
  waves.backoff.apply(Budget.plan(a2, c2, next_max, rem_n), a2,
    w_pass, w_fail, retry_paths, next_pending, st, go)

# Handle the wave decision, re-probing and shrinking concurrency on OOM backoff.
def waves.step(
  dec: Prove.StepDecision,
  st: RunState,
  go: RunState -> List<&2, String> -> IO(Prove.Summary)
) -> IO(Prove.Summary):
  match dec:
    case Prove.Continue{w_pass, w_fail, next_pending}:
      RunState{avail_mib, cpus, init_lanes, init_heap, cur_lanes, cur_heap,
        passed, failed, backoffs} = st
      go(RunState{avail_mib, cpus, init_lanes, init_heap, cur_lanes, cur_heap,
        List.append(&2, String, passed, w_pass),
        List.append(&2, Prove.Failure, failed, w_fail), backoffs}, next_pending)
    case Prove.Backoff{w_pass, w_fail, next_max, retry_paths, next_pending}:
      do IO<Prove.Summary>:
        p : Budget.Probe <- Mem.probe()
        waves.backoff.probe(p, next_max, w_pass, w_fail, retry_paths, next_pending, st, go)

# Execute one sliced wave of files and hand the decision to waves.step.
def waves.exec(
  pair: List<&2, String> & List<&2, String>,
  st: RunState,
  cwd: String,
  profiles: Maybe<&2, String>,
  go: RunState -> List<&2, String> -> IO(Prove.Summary)
) -> IO(Prove.Summary):
  (wave, rest) = pair
  RunState{avail_mib, cpus, init_lanes, init_heap, +cur_lanes, +cur_heap,
    passed, failed, backoffs} = st
  do IO<Prove.Summary>:
    +jobs : List<&2, Prove.Job> = Prove.build_jobs(wave, cwd, profiles)
    raw : String <- boltprove.batch(U32.show(cur_lanes), Budget.heap_arg(cur_heap),
      Prove.encode_jobs(jobs))
    split : Prove.WaveSplit = Prove.partition(Prove.decode_results(jobs, raw))
    waves.step(Prove.decide(cur_lanes, split, rest),
      RunState{avail_mib, cpus, init_lanes, init_heap, cur_lanes, cur_heap,
        passed, failed, backoffs}, go)

# Execute waves until the pending queue empties or fuel runs out.
def waves(  # noqa: L001 IO scheduler
  fuel: Nat,
  pending: List<&2, String>,
  st: RunState,
  +cwd: String,
  +profiles: Maybe<&2, String>
) -> IO(Prove.Summary):
  match fuel pending:
    case _ Nil{}:
      RunState{avail_mib, cpus, init_lanes, init_heap, cur_lanes, cur_heap,
        passed, failed, backoffs} = st
      IO.pure(Prove.Summary, Prove.Summary{avail_mib, cpus, init_lanes, init_heap,
        cur_lanes, cur_heap, passed, failed, backoffs})
    case 0n _rest:
      RunState{avail_mib, cpus, init_lanes, init_heap, cur_lanes, cur_heap,
        passed, failed, backoffs} = st
      IO.pure(Prove.Summary, Prove.Summary{avail_mib, cpus, init_lanes, init_heap,
        cur_lanes, cur_heap, passed, failed, backoffs})
    case 1n+f Con{h, t}:
      RunState{avail_mib, cpus, init_lanes, init_heap, +cur_lanes, cur_heap,
        passed, failed, backoffs} = st
      waves.exec(Prove.take_wave(cur_lanes, h <> t),
        RunState{avail_mib, cpus, init_lanes, init_heap, cur_lanes, cur_heap,
          passed, failed, backoffs},
        cwd, profiles,
        st2 => pend2 => waves(f, pend2, st2, cwd, profiles))

# Emit the rendered summary and exit with 0 on success or 1 on failure.
def run.finish(json: Bool, a: E.Answer) -> IO(Unit):
  E.Answer{text, payload, +ok} = a
  do IO<Unit>:
    emit(json, E.Answer{text, payload, ok})
    Stop.leave(Bool.pick(U32, ok, 0, 1))

# Start wave execution from a computed initial Budget.
def run.planned(
  b: Budget.Budget,
  avail: U32,
  cpus: U32,
  targets: List<&2, String>,
  json: Bool,
  cwd: String,
  profiles: Maybe<&2, String>
) -> IO(Unit):
  Budget.Budget{+lanes, +heap, _bs} = b
  st = {RunState{avail, cpus, lanes, heap, lanes, heap, [], [], []} : RunState}
  do IO<Unit>:
    summary : Prove.Summary <- waves(100000n, targets, st, cwd, profiles)
    run.finish(json, Prove.render(summary))

# Compute initial budget from the host probe and run all proof files.
def run.probed(
  p: Budget.Probe,
  +targets: List<&2, String>,
  jobs: U32,
  json: Bool,
  cwd: String,
  profiles: Maybe<&2, String>
) -> IO(Unit):
  Budget.Probe{+avail, +cpus} = p
  file_n = U32.from_nat(List.length(&2, String, targets))
  max_l = Budget.effective_max_lanes(jobs, cpus)
  run.planned(Budget.plan(avail, cpus, max_l, file_n), avail, cpus, targets, json, cwd, profiles)

# Run all discovered proof files with a loaded profile setting.
def run.files(
  targets: List<&2, String>,
  jobs: U32,
  json: Bool,
  cwd: String,
  profiles: Maybe<&2, String>
) -> IO(Unit):
  do IO<Unit>:
    p : Budget.Probe <- Mem.probe()
    run.probed(p, targets, jobs, json, cwd, profiles)

# Fail closed when BOLT_PROFILES is set to an unreadable file.
def run.profile(
  text: Maybe<&2, String>,
  paths: List<&2, String>,
  jobs: U32,
  json: Bool,
  cwd: String
) -> IO(Unit):
  match text:
    case None{}:
      do IO<Unit>:
        emit(json, E.Answer{"Cannot read BOLT_PROFILES", "null", False{}})
        Stop.leave(1)
    case Some{t}:
      do IO<Unit>:
        targets : List<&2, String> <- discover(paths)
        run.files(targets, jobs, json, cwd, Some{t})

# Check BOLT_PROFILES environment setting before launching checks.
def run.env(
  env: Result<&1, &1, U32 & String, String>,
  paths: List<&2, String>,
  jobs: U32,
  json: Bool,
  cwd: String
) -> IO(Unit):
  match env:
    case Fail{_e}:
      do IO<Unit>:
        targets : List<&2, String> <- discover(paths)
        run.files(targets, jobs, json, cwd, None{})
    case Done{file}:
      do IO<Unit>:
        text : Maybe<&2, String> <- Disk.read(file)
        run.profile(text, paths, jobs, json, cwd)

# Execute a validated `bolt prove` request.
def run.req(req: Cli.Request) -> IO(Unit):
  Cli.Request{paths, jobs, json, help} = req
  match help:
    case True{}:
      do IO<Unit>:
        IO.print(Cli.usage())
        Stop.leave(0)
    case False{}:
      do IO<Unit>:
        cwd : String <- Disk.cwd(Unit{})
        env : Result<&1, &1, U32 & String, String> <- IO.get_env("BOLT_PROFILES")
        run.env(env, paths, jobs, json, cwd)

# Entrypoint called from main.bend when `Cli.recognize` matches `prove`.
def run(p: Cli.Parsed) -> IO(Unit):  # noqa: L001 IO driver
  match p:
    case Cli.NotProve{}:
      IO.pure(Unit, Unit{})
    case Cli.Bad{msg, json}:
      do IO<Unit>:
        emit(json, E.Answer{msg, "null", False{}})
        Stop.leave(2)
    case Cli.Ok{req}:
      run.req(req)
