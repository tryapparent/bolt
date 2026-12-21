# `bolt prove` CLI parsing, target selection, wave batching, adaptive OOM
# backoff decisions, and run summary verdicts.
import Base
import ../src/agent/engine.bend as E
import ../src/lsp/checker/budget.bend as Budget
import ../src/lsp/checker/service.bend as Service
import ../src/prove/cli.bend as Cli
import ../src/prove/engine.bend as Prove
import ../src/syntax/outline.bend as Outline

# Extract the ok flag from an engine Answer.
def answer_ok(a: E.Answer) -> Bool:
  E.Answer{_t, _p, ok} = a
  ok

# Extract the wave from a take_wave pair.
def pair_fst(p: List<&2, String> & List<&2, String>) -> List<&2, String>:
  (a, _b) = p
  a

# Extract the remainder from a take_wave pair.
def pair_snd(p: List<&2, String> & List<&2, String>) -> List<&2, String>:
  (_a, b) = p
  b

# Non-prove commands are left to the existing CLI parsers.
law ignore_other_commands:
  for +cmd: String
  for rest: List<&2, String>
  for h: {String.eq(cmd, "prove") == False{} : Bool}
  {Cli.recognize(cmd <> rest) == Cli.NotProve{} : Cli.Parsed}

# Everything after `--` is kept verbatim as positional paths in order.
law literal_paths_after_dashdash:
  for +paths: List<&2, String>
  {Cli.recognize("prove" <> ("--" <> paths))
    == Cli.Ok{Cli.Request{paths, 0, False{}, False{}}} : Cli.Parsed}

# `--json` sets the JSON flag while preserving literal paths after `--`.
law json_flag_parsed:
  for +path: String
  {Cli.recognize(["prove", "--json", "--", path])
    == Cli.Ok{Cli.Request{[path], 0, True{}, False{}}} : Cli.Parsed}

# `--help` sets the help flag.
law help_flag_parsed:
  for +path: String
  {Cli.recognize(["prove", "--help", "--", path])
    == Cli.Ok{Cli.Request{[path], 0, False{}, True{}}} : Cli.Parsed}

# `--jobs 4` and `--jobs=4` set the lane cap to 4.
law jobs_flag_parsed:
  for +path: String
  {Cli.recognize(["prove", "--jobs", "4", "--", path])
    == Cli.Ok{Cli.Request{[path], 4, False{}, False{}}} : Cli.Parsed}

# `--jobs=4` sets the lane cap to 4.
law jobs_equals_parsed:
  for +path: String
  {Cli.recognize(["prove", "--jobs=4", "--", path])
    == Cli.Ok{Cli.Request{[path], 4, False{}, False{}}} : Cli.Parsed}

# Zero is rejected as a `--jobs` value.
law jobs_zero_rejected:
  for path: String
  {Cli.recognize(["prove", "--jobs", "0", "--", path])
    == Cli.Bad{"Invalid --jobs value; expected a positive integer.", False{}} : Cli.Parsed}

# Unknown flags fail with JSON awareness when `--json` also appears.
law unknown_flag_keeps_json:
  for +suffix: String
  {Cli.recognize(["prove", "--bogus-" ++ suffix, "--json"])
    == Cli.Bad{"Unknown option for prove: --bogus-" ++ suffix, True{}} : Cli.Parsed}

# Usage text begins with the `bolt prove` command header.
law usage_header:
  for s: String
  {String.starts_with(Cli.usage() ++ s, "Usage: bolt prove") == True{} : Bool}

# Any path ending in `/PROOF.bend` is recognized as a proof entrypoint.
law proof_file_suffix:
  for +dir: String
  {Prove.is_proof_file(dir ++ "/PROOF.bend") == True{} : Bool}

# Any path ending in `/bolt.bend` is recognized as a config file.
law config_file_suffix:
  for +dir: String
  {Prove.is_config_file(dir ++ "/bolt.bend") == True{} : Bool}

# An outline containing a top-level law item reports a law declaration.
law outline_law_detected:
  for name: String
  for line: U32
  for sig: String
  for doc: String
  for path: String
  for rest: List<&2, Outline.Item>
  {Prove.has_law.items(Outline.Item{Outline.ILaw{}, name, line, sig, doc, path} <> rest)
    == True{} : Bool}

# Law detection inspects top-level outline items of the source text.
law law_decl_uses_outline:
  for +text: String
  {Prove.has_law_decl(text) == Prove.has_law.items(Outline.items(text)) : Bool}

# When PROOF.bend entrypoints exist, target selection picks them over raw law files.
law select_prefers_proof_entrypoints:
  for law_files: List<&2, String>
  {Prove.select_targets(["PROOF.bend"], law_files) == ["PROOF.bend"] : List<&2, String>}

# When no PROOF.bend exists, target selection falls back to law-bearing files.
law select_falls_back_to_laws:
  for +p: String
  {Prove.select_targets([], [p]) == [p] : List<&2, String>}

