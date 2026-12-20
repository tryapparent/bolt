# Isolated checks key editor buffers by decoded absolute paths. Dot segments
# are resolved lexically, without consulting the filesystem.
import Base
import ../src/lsp/checker/overlay.bend as Overlay
import ../src/lsp/checker/service.bend as Bend
import ../src/lsp/checker/snapshot.bend as S
import ../src/lsp/docs.bend as Docs
import ../src/lsp/path.bend as Path
import ../src/lsp/proto.bend as Proto

# A subdirectory followed by its parent and a current-directory segment
# leaves the current directory unchanged for the rest of the path.
law dot_segments_cancel:
  for rest: List<&2, String>
  for acc: List<&2, String>
  {Path.norm("sub" <> ".." <> "." <> rest, acc) == Path.norm(rest, acc) : List<&2, String>}

# The editor may spell the matched path differently from the importer.
law normalized_head:
  for +cwd: String
  for +uri: String
  for +path: String
  for +text: String
  for docs: List<&2, Docs.Doc>
  for same: {S.absolute(cwd, Proto.path(uri)) == path : String}
  {S.lookup_at(Docs.Doc{uri, text, [], []} <> docs, cwd, path) == Some{text} : Maybe<&2, String>}

# An import whose path matches the normalized buffer is read without a disk effect.
law normalized_import:
  for -host: Bend.Host
  for +cwd: String
  for +uri: String
  for +path: String
  for +text: String
  for +docs: List<&2, Docs.Doc>
  for same: {S.absolute(cwd, Proto.path(uri)) == path : String}
  for -R: Type
  for -k: Maybe<&2, String> -> IO.OP<R>
  {Overlay.read(~host, Docs.Doc{uri, text, [], []} <> docs, cwd, path, R, k) == k(Some{text}) : IO.OP<R>}
