# Proofs of the `bolt prove` CLI, target selection, wave batching, adaptive
# OOM backoff, and summary verdict laws.
import Base
import ../src/lsp/checker/budget.bend as Budget
import ../src/prove/cli.bend as Cli
import ../src/prove/engine.bend as Prove
import ../laws/ProveCommand.bend as Laws
import ./lemmas/UnsafeStringCompare.bend as M1

# Proof of Laws.ignore_other_commands.
def Laws.ignore_other_commands(cmd, rest, h):
  e = Equal.sym(Bool, String.eq(cmd, "prove"), False{}, h)
  %e : {Cli.recognize.at(_, rest) == Cli.NotProve{} : Cli.Parsed}
  {==}

# Right identity of List.append on String lists.
def list_append_nil(xs: List<&2, String>) -> {List.append(&2, String, xs, []) == xs : List<&2, String>}:
  match xs:
    case Nil{}:
      {==}
    case Con{+h, +t}:
      Equal.cong(List<&2, String>, List<&2, String>, z => h <> z,
        List.append(&2, String, t, []), t, list_append_nil(t))

# Associativity of List.append on String lists.
law list_append_assoc:
  for xs: List<&2, String>
  for +ys: List<&2, String>
  for +zs: List<&2, String>
  {List.append(&2, String, List.append(&2, String, xs, ys), zs)
    == List.append(&2, String, xs, List.append(&2, String, ys, zs)) : List<&2, String>}

def list_append_assoc(xs, ys, zs):
  match xs:
    case Nil{}:
      {==}
    case Con{+h, +t}:
      Equal.cong(List<&2, String>, List<&2, String>, w => h <> w,
        List.append(&2, String, List.append(&2, String, t, ys), zs),
        List.append(&2, String, t, List.append(&2, String, ys, zs)),
        list_append_assoc(t, ys, zs))

# List.reverse.go specification in terms of List.append.
law list_rev_go:
  for xs: List<&2, String>
  for +acc: List<&2, String>
  {List.reverse.go(&2, String, xs, acc)
    == List.append(&2, String, List.reverse.go(&2, String, xs, []), acc) : List<&2, String>}

def list_rev_go(xs, acc):
  match xs:
    case Nil{}:
      {==}
    case Con{+h, +t}:
      e1 = list_rev_go(t, h <> acc)
      e2 = list_rev_go(t, [h])
      e3 = Equal.cong(List<&2, String>, List<&2, String>, w => List.append(&2, String, w, acc),
        List.reverse.go(&2, String, t, [h]),
        List.append(&2, String, List.reverse.go(&2, String, t, []), [h]), e2)
      e4 = list_append_assoc(List.reverse.go(&2, String, t, []), [h], acc)
      Equal.trans(List<&2, String>,
        List.reverse.go(&2, String, t, h <> acc),
        List.append(&2, String, List.reverse.go(&2, String, t, []), h <> acc),
        List.append(&2, String, List.reverse.go(&2, String, t, [h]), acc),
        e1,
        Equal.sym(List<&2, String>,
          List.append(&2, String, List.reverse.go(&2, String, t, [h]), acc),
          List.append(&2, String, List.reverse.go(&2, String, t, []), h <> acc),
          Equal.trans(List<&2, String>,
            List.append(&2, String, List.reverse.go(&2, String, t, [h]), acc),
            List.append(&2, String, List.append(&2, String, List.reverse.go(&2, String, t, []), [h]), acc),
            List.append(&2, String, List.reverse.go(&2, String, t, []), h <> acc),
            e3, e4)))

# Helper: parse.literal reverses acc onto paths in order.
law literal_rev_append:
  for xs: List<&2, String>
  for +acc: List<&2, String>
  {Cli.parse.literal(xs, acc, 0, False{}, False{})
    == Cli.Ok{Cli.Request{List.append(&2, String, List.reverse(&2, String, acc), xs),
      0, False{}, False{}}} : Cli.Parsed}

def literal_rev_append(xs, acc):
  match xs:
    case Nil{}:
      e = Equal.sym(List<&2, String>,
        List.append(&2, String, List.reverse(&2, String, acc), []),
        List.reverse(&2, String, acc),
        list_append_nil(List.reverse(&2, String, acc)))
      %e : {Cli.Ok{Cli.Request{List.reverse(&2, String, acc), 0, False{}, False{}}}
        == Cli.Ok{Cli.Request{_, 0, False{}, False{}}} : Cli.Parsed}
      {==}
    case Con{+h, +t}:
      ih = literal_rev_append(t, h <> acc)
      e1 = list_rev_go(acc, [h])
      e2 = list_append_assoc(List.reverse(&2, String, acc), [h], t)
      e_tot = Equal.trans(List<&2, String>,
        List.append(&2, String, List.reverse(&2, String, h <> acc), t),
        List.append(&2, String, List.append(&2, String, List.reverse(&2, String, acc), [h]), t),
        List.append(&2, String, List.reverse(&2, String, acc), h <> t),
        Equal.cong(List<&2, String>, List<&2, String>, z => List.append(&2, String, z, t),
          List.reverse(&2, String, h <> acc),
          List.append(&2, String, List.reverse(&2, String, acc), [h]), e1),
        e2)
      %e_tot : {Cli.parse.literal(t, h <> acc, 0, False{}, False{})
        == Cli.Ok{Cli.Request{_, 0, False{}, False{}}} : Cli.Parsed}
      ih

