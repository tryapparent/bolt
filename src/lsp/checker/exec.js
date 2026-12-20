// bendcheck.exec: the JS lane's twin of exec.c: `bend <path> <flag>`, the
// flag argv.bend's --check-only, which checks the file and its imports and
// never runs the program's main.
function bendcheck_exec(path, flag, compiler, lib) {
  const cp = require("child_process");
  const env = { ...process.env };
  if (lib !== "-") env.BEND_LIB = lib;
  const r = cp.spawnSync(compiler === "-" ? "bend" : compiler, [path, flag], { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"], env });
  // the tag first (bend.bend's bendcheck.exec): "x" when it could not be
  // spawned or exited 127, "s" on signal, "0" on success, otherwise "r"
  const tag = r.status === 127 || (r.error && r.status === null && r.signal === null) ? "x" : r.signal ? "s" : r.status === 0 ? "0" : "r";
  return tag + (r.stdout ?? "") + (r.stderr ?? "");
}

io_eff(CID(bendcheck.exec), bendcheck_exec);
