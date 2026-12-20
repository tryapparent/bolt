# Proofs for lexical dot segments and the normalized snapshot lookup.
import Base
import ../laws/SnapshotNormalizesPaths.bend as Laws
import ../src/lsp/checker/overlay.bend as Overlay
import ../src/lsp/checker/snapshot.bend as S
import ../src/lsp/docs.bend as Docs
import ../src/lsp/proto.bend as Proto
import ./lemmas/PublishComparisons.bend as M

def Laws.dot_segments_cancel(_rest, _acc):
  {==}

def normalized.eq(+a: String, +b: String, same: {a == b : String}) -> {String.eq(a, b) == True{} : Bool}:
  e = Equal.sym(String, a, b, same)
  Equal.trans(Bool, String.eq(a, b), String.eq(a, a), True{},
    Equal.cong(String, Bool, s => String.eq(a, s), b, a, e), M.pub.seq_refl(a))

def normalized.hit(
  docs: List<&2, Docs.Doc>,
  cwd: String,
  path: String,
  +text: String
) -> {S.lookup_at.go(docs, cwd, path, Some{text}) == Some{text} : Maybe<&2, String>}:
  match docs:
    case Nil{}:
      {==}
    case Con{Docs.Doc{_uri, _text, _errors, _marks}, _rest}:
      {==}

def Laws.normalized_head(cwd, uri, path, text, docs, same):
  +p = S.absolute(cwd, Proto.path(uri))
  eq = Equal.sym(Bool, String.eq(p, path), True{}, normalized.eq(p, path, same))
  %eq : {S.lookup_at.go(docs, cwd, path, Bool.pick(Maybe<&2, String>, _, Some{text}, None{}))
    == Some{text} : Maybe<&2, String>}
  normalized.hit(docs, cwd, path, text)

def Laws.normalized_import(host, cwd, uri, path, text, docs, same, R, k):
  +bufs = {Docs.Doc{uri, text, [], []} <> docs : List<&2, Docs.Doc>}
  e = Equal.sym(Maybe<&2, String>, S.lookup_at(bufs, cwd, path), Some{text},
    Laws.normalized_head(cwd, uri, path, text, docs, same))
  %e : {Overlay.read.at(~host, _, path, R, k) == k(Some{text}) : IO.OP<R>}
  {==}