# Proof of Laws.literal_paths_after_dashdash.
def Laws.literal_paths_after_dashdash(paths):
  literal_rev_append(paths, [])

# Proof of Laws.json_flag_parsed.
def Laws.json_flag_parsed(_path):
  {==}

# Proof of Laws.help_flag_parsed.
def Laws.help_flag_parsed(_path):
  {==}

# Proof of Laws.jobs_flag_parsed.
def Laws.jobs_flag_parsed(_path):
  {==}

# Proof of Laws.jobs_equals_parsed.
def Laws.jobs_equals_parsed(_path):
  {==}

# Proof of Laws.jobs_zero_rejected.
def Laws.jobs_zero_rejected(_path):
  {==}

# Proof of Laws.unknown_flag_keeps_json.
def Laws.unknown_flag_keeps_json(_suffix):
  {==}

# Proof of Laws.usage_header.
def Laws.usage_header(_s):
  {==}

# String.ends_with.len pulls one successor out of its accumulator.
def ends_len_succ(s: String, +n: Nat) -> {String.ends_with.len(s, 1n+n) == 1n+String.ends_with.len(s, n) : Nat}:
  match s:
    case SNil{}:
      {==}
    case SCon{_h, t}:
      ends_len_succ(t, 1n+n)

# String.ends_with.len distributes over string concatenation.
def ends_len_app(
  a: String,
  +b: String
) -> {String.ends_with.len(a ++ b, 0n) == Nat.add(String.ends_with.len(a, 0n), String.ends_with.len(b, 0n)) : Nat}:
  match a:
    case SNil{}:
      {==}
    case SCon{_h, +t}:
      e1 = ends_len_succ(t ++ b, 0n)
      e2 = Equal.cong(Nat, Nat, x => 1n+x,
        String.ends_with.len(t ++ b, 0n),
        Nat.add(String.ends_with.len(t, 0n), String.ends_with.len(b, 0n)),
        ends_len_app(t, b))
      e3 = Equal.cong(Nat, Nat, x => Nat.add(x, String.ends_with.len(b, 0n)),
        1n+String.ends_with.len(t, 0n), String.ends_with.len(t, 1n),
        Equal.sym(Nat, String.ends_with.len(t, 1n), 1n+String.ends_with.len(t, 0n), ends_len_succ(t, 0n)))
      Equal.trans(Nat, String.ends_with.len(t ++ b, 1n), 1n+String.ends_with.len(t ++ b, 0n),
        Nat.add(String.ends_with.len(t, 1n), String.ends_with.len(b, 0n)),
        e1,
        Equal.trans(Nat, 1n+String.ends_with.len(t ++ b, 0n),
          1n+Nat.add(String.ends_with.len(t, 0n), String.ends_with.len(b, 0n)),
          Nat.add(String.ends_with.len(t, 1n), String.ends_with.len(b, 0n)),
          e2, e3))

# Nat.add pulls Succ out of its right argument.
def nat_add_succ_r(a: Nat, +b: Nat) -> {Nat.add(a, 1n+b) == 1n+Nat.add(a, b) : Nat}:
  match a:
    case 0n:
      {==}
    case Succ{+ap}:
      Equal.cong(Nat, Nat, x => 1n+x, Nat.add(ap, 1n+b), 1n+Nat.add(ap, b), nat_add_succ_r(ap, b))

# Nat.add right identity.
def nat_add_zero_r(a: Nat) -> {Nat.add(a, 0n) == a : Nat}:
  match a:
    case 0n:
      {==}
    case Succ{+ap}:
      Equal.cong(Nat, Nat, x => 1n+x, Nat.add(ap, 0n), ap, nat_add_zero_r(ap))

# x - 0 == x.
def nat_sub_zero(x: Nat) -> {Nat.sub(x, 0n) == x : Nat}:
  match x:
    case 0n:
      {==}
    case Succ{_xp}:
      {==}