# Without a profile file, every job inherits compiler and library defaults.
law build_jobs_default_profile:
  for +p: String
  for cwd: String
  {Prove.build_jobs([p], cwd, None{}) == [Prove.Job{p, "-", "-"}] : List<&2, Prove.Job>}

# Encoding a single job joins its path, compiler, and library with NUL bytes.
law encode_single_job:
  for +p: String
  for +c: String
  for +l: String
  {Prove.encode_jobs([Prove.Job{p, c, l}]) == p ++ "\0" ++ c ++ "\0" ++ l : String}

# Decoding pairs each runner result string with its corresponding job path.
law decode_single_result:
  for +p: String
  for c: String
  for l: String
  for +raw: String
  {Prove.decode_results.zip([Prove.Job{p, c, l}], [raw])
    == [Prove.Outcome{p, Service.result(raw)}] : List<&2, Prove.Outcome>}

# Decoding an empty job list always produces no outcomes.
law decode_empty_jobs:
  for raw: String
  {Prove.decode_results([], raw) == [] : List<&2, Prove.Outcome>}

# Splitting a wave preserves all pending paths in order.
law take_wave_preserves_order:
  for +n: Nat
  for +pending: List<&2, String>
  {List.append(&2, String, pair_fst(Prove.take_wave.go(n, pending)),
    pair_snd(Prove.take_wave.go(n, pending))) == pending : List<&2, String>}

# Taking a wave from an empty queue yields empty wave and remainder.
law take_wave_empty:
  for lanes: U32
  {Prove.take_wave(lanes, []) == ([], []) : List<&2, String> & List<&2, String>}

# A run exiting 0 with `ALL PROOFS CHECK` is partitioned as verified.
law partition_verified_passes:
  for +p: String
  for suffix: String
  {Prove.partition([Prove.Outcome{p, Service.RunResult{True{}, "ALL PROOFS CHECK\n" ++ suffix, '0'}}])
    == Prove.WaveSplit{[p], [], []} : Prove.WaveSplit}

# A signal-killed failed run is partitioned as an OOM candidate.
law partition_signal_is_oom:
  for +p: String
  for +output: String
  {Prove.partition([Prove.Outcome{p, Service.RunResult{False{}, output, 's'}}])
    == Prove.WaveSplit{[], [Prove.Failure{p, True{}, output}], []} : Prove.WaveSplit}

# When concurrency exceeds 1 and any file OOMed, decide triggers backoff and
# re-queues the OOMed files ahead of the remaining queue.
law decide_triggers_backoff:
  for +lanes: U32
  for h: {Budget.can_backoff_u32(lanes) == True{} : Bool}
  for +passed: List<&2, String>
  for +f: Prove.Failure
  for +fs: List<&2, Prove.Failure>
  for +failed: List<&2, Prove.Failure>
  for +rest: List<&2, String>
  {Prove.decide(lanes, Prove.WaveSplit{passed, f <> fs, failed}, rest)
    == Prove.Backoff{passed, failed, Budget.backoff_u32(lanes),
      Prove.failure_paths(f <> fs),
      List.append(&2, String, Prove.failure_paths(f <> fs), rest)} : Prove.StepDecision}

# At 1 lane, OOM failures cannot back off further and become final failures.
law decide_at_one_lane_finalizes:
  for +passed: List<&2, String>
  for +oomed: List<&2, Prove.Failure>
  for +failed: List<&2, Prove.Failure>
  for +rest: List<&2, String>
  {Prove.decide(1, Prove.WaveSplit{passed, oomed, failed}, rest)
    == Prove.Continue{passed, List.append(&2, Prove.Failure, oomed, failed), rest}
    : Prove.StepDecision}

# An empty run with no verified files never reports ok.
law render_empty_fails:
  for avail: U32
  for cpus: U32
  for il: U32
  for ih: U32
  for fl: U32
  for fh: U32
  for bs: List<&2, Prove.BackoffEvent>
  {answer_ok(Prove.render(Prove.Summary{avail, cpus, il, ih, fl, fh, [], [], bs}))
    == False{} : Bool}

# Any failed proof file causes render to report ok = False.
law render_failure_fails:
  for avail: U32
  for cpus: U32
  for il: U32
  for ih: U32
  for fl: U32
  for fh: U32
  for passed: List<&2, String>
  for f: Prove.Failure
  for fs: List<&2, Prove.Failure>
  for bs: List<&2, Prove.BackoffEvent>
  {answer_ok(Prove.render(Prove.Summary{avail, cpus, il, ih, fl, fh, passed, f <> fs, bs}))
    == False{} : Bool}

# At least one verified proof file and zero failures causes render to report ok = True.
law render_verified_succeeds:
  for avail: U32
  for cpus: U32
  for il: U32
  for ih: U32
  for fl: U32
  for fh: U32
  for p: String
  for ps: List<&2, String>
  for bs: List<&2, Prove.BackoffEvent>
  {answer_ok(Prove.render(Prove.Summary{avail, cpus, il, ih, fl, fh, p <> ps, [], bs}))
    == True{} : Bool}
