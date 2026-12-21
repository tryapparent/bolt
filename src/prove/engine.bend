# prove/engine: pure (GPU-safe) proof target selection, wave batching,
# adaptive OOM backoff decisions, and text/JSON reporting for `bolt prove`.
import Base
import ezjson@1.5.0.0/main.bend as Json
import ezjson@1.5.0.0/src/value.bend as J
import ../agent/engine.bend as E
import ../lsp/checker/budget.bend as Budget
import ../lsp/checker/profile.bend as Profile
import ../lsp/checker/service.bend as Service
import ../lsp/checker/snapshot.bend as Snapshot
import ../syntax/outline.bend as Outline

# One resolved compiler invocation in a parallel prove wave.
type Job is Data:
  Job{path: String, compiler: String, lib: String}

# One file's checker result from a wave.
type Outcome is Data:
  Outcome{path: String, result: Service.RunResult}

# A proof failure recorded for the final report.
type Failure is Data:
  Failure{path: String, oom: Bool, output: String}

# A recorded adaptive concurrency reduction triggered by an OOM wave.
type BackoffEvent is Data:
  BackoffEvent{from_lanes: U32, to_lanes: U32, avail_mib: U32, heap_mib: U32, retried: U32}

# Wave results partitioned into verified proofs, OOM candidates, and hard failures.
type WaveSplit is Data:
  WaveSplit{passed: List<&2, String>, oomed: List<&2, Failure>, failed: List<&2, Failure>}

# Next step after scoring a wave.
type StepDecision is Data:
  Continue{passed: List<&2, String>, failed: List<&2, Failure>, next_pending: List<&2, String>}
  Backoff{passed: List<&2, String>, failed: List<&2, Failure>, next_max_lanes: U32,
    retry_paths: List<&2, String>, next_pending: List<&2, String>}

# Complete summary of a `bolt prove` run.
type Summary is Data:
  Summary{avail_mib: U32, cpus: U32, initial_lanes: U32, initial_heap_mib: U32,
    final_lanes: U32, final_heap_mib: U32, passed: List<&2, String>,
    failed: List<&2, Failure>, backoffs: List<&2, BackoffEvent>}

# Whether a path names a PROOF.bend proof entrypoint.
def is_proof_file(+path: String) -> Bool:
  Bool.or(String.eq(path, "PROOF.bend"), String.ends_with(path, "/PROOF.bend"))

# Whether a path names a bolt.bend configuration file.
def is_config_file(+path: String) -> Bool:
  Bool.or(String.eq(path, "bolt.bend"), String.ends_with(path, "/bolt.bend"))

# Whether an outline contains at least one top-level law declaration.
def has_law.items(items: List<&2, Outline.Item>) -> Bool:
  match items:
    case Nil{}:
      False{}
    case Con{Outline.Item{Outline.ILaw{}, _name, _line, _sig, _doc, _path}, _rest}:
      True{}
    case Con{_other, rest}:
      has_law.items(rest)

# Whether a Bend source file declares at least one top-level law.
def has_law_decl(text: String) -> Bool:
  has_law.items(Outline.items(text))

# Keep only PROOF.bend paths from a list.
def proof_files(paths: List<&2, String>) -> List<&2, String>:
  match paths:
    case Nil{}:
      []
    case Con{+p, rest}:
      +more = proof_files(rest)
      Bool.pick(List<&2, String>, is_proof_file(p), p <> more, more)

# Choose PROOF.bend entrypoints when present, else all law-bearing files.
def select_targets.pick(proofs: List<&2, String>, law_files: List<&2, String>) -> List<&2, String>:
  match proofs:
    case Nil{}:
      List.sort(~String, ~String.is_le, law_files)
    case Con{h, t}:
      List.sort(~String, ~String.is_le, h <> t)

# Select proof targets from a walked directory: PROOF.bend entrypoints if any
# exist in the walk, otherwise every law-bearing `.bend` file.
def select_targets(all_files: List<&2, String>, law_files: List<&2, String>) -> List<&2, String>:
  select_targets.pick(proof_files(all_files), law_files)

# Build one job from a resolved profile.
def build_jobs.profile(p: String, prof: Profile.Profile) -> Job:
  Profile.Profile{_root, compiler, lib} = prof
  Job{p, compiler, lib}

# Select a profile from an optional trusted profiles file.
def build_jobs.pick(profiles: Maybe<&2, String>, abs: String) -> Profile.Profile:
  match profiles:
    case None{}:
      Profile.default()
    case Some{text}:
      Profile.choose(text, abs)

# Resolve a wave of paths into Jobs using an optional trusted profile file.
def build_jobs(
  paths: List<&2, String>,
  +cwd: String,
  +profiles: Maybe<&2, String>
) -> List<&2, Job>:
  match paths:
    case Nil{}:
      []
    case Con{+p, rest}:
      build_jobs.profile(p, build_jobs.pick(profiles, Snapshot.absolute(cwd, p))) <>
        build_jobs(rest, cwd, profiles)

