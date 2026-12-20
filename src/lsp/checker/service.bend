# CPU-only services for proof actions. The checker receives the original path
# and the private input separately. Only the host imports foreign effects.
import Base

# The raw compiler output and whether it exited successfully. A failed launch,
# signal, or nonzero exit is never a successful check.
type RunResult is Data:
  RunResult{ok: Bool, output: String, tag: Char}

# Decode the effect's status byte without changing the compiler output.
def result(text: String) -> RunResult:
  match text:
    case SNil{}:
      RunResult{False{}, "", 'x'}
    case SCon{+c, rest}:
      RunResult{Char.is_eq(c, '0'), rest, c}

# Encode the result for the existing diagnostic parser.
def tagged(got: RunResult) -> String:
  RunResult{_ok, output, +tag} = got
  SCon{Bool.pick(Char, Char.is_eq(tag, '0'), 'r', tag), output}

# Disk access, snapshot storage and process execution supplied by the host.
type Host is Type:
  Host{read: String -> IO(Maybe<&2, String>), cwd: Unit -> IO(String),
    dir: String -> IO(Bool), entries: String -> IO(List<&2, String>),
    store: String -> String -> String -> IO(String), run: String -> String -> IO(RunResult)}

# Read a local module.
def read(host: Host, p: String) -> IO(Maybe<&2, String>):
  Host{r, _c, _d, _e, _s, _x} = host
  r(p)

# Resolve the current directory.
def cwd(host: Host) -> IO(String):
  Host{_r, c, _d, _e, _s, _x} = host
  c(Unit{})

# Determine whether the path is a directory.
def is_dir(host: Host, p: String) -> IO(Bool):
  Host{_r, _c, d, _e, _s, _x} = host
  d(p)

# Directory entries, including subdirectories.
def entries(host: Host, p: String) -> IO(List<&2, String>):
  Host{_r, _c, _d, e, _s, _x} = host
  e(p)

# Allocate a snapshot, write one module, or remove the snapshot.
def store(host: Host, root: String, path: String, text: String) -> IO(String):
  Host{_r, _c, _d, _e, s, _x} = host
  s(root, path, text)

# Run the official checker against an isolated copy.
def run(host: Host, path: String, input: String) -> IO(RunResult):
  Host{_r, _c, _d, _e, _s, x} = host
  x(path, input)
