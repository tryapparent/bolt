# prove/cli: pure (GPU-safe) argument recognition and parsing for `bolt prove`.
import Base
import ../lazy/lazy.bend as Lazy

# Parsed `bolt prove` request: explicit paths (empty means walk `.`),
# optional --jobs ceiling (0 means auto from host CPUs and memory),
# structured JSON flag, and help flag.
type Request is Data:
  Request{paths: List<&2, String>, jobs: U32, json: Bool, help: Bool}

# Result of inspecting argv for `bolt prove`.
type Parsed is Data:
  NotProve{}
  Ok{req: Request}
  Bad{msg: String, json: Bool}

# Help text for `bolt prove`.
def usage() -> String:
  "Usage: bolt prove [PATH...] [--jobs N] [--json]\n\n" ++
  "Verify Bend 2 proofs with adaptive memory sizing and OOM backoff.\n\n" ++
  "Options:\n" ++
  "  -j, --jobs N   Maximum parallel checker lanes (default: auto)\n" ++
  "      --json     Emit a structured JSON envelope on stdout\n" ++
  "  -h, --help     Print this help message"

# Whether `--json` appears before any `--` option terminator.
def has_json(xs: List<&2, String>) -> Bool:
  match xs:
    case Nil{}:
      False{}
    case Con{+w, rest}:
      Lazy.and_then(Bool.not(String.eq(w, "--")),
        _u => Lazy.or_else(String.eq(w, "--json"), _v => has_json(rest)))

# Parse a positive U32 job count; 0 or malformed text returns None.
def parse_jobs.val(m: Maybe<&2, U32>) -> Maybe<&2, U32>:
  match m:
    case None{}:
      None{}
    case Some{+n}:
      Bool.pick(Maybe<&2, U32>, U32.is_zero(n), None{}, Some{n})

# Parse a positive decimal integer for --jobs / -j.
def parse_jobs(s: String) -> Maybe<&2, U32>:
  parse_jobs.val(U32.read(s))

# Finalize an accumulated argument parse, reversing collected paths into order.
def finish(paths_rev: List<&2, String>, jobs: U32, json: Bool, help: Bool) -> Parsed:
  Ok{Request{List.reverse(&2, String, paths_rev), jobs, json, help}}

# Parse remaining tokens after a `--` separator as literal paths.
def parse.literal(
  xs: List<&2, String>,
  paths_rev: List<&2, String>,
  jobs: U32,
  json: Bool,
  help: Bool
) -> Parsed:
  match xs:
    case Nil{}:
      finish(paths_rev, jobs, json, help)
    case Con{p, rest}:
      parse.literal(rest, p <> paths_rev, jobs, json, help)

# Word classification before `--`.
type WordKind is Data:
  WEnd{}
  WJson{}
  WHelp{}
  WJobsFlag{}
  WJobsEq{}
  WUnknownFlag{}
  WPath{}

# Classify one argument word before `--`.
def classify(+w: String) -> WordKind:
  Bool.pick(WordKind, String.eq(w, "--"), WEnd{},
    Bool.pick(WordKind, String.eq(w, "--json"), WJson{},
      Bool.pick(WordKind, Bool.or(String.eq(w, "--help"), String.eq(w, "-h")), WHelp{},
        Bool.pick(WordKind, Bool.or(String.eq(w, "--jobs"), String.eq(w, "-j")), WJobsFlag{},
          Bool.pick(WordKind, String.starts_with(w, "--jobs="), WJobsEq{},
            Bool.pick(WordKind, String.starts_with(w, "-"), WUnknownFlag{}, WPath{}))))))

# One step of the argument parser loop.
type Step is Data:
  SDone{parsed: Parsed}
  SNext{rest: List<&2, String>, paths_rev: List<&2, String>, jobs: U32, json: Bool, help: Bool}

# Apply a parsed --jobs value to the current state.
def step.jobs(
  mj: Maybe<&2, U32>,
  rest: List<&2, String>,
  paths_rev: List<&2, String>,
  json: Bool,
  help: Bool,
  want_json: Bool
) -> Step:
  match mj:
    case None{}:
      SDone{Bad{"Invalid --jobs value; expected a positive integer.", want_json}}
    case Some{n}:
      SNext{rest, paths_rev, n, json, help}

# Consume the value argument following `--jobs` or `-j`.
def step.jobs_next(
  rest: List<&2, String>,
  paths_rev: List<&2, String>,
  json: Bool,
  help: Bool,
  want_json: Bool
) -> Step:
  match rest:
    case Nil{}:
      SDone{Bad{"Missing value for --jobs; expected a positive integer.", want_json}}
    case Con{val, more}:
      step.jobs(parse_jobs(val), more, paths_rev, json, help, want_json)

# Advance the parser state by one argument word.
def step(
  kind: WordKind,
  word: String,
  rest: List<&2, String>,
  paths_rev: List<&2, String>,
  jobs: U32,
  json: Bool,
  help: Bool,
  want_json: Bool
) -> Step:
  match kind:
    case WEnd{}:
      SDone{parse.literal(rest, paths_rev, jobs, json, help)}
    case WJson{}:
      SNext{rest, paths_rev, jobs, True{}, help}
    case WHelp{}:
      SNext{rest, paths_rev, jobs, json, True{}}
    case WJobsFlag{}:
      step.jobs_next(rest, paths_rev, json, help, want_json)
    case WJobsEq{}:
      step.jobs(parse_jobs(String.drop(word, 7n)), rest, paths_rev, json, help, want_json)
    case WUnknownFlag{}:
      SDone{Bad{"Unknown option for prove: " ++ word, want_json}}
    case WPath{}:
      SNext{rest, word <> paths_rev, jobs, json, help}

# Continue walking from a step result.
def parse.cont(
  s: Step,
  go: List<&2, String> -> List<&2, String> -> U32 -> Bool -> Bool -> Parsed
) -> Parsed:
  match s:
    case SDone{p}:
      p
    case SNext{rest, paths_rev, jobs, json, help}:
      go(rest, paths_rev, jobs, json, help)

# Walk arguments following `prove`, bounded by the argument list length.
def parse.go(
  fuel: Nat,
  xs: List<&2, String>,
  paths_rev: List<&2, String>,
  jobs: U32,
  json: Bool,
  help: Bool,
  +want_json: Bool
) -> Parsed:
  match fuel xs:
    case _ Nil{}:
      finish(paths_rev, jobs, json, help)
    case 0n _:
      finish(paths_rev, jobs, json, help)
    case 1n+f Con{+w, rest}:
      parse.cont(step(classify(w), w, rest, paths_rev, jobs, json, help, want_json),
        xs2 => ps2 => j2 => js2 => h2 => parse.go(f, xs2, ps2, j2, js2, h2, want_json))

# Recognize `prove` only in the first argument position.
def recognize.at(is_prove: Bool, +rest: List<&2, String>) -> Parsed:
  match is_prove:
    case False{}:
      NotProve{}
    case True{}:
      parse.go(List.length(&2, String, rest), rest, [], 0, False{}, False{}, has_json(rest))

# Parse argv for `bolt prove`, or return NotProve{} when another command owns it.
def recognize(av: List<&2, String>) -> Parsed:
  match av:
    case Nil{}:
      NotProve{}
    case Con{cmd, rest}:
      recognize.at(String.eq(cmd, "prove"), rest)
