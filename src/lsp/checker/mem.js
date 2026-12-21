// boltmem.probe: JS lane twin of mem.c. Returns "<avail_mib> <cpus>".
function boltmem_probe() {
  try {
    const os = require("os");
    const availBytes = typeof process.availableMemory === "function"
      ? process.availableMemory()
      : os.freemem();
    const avail = Math.min(0xffffffff, Math.max(0, Math.floor(availBytes / 1048576)));
    const cpus = typeof os.availableParallelism === "function"
      ? os.availableParallelism()
      : (os.cpus().length || 0);
    return `${avail} ${Math.min(0xffffffff, Math.max(0, cpus))}`;
  } catch (e) {
    return "0 0";
  }
}

io_eff(CID(boltmem.probe), boltmem_probe);
