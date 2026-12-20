# Pure structural index for quantified laws. The outline and lexer are trusted
# to read Bend syntax; this is syntactic matching, not type checking or proof.
import Base
import ../syntax/outline.bend as Outline
import ../syntax/lex.bend as Lex

# A source supplied by the caller, including unsaved editor contents.
type Source is Data:
  Source{path: String, text: String}

# A law and its source context. Positions are zero based.
type Entry is Data:
  Entry{path: String, line: U32, name: String, signature: String, imports: List<&2, String>}

# The text of every significant token.
def words(toks: List<&2, Lex.Tok>) -> List<&2, String>:
  match toks:
    case Nil{}:
      []
    case Con{Lex.Tok{k, s, _l, _c}, t}:
      +rest = words(t)
      Bool.pick(List<&2, String>, Lex.significant(k), s <> rest, rest)

# All import statements in one source, in source order.
def imports(items: List<&2, Outline.Item>) -> List<&2, String>:
  match items:
    case Nil{}:
      []
    case Con{Outline.Item{k, _n, _l, s, _d, _p}, t}:
      +rest = imports(t)
      Bool.pick(List<&2, String>, Outline.is_import(k), s <> rest, rest)

# Include a law, and ignore other outline items.
def entries.one(
  k: Outline.ItemKind,
  path: String,
  name: String,
  line: U32,
  sig: String,
  imps: List<&2, String>,
  rest: List<&2, Entry>
) -> List<&2, Entry>:
  match k:
    case Outline.ILaw{}:
      Entry{path, line, name, sig, imps} <> rest
    case _other:
      rest

# Laws in an outline carry their complete block, including hypotheses.
def entries(items: List<&2, Outline.Item>, +path: String, +imps: List<&2, String>) -> List<&2, Entry>:
  match items:
    case Nil{}:
      []
    case Con{Outline.Item{k, n, l, s, _d, _p}, t}:
      +rest = entries(t, path, imps)
      entries.one(k, path, n, l, s, imps, rest)

# Index supplied sources in order.
def index(sources: List<&2, Source>) -> List<&2, Entry>:
  match sources:
    case Nil{}:
      []
    case Con{Source{path, text}, t}:
      +items = Outline.items(text)
      List.append(&2, Entry, entries(items, path, imports(items)), index(t))

# A name bound by a for/exs line, including an optional quantity marker.
def binder.name(ws: List<&2, String>) -> String:
  match ws:
    case Con{"-", Con{n, _r}}:
      n
    case Con{"+", Con{n, _r}}:
      n
    case Con{n, _r}:
      n
    case Nil{}:
      ""

# Add a binder's name, if the line opens one.
def binders.line(ws: List<&2, String>, rest: List<&2, String>) -> List<&2, String>:
  match ws:
    case Con{"for", more}:
      binder.name(more) <> rest
    case Con{"exs", more}:
      binder.name(more) <> rest
    case _other:
      rest

# The law's binders, used only for consistent syntactic renaming.
def binders(lines: List<&2, String>) -> List<&2, String>:
  match lines:
    case Nil{}:
      []
    case Con{line, t}:
      binders.line(words(Lex.tokens(line)), binders(t))

# Lines which precede a conclusion.
def prelude(ws: List<&2, String>) -> Bool:
  match ws:
    case Nil{}:
      True{}
    case Con{"law", _r}:
      True{}
    case Con{"for", _r}:
      True{}
    case Con{"exs", _r}:
      True{}
    case _other:
      False{}

# Collect conclusion tokens after the header and binder lines.
def conclusion(lines: List<&2, String>, +started: Bool) -> List<&2, String>:
  match lines:
    case Nil{}:
      []
    case Con{line, t}:
      +ws = words(Lex.tokens(line))
      +take = Bool.or(started, Bool.not(prelude(ws)))
      +rest = conclusion(t, take)
      Bool.pick(List<&2, String>, take, List.append(&2, String, ws, rest), rest)

# Membership, carrying the latest comparison so the walk can stop early.
def has.go(xs: List<&2, String>, +name: String, hit: Bool) -> Bool:
  match xs hit:
    case _xs True{}:
      True{}
    case Nil{} False{}:
      False{}
    case Con{h, t} False{}:
      has.go(t, name, String.eq(h, name))

# Membership among binder names.
def has(xs: List<&2, String>, name: String) -> Bool:
  has.go(xs, name, False{})

# A candidate binder's already chosen query spelling.
type Rename is Data:
  Rename{from: String, to: String}

# Carry a found value to the next step so lookup stops on a hit.
def lookup.go(xs: List<&2, Rename>, +key: String, found: Maybe<&2, String>) -> Maybe<&2, String>:
  match xs found:
    case _xs Some{value}:
      Some{value}
    case Nil{} None{}:
      None{}
    case Con{Rename{from, to}, t} None{}:
      lookup.go(t, key, Bool.pick(Maybe<&2, String>, String.eq(from, key), Some{to}, None{}))

# Existing mapping, if any.
def lookup(xs: List<&2, Rename>, key: String) -> Maybe<&2, String>:
  lookup.go(xs, key, None{})

# Carry the latest comparison so the scan stops at the first collision.
def used.go(xs: List<&2, Rename>, +value: String, hit: Bool) -> Bool:
  match xs hit:
    case _xs True{}:
      True{}
    case Nil{} False{}:
      False{}
    case Con{Rename{_from, to}, t} False{}:
      used.go(t, value, String.eq(to, value))

