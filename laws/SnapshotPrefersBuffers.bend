# A matching buffer shadows disk, even when empty. No failed process can
# certify a substitution. Filesystem isolation and compiler output are trusted.
import Base
import ../src/lsp/checker/snapshot.bend as S
import ../src/lsp/docs.bend as Docs
import ../src/lsp/proto.bend as Proto

# The most recent buffer for this URI wins over the remaining documents.
law snapshot_head:
  for +uri: String
  for +text: String
  for docs: List<&2, Docs.Doc>
  {S.lookup(Docs.Doc{uri, text, [], []} <> docs, Proto.path(uri)) == Some{text} : Maybe<&2, String>}

# A failed compiler run is never a certificate, regardless of its output.
law snapshot_failed:
  for text: String
  {S.verified(False{}, text) == False{} : Bool}