# Flatten jobs into NUL-delimited fields: path, compiler, lib per job.
def encode_jobs.fields(jobs: List<&2, Job>) -> List<&2, String>:
  match jobs:
    case Nil{}:
      []
    case Con{Job{path, compiler, lib}, rest}:
      path <> (compiler <> (lib <> encode_jobs.fields(rest)))

# Encode a wave of jobs as one NUL-separated string for the batch runner.
def encode_jobs(jobs: List<&2, Job>) -> String:
  String.join(encode_jobs.fields(jobs), "\0")

# Pair raw NUL-separated runner outputs back to their jobs in order.
def decode_results.zip(jobs: List<&2, Job>, raws: List<&2, String>) -> List<&2, Outcome>:
  match jobs raws:
    case Nil{} _:
      []
    case Con{Job{path, _c, _l}, js} Nil{}:
      Outcome{path, Service.RunResult{False{}, "Missing checker result", 'x'}} <>
        decode_results.zip(js, [])
    case Con{Job{path, _c, _l}, js} Con{raw, rs}:
      Outcome{path, Service.result(raw)} <> decode_results.zip(js, rs)

# Decode a batch runner's NUL-separated result string into per-job Outcomes.
def decode_results(jobs: List<&2, Job>, raw: String) -> List<&2, Outcome>:
  decode_results.zip(jobs, String.split(raw, '\0'))

# Prepend one path to the wave component of a split.
def take_wave.cons(h: String, pair: List<&2, String> & List<&2, String>) -> List<&2, String> & List<&2, String>:
  (wave, rest) = pair
  (h <> wave, rest)

# Split a pending queue into a wave of `n` files and the remaining files.
def take_wave.go(n: Nat, pending: List<&2, String>) -> List<&2, String> & List<&2, String>:
  match n pending:
    case 0n xs:
      ([], xs)
    case 1n+_p Nil{}:
      ([], [])
    case 1n+p Con{h, t}:
      take_wave.cons(h, take_wave.go(p, t))

# Take at least 1 and at most `lanes` files for the next execution wave.
def take_wave(lanes: U32, pending: List<&2, String>) -> List<&2, String> & List<&2, String>:
  take_wave.go(Nat.max(1n, Budget.to_count(lanes)), pending)

# Classify one outcome into the running wave partition.
def partition.one(
  verified: Bool,
  oom: Bool,
  path: String,
  output: String,
  rest: WaveSplit
) -> WaveSplit:
  match verified oom rest:
    case True{} _oom WaveSplit{passed, oomed, failed}:
      WaveSplit{path <> passed, oomed, failed}
    case False{} True{} WaveSplit{passed, oomed, failed}:
      WaveSplit{passed, Failure{path, True{}, output} <> oomed, failed}
    case False{} False{} WaveSplit{passed, oomed, failed}:
      WaveSplit{passed, oomed, Failure{path, False{}, output} <> failed}

# Partition wave outcomes into passed files, OOM failures, and hard failures.
def partition(outcomes: List<&2, Outcome>) -> WaveSplit:
  match outcomes:
    case Nil{}:
      WaveSplit{[], [], []}
    case Con{Outcome{path, Service.RunResult{+ok, +output, +tag}}, rest}:
      partition.one(Snapshot.verified(ok, output),
        Budget.is_oom(Service.RunResult{ok, output, tag}),
        path, output, partition(rest))

# Extract paths from a list of failures in order.
def failure_paths(fs: List<&2, Failure>) -> List<&2, String>:
  match fs:
    case Nil{}:
      []
    case Con{Failure{path, _oom, _out}, rest}:
      path <> failure_paths(rest)

# Choose between backing off (retrying OOMed files at fewer lanes) or continuing.
def decide.at(
  can_back: Bool,
  lanes: U32,
  passed: List<&2, String>,
  oomed: List<&2, Failure>,
  failed: List<&2, Failure>,
  rest: List<&2, String>
) -> StepDecision:
  match can_back oomed:
    case True{} Con{f, fs}:
      +retry = failure_paths(f <> fs)
      Backoff{passed, failed, Budget.backoff_u32(lanes), retry,
        List.append(&2, String, retry, rest)}
    case _can other:
      Continue{passed, List.append(&2, Failure, other, failed), rest}

# Decide whether a wave's OOM failures trigger concurrency backoff or finalize.
def decide(+lanes: U32, split: WaveSplit, rest: List<&2, String>) -> StepDecision:
  WaveSplit{passed, oomed, failed} = split
  decide.at(Budget.can_backoff_u32(lanes), lanes, passed, oomed, failed, rest)

# Format a failure entry for human output.
def format_failure(f: Failure) -> String:
  Failure{+path, oom, output} = f
  +label = Bool.pick(String, oom, " [OOM]", "")
  +body = String.trim(output)
  Bool.pick(String, String.is_empty(body), "FAIL " ++ path ++ label,
    "FAIL " ++ path ++ label ++ ":\n" ++ body)

# Format all failures for human output.
def format_failures(fs: List<&2, Failure>) -> List<&2, String>:
  match fs:
    case Nil{}:
      []
    case Con{f, rest}:
      format_failure(f) <> format_failures(rest)

