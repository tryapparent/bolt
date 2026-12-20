# Custom proof actions run only for messages with an id member. A
# notification has no checker effect, sends no replies and keeps the documents.
import Base
import ezjson@1.5.0.0/main.bend as Ezjson
import ezjson@1.5.0.0/src/value.bend as J
import ../src/lsp/checker/answer.bend as C
import ../src/lsp/docs.bend as Docs
import ../src/lsp/server.bend as Server

# The action and checker cannot affect the outcome of an id-less message.
law ignored:
  for ck: C.Checker
  for action: String
  for msg: J.Json
  for docs: List<&2, Docs.Doc>
  for absent: {Ezjson.has(msg, "id") == False{} : Bool}
  {Server.handle.proof(ck, action, msg, docs) == IO.pure(Server.Out, Server.Out{[], False{}, docs}) : IO(Server.Out)}

# A present id is echoed exactly once with the checker's result.
law answers_with_id:
  for action: String
  for msg: J.Json
  for docs: List<&2, Docs.Doc>
  for raw: String
  for present: {Ezjson.has(msg, "id") == True{} : Bool}
  {Server.handle.proof(C.Live{_path => _text => _docs => IO.pure(C.Answer, C.Unrun{}),
    _name => _path => _hole => _docs => IO.pure(String, raw)}, action, msg, docs)
    == IO.pure(Server.Out, Server.Out{[Server.RResult{Server.id_of(msg),
    Maybe.default(&2, J.Json, Ezjson.parse(raw), J.JNull{})}], False{}, docs}) : IO(Server.Out)}
