# checker/mem: an effect (CPU event loop only): probes cgroup-aware available
# host memory (MiB) and logical CPU count. Never imported by proofs.
import Base
import ./budget.bend as Budget

# Raw "<avail_mib> <cpus>" string from the host OS/cgroup, or "0 0" if unreadable.
def boltmem.probe(u: Unit) -> IO(String):
  import "./mem.c"
  import "./mem.js"

# Probe available memory and CPUs and parse them into a pure Budget.Probe.
def probe() -> IO(Budget.Probe):  # noqa: L001 host probe effect
  do IO<Budget.Probe>:
    raw : String <- boltmem.probe(Unit{})
    return Budget.parse_probe(raw)
