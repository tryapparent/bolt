# checker/profile: pure selection from an explicitly trusted profile file.
# Paths are lexical absolute paths; no project file is read or executed.
import Base

# A compiler and library setting; "-" inherits the process default.
type Profile is Data:
  Profile{root: String, compiler: String, lib: String}

# The default preserves PATH and BEND_LIB.
def default() -> Profile:
  Profile{"", "-", "-"}

# A complete profile row; other lines, including comments, are ignored.
def row.parts(parts: List<&2, String>) -> Maybe<&2, Profile>:
  match parts:
    case Con{+root, Con{+compiler, Con{lib, Nil{}}}}:
      valid = Bool.and(String.starts_with(root, "/"), Bool.or(String.eq(compiler, "-"), String.starts_with(compiler, "/")))
      Bool.pick(Maybe<&2, Profile>, valid, Some{Profile{root, compiler, lib}}, None{})
    case _:
      None{}

# Parse one tab-separated root, compiler, BEND_LIB row. Only absolute roots
# and literal absolute compiler paths (or the default) are accepted.
def row(line: String) -> Maybe<&2, Profile>:
  row.parts(String.split(line, '\t'))

# A root matches a whole path component, not a similarly named sibling.
def matches(+root: String, +path: String) -> Bool:
  Bool.or(String.eq(root, "/"), Bool.or(String.eq(path, root), String.starts_with(path, root ++ "/")))

# Choose the longest matching root; equal roots retain the first row.
def choose.one(m: Maybe<&2, Profile>, +path: String, +best: Profile) -> Profile:
  match m:
    case None{}:
      best
    case Some{Profile{+root, compiler, lib}}:
      Profile{+old, _c, _l} = best
      longer = Nat.is_gt(String.length(root), String.length(old))
      Bool.pick(Profile, Bool.and(matches(root, path), longer), Profile{root, compiler, lib}, best)

# Fold the trusted rows in file order.
def choose.rows(lines: List<&2, String>, +path: String, best: Profile) -> Profile:
  match lines:
    case Nil{}:
      best
    case Con{line, rest}:
      choose.rows(rest, path, choose.one(row(line), path, best))

# Select a profile for the original absolute path.
def choose(text: String, path: String) -> Profile:
  choose.rows(String.split(text, '\n'), path, default())