# Distinct source binders cannot collapse to the same query spelling.
def used(xs: List<&2, Rename>, value: String) -> Bool:
  used.go(xs, value, False{})

# Query variables include unqualified uppercase identifiers such as type binders.
def variable.tokens(ts: List<&2, Lex.Tok>) -> Bool:
  match ts:
    case Con{Lex.Tok{Lex.TName{}, _s, _l, _c}, Nil{}}:
      True{}
    case Con{Lex.Tok{Lex.TUpper{}, _s, _l, _c}, Nil{}}:
      True{}
    case _other:
      False{}

# An identifier in a query.
def variable(s: String) -> Bool:
  variable.tokens(Lex.tokens(s))

# Extend an existing mapping or reject an inconsistent one.
def rename.new(found: Maybe<&2, String>, +a: String, b: String, +ren: List<&2, Rename>) -> Maybe<&2, List<&2, Rename>>:
  match found:
    case Some{prior}:
      Bool.pick(Maybe<&2, List<&2, Rename>>, String.eq(a, prior), Some{ren}, None{})
    case None{}:
      Bool.pick(Maybe<&2, List<&2, Rename>>, Bool.and(variable(a), Bool.not(used(ren, a))),
        Some{Rename{b, a} <> ren}, None{})

# Decide one token pair and update its renaming.
def rename(bound: Bool, +a: String, +b: String, +ren: List<&2, Rename>) -> Maybe<&2, List<&2, Rename>>:
  match bound:
    case False{}:
      Bool.pick(Maybe<&2, List<&2, Rename>>, String.eq(a, b), Some{ren}, None{})
    case True{}:
      rename.new(lookup(ren, b), a, b, ren)

# Resume token comparison when a mapping is valid.
def matches.next(
  m: Maybe<&2, List<&2, Rename>>,
  rest: List<&2, Rename> -> Maybe<&2, List<&2, Rename>>
) -> Maybe<&2, List<&2, Rename>>:
  match m:
    case None{}:
      None{}
    case Some{r}:
      rest(r)

# Match tokens exactly and retain the complete renaming for capture checking.
def matches.walk(
  q: List<&2, String>,
  c: List<&2, String>,
  +bs: List<&2, String>,
  ren: List<&2, Rename>
) -> Maybe<&2, List<&2, Rename>>:
  match q c:
    case Nil{} Nil{}:
      Some{ren}
    case Con{a, at} Con{+b, bt}:
      matches.next(rename(has(bs, b), a, b, ren), r => matches.walk(at, bt, bs, r))
    case _q _c:
      None{}

# Free tokens keep their spelling, so no rename may target one.
def matches.free(c: List<&2, String>, +bs: List<&2, String>, +ren: List<&2, Rename>, captured: Bool) -> Bool:
  match c captured:
    case _c True{}:
      False{}
    case Nil{} False{}:
      True{}
    case Con{+h, t} False{}:
      matches.free(t, bs, ren, Bool.and(used(ren, h), Bool.not(has(bs, h))))

# Check capture once all binder spellings are known, independent of token order.
def matches.valid(ren: Maybe<&2, List<&2, Rename>>, c: List<&2, String>, bs: List<&2, String>) -> Bool:
  match ren:
    case None{}:
      False{}
    case Some{Nil{}}:
      True{}
    case Some{rs}:
      matches.free(c, bs, rs, False{})

# Match tokens with consistent, injective, capture-free binder renaming.
def matches(q: List<&2, String>, +c: List<&2, String>, +bs: List<&2, String>, ren: List<&2, Rename>) -> Bool:
  matches.valid(matches.walk(q, c, bs, ren), c, bs)

# Drop a law's name while retaining all other syntax.
def body.line(ws: List<&2, String>, rest: List<&2, String>) -> List<&2, String>:
  match ws:
    case Con{"law", _more}:
      rest
    case other:
      List.append(&2, String, other, rest)

# Tokens after an optional law header, preserving binders and hypotheses.
def body(lines: List<&2, String>) -> List<&2, String>:
  match lines:
    case Nil{}:
      []
    case Con{line, t}:
      +ws = words(Lex.tokens(line))
      +rest = body(t)
      body.line(ws, rest)

# A query beginning with a binder or a law header requests its hypotheses too.
def full(ws: List<&2, String>) -> Bool:
  match ws:
    case Con{"law", _t}:
      True{}
    case Con{"for", _t}:
      True{}
    case Con{"exs", _t}:
      True{}
    case _other:
      False{}

# Query syntax selected without evaluating the other branch.
def query.tokens(whole: Bool, query: String) -> List<&2, String>:
  match whole:
    case True{}:
      body(String.lines(query))
    case False{}:
      words(Lex.tokens(query))

# Candidate syntax selected without evaluating the other branch.
def candidate.tokens(whole: Bool, lines: List<&2, String>) -> List<&2, String>:
  match whole:
    case True{}:
      body(lines)
    case False{}:
      conclusion(lines, False{})

# Search a prepared index by a complete conclusion or quantified law body.
def search(es: List<&2, Entry>, +query: String) -> List<&2, Entry>:
  match es:
    case Nil{}:
      []
    case Con{Entry{+p, +l, +n, +s, +imps}, t}:
      +rest = search(t, query)
      +lines = String.lines(s)
      +whole = full(words(Lex.tokens(query)))
      +qt = query.tokens(whole, query)
      +ct = candidate.tokens(whole, lines)
      +hit = matches(qt, ct, binders(lines), [])
      Bool.pick(List<&2, Entry>, hit, Entry{p, l, n, s, imps} <> rest, rest)
