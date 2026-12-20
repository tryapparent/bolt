# agent/engine: the pure boundary shared by command-line and editor actions.
# Callers supply source text when it is available, including unsaved edits.
# An implementation must return a JSON value serialized in `payload`.
import Base
import ezjson@1.5.0.0/main.bend as Json
import ezjson@1.5.0.0/src/value.bend as J

# An engine result: human explanation, serialized JSON payload, and success.
type Answer is Data:
  Answer{text: String, payload: String, ok: Bool}

# The unavailable implementation is explicit until real engines are wired.
def unavailable(_action: String, _args: List<&2, String>, _source: Maybe<&2, String>) -> Answer:
  Answer{"This action is not available in this build.", "null", False{}}

# A stable versioned response; invalid engine JSON becomes null.
def envelope(action: String, a: Answer) -> String:
  Answer{text, payload, ok} = a
  Json.print(Json.obj([("version", J.JNum{"1"}), ("command", J.JStr{action}),
    ("ok", J.JBool{ok}), ("text", J.JStr{text}),
    ("data", Maybe.default(&2, J.Json, Json.parse(payload), J.JNull{}))]))
