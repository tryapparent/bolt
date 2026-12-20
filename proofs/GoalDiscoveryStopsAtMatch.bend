# Proofs of the discovery mode and its stopping point.
import Base
import ../laws/GoalDiscoveryStopsAtMatch.bend as Laws
import ../src/agent/actions.bend as Actions
import ../src/tools/goal.bend as Goal

def Laws.goal_selection(_c, _rest):
  {==}

def Laws.suggest_first(_selector):
  {==}

def Laws.matched(name, ty, ctx, place, line, _rest, source, want, go, h):
  e = Equal.sym(Bool, Goal.selected(name, want), True{}, h)
  %e : {Actions.probe.more(True{}, _, Goal.Goal{name, ty, ctx, place, line}, source, go) ==
    IO.pure(List<&2, Goal.Goal>, [Goal.Goal{name, ty, ctx, place, line}]) : IO(List<&2, Goal.Goal>)}
  {==}
