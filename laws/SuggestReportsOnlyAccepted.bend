# The candidate filter never reports a rejected term and preserves an accepted
# term. The injected checker is trusted to reject incomplete or unsafe files.
import Base
import ../src/tools/suggest.bend as Suggest

# LAW: a rejected candidate is absent from the returned list
law rejected:
  for candidate: String
  for rest: List<&2, String>
  {Suggest.accepted(False{}, candidate, rest) == rest : List<&2, String>}

# LAW: an accepted candidate is placed before the remaining results
law approved:
  for candidate: String
  for rest: List<&2, String>
  {Suggest.accepted(True{}, candidate, rest) == candidate <> rest : List<&2, String>}

# LAW: a missing target invokes no checker and yields no candidates
law missing:
  for parts: List<&2, String>
  for check: String -> IO(Bool)
  {Suggest.try_one(Suggest.Scan{0n, parts}, check) == IO.pure(List<&2, String>, []) : IO(List<&2, String>)}

# LAW: a repeated target invokes no checker and yields no candidates
law repeated:
  for count: Nat
  for parts: List<&2, String>
  for check: String -> IO(Bool)
  {Suggest.try_one(Suggest.Scan{1n+1n+count, parts}, check) == IO.pure(List<&2, String>, []) : IO(List<&2, String>)}

# LAW: an empty source does not invoke the checker or report a candidate
law empty_source:
  for +path: String
  for +hole: String
  for check: String -> IO(Bool)
  {Suggest.run(path, "", hole, check) == IO.pure(String & String, Suggest.report(path, hole, [])) : IO(String & String)}
