# Searching an empty index never invents a proof location.
import Base
import ../src/tools/find-engine.bend as Find

# An empty index has no matching laws for any query.
law empty:
  for query: String
  {Find.search([], query) == [] : List<&2, Find.Entry>}