# (x + y) - y == x.
def nat_sub_add_cancel(+x: Nat, y: Nat) -> {Nat.sub(Nat.add(x, y), y) == x : Nat}:
  match y:
    case 0n:
      e = nat_add_zero_r(x)
      %Equal.sym(Nat, Nat.add(x, 0n), x, e) : {Nat.sub(_, 0n) == x : Nat}
      nat_sub_zero(x)
    case Succ{+yp}:
      e = nat_add_succ_r(x, yp)
      %Equal.sym(Nat, Nat.add(x, 1n+yp), 1n+Nat.add(x, yp), e) : {Nat.sub(_, 1n+yp) == x : Nat}
      nat_sub_add_cancel(x, yp)

# Dropping 0 chars returns the string unchanged.
def str_drop_zero(b: String) -> {String.drop(b, 0n) == b : String}:
  match b:
    case SNil{}:
      {==}
    case SCon{_h, _t}:
      {==}

# Dropping len(a) chars from a ++ b yields b.
def str_drop_len(a: String, +b: String) -> {String.drop(a ++ b, String.ends_with.len(a, 0n)) == b : String}:
  match a:
    case SNil{}:
      str_drop_zero(b)
    case SCon{+h, +t}:
      e = ends_len_succ(t, 0n)
      %Equal.sym(Nat, String.ends_with.len(t, 1n), 1n+String.ends_with.len(t, 0n), e) :
        {String.drop(SCon{h, t ++ b}, _) == b : String}
      str_drop_len(t, b)

# Any string a ++ SCon{c, t} ends with SCon{c, t}.
def str_ends_with_app(
  +a: String,
  +c: Char,
  +t: String
) -> {String.ends_with(a ++ SCon{c, t}, SCon{c, t}) == True{} : Bool}:
  +suf = {SCon{c, t} : String}
  e1 = Equal.trans(Nat,
    Nat.sub(String.ends_with.len(a ++ suf, 0n), String.ends_with.len(suf, 0n)),
    Nat.sub(Nat.add(String.ends_with.len(a, 0n), String.ends_with.len(suf, 0n)),
      String.ends_with.len(suf, 0n)),
    String.ends_with.len(a, 0n),
    Equal.cong(Nat, Nat, x => Nat.sub(x, String.ends_with.len(suf, 0n)),
      String.ends_with.len(a ++ suf, 0n),
      Nat.add(String.ends_with.len(a, 0n), String.ends_with.len(suf, 0n)),
      ends_len_app(a, suf)),
    nat_sub_add_cancel(String.ends_with.len(a, 0n), String.ends_with.len(suf, 0n)))
  e2 = Equal.trans(String,
    String.drop(a ++ suf, Nat.sub(String.ends_with.len(a ++ suf, 0n), String.ends_with.len(suf, 0n))),
    String.drop(a ++ suf, String.ends_with.len(a, 0n)),
    suf,
    Equal.cong(Nat, String, n => String.drop(a ++ suf, n),
      Nat.sub(String.ends_with.len(a ++ suf, 0n), String.ends_with.len(suf, 0n)),
      String.ends_with.len(a, 0n), e1),
    str_drop_len(a, suf))
  Equal.trans(Bool,
    String.eq(String.drop(a ++ suf, Nat.sub(String.ends_with.len(a ++ suf, 0n),
      String.ends_with.len(suf, 0n))), suf),
    String.eq(suf, suf),
    True{},
    Equal.cong(String, Bool, s => String.eq(s, suf),
      String.drop(a ++ suf, Nat.sub(String.ends_with.len(a ++ suf, 0n),
        String.ends_with.len(suf, 0n))),
      suf, e2),
    M1.unsafe.srefl(suf))

# Bool.or(a, True{}) == True{}.
def bool_or_true_r(a: Bool) -> {Bool.or(a, True{}) == True{} : Bool}:
  match a:
    case True{}:
      {==}
    case False{}:
      {==}

# Proof of Laws.proof_file_suffix.
def Laws.proof_file_suffix(dir):
  +p = dir ++ "/PROOF.bend"
  e = str_ends_with_app(dir, '/', "PROOF.bend")
  Equal.trans(Bool,
    Bool.or(String.eq(p, "PROOF.bend"), String.ends_with(p, "/PROOF.bend")),
    Bool.or(String.eq(p, "PROOF.bend"), True{}),
    True{},
    Equal.cong(Bool, Bool, b => Bool.or(String.eq(p, "PROOF.bend"), b),
      String.ends_with(p, "/PROOF.bend"), True{}, e),
    bool_or_true_r(String.eq(p, "PROOF.bend")))

