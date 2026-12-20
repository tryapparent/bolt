# explain keeps the complete checker report in both outputs, even if it is
# unrecognized. An incomplete expected/observed pair has no invented focus.
import Base
import ../src/tools/explain.bend as Explain
import ../src/lsp/report.bend as Rep
import ezjson@1.5.0.0/main.bend as Json
import ezjson@1.5.0.0/src/value.bend as J

# LAW: the outputs contain the original report and every parsed error.
law explain_retains_report:
  for +raw: String
  {Explain.render(raw) ==
    (Explain.summaries(Explain.items(Rep.finish(
      Rep.run(String.lines(raw), Rep.St{False{}, False{}, [], 0, "", []})))) ++ raw,
      Json.print(Json.obj([("raw", J.JStr{raw}), ("errors", Json.arr(Explain.items_json(Explain.items(
        Rep.finish(Rep.run(String.lines(raw), Rep.St{False{}, False{}, [], 0, "", []}))))))]))) : String & String}

# LAW: no expected type means no focused explanation.
law explain_without_expected:
  for observed: Maybe<&2, String>
  {Explain.detail(None{}, observed) == "" : String}

# LAW: no observed type means no focused explanation.
law explain_without_observed:
  for expected: Maybe<&2, String>
  {Explain.detail(expected, None{}) == "" : String}
