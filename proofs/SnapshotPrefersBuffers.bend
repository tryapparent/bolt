# The first matching document decides lookup. Exit failure rejects any text.
import Base
import ../src/lazy/lazy.bend as Lazy
import ../src/lsp/checker/snapshot.bend as S
import ../laws/SnapshotPrefersBuffers.bend as Laws
import ../src/lsp/proto.bend as Proto
import ./lemmas/PublishComparisons.bend as M

def Laws.snapshot_head(uri, text, docs):
  +p = Proto.path(uri)
  e = Equal.sym(Bool, String.eq(p, p), True{}, M.pub.seq_refl(p))
  %e : {Lazy.stop(Maybe<&2, String>, _, Some{text}, _u => S.lookup(docs, p)) == Some{text} : Maybe<&2, String>}
  {==}

def Laws.snapshot_failed(_text):
  {==}
