// boltprove.batch: JS lane twin of batch.c. Executes each job in `spec` with
// BEND_LIB, BOLT_HEAP_MIB, and NODE_OPTIONS applied, returning NUL-separated
// tagged results in input order.
function boltprove_apply_heap(env, heap) {
  if (!heap || heap === "-" || heap === "0") return;
  env.BOLT_HEAP_MIB = heap;
  const prev = env.NODE_OPTIONS || "";
  const parts = prev ? [prev] : [];
  if (!/(^|\s)--max-old-space-size(=|\s|$)/.test(prev)) {
    parts.push("--max-old-space-size=" + heap);
  }
  if (!/(^|\s)--stack-size(=|\s|$)/.test(prev)) {
    parts.push("--stack-size=8192");
  }
  if (parts.length) env.NODE_OPTIONS = parts.join(" ");
}

function boltprove_batch(_lanes, heap, spec) {
  if (!spec) return "";
  const cp = require("child_process");
  const fields = spec.split("\0");
  const njobs = Math.floor(fields.length / 3);
  if (njobs === 0) return "";
  const out = [];
  for (let i = 0; i < njobs; i++) {
    const file = fields[3 * i];
    const compiler = fields[3 * i + 1];
    const lib = fields[3 * i + 2];
    const env = { ...process.env };
    if (lib !== "-") env.BEND_LIB = lib;
    boltprove_apply_heap(env, heap);
    const r = cp.spawnSync(compiler === "-" ? "bend" : compiler, [file, "--check-only"],
      { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"], env });
    const tag = r.status === 127 || (r.error && r.status === null && r.signal === null)
      ? "x" : r.signal ? "s" : r.status === 0 ? "0" : "r";
    const body = ((r.stdout ?? "") + (r.stderr ?? "")).replace(/\0/g, " ");
    out.push(tag + body);
  }
  return out.join("\0");
}

io_eff(CID(boltprove.batch), boltprove_batch);
