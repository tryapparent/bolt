# Profile selection leaves the caller's compiler and library defaults intact
# when the trusted profile list is empty, and a root profile covers every path.
import Base
import ../src/lsp/checker/profile.bend as Profile

# No configured rows means no override for any original path.
law empty_profiles:
  for path: String
  {Profile.choose("", path) == Profile.default() : Profile.Profile}

# A filesystem-root profile can cover any original path.
law root_matches:
  for path: String
  {Profile.matches("/", path) == True{} : Bool}