# Format one backoff event for human output.
def format_backoff(ev: BackoffEvent) -> String:
  BackoffEvent{from_l, to_l, avail, heap, retried} = ev
  "Backoff: " ++ U32.show(from_l) ++ " -> " ++ U32.show(to_l) ++ " lane(s), " ++
  U32.show(heap) ++ " MiB heap (avail " ++ U32.show(avail) ++ " MiB), retrying " ++
  U32.show(retried) ++ " file(s)"

# Format all backoff events for human output.
def format_backoffs(bs: List<&2, BackoffEvent>) -> List<&2, String>:
  match bs:
    case Nil{}:
      []
    case Con{b, rest}:
      format_backoff(b) <> format_backoffs(rest)

# Encode a string list as JSON.
def json_strings(xs: List<&2, String>) -> List<&2, J.Json>:
  match xs:
    case Nil{}:
      []
    case Con{x, rest}:
      J.JStr{x} <> json_strings(rest)

# Encode one failure as JSON.
def json_failure(f: Failure) -> J.Json:
  Failure{+path, oom, output} = f
  Json.obj([("path", J.JStr{path}), ("oom", J.JBool{oom}), ("output", J.JStr{output})])

# Encode failures as JSON.
def json_failures(fs: List<&2, Failure>) -> List<&2, J.Json>:
  match fs:
    case Nil{}:
      []
    case Con{f, rest}:
      json_failure(f) <> json_failures(rest)

# Encode one backoff event as JSON.
def json_backoff(ev: BackoffEvent) -> J.Json:
  BackoffEvent{from_l, to_l, avail, heap, retried} = ev
  Json.obj([("fromLanes", J.JNum{U32.show(from_l)}),
    ("toLanes", J.JNum{U32.show(to_l)}),
    ("availMib", J.JNum{U32.show(avail)}),
    ("heapMib", J.JNum{U32.show(heap)}),
    ("retried", J.JNum{U32.show(retried)})])

# Encode backoff events as JSON.
def json_backoffs(bs: List<&2, BackoffEvent>) -> List<&2, J.Json>:
  match bs:
    case Nil{}:
      []
    case Con{b, rest}:
      json_backoff(b) <> json_backoffs(rest)

# Format human summary text once emptiness is known.
def render.text.at(empty: Bool, s: Summary, +passed_n: U32, +failed_n: U32) -> String:
  match empty:
    case True{}:
      "No proof files found."
    case False{}:
      Summary{avail_mib, cpus, init_lanes, init_heap, _fl, _fh, _p, failed, backoffs} = s
      total = U32.add(passed_n, failed_n)
      header = "Budget: " ++ U32.show(init_lanes) ++ " lane(s), " ++ U32.show(init_heap) ++
        " MiB heap (avail " ++ U32.show(avail_mib) ++ " MiB, " ++ U32.show(cpus) ++ " CPU(s))"
      tail = Bool.pick(String, U32.is_zero(failed_n),
        "Verified " ++ U32.show(passed_n) ++ " proof file(s).",
        "Failed " ++ U32.show(failed_n) ++ " of " ++ U32.show(total) ++ " proof file(s).")
      String.join(List.concat(&2, String,
        [[header], format_backoffs(backoffs), format_failures(failed), [tail]]), "\n")

# Build the human summary text for a prove run.
def render.text(s: Summary, +passed_n: U32, +failed_n: U32) -> String:
  render.text.at(U32.is_zero(U32.add(passed_n, failed_n)), s, passed_n, failed_n)

# Render a complete Summary as the shared CLI Answer (text, JSON payload, ok).
def render(s: Summary) -> E.Answer:
  Summary{+avail_mib, +cpus, +init_lanes, +init_heap, +fin_lanes, +fin_heap,
    +passed, +failed, +backoffs} = s
  +passed_n = U32.from_nat(List.length(&2, String, passed))
  +failed_n = U32.from_nat(List.length(&2, Failure, failed))
  +ok = Bool.and(List.is_empty(&2, Failure, failed), Bool.not(List.is_empty(&2, String, passed)))
  +text = render.text(Summary{avail_mib, cpus, init_lanes, init_heap, fin_lanes, fin_heap,
    passed, failed, backoffs}, passed_n, failed_n)
  +payload = Json.print(Json.obj([
    ("availMib", J.JNum{U32.show(avail_mib)}),
    ("cpus", J.JNum{U32.show(cpus)}),
    ("initialLanes", J.JNum{U32.show(init_lanes)}),
    ("initialHeapMib", J.JNum{U32.show(init_heap)}),
    ("finalLanes", J.JNum{U32.show(fin_lanes)}),
    ("finalHeapMib", J.JNum{U32.show(fin_heap)}),
    ("verified", Json.arr(json_strings(passed))),
    ("failed", Json.arr(json_failures(failed))),
    ("backoffs", Json.arr(json_backoffs(backoffs)))]))
  E.Answer{text, payload, ok}
