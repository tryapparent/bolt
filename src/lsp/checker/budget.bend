# checker/budget: pure (GPU-safe) adaptive memory and concurrency planner for
# Bend 2 checker runs, plus probe parsing, OOM classification, and backoff.
# All sizing math runs on Nat counts of 256 MiB blocks so bounds and
# non-oversubscription are proved over all inputs without 32-bit wraparound.
import Base
import ./service.bend as Service

# Host probe output: available memory in MiB and logical CPU count (0 = unknown).
type Probe is Data:
  Probe{avail_mib: U32, cpus: U32}

# Planned concurrency, per-lane Node old-space cap (MiB), and batch size.
type Budget is Data:
  Budget{lanes: U32, heap_mib: U32, batch_size: U32}

# Internal plan in 256 MiB blocks for overflow-free arithmetic and proofs.
type BlockBudget is Data:
  BlockBudget{lanes: Nat, heap_blocks: Nat, batch_size: Nat}

# One sizing quantum in MiB.
def block_mib() -> U32:
  256

# Minimum memory reserved for the OS, parent process, and native buffers (1024 MiB).
def min_reserve_blocks() -> Nat:
  4n

# Minimum usable memory per parallel lane before adding another lane (6144 MiB).
def min_lane_blocks() -> Nat:
  24n

# Minimum per-lane heap cap (2048 MiB).
def min_heap_blocks() -> Nat:
  8n

# Safe fallback per-lane heap cap when host memory cannot be probed (6144 MiB).
def default_heap_blocks() -> Nat:
  24n

# Maximum per-lane heap cap (16384 MiB).
def max_heap_blocks() -> Nat:
  64n

# Per-lane usable threshold for 2-file batches (8192 MiB).
def batch_two_blocks() -> Nat:
  32n

# Per-lane usable threshold for 4-file batches (12288 MiB).
def batch_four_blocks() -> Nat:
  48n

# Upper bound on converted 256 MiB blocks (1 TiB) to keep unary Nat tiny.
def max_blocks_cap() -> U32:
  4096

# Upper bound on converted lane/file counts to keep unary Nat tiny.
def max_count_cap() -> U32:
  1024

# Extract quotient from Nat.divmod.
def div.fst(qr: Nat & Nat) -> Nat:
  (q, _r) = qr
  q

# Natural floor division; returns 0n when dividing by 0n.
def div(a: Nat, b: Nat) -> Nat:
  div.fst(Nat.divmod(a, b))

# Memory held back for OS and parent overhead: max(1024 MiB, avail / 5).
def reserve(avail: Nat) -> Nat:
  Nat.max(min_reserve_blocks(), div(avail, 5n))

# Memory left for checker lanes after reserving headroom.
def usable(+avail: Nat) -> Nat:
  Nat.sub(avail, reserve(avail))

# Maximum parallel lanes supported by available memory alone.
def mem_lanes(avail: Nat) -> Nat:
  div(usable(avail), min_lane_blocks())

# Planned parallel lanes, always at least 1 and bounded by memory, CPUs,
# max_lanes, and pending file count.
def plan_lanes(avail: Nat, cpus: Nat, max_lanes: Nat, files: Nat) -> Nat:
  Nat.max(1n, Nat.min(mem_lanes(avail), Nat.min(cpus, Nat.min(max_lanes, files))))

# Target per-lane heap before clamping: 75% of per-lane usable memory,
# leaving headroom for V8 off-heap, stack, and C/compiler buffers.
def raw_heap(per_lane: Nat) -> Nat:
  div(Nat.mul(3n, per_lane), 4n)

# Clamp a per-lane heap target into [min_heap_blocks, max_heap_blocks].
def clamp_heap(raw: Nat) -> Nat:
  Nat.min(max_heap_blocks(), Nat.max(min_heap_blocks(), raw))

# Batch size stays at 1 when per-lane headroom is under 8 GiB, scaling only
# when headroom is ample.
def plan_batch(+per_lane: Nat) -> Nat:
  Bool.pick(Nat, Nat.is_lt(per_lane, batch_two_blocks()), 1n,
    Bool.pick(Nat, Nat.is_lt(per_lane, batch_four_blocks()), 2n, 4n))

# Plan concurrency, heap (in 256 MiB blocks), and batch size from block counts.
# An available memory of 0n means unreadable and returns safe non-zero defaults.
def plan_blocks(avail: Nat, cpus: Nat, max_lanes: Nat, files: Nat) -> BlockBudget:
  match avail:
    case 0n:
      BlockBudget{1n, default_heap_blocks(), 1n}
    case Succ{+a}:
      +l = plan_lanes(1n+a, cpus, max_lanes, files)
      +per = div(usable(1n+a), l)
      BlockBudget{l, clamp_heap(raw_heap(per)), plan_batch(per)}

# Extract lanes from a block budget.
def blocks_lanes(b: BlockBudget) -> Nat:
  BlockBudget{l, _h, _bs} = b
  l

