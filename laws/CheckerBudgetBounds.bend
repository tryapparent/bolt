# Checker budget planning stays within memory and concurrency bounds, never
# oversubscribes usable memory when at least the minimum heap fits, scales
# monotonically with available memory, falls back to safe non-zero defaults
# when probing fails, and shrinks concurrency cleanly on OOM backoff.
import Base
import ../src/lsp/checker/budget.bend as Budget
import ../src/lsp/checker/service.bend as Service

# Planned concurrency is always at least one lane.
law lanes_at_least_one:
  for avail: Nat
  for cpus: Nat
  for max_lanes: Nat
  for files: Nat
  {Nat.is_ge(Budget.blocks_lanes(Budget.plan_blocks(avail, cpus, max_lanes, files)), 1n)
    == True{} : Bool}

# Planned concurrency never exceeds max(1, max_lanes).
law lanes_within_max_lanes:
  for avail: Nat
  for +cpus: Nat
  for +max_lanes: Nat
  for +files: Nat
  {Nat.is_le(Budget.blocks_lanes(Budget.plan_blocks(avail, cpus, max_lanes, files)),
    Nat.max(1n, max_lanes)) == True{} : Bool}

# Planned concurrency never exceeds max(1, cpus).
law lanes_within_cpus:
  for avail: Nat
  for +cpus: Nat
  for +max_lanes: Nat
  for +files: Nat
  {Nat.is_le(Budget.blocks_lanes(Budget.plan_blocks(avail, cpus, max_lanes, files)),
    Nat.max(1n, cpus)) == True{} : Bool}

# Planned concurrency never exceeds max(1, files).
law lanes_within_files:
  for avail: Nat
  for +cpus: Nat
  for +max_lanes: Nat
  for +files: Nat
  {Nat.is_le(Budget.blocks_lanes(Budget.plan_blocks(avail, cpus, max_lanes, files)),
    Nat.max(1n, files)) == True{} : Bool}

# Per-lane heap is always at least the configured floor.
law heap_at_least_min:
  for avail: Nat
  for cpus: Nat
  for max_lanes: Nat
  for files: Nat
  {Nat.is_ge(Budget.blocks_heap(Budget.plan_blocks(avail, cpus, max_lanes, files)),
    Budget.min_heap_blocks()) == True{} : Bool}

# Per-lane heap never exceeds the configured ceiling.
law heap_at_most_max:
  for avail: Nat
  for cpus: Nat
  for max_lanes: Nat
  for files: Nat
  {Nat.is_le(Budget.blocks_heap(Budget.plan_blocks(avail, cpus, max_lanes, files)),
    Budget.max_heap_blocks()) == True{} : Bool}

# Planned batch size is always at least one file.
law batch_at_least_one:
  for avail: Nat
  for cpus: Nat
  for max_lanes: Nat
  for files: Nat
  {Nat.is_ge(Budget.blocks_batch(Budget.plan_blocks(avail, cpus, max_lanes, files)), 1n)
    == True{} : Bool}

# Unreadable host memory (0n) produces safe non-zero defaults.
law unknown_avail_defaults:
  for cpus: Nat
  for max_lanes: Nat
  for files: Nat
  {Budget.plan_blocks(0n, cpus, max_lanes, files)
    == Budget.BlockBudget{1n, Budget.default_heap_blocks(), 1n} : Budget.BlockBudget}

# Unreadable CPU count (0n) falls back to one lane.
law zero_cpus_single_lane:
  for avail: Nat
  for max_lanes: Nat
  for files: Nat
  {Budget.blocks_lanes(Budget.plan_blocks(avail, 0n, max_lanes, files)) == 1n : Nat}

# Whenever usable memory can hold at least one minimum heap, total planned
# heap across all lanes never oversubscribes usable memory.
law no_oversubscribe:
  for +a: Nat
  for +cpus: Nat
  for +max_lanes: Nat
  for +files: Nat
  for h: {Nat.is_ge(Budget.usable(1n+a), Budget.min_heap_blocks()) == True{} : Bool}
  {Nat.is_le(Nat.mul(Budget.blocks_lanes(Budget.plan_blocks(1n+a, cpus, max_lanes, files)),
    Budget.blocks_heap(Budget.plan_blocks(1n+a, cpus, max_lanes, files))),
    Budget.usable(1n+a)) == True{} : Bool}

