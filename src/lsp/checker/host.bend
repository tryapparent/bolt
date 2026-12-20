# CPU-only implementation of the proof tools' host services.
import Base
import ./service.bend as Service
import ./bend.bend as Bend
import ../files/disk.bend as Disk
import ../../walk/disk.bend as Walk

# Empty root allocates, empty path removes, otherwise create a new file.
def bolt.snapshot(root: String, path: String, text: String) -> IO(String):
  import "./private.c"
  import "./private.js"

# Production dependencies. No action gets arbitrary shell access.
def new() -> Service.Host:  # noqa: L001 effect service
  Service.Host{Disk.read, Disk.cwd, Walk.is_dir, Walk.entries, bolt.snapshot, p => i => Bend.run(p, i)}
