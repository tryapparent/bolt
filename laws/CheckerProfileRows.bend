# Trusted profile rows preserve literal paths and ignore malformed settings.
import Base
import ../src/lsp/checker/profile.bend as Profile

# CRLF preserves spaces in explicit paths.
law crlf_paths:
  for path: String
  {Profile.choose("/\t/opt/Bend Tools/bend\t/opt/Bend Store \r\n", path)
    == Profile.Profile{"/", "/opt/Bend Tools/bend", "/opt/Bend Store "} : Profile.Profile}

# A dash in either field inherits the corresponding process setting.
law crlf_defaults:
  for path: String
  {Profile.choose("/\t-\t-\r\n", path) == Profile.Profile{"/", "-", "-"} : Profile.Profile}

# Empty, missing and relative library settings cannot override the defaults.
law invalid_library:
  for path: String
  {Profile.choose("/\t/opt/bend\t\r\n/\t/opt/bend\n/\t/opt/bend\trelative\n", path)
    == Profile.default() : Profile.Profile}

# Surplus fields, stray carriage returns and NULs invalidate their rows.
law malformed_rows:
  for path: String
  {Profile.choose("/\t/opt/bend\t/lib\t\n/\t/opt/be\rnd\t/lib\r\n/\t/opt/bend\t/lib\0other\n", path)
    == Profile.default() : Profile.Profile}

# Mixed line endings preserve longest component matches and first-row ties.
law longest_match:
  for suffix: String
  {Profile.choose("/work/next/s\t/wrong\t-\r\n/work/next\t/first\t/lib\r\n/work/next\t/second\t-\n/work\t-\t-\n",
    "/work/next/sibling/" ++ suffix) == Profile.Profile{"/work/next", "/first", "/lib"} : Profile.Profile}