# Usable memory grows monotonically with available memory.
law usable_monotone:
  for +a: Nat
  for +b: Nat
  for h: {Nat.is_le(a, b) == True{} : Bool}
  {Nat.is_le(Budget.usable(a), Budget.usable(b)) == True{} : Bool}

# Planned concurrency grows monotonically with available memory.
law lanes_monotone_avail:
  for +a: Nat
  for +b: Nat
  for +cpus: Nat
  for +max_lanes: Nat
  for +files: Nat
  for h: {Nat.is_le(a, b) == True{} : Bool}
  {Nat.is_le(Budget.blocks_lanes(Budget.plan_blocks(a, cpus, max_lanes, files)),
    Budget.blocks_lanes(Budget.plan_blocks(b, cpus, max_lanes, files))) == True{} : Bool}

# OOM backoff always keeps at least one lane.
law backoff_at_least_one:
  for lanes: Nat
  {Nat.is_ge(Budget.backoff(lanes), 1n) == True{} : Bool}

# OOM backoff strictly reduces concurrency whenever more than one lane ran.
law backoff_shrinks:
  for +k: Nat
  {Nat.is_lt(Budget.backoff(2n+k), 2n+k) == True{} : Bool}

# Backoff is available whenever more than one lane is active.
law can_backoff_above_one:
  for k: Nat
  {Budget.can_backoff(2n+k) == True{} : Bool}

# Signal-terminated runs are classified as OOM candidates for backoff.
law signal_is_oom:
  for ok: Bool
  for output: String
  {Budget.is_oom(Service.RunResult{ok, output, 's'}) == True{} : Bool}

# Successful runs with exit tag '0' are never classified as OOM.
law success_not_oom:
  for output: String
  {Budget.is_oom(Service.RunResult{True{}, output, '0'}) == False{} : Bool}

# Failed runs reporting V8 old-space exhaustion are classified as OOM.
law v8_heap_oom_detected:
  for suffix: String
  {Budget.is_oom(Service.RunResult{False{}, "JavaScript heap out of memory" ++ suffix, 'r'})
    == True{} : Bool}

# Zero MiB probe input uses the safe 6144 MiB single-lane default.
law plan_zero_mib_defaults:
  for cpus: U32
  for max_lanes: U32
  for files: U32
  {Budget.plan(0, cpus, max_lanes, files) == Budget.Budget{1, 6144, 1} : Budget.Budget}

# Single-file heap sizing falls back to 6144 MiB when memory is unreadable.
law single_heap_zero_defaults:
  for cpus: U32
  {Budget.single_heap_mib(Budget.Probe{0, cpus}) == 6144 : U32}

# Omitted --jobs (0) defaults the lane cap to max(1, cpus).
law effective_max_lanes_zero:
  for +cpus: U32
  {Budget.effective_max_lanes(0, cpus) == U32.max(1, cpus) : U32}

# Heap argument formatting encodes 0 as "-" and positive MiB as decimal text.
law heap_arg_format:
  for +h: U32
  {Budget.heap_arg(h) == Bool.pick(String, U32.is_zero(h), "-", U32.show(h)) : String}

# U32 backoff and backoff availability mirror their definitions.
law u32_backoff_contract:
  for +lanes: U32
  {Budget.backoff_u32(lanes) == U32.max(1, U32.div(lanes, 2)) : U32}

# U32 backoff availability is true iff lanes > 1.
law u32_can_backoff_contract:
  for +lanes: U32
  {Budget.can_backoff_u32(lanes) == U32.is_gt(lanes, 1) : Bool}

# Valid two-field probe lines parse into their available MiB and CPU counts.
law parse_probe_two_fields:
  for +sa: String
  for +sc: String
  for a: U32
  for c: U32
  for ha: {U32.read(String.trim(sa)) == Some{a} : Maybe<&2, U32>}
  for hc: {U32.read(String.trim(sc)) == Some{c} : Maybe<&2, U32>}
  {Budget.parse_probe.parts([sa, sc]) == Budget.Probe{a, c} : Budget.Probe}

# Malformed single-field probe lines fall back to (0, 0).
law parse_probe_single_field:
  for s: String
  {Budget.parse_probe.parts([s]) == Budget.Probe{0, 0} : Budget.Probe}

# Raw probe parsing splits trimmed input on spaces.
law parse_probe_splits:
  for +raw: String
  {Budget.parse_probe(raw) == Budget.parse_probe.parts(String.split(String.trim(raw), ' '))
    : Budget.Probe}
