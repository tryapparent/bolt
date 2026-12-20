# The live CLI validates before invoking a host. Structural matching cannot
# discard an unmatched token or accept an inconsistent renaming.
import Base
import ../src/agent/cli.bend as Cli
import ../src/agent/run.bend as Run
import ../src/agent/engine.bend as E
import ../src/tools/find-engine.bend as Find
import ../src/tools/explain.bend as Explain

# Validation is independent of the installed checker.
law live_validation:
  for +r: Cli.Request
  for execute: String -> List<&2, String> -> IO(E.Answer)
  {Run.live(r, execute) == Run.dispatch(Cli.valid(r), r, execute) : IO(Unit)}

# The query must consume the entire conclusion.
law no_trailing_tokens:
  for token: String
  for rest: List<&2, String>
  for binders: List<&2, String>
  for names: List<&2, Find.Rename>
  {Find.matches([], token <> rest, binders, names) == False{} : Bool}

# A repeated variable is compared to the spelling chosen at its first occurrence.
law consistent_rename:
  for +prior: String
  for +query: String
  for binder: String
  for +names: List<&2, Find.Rename>
  {Find.rename.new(Some{prior}, query, binder, names) ==
    Bool.pick(Maybe<&2, List<&2, Find.Rename>>, String.eq(query, prior), Some{names}, None{}) :
      Maybe<&2, List<&2, Find.Rename>>}

# A separator advances only the innermost argument.
law inner_argument:
  for +n: U32
  for +outer: List<&2, U32>
  {Explain.position.step(",", n <> outer) == (n + 1 : U32) <> outer : List<&2, U32>}
