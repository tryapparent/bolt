# Proofs of the suggestion filter's verdict handling.
import Base
import ../laws/SuggestReportsOnlyAccepted.bend as Laws

def Laws.rejected(_candidate, _rest):
  {==}

def Laws.approved(_candidate, _rest):
  {==}

# A missing hole has no candidates.
def Laws.missing(_parts, _check):
  {==}

# A repeated hole has no candidates.
def Laws.repeated(_count, _parts, _check):
  {==}

# An empty source cannot contain the requested hole.
def Laws.empty_source(_path, _hole, _check):
  {==}
