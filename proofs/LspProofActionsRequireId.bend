# Proofs of the custom proof action dispatch.
import Base
import ezjson@1.5.0.0/main.bend as Ezjson
import ezjson@1.5.0.0/src/value.bend as J
import ../src/lsp/checker/answer.bend as C
import ../src/lsp/server.bend as Server
import ../laws/LspProofActionsRequireId.bend as Laws

def Laws.ignored(ck, action, msg, docs, absent):
  %Equal.sym(Bool, Ezjson.has(msg, "id"), False{}, absent) :
    {Server.handle.proof.go(_, ck, action, msg, docs) == IO.pure(Server.Out, Server.Out{[], False{}, docs}) :
      IO(Server.Out)}
  {==}

def Laws.answers_with_id(action, msg, docs, raw, present):
  %Equal.sym(Bool, Ezjson.has(msg, "id"), True{}, present) :
    {Server.handle.proof.go(_, C.Live{_path => _text => _docs => IO.pure(C.Answer, C.Unrun{}),
      _name => _path => _hole => _docs => IO.pure(String, raw)}, action, msg, docs)
      == IO.pure(Server.Out, Server.Out{[Server.RResult{Server.id_of(msg),
      Maybe.default(&2, J.Json, Ezjson.parse(raw), J.JNull{})}], False{}, docs}) : IO(Server.Out)}
  {==}
