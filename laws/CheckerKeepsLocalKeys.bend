# A proof defined through an import alias owns both spellings of its key.
# Importing a module contributes no keys for the module's other items.
import Base
import ../src/lsp/checker/names.bend as Names
import ../src/syntax/outline.bend as Outline

# LAW: an import alone contributes no local key
law checker_keys_skip_import:
  for alias: String
  for line: U32
  for sig: String
  for doc: String
  for path: String
  for rest: List<&2, Outline.Item>
  for items: List<&2, Outline.Item>
  for acc: List<&2, String>
  {Names.keys(Outline.Item{Outline.IImport{}, alias, line, sig, doc, path} <> rest, items, acc)
    == Names.keys(rest, items, acc) : List<&2, String>}

# LAW: a qualified proof under a matching import keeps its source name
# as well as the key in the imported namespace, for any target path
law checker_keys_keep_both_spellings:
  for path: String
  for line: U32
  for more: List<&2, Outline.Item>
  for acc: List<&2, String>
  {Names.keys([Outline.Item{Outline.IDef{}, "L.same", line, "", "", ""}],
      Outline.Item{Outline.IImport{}, "L", 0, "", "", path} <> more, acc)
    == "L.same" <> (Names.ns(path) ++ ".same") <> acc : List<&2, String>}

# LAW: an unrelated alias does not qualify a dotted definition
law checker_keys_ignore_unrelated_alias:
  for path: String
  for line: U32
  for acc: List<&2, String>
  {Names.keys([Outline.Item{Outline.IDef{}, "L.same", line, "", "", ""}],
      [Outline.Item{Outline.IImport{}, "Other", 0, "", "", path}], acc)
    == "L.same" <> acc : List<&2, String>}
