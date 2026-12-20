# Proofs of goal selection and rejection.
import Base
import ../laws/GoalReadsNamedHoles.bend as Laws
import ./lemmas/PublishComparisons.bend as M

def Laws.goal_select_all(_name):
  {==}

law goal.or_true:
  for a: Bool
  for b: Bool
  {Bool.or(a, Bool.or(b, True{})) == True{} : Bool}

def goal.or_true(a, b):
  match a b:
    case False{} False{}:
      {==}
    case False{} True{}:
      {==}
    case True{} _:
      {==}

def Laws.goal_select_name(name):
  %Equal.sym(Bool, String.eq(name, name), True{}, M.pub.seq_refl(name)) :
    {Bool.or(String.is_empty(name), Bool.or(_, String.eq("?" ++ name, name))) == True{} : Bool}
  goal.or_true(String.is_empty(name), True{})

def Laws.goal_select_question_name(name):
  +s = "?" ++ name
  %Equal.sym(Bool, String.eq(s, s), True{}, M.pub.seq_refl(s)) :
    {Bool.or(String.is_empty(s), Bool.or(String.eq(name, s), _)) == True{} : Bool}
  goal.or_true(String.is_empty(s), String.eq(name, s))

def Laws.goal_reject(_observed, _expected, _context, _place, _line):
  {==}
