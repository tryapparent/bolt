# lsp/run: the container; `bolt lsp` runs it. Native only: the JS lane
# overflows its stack on big messages.
import Base
import ./docs.bend as Docs
import ./checker/host.bend as Host
import ./server.bend as Server
import ./transport/stdio.bend as Stdio
import ./files/disk.bend as Disk
import ./checker/answer.bend as C
import ./checker/overlay.bend as Overlay
import ../agent/actions.bend as Actions

# Instantiate the host once, outside the server's transport templates.
def live(path: String, text: String, docs: List<&2, Docs.Doc>) -> IO(C.Answer):  # noqa: L001 host
  Overlay.check(~Host.new(), path, text, docs)

# Keep the entire action engine out of the transport template argument.
def action(name: String, path: String, hole: String, docs: List<&2, Docs.Doc>) -> IO(String):  # noqa: L001 host
  Actions.editor(~Host.new(), name, path, hole, docs)

# the server over stdio, reading the disk
def run() -> IO(Unit):  # noqa: L001 host
  do IO<Unit>:
    h : Stdio.Stdio <- Stdio.open()
    Server.serve(~Stdio.Stdio, ~Stdio.new(), ~Disk.new(),
      ~C.Live{live, action}, 4294967295n, h, [])
