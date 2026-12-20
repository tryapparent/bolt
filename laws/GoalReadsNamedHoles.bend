# Goal selection accepts an empty selector, or the exact checker hole name
# with or without its leading question mark. Reports rejected by the parser
# never become goals. The checker output and source supplied together are
# trusted to describe the same isolated check (src/tools/goal.bend).
import Base
import ../src/tools/goal.bend as Goal

# An empty selector retains every named goal.
law goal_select_all:
  for name: String
  {Goal.selected(name, "") == True{} : Bool}

# A bare name selects that goal.
law goal_select_name:
  for +name: String
  {Goal.selected(name, name) == True{} : Bool}

# A question-mark-prefixed name selects that goal.
law goal_select_question_name:
  for +name: String
  {Goal.selected(name, "?" ++ name) == True{} : Bool}

# A rejected report cannot produce a goal.
law goal_reject:
  for observed: String
  for expected: String
  for context: String
  for place: String
  for line: U32
  {Goal.goal.at(False{}, observed, expected, context, place, line) == None{} : Maybe<&2, Goal.Goal>}
