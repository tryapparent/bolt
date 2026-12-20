# lsp/run: the container; `bolt lsp` runs it. Native only: the JS lane
# overflows its stack on big messages.
import Base
import ./checker/host.bend as Host
import ./server.bend as Server
import ./transport/stdio.bend as Stdio
import ./files/disk.bend as Disk
import ./checker/answer.bend as C
import ./checker/overlay.bend as Overlay
import ../agent/actions.bend as Actions

# the server over stdio, reading the disk
def run() -> IO(Unit):  # noqa: L001 IO entry point
  do IO<Unit>:
    h : Stdio.Stdio <- Stdio.open()
    Server.serve(~Stdio.Stdio, ~Stdio.new(), ~Disk.new(),
      ~C.Live{p => t => d => Overlay.check(~Host.new(), p, t, d),
        n => p => h1 => d => Actions.editor(~Host.new(), n, p, h1, d)},
      4294967295n, h, [])
