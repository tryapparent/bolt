# Proofs for the checker profile selection laws.
import Base
import ../laws/CheckerProfiles.bend as Laws

# Empty configuration has no usable rows.
def Laws.empty_profiles(_path):
  {==}

# The root is a prefix of every absolute path.
def Laws.root_matches(_path):
  {==}