# Extract heap blocks from a block budget.
def blocks_heap(b: BlockBudget) -> Nat:
  BlockBudget{_l, h, _bs} = b
  h

# Extract batch size from a block budget.
def blocks_batch(b: BlockBudget) -> Nat:
  BlockBudget{_l, _h, bs} = b
  bs

# Convert a positive MiB reading into at least 1n block, capped at 1 TiB.
def to_blocks(avail_mib: U32) -> Nat:
  Nat.max(1n, U32.to_nat(U32.min(U32.div(avail_mib, block_mib()), max_blocks_cap())))

# Convert a small count into Nat, capped to avoid large unary allocations.
def to_count(n: U32) -> Nat:
  U32.to_nat(U32.min(n, max_count_cap()))

# Convert a block budget into MiB and U32 counts.
def to_budget(b: BlockBudget) -> Budget:
  BlockBudget{l, h, bs} = b
  Budget{U32.from_nat(l), U32.mul(U32.from_nat(h), block_mib()), U32.from_nat(bs)}

# Plan using known positive memory, or safe defaults when avail_mib is 0.
def plan.at(unknown: Bool, avail_mib: U32, cpus: U32, max_lanes: U32, files: U32) -> Budget:
  match unknown:
    case True{}:
      to_budget(plan_blocks(0n, 0n, 1n, 1n))
    case False{}:
      to_budget(plan_blocks(to_blocks(avail_mib), to_count(cpus), to_count(max_lanes), to_count(files)))

# Plan concurrency, per-lane heap (MiB), and batch size from MiB and U32 counts.
def plan(+avail_mib: U32, cpus: U32, max_lanes: U32, files: U32) -> Budget:
  plan.at(U32.is_zero(avail_mib), avail_mib, cpus, max_lanes, files)

# Effective lane ceiling when --jobs is omitted (0) versus explicitly set.
def effective_max_lanes(+jobs: U32, cpus: U32) -> U32:
  Bool.pick(U32, U32.is_zero(jobs), U32.max(1, cpus), jobs)

# Extract heap_mib from a Budget.
def budget_heap(b: Budget) -> U32:
  Budget{_l, heap, _bs} = b
  heap

# Single-file heap cap (MiB) for LSP and single-file proof actions.
def single_heap_mib(p: Probe) -> U32:
  Probe{avail, cpus} = p
  budget_heap(plan(avail, cpus, 1, 1))

# Encode a heap cap for the foreign exec shim ("-" means inherit).
def heap_arg(+heap_mib: U32) -> String:
  Bool.pick(String, U32.is_zero(heap_mib), "-", U32.show(heap_mib))

# Halve concurrency on OOM backoff, floored at 1n.
def backoff(lanes: Nat) -> Nat:
  Nat.max(1n, div(lanes, 2n))

# Whether concurrency can be reduced further after an OOM failure.
def can_backoff(lanes: Nat) -> Bool:
  Nat.is_gt(lanes, 1n)

# U32 backoff for the effectful wave scheduler.
def backoff_u32(lanes: U32) -> U32:
  U32.max(1, U32.div(lanes, 2))

# Whether a U32 lane count can back off further.
def can_backoff_u32(lanes: U32) -> Bool:
  U32.is_gt(lanes, 1)

# Recognize V8, Node, Bun, and kernel OOM markers in checker output.
def oom_text(+output: String) -> Bool:
  Bool.or(String.contains(output, "JavaScript heap out of memory"),
    Bool.or(String.contains(output, "ERR_HEAP"),
      Bool.or(String.contains(output, "Allocation failed - JavaScript heap"),
        Bool.or(String.contains(output, "Out of memory"),
          Bool.or(String.contains(output, "out of memory"), String.contains(output, "ENOMEM"))))))

# Classify a checker run result as an OOM failure.
def is_oom.at(ok: Bool, killed: Bool, output: String) -> Bool:
  match ok killed:
    case _ok True{}:
      True{}
    case True{} False{}:
      False{}
    case False{} False{}:
      oom_text(output)

# Signal kills (e.g. kernel OOM killer SIGKILL) and heap-exhaustion errors
# trigger backoff; clean exits never do.
def is_oom(r: Service.RunResult) -> Bool:
  Service.RunResult{ok, output, tag} = r
  is_oom.at(ok, Char.is_eq(tag, 's'), output)

# Parse an unsigned integer field, defaulting to 0 on malformed text.
def parse_u32(s: String) -> U32:
  Maybe.default(&2, U32, U32.read(String.trim(s)), 0)

# Parse "<avail_mib> <cpus>" parts, falling back to (0, 0) on any mismatch.
def parse_probe.parts(parts: List<&2, String>) -> Probe:
  match parts:
    case Con{a, Con{c, Nil{}}}:
      Probe{parse_u32(a), parse_u32(c)}
    case _other:
      Probe{0, 0}

# Parse the raw string returned by the host memory/CPU probe.
def parse_probe(raw: String) -> Probe:
  parse_probe.parts(String.split(String.trim(raw), ' '))
