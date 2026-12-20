# Pure. Open buffers override disk contents throughout a local import graph.
import Base
import ../docs.bend as Docs
import ../proto.bend as Proto
import ../path.bend as Path
import ../../lazy/lazy.bend as Lazy
import ../../syntax/outline.bend as Outline

# Resolve a CLI argument or a decoded file URI against the working directory.
def absolute(cwd: String, +path: String) -> String:
  Path.join(Bool.pick(String, String.starts_with(path, "/"), "", cwd), path)

# The latest text with the exact decoded path wins, even when empty.
def lookup(docs: List<&2, Docs.Doc>, +path: String) -> Maybe<&2, String>:
  match docs:
    case Nil{}:
      None{}
    case Con{Docs.Doc{uri, text, _errors, _marks}, rest}:
      Lazy.stop(Maybe<&2, String>, String.eq(Proto.path(uri), path), Some{text}, _u => lookup(rest, path))

def lookup_at.go(docs: List<&2, Docs.Doc>, +cwd: String, +path: String, hit: Maybe<&2, String>) -> Maybe<&2, String>:
  match docs hit:
    case _ Some{t}:
      Some{t}
    case Nil{} None{}:
      None{}
    case Con{Docs.Doc{uri, text, _errors, _marks}, rest} None{}:
      lookup_at.go(rest, cwd, path,
        Bool.pick(Maybe<&2, String>, String.eq(absolute(cwd, Proto.path(uri)), path), Some{text}, None{}))

# The latest buffer for an absolute normalized path wins, regardless of URI spelling.
def lookup_at(docs: List<&2, Docs.Doc>, cwd: String, path: String) -> Maybe<&2, String>:
  lookup_at.go(docs, cwd, path, None{})

# Named and content-addressed packages stay in the selected compiler library.
def local(+path: String) -> Bool:
  Bool.and(String.ends_with(path, ".bend"),
    Bool.not(Bool.or(String.contains(path, "@"), String.starts_with(path, "0x"))))

# Resolve local dependencies relative to the importing file.
def deps(items: List<&2, Outline.Item>, +dir: String) -> List<&2, String>:
  match items:
    case Nil{}:
      []
    case Con{Outline.Item{Outline.IImport{}, _name, _line, _sig, _doc, +path}, rest}:
      +more = deps(rest, dir)
      Bool.pick(List<&2, String>, local(path), absolute(dir, path) <> more, more)
    case Con{_other, rest}:
      deps(rest, dir)

# A check succeeds only on a successful exit and an explicit positive verdict.
def verified(ok: Bool, text: String) -> Bool:
  Bool.and(ok, String.starts_with(text, "ALL PROOFS CHECK\n"))
