// Same private file lifecycle as private.c, for interpreted checks.
let boltSnapshotRoot;
function bolt_snapshot(root, path, text) {
  const fs = require("fs"), p = require("path");
  try {
    if (!root && !boltSnapshotRoot)
      return boltSnapshotRoot = fs.mkdtempSync(p.join(require("os").tmpdir(), "bolt-snapshot-"));
    if (root !== boltSnapshotRoot) return "";
    if (!path) {
      fs.rmSync(root, {recursive: true, force: true});
      boltSnapshotRoot = undefined;
    } else if (path.startsWith("/") && p.normalize(path) === path) {
      fs.mkdirSync(p.dirname(root + path), {recursive: true, mode: 0o700});
      fs.writeFileSync(root + path, text, {flag: "wx", mode: 0o600});
      return "ok";
    }
  } catch {}
  return "";
}
io_eff(CID(bolt.snapshot), bolt_snapshot);
