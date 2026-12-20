# Structural search keeps free names distinct from renamed quantified binders.
import Base
import ../src/tools/find-engine.bend as Find

# A free occurrence before the binder's use prevents the rename.
law free_first:
  for path: String
  for line: U32
  for rest: List<&2, Find.Entry>
  {Find.search(Find.Entry{path, line, "before", "law before:\n  for n: Nat\n  {f(n) == n : Nat}", []} <> rest,
    "{f(f) == f : Nat}") == Find.search(rest, "{f(f) == f : Nat}") : List<&2, Find.Entry>}

# A free occurrence after the binder's use prevents the same rename.
law bound_first:
  for path: String
  for line: U32
  for rest: List<&2, Find.Entry>
  {Find.search(Find.Entry{path, line, "after", "law after:\n  for n: Nat\n  {n == f(n) : Nat}", []} <> rest,
    "{f == f(f) : Nat}") == Find.search(rest, "{f == f(f) : Nat}") : List<&2, Find.Entry>}

# A free uppercase name in a binder type still prevents capture in a full query.
law uppercase_free:
  for path: String
  for line: U32
  for rest: List<&2, Find.Entry>
  {Find.search(Find.Entry{path, line, "typed", "law typed:\n  for n: Nat\n  {n == n : Nat}", []} <> rest,
    "for Nat: Nat\n  {Nat == Nat : Nat}") == Find.search(rest, "for Nat: Nat\n  {Nat == Nat : Nat}") :
      List<&2, Find.Entry>}

# A binder may take a fresh spelling while the free name stays fixed.
law fresh:
  for +path: String
  for +line: U32
  for rest: List<&2, Find.Entry>
  {Find.search(Find.Entry{path, line, "before", "law before:\n  for n: Nat\n  {f(n) == n : Nat}", []} <> rest,
    "{f(k) == k : Nat}") == Find.Entry{path, line, "before", "law before:\n  for n: Nat\n  {f(n) == n : Nat}", []}
      <> Find.search(rest, "{f(k) == k : Nat}") : List<&2, Find.Entry>}

# Two quantified binders may exchange spellings.
law swap:
  for +path: String
  for +line: U32
  for rest: List<&2, Find.Entry>
  {Find.search(Find.Entry{path, line, "swap", "law swap:\n  for x: Nat\n  for y: Nat\n  {x == y : Nat}", []} <> rest,
    "{y == x : Nat}") == Find.Entry{path, line, "swap", "law swap:\n  for x: Nat\n  for y: Nat\n  {x == y : Nat}", []}
      <> Find.search(rest, "{y == x : Nat}") : List<&2, Find.Entry>}

# Two quantified binders cannot share a target spelling.
law injective:
  for path: String
  for line: U32
  for rest: List<&2, Find.Entry>
  {Find.search(Find.Entry{path, line, "swap", "law swap:\n  for x: Nat\n  for y: Nat\n  {x == y : Nat}", []} <> rest,
    "{z == z : Nat}") == Find.search(rest, "{z == z : Nat}") : List<&2, Find.Entry>}
