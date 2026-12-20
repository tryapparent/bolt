# Proofs for trusted profile row parsing and selection.
import Base
import ../laws/CheckerProfileRows.bend as Laws

# A terminal carriage return is removed before field parsing.
def Laws.crlf_paths(_path):
  {==}

# Both dash fields survive CRLF.
def Laws.crlf_defaults(_path):
  {==}

# The invalid library fields fall through to the process defaults.
def Laws.invalid_library(_path):
  {==}

# Malformed rows yield no profiles.
def Laws.malformed_rows(_path):
  {==}

# Only the first profile at the longest matching component wins.
def Laws.longest_match(_suffix):
  {==}
