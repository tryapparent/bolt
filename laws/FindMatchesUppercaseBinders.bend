# A type binder participates in the same consistent renaming as a value binder.
import Base
import ../src/tools/find-engine.bend as Find

# Source of a law with both a type binder and a value binder.
def id_eq_source() -> String:
  "law id_eq:\n  for A: Type\n  for x: A\n  {x == x : A}"

# The exact conclusion locates the law at its source path.
law exact_conclusion:
  for +path: String
  {Find.search(Find.index([Find.Source{path, id_eq_source()}]), "{x == x : A}")
    == [Find.Entry{path, 0, "id_eq", id_eq_source(), []}] : List<&2, Find.Entry>}

# The conclusion can consistently rename both binders.
law renamed_conclusion:
  for +path: String
  {Find.search(Find.index([Find.Source{path, id_eq_source()}]), "{y == y : B}")
    == [Find.Entry{path, 0, "id_eq", id_eq_source(), []}] : List<&2, Find.Entry>}

# A full query with the original binders locates the law.
law exact_full:
  for +path: String
  {Find.search(Find.index([Find.Source{path, id_eq_source()}]), id_eq_source())
    == [Find.Entry{path, 0, "id_eq", id_eq_source(), []}] : List<&2, Find.Entry>}

# A full query can rename binders in their declarations and uses.
law renamed_full:
  for +path: String
  {Find.search(Find.index([Find.Source{path, id_eq_source()}]), "for B: Type\nfor y: B\n{y == y : B}")
    == [Find.Entry{path, 0, "id_eq", id_eq_source(), []}] : List<&2, Find.Entry>}
