# Exact goal requests and suggestions need only the first matching goal.
# An unfiltered goal request continues discovering the remaining goals.
import Base
import ../src/agent/actions.bend as Actions
import ../src/tools/goal.bend as Goal

# Goal requests ask for a single match only with a nonempty selector.
law goal_selection:
  for c: Char
  for rest: String
  {(Actions.probe.first("goal", ""), Actions.probe.first("goal", SCon{c, rest})) ==
    (False{}, True{}) : Bool & Bool}

# Suggestions need just one match, regardless of the selector.
law suggest_first:
  for selector: String
  {Actions.probe.first("suggest", selector) == True{} : Bool}

# Once a goal matches in first-match mode, the masking continuation is unused.
law matched:
  for +name: String
  for +ty: String
  for +ctx: String
  for +place: String
  for +line: U32
  for rest: List<&2, Goal.Goal>
  for source: String
  for +want: String
  for go: String -> IO(List<&2, Goal.Goal>)
  for h: {Goal.selected(name, want) == True{} : Bool}
  {Actions.probe.next(Goal.Goal{name, ty, ctx, place, line} <> rest, source, True{}, want, go) ==
    IO.pure(List<&2, Goal.Goal>, [Goal.Goal{name, ty, ctx, place, line}]) : IO(List<&2, Goal.Goal>)}