# Proof of Laws.config_file_suffix.
def Laws.config_file_suffix(dir):
  +p = dir ++ "/bolt.bend"
  e = str_ends_with_app(dir, '/', "bolt.bend")
  Equal.trans(Bool,
    Bool.or(String.eq(p, "bolt.bend"), String.ends_with(p, "/bolt.bend")),
    Bool.or(String.eq(p, "bolt.bend"), True{}),
    True{},
    Equal.cong(Bool, Bool, b => Bool.or(String.eq(p, "bolt.bend"), b),
      String.ends_with(p, "/bolt.bend"), True{}, e),
    bool_or_true_r(String.eq(p, "bolt.bend")))

# Proof of Laws.outline_law_detected.
def Laws.outline_law_detected(_name, _line, _sig, _doc, _path, _rest):
  {==}

# Proof of Laws.law_decl_uses_outline.
def Laws.law_decl_uses_outline(_text):
  {==}

# Proof of Laws.select_prefers_proof_entrypoints.
def Laws.select_prefers_proof_entrypoints(_law_files):
  {==}

# Proof of Laws.select_falls_back_to_laws.
def Laws.select_falls_back_to_laws(_p):
  {==}

# Proof of Laws.build_jobs_default_profile.
def Laws.build_jobs_default_profile(_p, _cwd):
  {==}

# Proof of Laws.encode_single_job.
def Laws.encode_single_job(_p, _c, _l):
  {==}

# Proof of Laws.decode_single_result.
def Laws.decode_single_result(_p, _c, _l, _raw):
  {==}

# Proof of Laws.decode_empty_jobs.
def Laws.decode_empty_jobs(_raw):
  {==}

# Helper: take_wave.cons commutes with pair_fst/pair_snd append.
law take_wave_cons_eq:
  for +h: String
  for pair: List<&2, String> & List<&2, String>
  for +t: List<&2, String>
  for ih: {List.append(&2, String, Laws.pair_fst(pair), Laws.pair_snd(pair)) == t : List<&2, String>}
  {List.append(&2, String, Laws.pair_fst(Prove.take_wave.cons(h, pair)),
    Laws.pair_snd(Prove.take_wave.cons(h, pair))) == h <> t : List<&2, String>}

def take_wave_cons_eq(h, pair, t, ih):
  (wave, rest) = pair
  Equal.cong(List<&2, String>, List<&2, String>, xs => h <> xs,
    List.append(&2, String, wave, rest), t, ih)

# Proof of Laws.take_wave_preserves_order.
def Laws.take_wave_preserves_order(n, pending):
  match n pending:
    case 0n _:
      {==}
    case Succ{_p} Nil{}:
      {==}
    case Succ{+p} Con{+h, +t}:
      take_wave_cons_eq(h, Prove.take_wave.go(p, t), t, Laws.take_wave_preserves_order(p, t))

# Helper: take_wave.go on an empty queue always yields ([], []).
def take_wave_go_nil(n: Nat) -> {Prove.take_wave.go(n, []) == ([], []) : List<&2, String> & List<&2, String>}:
  match n:
    case 0n:
      {==}
    case Succ{_p}:
      {==}

# Proof of Laws.take_wave_empty.
def Laws.take_wave_empty(lanes):
  take_wave_go_nil(Nat.max(1n, Budget.to_count(lanes)))

# Proof of Laws.partition_verified_passes.
def Laws.partition_verified_passes(_p, _suffix):
  {==}

# Proof of Laws.partition_signal_is_oom.
def Laws.partition_signal_is_oom(_p, _output):
  {==}

# Proof of Laws.decide_triggers_backoff.
def Laws.decide_triggers_backoff(lanes, h, passed, f, fs, failed, rest):
  e = Equal.sym(Bool, Budget.can_backoff_u32(lanes), True{}, h)
  %e : {Prove.decide.at(_, lanes, passed, f <> fs, failed, rest)
    == Prove.Backoff{passed, failed, Budget.backoff_u32(lanes),
      Prove.failure_paths(f <> fs),
      List.append(&2, String, Prove.failure_paths(f <> fs), rest)} : Prove.StepDecision}
  {==}

# Proof of Laws.decide_at_one_lane_finalizes.
def Laws.decide_at_one_lane_finalizes(_passed, _oomed, _failed, _rest):
  {==}

# Proof of Laws.render_empty_fails.
def Laws.render_empty_fails(_avail, _cpus, _il, _ih, _fl, _fh, _bs):
  {==}

# Proof of Laws.render_failure_fails.
def Laws.render_failure_fails(_avail, _cpus, _il, _ih, _fl, _fh, _passed, _f, _fs, _bs):
  {==}

# Proof of Laws.render_verified_succeeds.
def Laws.render_verified_succeeds(_avail, _cpus, _il, _ih, _fl, _fh, _p, _ps, _bs):
  {==}
