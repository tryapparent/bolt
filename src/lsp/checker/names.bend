# checker/names: pure. The names bend gives the items of the file it
# checks, so a report's Location can be told apart as this file's or an
# import's (report.bend's mine). Keep the source name of each local item,
# including a qualified proof such as `def Laws.x`. Also keep its namespace
# spelling (`LAWS.x` for `import ./LAWS.bend as Laws`). An import adds keys
# only for qualified items declared in this file.
import Base
import ../../syntax/outline.bend as Outline
import ../../lazy/lazy.bend as Lazy

# a path without its leading `./`s
def ns.lead(s: String) -> String:
  match s:
    case SCon{'.', SCon{'/', t}}:
      ns.lead(t)
    case other:
      other

# an import's namespace: its path, without a leading `./` or its `.bend`
def ns(path: String) -> String:
  +p = ns.lead(path)
  Bool.pick(String, String.ends_with(p, ".bend"), String.take(p, Nat.sub(String.length(p), 5n)), p)

# prepend the namespace key when the qualifier resolves to an import
def keys.namespace(path: Maybe<&2, String>, rest: List<&2, String>, acc: List<&2, String>) -> List<&2, String>:
  match path:
    case None{}:
      acc
    case Some{p}:
      (ns(p) ++ "." ++ String.join(rest, ".")) <> acc

# a dotted item can also be keyed through the import named by its head
def keys.parts(items: List<&2, Outline.Item>, parts: List<&2, String>, acc: List<&2, String>) -> List<&2, String>:
  match parts:
    case Con{+head, Con{r, more}}:
      keys.namespace(Outline.import_path(items, head), r <> more, acc)
    case other:
      acc

# the keys of the items, imports aside, onto acc (in no particular order)
def keys(its: List<&2, Outline.Item>, +items: List<&2, Outline.Item>, +acc: List<&2, String>) -> List<&2, String>:
  match its:
    case Nil{}:
      acc
    case Con{Outline.Item{+k, +n, _line, _sig, _doc, _path}, rest}:
      keys(rest, items, Lazy.stop(List<&2, String>, Outline.is_import(k), acc,
        _u => n <> keys.parts(items, String.split(n, '.'), acc)))

# the names bend gives a file's items, when its text could be read
def of(m: Maybe<&2, String>) -> Maybe<&2, List<&2, String>>:
  match m:
    case None{}:
      None{}
    case Some{text}:
      +items = Outline.items(text)
      Some{keys(items, items, [])}
