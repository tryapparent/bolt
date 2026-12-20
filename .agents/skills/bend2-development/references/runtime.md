# Runtime and editor checks

## When type checking passes but the program fails

- Build the backend the user actually runs. Check a native build with the
  project's compiler wrapper. For excessive generated arity, inspect the
  pinned backend and split wide records or intermediate computations.
  Counting source parameters alone can miss a wide generated layout.
- For JavaScript stack overflows, exercise a long input at the default stack
  size, including a match near its end. Inspect generated calls for nested
  recursion per character. A direct tail-recursive scan with a reversed
  accumulator can avoid this in string splitting or case conversion.
  Compare empty, short and long inputs across the affected backends.
- When combining test executables on Bend 2.0.41, keep a name such as
  `suite.test.bend` for an entry point. Imported module names cannot have
  internal dots. Extract helpers into a plain module such as `suite-smoke.bend`.
  Check that all original cases and failure exits still run.
- Fork only independent computations. Combine results after both return.
  Keep stateful I/O ordered. Compare with a sequential implementation on
  uneven and empty inputs, then measure representative workloads. A fork
  site establishes no speedup by itself.

## When editor and disk results disagree

Check which Bolt executable the editor starts, its working directory, the
compiler on its PATH and the inherited `BEND_LIB`. For builds supporting
`BOLT_PROFILES`, select profiles from a user-trusted file using the original
absolute source path. Do not execute commands from repository settings.
Check nested project roots and separate worktrees explicitly.

Start with hover and definition to confirm the intended module. Separate
diagnostics with source `bend` from lint findings. A server that checks only
on open and save can show fresh lint alongside an old compiler error.
Use scratch copies when reproducing an edit without saving the user's file.

For live diagnostics, open both caller and dependency. Break the dependency
in memory, verify the caller updates, repair it and confirm the errors clear.
Close the dependency and verify the caller reads disk again. Repeat through
a transitive import. A client that starts a fresh session per request must
resend all relevant unsaved buffers. Check the original files stayed unchanged.

When debugging transport, test a Node-spawned child with socket-backed
stdio. Frame messages by UTF-8 byte length. Use the negotiated position
encoding for columns, defaulting to UTF-16. Include a non-BMP character and
a document larger than one read. Preserve the client's URI when publishing
diagnostics even if path lookup normalizes dot segments. Requests with ID
zero need a response. Notifications without an ID receive none.

## When contributing to Bolt

Read the checkout's `AGENTS.md` and build instructions. Register each new
quantified guarantee in `LAWS.bend` and its proof in `PROOF.bend`. Preserve
human-owned claims. Check every proof aggregate and use a binary built
from the changed tree for lint and formatting. Run the existing host checks
for external behavior. A companion proof check that fails to launch or
terminates early cannot establish that open laws were proved.
