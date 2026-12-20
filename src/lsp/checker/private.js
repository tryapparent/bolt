// Same private file lifecycle as private.c, for interpreted checks.
let boltSnapshotRoot;
function bolt_snapshot(root, path, text) {
  const fs = require("fs"), p = require("path");
  try {
    if (!root && !boltSnapshotRoot) {
      // Match the canonical prefix the compiler uses in diagnostics.
      const parent = fs.realpathSync(require("os").tmpdir());
      return boltSnapshotRoot = fs.mkdtempSync(p.join(parent, "bolt-snapshot-"));
    }
    if (root !== boltSnapshotRoot) return "";
    if (!path) {
      fs.rmSync(root, {recursive: true, force: true});
      boltSnapshotRoot = undefined;
    } else if (path.startsWith("/") && !path.endsWith("/.") && !path.endsWith("/..") &&
               p.normalize(path) === path) {
      fs.mkdirSync(p.dirname(root + path), {recursive: true, mode: 0o700});
      fs.writeFileSync(root + path, text, {flag: "wx", mode: 0o600});
      return "ok";
    }
  } catch {}
  return "";
}
io_eff(CID(bolt.snapshot), bolt_snapshot);
