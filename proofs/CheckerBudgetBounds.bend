# Proofs of the checker budget bounds, non-oversubscription, monotonicity,
# backoff termination, probe parsing, and OOM classification laws.
import Base
import ../src/lsp/checker/budget.bend as Budget
import ../src/lsp/checker/service.bend as Service
import ../laws/CheckerBudgetBounds.bend as Laws
import ./lemmas/BoolEmptiness.bend as M1

# Reflexivity of Nat.is_le.
def nat_le_refl(a: Nat) -> {Nat.is_le(a, a) == True{} : Bool}:
  match a:
    case 0n:
      {==}
    case 1n+p:
      nat_le_refl(p)

# A natural is <= its successor.
def nat_le_step_r(a: Nat) -> {Nat.is_le(a, 1n+a) == True{} : Bool}:
  match a:
    case 0n:
      {==}
    case 1n+ap:
      nat_le_step_r(ap)

# Zero is <= every natural number.
def nat_zero_le(a: Nat) -> {Nat.is_le(0n, a) == True{} : Bool}:
  match a:
    case 0n:
      {==}
    case 1n+_ap:
      {==}

# Transitivity of Nat.is_le.
def nat_le_trans(
  a: Nat,
  b: Nat,
  c: Nat,
  hab: {Nat.is_le(a, b) == True{} : Bool},
  hbc: {Nat.is_le(b, c) == True{} : Bool}
) -> {Nat.is_le(a, c) == True{} : Bool}:
  match a b c:
    case 0n _ 0n:
      {==}
    case 0n _ 1n+_cp:
      {==}
    case 1n+ap 0n _:
      Empty.absurd({Nat.is_le(1n+ap, c) == True{} : Bool}, M1.false_true(hab))
    case 1n+ap 1n+_bp 0n:
      Empty.absurd({Nat.is_le(1n+ap, 0n) == True{} : Bool}, M1.false_true(hbc))
    case 1n+ap 1n+bp 1n+cp:
      nat_le_trans(ap, bp, cp, hab, hbc)

# Convert Nat.is_ge(a, b) to Nat.is_le(b, a).
def nat_ge_to_le(a: Nat, b: Nat, h: {Nat.is_ge(a, b) == True{} : Bool}) -> {Nat.is_le(b, a) == True{} : Bool}:
  match a b:
    case 0n 0n:
      {==}
    case 0n 1n+bp:
      Empty.absurd({Nat.is_le(1n+bp, 0n) == True{} : Bool}, M1.false_true(h))
    case 1n+_ap 0n:
      {==}
    case 1n+ap 1n+bp:
      nat_ge_to_le(ap, bp, h)

# Convert Nat.is_le(a, b) to Nat.is_ge(b, a).
def nat_le_to_ge(a: Nat, b: Nat, h: {Nat.is_le(a, b) == True{} : Bool}) -> {Nat.is_ge(b, a) == True{} : Bool}:
  match a b:
    case 0n 0n:
      {==}
    case 0n 1n+_bp:
      {==}
    case 1n+ap 0n:
      Empty.absurd({Nat.is_ge(0n, 1n+ap) == True{} : Bool}, M1.false_true(h))
    case 1n+ap 1n+bp:
      nat_le_to_ge(ap, bp, h)

# Convert Nat.is_lt(a, b) to Nat.is_le(1n+a, b).
def nat_lt_to_le(a: Nat, b: Nat, h: {Nat.is_lt(a, b) == True{} : Bool}) -> {Nat.is_le(1n+a, b) == True{} : Bool}:
  match a b:
    case 0n 0n:
      Empty.absurd({Nat.is_le(1n, 0n) == True{} : Bool}, M1.false_true(h))
    case 0n 1n+bp:
      nat_zero_le(bp)
    case 1n+ap 0n:
      Empty.absurd({Nat.is_le(2n+ap, 0n) == True{} : Bool}, M1.false_true(h))
    case 1n+ap 1n+bp:
      nat_lt_to_le(ap, bp, h)

# Convert Nat.is_le(1n+a, b) to Nat.is_lt(a, b).
def nat_le_to_lt(a: Nat, b: Nat, h: {Nat.is_le(1n+a, b) == True{} : Bool}) -> {Nat.is_lt(a, b) == True{} : Bool}:
  match a b:
    case 0n 0n:
      Empty.absurd({Nat.is_lt(0n, 0n) == True{} : Bool}, M1.false_true(h))
    case 0n 1n+_bp:
      {==}
    case 1n+ap 0n:
      Empty.absurd({Nat.is_lt(1n+ap, 0n) == True{} : Bool}, M1.false_true(h))
    case 1n+ap 1n+bp:
      nat_le_to_lt(ap, bp, h)

# Dichotomy: if not (a <= b), then 1 + b <= a.
def nat_le_or_gt(
  a: Nat,
  b: Nat,
  h: {Nat.is_le(a, b) == False{} : Bool}
) -> {Nat.is_le(1n+b, a) == True{} : Bool}:
  match a b:
    case 0n 0n:
      Empty.absurd({Nat.is_le(1n, 0n) == True{} : Bool}, M1.true_false(h))
    case 0n 1n+bp:
      Empty.absurd({Nat.is_le(2n+bp, 0n) == True{} : Bool}, M1.true_false(h))
    case 1n+ap 0n:
      nat_zero_le(ap)
    case 1n+ap 1n+bp:
      nat_le_or_gt(ap, bp, h)

# Antisymmetry of Nat.is_le.
def nat_le_antisym(
  a: Nat,
  b: Nat,
  hab: {Nat.is_le(a, b) == True{} : Bool},
  hba: {Nat.is_le(b, a) == True{} : Bool}
) -> {a == b : Nat}:
  match a b:
    case 0n 0n:
      {==}
    case 0n 1n+bp:
      Empty.absurd({0n == 1n+bp : Nat}, M1.false_true(hba))
    case 1n+ap 0n:
      Empty.absurd({1n+ap == 0n : Nat}, M1.false_true(hab))
    case Succ{+ap} Succ{+bp}:
      Equal.cong(Nat, Nat, x => 1n+x, ap, bp, nat_le_antisym(ap, bp, hab, hba))

# No natural number satisfies 1 + a <= a.
def nat_not_succ_le(a: Nat, h: {Nat.is_le(1n+a, a) == True{} : Bool}) -> Empty:
  match a:
    case 0n:
      M1.false_true(h)
    case 1n+ap:
      nat_not_succ_le(ap, h)

# Branch on Nat.is_le(a, b) to prove a <= b by contradiction.
def nat_le_by_contra.arm(
  +a: Nat,
  +b: Nat,
  val: Bool,
  ev: {Nat.is_le(a, b) == val : Bool},
  contra: {Nat.is_le(1n+b, a) == True{} : Bool} -> Empty
) -> {Nat.is_le(a, b) == True{} : Bool}:
  match val:
    case True{}:
      ev
    case False{}:
      Empty.absurd({Nat.is_le(a, b) == True{} : Bool}, contra(nat_le_or_gt(a, b, ev)))

# Prove a <= b by deriving Empty from 1 + b <= a.
def nat_le_by_contra(
  +a: Nat,
  +b: Nat,
  contra: {Nat.is_le(1n+b, a) == True{} : Bool} -> Empty
) -> {Nat.is_le(a, b) == True{} : Bool}:
  nat_le_by_contra.arm(a, b, Nat.is_le(a, b), {==}, contra)

# Nat.min is <= its left argument.
def nat_min_le_l(a: Nat, b: Nat) -> {Nat.is_le(Nat.min(a, b), a) == True{} : Bool}:
  match a b:
    case 0n _:
      {==}
    case 1n+_ap 0n:
      {==}
    case 1n+ap 1n+bp:
      nat_min_le_l(ap, bp)

# Nat.min is <= its right argument.
def nat_min_le_r(a: Nat, b: Nat) -> {Nat.is_le(Nat.min(a, b), b) == True{} : Bool}:
  match a b:
    case 0n 0n:
      {==}
    case 0n 1n+_bp:
      {==}
    case 1n+_ap 0n:
      {==}
    case 1n+ap 1n+bp:
      nat_min_le_r(ap, bp)

# a <= min(b, c) whenever a <= b and a <= c.
def nat_min_ge(
  a: Nat,
  b: Nat,
  c: Nat,
  hab: {Nat.is_le(a, b) == True{} : Bool},
  hac: {Nat.is_le(a, c) == True{} : Bool}
) -> {Nat.is_le(a, Nat.min(b, c)) == True{} : Bool}:
  match a b c:
    case 0n _ _:
      nat_zero_le(Nat.min(b, c))
    case 1n+ap 0n _:
      Empty.absurd({Nat.is_le(1n+ap, 0n) == True{} : Bool}, M1.false_true(hab))
    case 1n+ap 1n+_bp 0n:
      Empty.absurd({Nat.is_le(1n+ap, 0n) == True{} : Bool}, M1.false_true(hac))
    case 1n+ap 1n+bp 1n+cp:
      nat_min_ge(ap, bp, cp, hab, hac)

# Nat.max(a, b) <= c whenever a <= c and b <= c.
def nat_max_le(
  a: Nat,
  b: Nat,
  c: Nat,
  ha: {Nat.is_le(a, c) == True{} : Bool},
  hb: {Nat.is_le(b, c) == True{} : Bool}
) -> {Nat.is_le(Nat.max(a, b), c) == True{} : Bool}:
  match a b c:
    case 0n _ _:
      hb
    case 1n+_ap 0n _:
      ha
    case 1n+ap 1n+bp 0n:
      Empty.absurd({Nat.is_le(1n+Nat.max(ap, bp), 0n) == True{} : Bool}, M1.false_true(ha))
    case 1n+ap 1n+bp 1n+cp:
      nat_max_le(ap, bp, cp, ha, hb)

# Nat.max is monotone in its second argument.
def nat_max_mono_r(
  c: Nat,
  a: Nat,
  b: Nat,
  hab: {Nat.is_le(a, b) == True{} : Bool}
) -> {Nat.is_le(Nat.max(c, a), Nat.max(c, b)) == True{} : Bool}:
  match c a b:
    case 0n _ _:
      hab
    case Succ{cp} 0n 0n:
      nat_le_refl(cp)
    case Succ{+cp} 0n Succ{+bp}:
      nat_ge_to_le(Nat.max(cp, bp), cp, Nat.max_ge_l(cp, bp))
    case Succ{cp} Succ{ap} 0n:
      Empty.absurd({Nat.is_le(1n+Nat.max(cp, ap), 1n+cp) == True{} : Bool}, M1.false_true(hab))
    case Succ{cp} Succ{ap} Succ{bp}:
      nat_max_mono_r(cp, ap, bp, hab)

# Nat.min is monotone in its first argument.
def nat_min_mono_l(
  a: Nat,
  b: Nat,
  c: Nat,
  hab: {Nat.is_le(a, b) == True{} : Bool}
) -> {Nat.is_le(Nat.min(a, c), Nat.min(b, c)) == True{} : Bool}:
  match a b c:
    case 0n _ 0n:
      {==}
    case 0n 0n 1n+_cp:
      {==}
    case 0n 1n+_bp 1n+_cp:
      {==}
    case 1n+ap 0n _:
      Empty.absurd({Nat.is_le(Nat.min(1n+ap, c), 0n) == True{} : Bool}, M1.false_true(hab))
    case 1n+_ap 1n+_bp 0n:
      {==}
    case 1n+ap 1n+bp 1n+cp:
      nat_min_mono_l(ap, bp, cp, hab)

# Nat.add right identity.
def nat_add_zero(a: Nat) -> {Nat.add(a, 0n) == a : Nat}:
  match a:
    case 0n:
      {==}
    case Succ{+ap}:
      Equal.cong(Nat, Nat, x => 1n+x, Nat.add(ap, 0n), ap, nat_add_zero(ap))

# Nat.add pulls Succ out of its right argument.
def nat_add_succ(a: Nat, +b: Nat) -> {Nat.add(a, 1n+b) == 1n+Nat.add(a, b) : Nat}:
  match a:
    case 0n:
      {==}
    case Succ{+ap}:
      Equal.cong(Nat, Nat, x => 1n+x, Nat.add(ap, 1n+b), 1n+Nat.add(ap, b), nat_add_succ(ap, b))

# Nat.add associativity.
def nat_add_assoc(a: Nat, +b: Nat, +c: Nat) -> {Nat.add(Nat.add(a, b), c) == Nat.add(a, Nat.add(b, c)) : Nat}:
  match a:
    case 0n:
      {==}
    case Succ{+ap}:
      Equal.cong(Nat, Nat, x => 1n+x, Nat.add(Nat.add(ap, b), c), Nat.add(ap, Nat.add(b, c)),
        nat_add_assoc(ap, b, c))

# Nat.add commutativity.
def nat_add_comm(a: Nat, +b: Nat) -> {Nat.add(a, b) == Nat.add(b, a) : Nat}:
  match a:
    case 0n:
      Equal.sym(Nat, Nat.add(b, 0n), b, nat_add_zero(b))
    case Succ{+ap}:
      e1 = Equal.cong(Nat, Nat, x => 1n+x, Nat.add(ap, b), Nat.add(b, ap), nat_add_comm(ap, b))
      e2 = Equal.sym(Nat, Nat.add(b, 1n+ap), 1n+Nat.add(b, ap), nat_add_succ(b, ap))
      Equal.trans(Nat, 1n+Nat.add(ap, b), 1n+Nat.add(b, ap), Nat.add(b, 1n+ap), e1, e2)

# Nat.add monotonicity on both arguments.
def nat_add_le(
  a: Nat,
  b: Nat,
  +c: Nat,
  +d: Nat,
  hab: {Nat.is_le(a, b) == True{} : Bool},
  hcd: {Nat.is_le(c, d) == True{} : Bool}
) -> {Nat.is_le(Nat.add(a, c), Nat.add(b, d)) == True{} : Bool}:
  match a b:
    case 0n 0n:
      hcd
    case 0n Succ{+bp}:
      nat_le_trans(c, d, 1n+Nat.add(bp, d), hcd,
        nat_le_trans(d, Nat.add(bp, d), 1n+Nat.add(bp, d),
          nat_add_le(0n, bp, d, d, nat_zero_le(bp), nat_le_refl(d)),
          nat_le_step_r(Nat.add(bp, d))))
    case Succ{ap} 0n:
      Empty.absurd({Nat.is_le(1n+Nat.add(ap, c), d) == True{} : Bool}, M1.false_true(hab))
    case Succ{ap} Succ{bp}:
      nat_add_le(ap, bp, c, d, hab, hcd)

# a <= a + b.
def nat_le_add_r(a: Nat, b: Nat) -> {Nat.is_le(a, Nat.add(a, b)) == True{} : Bool}:
  match a:
    case 0n:
      nat_zero_le(b)
    case 1n+ap:
      nat_le_add_r(ap, b)

# b <= a + b.
def nat_le_add_l(+a: Nat, +b: Nat) -> {Nat.is_le(b, Nat.add(a, b)) == True{} : Bool}:
  %nat_add_comm(b, a) : {Nat.is_le(b, _) == True{} : Bool}
  nat_le_add_r(b, a)

# Nat.mul monotonicity in its second argument.
def nat_mul_le_r(
  k: Nat,
  +a: Nat,
  +b: Nat,
  +hab: {Nat.is_le(a, b) == True{} : Bool}
) -> {Nat.is_le(Nat.mul(k, a), Nat.mul(k, b)) == True{} : Bool}:
  match k:
    case 0n:
      {==}
    case Succ{+kp}:
      nat_add_le(a, b, Nat.mul(kp, a), Nat.mul(kp, b), hab, nat_mul_le_r(kp, a, b, hab))

# Nat.mul monotonicity in its first argument.
def nat_mul_le_l(
  a: Nat,
  b: Nat,
  +k: Nat,
  hab: {Nat.is_le(a, b) == True{} : Bool}
) -> {Nat.is_le(Nat.mul(a, k), Nat.mul(b, k)) == True{} : Bool}:
  match a b:
    case 0n _:
      nat_zero_le(Nat.mul(b, k))
    case Succ{ap} 0n:
      Empty.absurd({Nat.is_le(Nat.add(k, Nat.mul(ap, k)), 0n) == True{} : Bool}, M1.false_true(hab))
    case Succ{+ap} Succ{+bp}:
      nat_add_le(k, k, Nat.mul(ap, k), Nat.mul(bp, k), nat_le_refl(k), nat_mul_le_l(ap, bp, k, hab))

# Nat.mul right zero.
def nat_mul_zero(a: Nat) -> {Nat.mul(a, 0n) == 0n : Nat}:
  match a:
    case 0n:
      {==}
    case 1n+ap:
      nat_mul_zero(ap)

# Nat.mul right one.
def nat_mul_one(a: Nat) -> {Nat.mul(a, 1n) == a : Nat}:
  match a:
    case 0n:
      {==}
    case Succ{+ap}:
      Equal.cong(Nat, Nat, x => 1n+x, Nat.mul(ap, 1n), ap, nat_mul_one(ap))

# Nat.mul right successor.
def nat_mul_succ(a: Nat, +b: Nat) -> {Nat.mul(a, 1n+b) == Nat.add(a, Nat.mul(a, b)) : Nat}:
  match a:
    case 0n:
      {==}
    case Succ{+ap}:
      ih = nat_mul_succ(ap, b)
      e1 = Equal.cong(Nat, Nat, x => 1n+Nat.add(b, x), Nat.mul(ap, 1n+b), Nat.add(ap, Nat.mul(ap, b)), ih)
      e2 = Equal.cong(Nat, Nat, x => 1n+x, Nat.add(b, Nat.add(ap, Nat.mul(ap, b))),
        Nat.add(Nat.add(b, ap), Nat.mul(ap, b)),
        Equal.sym(Nat, Nat.add(Nat.add(b, ap), Nat.mul(ap, b)), Nat.add(b, Nat.add(ap, Nat.mul(ap, b))),
          nat_add_assoc(b, ap, Nat.mul(ap, b))))
      e3 = Equal.cong(Nat, Nat, x => 1n+Nat.add(x, Nat.mul(ap, b)), Nat.add(b, ap), Nat.add(ap, b),
        nat_add_comm(b, ap))
      e4 = Equal.cong(Nat, Nat, x => 1n+x, Nat.add(Nat.add(ap, b), Nat.mul(ap, b)),
        Nat.add(ap, Nat.add(b, Nat.mul(ap, b))), nat_add_assoc(ap, b, Nat.mul(ap, b)))
      Equal.trans(Nat, 1n+Nat.add(b, Nat.mul(ap, 1n+b)), 1n+Nat.add(b, Nat.add(ap, Nat.mul(ap, b))),
        1n+Nat.add(ap, Nat.add(b, Nat.mul(ap, b))), e1,
        Equal.trans(Nat, 1n+Nat.add(b, Nat.add(ap, Nat.mul(ap, b))),
          1n+Nat.add(Nat.add(b, ap), Nat.mul(ap, b)),
          1n+Nat.add(ap, Nat.add(b, Nat.mul(ap, b))), e2,
          Equal.trans(Nat, 1n+Nat.add(Nat.add(b, ap), Nat.mul(ap, b)),
            1n+Nat.add(Nat.add(ap, b), Nat.mul(ap, b)),
            1n+Nat.add(ap, Nat.add(b, Nat.mul(ap, b))), e3, e4)))

# Nat.mul commutativity.
def nat_mul_comm(+a: Nat, +b: Nat) -> {Nat.mul(a, b) == Nat.mul(b, a) : Nat}:
  match a:
    case 0n:
      Equal.sym(Nat, Nat.mul(b, 0n), 0n, nat_mul_zero(b))
    case Succ{+ap}:
      e1 = Equal.cong(Nat, Nat, x => Nat.add(b, x), Nat.mul(ap, b), Nat.mul(b, ap), nat_mul_comm(ap, b))
      e2 = Equal.sym(Nat, Nat.mul(b, 1n+ap), Nat.add(b, Nat.mul(b, ap)), nat_mul_succ(b, ap))
      Equal.trans(Nat, Nat.add(b, Nat.mul(ap, b)), Nat.add(b, Nat.mul(b, ap)), Nat.mul(b, 1n+ap), e1, e2)

# Remainder extracted from Nat.divmod.
def rem_of(qr: Nat & Nat) -> Nat:
  (_q, r) = qr
  r

# Quotient extracted from Nat.divmod.
def q_of(qr: Nat & Nat) -> Nat:
  (q, _r) = qr
  q

# Fundamental invariant of Nat.divmod.go: q * (1 + m + r) + rem == n + d * (1 + m + r) + r.
law divmod_go_eq:
  for n: Nat
  for +m: Nat
  for +d: Nat
  for +r: Nat
  {Nat.add(Nat.mul(q_of(Nat.divmod.go(n, m, d, r)), 1n+Nat.add(m, r)),
    rem_of(Nat.divmod.go(n, m, d, r)))
    == Nat.add(n, Nat.add(Nat.mul(d, 1n+Nat.add(m, r)), r)) : Nat}

def divmod_go_eq(n, m, d, r):
  match n:
    case 0n:
      {==}
    case Succ{+np}:
      match m:
        case 0n:
          +b = {1n+r : Nat}
          ih = divmod_go_eq(np, r, 1n+d, 0n)
          +eb = Equal.cong(Nat, Nat, x => 1n+x, Nat.add(r, 0n), r, nat_add_zero(r))
          lhs_eq = Equal.cong(Nat, Nat, bb => Nat.add(Nat.mul(q_of(Nat.divmod.go(np, r, 1n+d, 0n)), bb),
            rem_of(Nat.divmod.go(np, r, 1n+d, 0n))), 1n+Nat.add(r, 0n), b, eb)
          rhs_eq = Equal.cong(Nat, Nat, bb => Nat.add(np, Nat.add(Nat.mul(1n+d, bb), 0n)),
            1n+Nat.add(r, 0n), b, eb)
          step0 = Equal.trans(Nat,
            Nat.add(Nat.mul(q_of(Nat.divmod.go(np, r, 1n+d, 0n)), b), rem_of(Nat.divmod.go(np, r, 1n+d, 0n))),
            Nat.add(Nat.mul(q_of(Nat.divmod.go(np, r, 1n+d, 0n)), 1n+Nat.add(r, 0n)),
              rem_of(Nat.divmod.go(np, r, 1n+d, 0n))),
            Nat.add(np, Nat.add(Nat.mul(1n+d, b), 0n)),
            Equal.sym(Nat,
              Nat.add(Nat.mul(q_of(Nat.divmod.go(np, r, 1n+d, 0n)), 1n+Nat.add(r, 0n)),
                rem_of(Nat.divmod.go(np, r, 1n+d, 0n))),
              Nat.add(Nat.mul(q_of(Nat.divmod.go(np, r, 1n+d, 0n)), b), rem_of(Nat.divmod.go(np, r, 1n+d, 0n))),
              lhs_eq),
            Equal.trans(Nat,
              Nat.add(Nat.mul(q_of(Nat.divmod.go(np, r, 1n+d, 0n)), 1n+Nat.add(r, 0n)),
                rem_of(Nat.divmod.go(np, r, 1n+d, 0n))),
              Nat.add(np, Nat.add(Nat.mul(1n+d, 1n+Nat.add(r, 0n)), 0n)),
              Nat.add(np, Nat.add(Nat.mul(1n+d, b), 0n)),
              ih, rhs_eq))
          e_z = Equal.cong(Nat, Nat, x => Nat.add(np, x), Nat.add(Nat.mul(1n+d, b), 0n), Nat.mul(1n+d, b),
            nat_add_zero(Nat.mul(1n+d, b)))
          e_c = Equal.cong(Nat, Nat, x => Nat.add(np, x), Nat.add(b, Nat.mul(d, b)),
            Nat.add(Nat.mul(d, b), b), nat_add_comm(b, Nat.mul(d, b)))
          e_s = Equal.cong(Nat, Nat, x => Nat.add(np, x), Nat.add(Nat.mul(d, b), 1n+r),
            1n+Nat.add(Nat.mul(d, b), r), nat_add_succ(Nat.mul(d, b), r))
          e_top = nat_add_succ(np, Nat.add(Nat.mul(d, b), r))
          Equal.trans(Nat,
            Nat.add(Nat.mul(q_of(Nat.divmod.go(np, r, 1n+d, 0n)), b), rem_of(Nat.divmod.go(np, r, 1n+d, 0n))),
            Nat.add(np, Nat.add(Nat.mul(1n+d, b), 0n)),
            1n+Nat.add(np, Nat.add(Nat.mul(d, b), r)),
            step0,
            Equal.trans(Nat, Nat.add(np, Nat.add(Nat.mul(1n+d, b), 0n)), Nat.add(np, Nat.add(b, Nat.mul(d, b))),
              1n+Nat.add(np, Nat.add(Nat.mul(d, b), r)), e_z,
              Equal.trans(Nat, Nat.add(np, Nat.add(b, Nat.mul(d, b))),
                Nat.add(np, Nat.add(Nat.mul(d, b), b)),
                1n+Nat.add(np, Nat.add(Nat.mul(d, b), r)), e_c,
                Equal.trans(Nat, Nat.add(np, Nat.add(Nat.mul(d, b), b)),
                  Nat.add(np, 1n+Nat.add(Nat.mul(d, b), r)),
                  1n+Nat.add(np, Nat.add(Nat.mul(d, b), r)), e_s, e_top))))
        case Succ{+mp}:
          +b = {2n+Nat.add(mp, r) : Nat}
          ih = divmod_go_eq(np, mp, d, 1n+r)
          +eb = Equal.cong(Nat, Nat, x => 1n+x, Nat.add(mp, 1n+r), 1n+Nat.add(mp, r), nat_add_succ(mp, r))
          lhs_eq = Equal.cong(Nat, Nat, bb => Nat.add(Nat.mul(q_of(Nat.divmod.go(np, mp, d, 1n+r)), bb),
            rem_of(Nat.divmod.go(np, mp, d, 1n+r))), 1n+Nat.add(mp, 1n+r), b, eb)
          rhs_eq = Equal.cong(Nat, Nat, bb => Nat.add(np, Nat.add(Nat.mul(d, bb), 1n+r)),
            1n+Nat.add(mp, 1n+r), b, eb)
          step0 = Equal.trans(Nat,
            Nat.add(Nat.mul(q_of(Nat.divmod.go(np, mp, d, 1n+r)), b), rem_of(Nat.divmod.go(np, mp, d, 1n+r))),
            Nat.add(Nat.mul(q_of(Nat.divmod.go(np, mp, d, 1n+r)), 1n+Nat.add(mp, 1n+r)),
              rem_of(Nat.divmod.go(np, mp, d, 1n+r))),
            Nat.add(np, Nat.add(Nat.mul(d, b), 1n+r)),
            Equal.sym(Nat,
              Nat.add(Nat.mul(q_of(Nat.divmod.go(np, mp, d, 1n+r)), 1n+Nat.add(mp, 1n+r)),
                rem_of(Nat.divmod.go(np, mp, d, 1n+r))),
              Nat.add(Nat.mul(q_of(Nat.divmod.go(np, mp, d, 1n+r)), b), rem_of(Nat.divmod.go(np, mp, d, 1n+r))),
              lhs_eq),
            Equal.trans(Nat,
              Nat.add(Nat.mul(q_of(Nat.divmod.go(np, mp, d, 1n+r)), 1n+Nat.add(mp, 1n+r)),
                rem_of(Nat.divmod.go(np, mp, d, 1n+r))),
              Nat.add(np, Nat.add(Nat.mul(d, 1n+Nat.add(mp, 1n+r)), 1n+r)),
              Nat.add(np, Nat.add(Nat.mul(d, b), 1n+r)),
              ih, rhs_eq))
          e_s = Equal.cong(Nat, Nat, x => Nat.add(np, x), Nat.add(Nat.mul(d, b), 1n+r),
            1n+Nat.add(Nat.mul(d, b), r), nat_add_succ(Nat.mul(d, b), r))
          e_top = nat_add_succ(np, Nat.add(Nat.mul(d, b), r))
          Equal.trans(Nat,
            Nat.add(Nat.mul(q_of(Nat.divmod.go(np, mp, d, 1n+r)), b), rem_of(Nat.divmod.go(np, mp, d, 1n+r))),
            Nat.add(np, Nat.add(Nat.mul(d, b), 1n+r)),
            1n+Nat.add(np, Nat.add(Nat.mul(d, b), r)),
            step0,
            Equal.trans(Nat, Nat.add(np, Nat.add(Nat.mul(d, b), 1n+r)),
              Nat.add(np, 1n+Nat.add(Nat.mul(d, b), r)),
              1n+Nat.add(np, Nat.add(Nat.mul(d, b), r)), e_s, e_top))

# Remainder bound of Nat.divmod.go: rem < 1 + m + r.
def divmod_go_rem_lt(
  n: Nat,
  +m: Nat,
  +d: Nat,
  +r: Nat
) -> {Nat.is_lt(rem_of(Nat.divmod.go(n, m, d, r)), 1n+Nat.add(m, r)) == True{} : Bool}:
  match n:
    case 0n:
      nat_le_to_lt(r, 1n+Nat.add(m, r), nat_le_add_l(m, r))
    case Succ{+np}:
      match m:
        case 0n:
          ih = divmod_go_rem_lt(np, r, 1n+d, 0n)
          +eb = Equal.cong(Nat, Nat, x => 1n+x, Nat.add(r, 0n), r, nat_add_zero(r))
          Equal.trans(Bool,
            Nat.is_lt(rem_of(Nat.divmod.go(np, r, 1n+d, 0n)), 1n+r),
            Nat.is_lt(rem_of(Nat.divmod.go(np, r, 1n+d, 0n)), 1n+Nat.add(r, 0n)),
            True{},
            Equal.sym(Bool,
              Nat.is_lt(rem_of(Nat.divmod.go(np, r, 1n+d, 0n)), 1n+Nat.add(r, 0n)),
              Nat.is_lt(rem_of(Nat.divmod.go(np, r, 1n+d, 0n)), 1n+r),
              Equal.cong(Nat, Bool, bb => Nat.is_lt(rem_of(Nat.divmod.go(np, r, 1n+d, 0n)), bb),
                1n+Nat.add(r, 0n), 1n+r, eb)),
            ih)
        case Succ{+mp}:
          ih = divmod_go_rem_lt(np, mp, d, 1n+r)
          +eb = Equal.cong(Nat, Nat, x => 1n+x, Nat.add(mp, 1n+r), 1n+Nat.add(mp, r), nat_add_succ(mp, r))
          Equal.trans(Bool,
            Nat.is_lt(rem_of(Nat.divmod.go(np, mp, d, 1n+r)), 2n+Nat.add(mp, r)),
            Nat.is_lt(rem_of(Nat.divmod.go(np, mp, d, 1n+r)), 1n+Nat.add(mp, 1n+r)),
            True{},
            Equal.sym(Bool,
              Nat.is_lt(rem_of(Nat.divmod.go(np, mp, d, 1n+r)), 1n+Nat.add(mp, 1n+r)),
              Nat.is_lt(rem_of(Nat.divmod.go(np, mp, d, 1n+r)), 2n+Nat.add(mp, r)),
              Equal.cong(Nat, Bool, bb => Nat.is_lt(rem_of(Nat.divmod.go(np, mp, d, 1n+r)), bb),
                1n+Nat.add(mp, 1n+r), 2n+Nat.add(mp, r), eb)),
            ih)

# q_of and Budget.div.fst agree on every pair.
def q_eq_div_fst(qr: Nat & Nat) -> {q_of(qr) == Budget.div.fst(qr) : Nat}:
  (_q, _r) = qr
  {==}

# Division equation: div(a, 1+bp) * (1+bp) + rem(a, 1+bp) == a.
def div_rem_eq(
  +a: Nat,
  +bp: Nat
) -> {Nat.add(Nat.mul(Budget.div(a, 1n+bp), 1n+bp), rem_of(Nat.divmod(a, 1n+bp))) == a : Nat}:
  e0 = divmod_go_eq(a, bp, 0n, 0n)
  eb = Equal.cong(Nat, Nat, x => 1n+x, Nat.add(bp, 0n), bp, nat_add_zero(bp))
  e_q = Equal.cong(Nat, Nat, q => Nat.add(Nat.mul(q, 1n+bp), rem_of(Nat.divmod.go(a, bp, 0n, 0n))),
    q_of(Nat.divmod.go(a, bp, 0n, 0n)), Budget.div.fst(Nat.divmod.go(a, bp, 0n, 0n)),
    q_eq_div_fst(Nat.divmod.go(a, bp, 0n, 0n)))
  e_b = Equal.cong(Nat, Nat, bb => Nat.add(Nat.mul(q_of(Nat.divmod.go(a, bp, 0n, 0n)), bb),
    rem_of(Nat.divmod.go(a, bp, 0n, 0n))), 1n+Nat.add(bp, 0n), 1n+bp, eb)
  e_r = nat_add_zero(a)
  Equal.trans(Nat,
    Nat.add(Nat.mul(Budget.div.fst(Nat.divmod.go(a, bp, 0n, 0n)), 1n+bp), rem_of(Nat.divmod.go(a, bp, 0n, 0n))),
    Nat.add(Nat.mul(q_of(Nat.divmod.go(a, bp, 0n, 0n)), 1n+bp), rem_of(Nat.divmod.go(a, bp, 0n, 0n))),
    a,
    Equal.sym(Nat,
      Nat.add(Nat.mul(q_of(Nat.divmod.go(a, bp, 0n, 0n)), 1n+bp), rem_of(Nat.divmod.go(a, bp, 0n, 0n))),
      Nat.add(Nat.mul(Budget.div.fst(Nat.divmod.go(a, bp, 0n, 0n)), 1n+bp), rem_of(Nat.divmod.go(a, bp, 0n, 0n))),
      e_q),
    Equal.trans(Nat,
      Nat.add(Nat.mul(q_of(Nat.divmod.go(a, bp, 0n, 0n)), 1n+bp), rem_of(Nat.divmod.go(a, bp, 0n, 0n))),
      Nat.add(Nat.mul(q_of(Nat.divmod.go(a, bp, 0n, 0n)), 1n+Nat.add(bp, 0n)),
        rem_of(Nat.divmod.go(a, bp, 0n, 0n))),
      a,
      Equal.sym(Nat,
        Nat.add(Nat.mul(q_of(Nat.divmod.go(a, bp, 0n, 0n)), 1n+Nat.add(bp, 0n)),
          rem_of(Nat.divmod.go(a, bp, 0n, 0n))),
        Nat.add(Nat.mul(q_of(Nat.divmod.go(a, bp, 0n, 0n)), 1n+bp), rem_of(Nat.divmod.go(a, bp, 0n, 0n))),
        e_b),
      Equal.trans(Nat,
        Nat.add(Nat.mul(q_of(Nat.divmod.go(a, bp, 0n, 0n)), 1n+Nat.add(bp, 0n)),
          rem_of(Nat.divmod.go(a, bp, 0n, 0n))),
        Nat.add(a, 0n),
        a,
        e0, e_r)))

# Remainder is strictly less than the positive divisor.
def div_rem_lt(+a: Nat, +bp: Nat) -> {Nat.is_lt(rem_of(Nat.divmod(a, 1n+bp)), 1n+bp) == True{} : Bool}:
  ih = divmod_go_rem_lt(a, bp, 0n, 0n)
  eb = Equal.cong(Nat, Nat, x => 1n+x, Nat.add(bp, 0n), bp, nat_add_zero(bp))
  Equal.trans(Bool,
    Nat.is_lt(rem_of(Nat.divmod.go(a, bp, 0n, 0n)), 1n+bp),
    Nat.is_lt(rem_of(Nat.divmod.go(a, bp, 0n, 0n)), 1n+Nat.add(bp, 0n)),
    True{},
    Equal.sym(Bool,
      Nat.is_lt(rem_of(Nat.divmod.go(a, bp, 0n, 0n)), 1n+Nat.add(bp, 0n)),
      Nat.is_lt(rem_of(Nat.divmod.go(a, bp, 0n, 0n)), 1n+bp),
      Equal.cong(Nat, Bool, bb => Nat.is_lt(rem_of(Nat.divmod.go(a, bp, 0n, 0n)), bb),
        1n+Nat.add(bp, 0n), 1n+bp, eb)),
    ih)

# div(a, 1+bp) * (1+bp) <= a.
def div_mul_le(+a: Nat, +bp: Nat) -> {Nat.is_le(Nat.mul(Budget.div(a, 1n+bp), 1n+bp), a) == True{} : Bool}:
  eq = div_rem_eq(a, bp)
  le = nat_le_add_r(Nat.mul(Budget.div(a, 1n+bp), 1n+bp), rem_of(Nat.divmod(a, 1n+bp)))
  %eq : {Nat.is_le(Nat.mul(Budget.div(a, 1n+bp), 1n+bp), _) == True{} : Bool}
  le

# (1+bp) * div(a, 1+bp) <= a.
def mul_div_le(+a: Nat, +bp: Nat) -> {Nat.is_le(Nat.mul(1n+bp, Budget.div(a, 1n+bp)), a) == True{} : Bool}:
  e = nat_mul_comm(1n+bp, Budget.div(a, 1n+bp))
  %Equal.sym(Nat, Nat.mul(1n+bp, Budget.div(a, 1n+bp)), Nat.mul(Budget.div(a, 1n+bp), 1n+bp), e) :
    {Nat.is_le(_, a) == True{} : Bool}
  div_mul_le(a, bp)

# Strict upper bound: 1 + a <= (1 + div(a, 1+bp)) * (1+bp).
def a_lt_succ_div_mul(
  +a: Nat,
  +bp: Nat
) -> {Nat.is_le(1n+a, Nat.mul(1n+Budget.div(a, 1n+bp), 1n+bp)) == True{} : Bool}:
  +q = Budget.div(a, 1n+bp)
  +r = rem_of(Nat.divmod(a, 1n+bp))
  hr = nat_lt_to_le(r, 1n+bp, div_rem_lt(a, bp))
  h1 = nat_add_le(1n+r, 1n+bp, Nat.mul(q, 1n+bp), Nat.mul(q, 1n+bp), hr, nat_le_refl(Nat.mul(q, 1n+bp)))
  ec = Equal.cong(Nat, Nat, x => 1n+x, Nat.add(Nat.mul(q, 1n+bp), r), Nat.add(r, Nat.mul(q, 1n+bp)),
    nat_add_comm(Nat.mul(q, 1n+bp), r))
  ea = Equal.cong(Nat, Nat, x => 1n+x, Nat.add(Nat.mul(q, 1n+bp), r), a, div_rem_eq(a, bp))
  e_lhs = Equal.trans(Nat, 1n+Nat.add(r, Nat.mul(q, 1n+bp)), 1n+Nat.add(Nat.mul(q, 1n+bp), r), 1n+a,
    Equal.sym(Nat, 1n+Nat.add(Nat.mul(q, 1n+bp), r), 1n+Nat.add(r, Nat.mul(q, 1n+bp)), ec), ea)
  %e_lhs : {Nat.is_le(_, Nat.mul(1n+q, 1n+bp)) == True{} : Bool}
  h1

# If k * (1+bp) <= a then k <= div(a, 1+bp).
def div_ge_of_mul_le(
  +k: Nat,
  +a: Nat,
  +bp: Nat,
  h: {Nat.is_le(Nat.mul(k, 1n+bp), a) == True{} : Bool}
) -> {Nat.is_le(k, Budget.div(a, 1n+bp)) == True{} : Bool}:
  nat_le_by_contra(k, Budget.div(a, 1n+bp), hgt =>
    nat_not_succ_le(a,
      nat_le_trans(1n+a, Nat.mul(1n+Budget.div(a, 1n+bp), 1n+bp), a,
        a_lt_succ_div_mul(a, bp),
        nat_le_trans(Nat.mul(1n+Budget.div(a, 1n+bp), 1n+bp), Nat.mul(k, 1n+bp), a,
          nat_mul_le_l(1n+Budget.div(a, 1n+bp), k, 1n+bp, hgt), h))))

# If 1 + a <= (1+k) * (1+bp) then div(a, 1+bp) <= k.
def div_le_of_lt_mul(
  +a: Nat,
  +k: Nat,
  +bp: Nat,
  h: {Nat.is_le(1n+a, Nat.mul(1n+k, 1n+bp)) == True{} : Bool}
) -> {Nat.is_le(Budget.div(a, 1n+bp), k) == True{} : Bool}:
  nat_le_by_contra(Budget.div(a, 1n+bp), k, hgt =>
    nat_not_succ_le(a,
      nat_le_trans(1n+a, Nat.mul(1n+k, 1n+bp), a, h,
        nat_le_trans(Nat.mul(1n+k, 1n+bp), Nat.mul(Budget.div(a, 1n+bp), 1n+bp), a,
          nat_mul_le_l(1n+k, Budget.div(a, 1n+bp), 1n+bp, hgt), div_mul_le(a, bp)))))

# Monotonicity of floor division in its dividend.
def div_mono(
  +a: Nat,
  +b: Nat,
  d: Nat,
  hab: {Nat.is_le(a, b) == True{} : Bool}
) -> {Nat.is_le(Budget.div(a, d), Budget.div(b, d)) == True{} : Bool}:
  match d:
    case 0n:
      {==}
    case Succ{+dp}:
      div_ge_of_mul_le(Budget.div(a, 1n+dp), b, dp,
        nat_le_trans(Nat.mul(Budget.div(a, 1n+dp), 1n+dp), a, b, div_mul_le(a, dp), hab))

# raw_heap(x) = div(3 * x, 4) <= x.
def raw_heap_le(+x: Nat) -> {Nat.is_le(Budget.raw_heap(x), x) == True{} : Bool}:
  +three_x = Nat.mul(3n, x)
  h1 = nat_mul_le_l(3n, 4n, x, {==})
  h2 = nat_le_trans(three_x, Nat.mul(4n, x), Nat.add(3n, Nat.mul(4n, x)), h1,
    nat_le_add_l(3n, Nat.mul(4n, x)))
  e_rhs = Equal.trans(Nat, Nat.add(4n, Nat.mul(4n, x)), Nat.mul(4n, 1n+x), Nat.mul(1n+x, 4n),
    Equal.sym(Nat, Nat.mul(4n, 1n+x), Nat.add(4n, Nat.mul(4n, x)), nat_mul_succ(4n, x)),
    nat_mul_comm(4n, 1n+x))
  h_strict = Equal.trans(Bool, Nat.is_le(1n+three_x, Nat.mul(1n+x, 4n)),
    Nat.is_le(1n+three_x, Nat.add(4n, Nat.mul(4n, x))), True{},
    Equal.sym(Bool, Nat.is_le(1n+three_x, Nat.add(4n, Nat.mul(4n, x))),
      Nat.is_le(1n+three_x, Nat.mul(1n+x, 4n)),
      Equal.cong(Nat, Bool, t => Nat.is_le(1n+three_x, t), Nat.add(4n, Nat.mul(4n, x)),
        Nat.mul(1n+x, 4n), e_rhs)),
    h2)
  div_le_of_lt_mul(three_x, x, 3n, h_strict)

# Nat.sub(a, b) <= a.
def nat_sub_le(a: Nat, b: Nat) -> {Nat.is_le(Nat.sub(a, b), a) == True{} : Bool}:
  match a b:
    case 0n _:
      {==}
    case Succ{ap} 0n:
      nat_le_refl(ap)
    case Succ{+ap} Succ{+bp}:
      nat_le_trans(Nat.sub(ap, bp), ap, 1n+ap, nat_sub_le(ap, bp), nat_le_step_r(ap))

# Nat.sub(a, b) <= Nat.sub(a, c) when c <= b.
def nat_sub_anti_r(
  a: Nat,
  b: Nat,
  c: Nat,
  hcb: {Nat.is_le(c, b) == True{} : Bool}
) -> {Nat.is_le(Nat.sub(a, b), Nat.sub(a, c)) == True{} : Bool}:
  match a b c:
    case 0n _ _:
      {==}
    case Succ{ap} 0n 0n:
      nat_le_refl(ap)
    case Succ{ap} 0n Succ{cp}:
      Empty.absurd({Nat.is_le(1n+ap, Nat.sub(ap, cp)) == True{} : Bool}, M1.false_true(hcb))
    case Succ{+ap} Succ{+bp} 0n:
      nat_le_trans(Nat.sub(ap, bp), ap, 1n+ap, nat_sub_le(ap, bp), nat_le_step_r(ap))
    case Succ{ap} Succ{bp} Succ{cp}:
      nat_sub_anti_r(ap, bp, cp, hcb)

# div(1+n, 5) <= 1 + div(n, 5).
def div5_step(+n: Nat) -> {Nat.is_le(Budget.div(1n+n, 5n), 1n+Budget.div(n, 5n)) == True{} : Bool}:
  +q = Budget.div(n, 5n)
  h_lt = a_lt_succ_div_mul(n, 4n)
  h_step = nat_le_trans(2n+n, 1n+Nat.mul(1n+q, 5n), Nat.mul(2n+q, 5n), h_lt,
    nat_add_le(1n, 5n, Nat.mul(1n+q, 5n), Nat.mul(1n+q, 5n), {==}, nat_le_refl(Nat.mul(1n+q, 5n))))
  div_le_of_lt_mul(1n+n, 1n+q, 4n, h_step)

# max(4n, 1n+x) <= 1n+max(4n, x).
def max4_step(+x: Nat) -> {Nat.is_le(Nat.max(4n, 1n+x), 1n+Nat.max(4n, x)) == True{} : Bool}:
  nat_max_le(4n, 1n+x, 1n+Nat.max(4n, x),
    nat_le_trans(4n, Nat.max(4n, x), 1n+Nat.max(4n, x),
      nat_ge_to_le(Nat.max(4n, x), 4n, Nat.max_ge_l(4n, x)),
      nat_le_step_r(Nat.max(4n, x))),
    nat_ge_to_le(Nat.max(4n, x), x, Nat.max_ge_r(4n, x)))

# usable(n) <= usable(1n+n).
def usable_step(+n: Nat) -> {Nat.is_le(Budget.usable(n), Budget.usable(1n+n)) == True{} : Bool}:
  h1 = nat_max_mono_r(4n, Budget.div(1n+n, 5n), 1n+Budget.div(n, 5n), div5_step(n))
  h2 = nat_le_trans(Budget.reserve(1n+n), Nat.max(4n, 1n+Budget.div(n, 5n)), 1n+Budget.reserve(n),
    h1, max4_step(Budget.div(n, 5n)))
  nat_sub_anti_r(1n+n, 1n+Budget.reserve(n), Budget.reserve(1n+n), h2)

# Branch on whether a <= bp or a == 1+bp, given the recursive step on bp.
def usable_mono.arm(
  +a: Nat,
  +bp: Nat,
  le_bp: Bool,
  ev: {Nat.is_le(a, bp) == le_bp : Bool},
  h: {Nat.is_le(a, 1n+bp) == True{} : Bool},
  ih: {Nat.is_le(a, bp) == True{} : Bool} -> {Nat.is_le(Budget.usable(a), Budget.usable(bp)) == True{} : Bool}
) -> {Nat.is_le(Budget.usable(a), Budget.usable(1n+bp)) == True{} : Bool}:
  match le_bp:
    case True{}:
      nat_le_trans(Budget.usable(a), Budget.usable(bp), Budget.usable(1n+bp),
        ih(ev), usable_step(bp))
    case False{}:
      hgt = nat_le_or_gt(a, bp, ev)
      eq = nat_le_antisym(a, 1n+bp, h, hgt)
      %Equal.sym(Nat, a, 1n+bp, eq) : {Nat.is_le(Budget.usable(_), Budget.usable(1n+bp)) == True{} : Bool}
      nat_le_refl(Budget.usable(1n+bp))

# Usable memory is monotone in available memory.
def usable_mono.go(
  +b: Nat,
  +a: Nat,
  h: {Nat.is_le(a, b) == True{} : Bool}
) -> {Nat.is_le(Budget.usable(a), Budget.usable(b)) == True{} : Bool}:
  match b:
    case 0n:
      match a:
        case 0n:
          {==}
        case Succ{ap}:
          Empty.absurd({Nat.is_le(Budget.usable(1n+ap), Budget.usable(0n)) == True{} : Bool}, M1.false_true(h))
    case Succ{+bp}:
      usable_mono.arm(a, bp, Nat.is_le(a, bp), {==}, h, hev => usable_mono.go(bp, a, hev))

# Proof of Laws.lanes_at_least_one.
def Laws.lanes_at_least_one(avail, cpus, max_lanes, files):
  match avail:
    case 0n:
      {==}
    case Succ{+a}:
      Nat.max_ge_l(1n, Nat.min(Budget.mem_lanes(1n+a), Nat.min(cpus, Nat.min(max_lanes, files))))

# Proof of Laws.lanes_within_max_lanes.
def Laws.lanes_within_max_lanes(avail, cpus, max_lanes, files):
  match avail:
    case 0n:
      nat_ge_to_le(Nat.max(1n, max_lanes), 1n, Nat.max_ge_l(1n, max_lanes))
    case Succ{+a}:
      +m = Nat.min(Budget.mem_lanes(1n+a), Nat.min(cpus, Nat.min(max_lanes, files)))
      hm = nat_le_trans(m, Nat.min(cpus, Nat.min(max_lanes, files)), max_lanes,
        nat_min_le_r(Budget.mem_lanes(1n+a), Nat.min(cpus, Nat.min(max_lanes, files))),
        nat_le_trans(Nat.min(cpus, Nat.min(max_lanes, files)), Nat.min(max_lanes, files), max_lanes,
          nat_min_le_r(cpus, Nat.min(max_lanes, files)), nat_min_le_l(max_lanes, files)))
      nat_max_mono_r(1n, m, max_lanes, hm)

# Proof of Laws.lanes_within_cpus.
def Laws.lanes_within_cpus(avail, cpus, max_lanes, files):
  match avail:
    case 0n:
      nat_ge_to_le(Nat.max(1n, cpus), 1n, Nat.max_ge_l(1n, cpus))
    case Succ{+a}:
      +m = Nat.min(Budget.mem_lanes(1n+a), Nat.min(cpus, Nat.min(max_lanes, files)))
      hm = nat_le_trans(m, Nat.min(cpus, Nat.min(max_lanes, files)), cpus,
        nat_min_le_r(Budget.mem_lanes(1n+a), Nat.min(cpus, Nat.min(max_lanes, files))),
        nat_min_le_l(cpus, Nat.min(max_lanes, files)))
      nat_max_mono_r(1n, m, cpus, hm)

# Proof of Laws.lanes_within_files.
def Laws.lanes_within_files(avail, cpus, max_lanes, files):
  match avail:
    case 0n:
      nat_ge_to_le(Nat.max(1n, files), 1n, Nat.max_ge_l(1n, files))
    case Succ{+a}:
      +m = Nat.min(Budget.mem_lanes(1n+a), Nat.min(cpus, Nat.min(max_lanes, files)))
      hm = nat_le_trans(m, Nat.min(cpus, Nat.min(max_lanes, files)), files,
        nat_min_le_r(Budget.mem_lanes(1n+a), Nat.min(cpus, Nat.min(max_lanes, files))),
        nat_le_trans(Nat.min(cpus, Nat.min(max_lanes, files)), Nat.min(max_lanes, files), files,
          nat_min_le_r(cpus, Nat.min(max_lanes, files)), nat_min_le_r(max_lanes, files)))
      nat_max_mono_r(1n, m, files, hm)

# Helper: min(64n, max(8n, r)) >= 8n.
def clamp_heap_ge_min(+r: Nat) -> {Nat.is_ge(Budget.clamp_heap(r), 8n) == True{} : Bool}:
  nat_le_to_ge(8n, Nat.min(64n, Nat.max(8n, r)),
    nat_min_ge(8n, 64n, Nat.max(8n, r), {==}, nat_ge_to_le(Nat.max(8n, r), 8n, Nat.max_ge_l(8n, r))))

# Proof of Laws.heap_at_least_min.
def Laws.heap_at_least_min(avail, cpus, max_lanes, files):
  match avail:
    case 0n:
      {==}
    case Succ{+a}:
      clamp_heap_ge_min(Budget.raw_heap(Budget.div(Budget.usable(1n+a),
        Budget.plan_lanes(1n+a, cpus, max_lanes, files))))

# Proof of Laws.heap_at_most_max.
def Laws.heap_at_most_max(avail, cpus, max_lanes, files):
  match avail:
    case 0n:
      {==}
    case Succ{+a}:
      nat_min_le_l(64n, Nat.max(8n, Budget.raw_heap(Budget.div(Budget.usable(1n+a),
        Budget.plan_lanes(1n+a, cpus, max_lanes, files)))))

# Helper: Bool.pick on >= 1n batch sizes is >= 1n.
def plan_batch_ge_one.arm(
  b1: Bool,
  b2: Bool
) -> {Nat.is_ge(Bool.pick(Nat, b1, 1n, Bool.pick(Nat, b2, 2n, 4n)), 1n) == True{} : Bool}:
  match b1 b2:
    case True{} _:
      {==}
    case False{} True{}:
      {==}
    case False{} False{}:
      {==}

# Proof of Laws.batch_at_least_one.
def Laws.batch_at_least_one(avail, cpus, max_lanes, files):
  match avail:
    case 0n:
      {==}
    case Succ{+a}:
      +per = Budget.div(Budget.usable(1n+a), Budget.plan_lanes(1n+a, cpus, max_lanes, files))
      plan_batch_ge_one.arm(Nat.is_lt(per, 32n), Nat.is_lt(per, 48n))

# Proof of Laws.unknown_avail_defaults.
def Laws.unknown_avail_defaults(_cpus, _max_lanes, _files):
  {==}

# Helper: min(a, 0n) == 0n.
def nat_min_zero_r(a: Nat) -> {Nat.min(a, 0n) == 0n : Nat}:
  match a:
    case 0n:
      {==}
    case 1n+_ap:
      {==}

# Proof of Laws.zero_cpus_single_lane.
def Laws.zero_cpus_single_lane(avail, _max_lanes, _files):
  match avail:
    case 0n:
      {==}
    case Succ{+a}:
      Equal.cong(Nat, Nat, x => Nat.max(1n, x), Nat.min(Budget.mem_lanes(1n+a), 0n), 0n,
        nat_min_zero_r(Budget.mem_lanes(1n+a)))

# From 2 + k <= max(1, ml), deduce 2 + k <= ml.
def no_oversubscribe.ml(
  k: Nat,
  ml: Nat,
  h: {Nat.is_le(2n+k, Nat.max(1n, ml)) == True{} : Bool}
) -> {Nat.is_le(2n+k, ml) == True{} : Bool}:
  match ml:
    case 0n:
      Empty.absurd({Nat.is_le(2n+k, 0n) == True{} : Bool}, M1.false_true(h))
    case 1n+_mp:
      h

# Helper for no_oversubscribe once lanes = l is split on 0n / 1n / 2n+k.
def no_oversubscribe.arm(
  +u: Nat,
  l: Nat,
  +ml: Nat,
  hl_ge: {Nat.is_ge(l, 1n) == True{} : Bool},
  hl_ml: {Nat.is_le(l, Nat.max(1n, ml)) == True{} : Bool},
  h_ml: {ml == Budget.div(u, 24n) : Nat},
  hu: {Nat.is_ge(u, 8n) == True{} : Bool}
) -> {Nat.is_le(Nat.mul(l, Budget.clamp_heap(Budget.raw_heap(Budget.div(u, l)))), u) == True{} : Bool}:
  match l:
    case 0n:
      Empty.absurd({Nat.is_le(0n, u) == True{} : Bool}, M1.false_true(hl_ge))
    case 1n:
      +per = Budget.div(u, 1n)
      +raw = Budget.raw_heap(per)
      hper = Equal.trans(Bool, Nat.is_le(per, u), Nat.is_le(Nat.mul(per, 1n), u), True{},
        Equal.sym(Bool, Nat.is_le(Nat.mul(per, 1n), u), Nat.is_le(per, u),
          Equal.cong(Nat, Bool, x => Nat.is_le(x, u), Nat.mul(per, 1n), per, nat_mul_one(per))),
        div_mul_le(u, 0n))
      hraw = nat_le_trans(raw, per, u, raw_heap_le(per), hper)
      hmax = nat_max_le(8n, raw, u, nat_ge_to_le(u, 8n, hu), hraw)
      hclamp = nat_le_trans(Budget.clamp_heap(raw), Nat.max(8n, raw), u,
        nat_min_le_r(64n, Nat.max(8n, raw)), hmax)
      e1 = nat_add_zero(Budget.clamp_heap(raw))
      %Equal.sym(Nat, Nat.add(Budget.clamp_heap(raw), 0n), Budget.clamp_heap(raw), e1) :
        {Nat.is_le(_, u) == True{} : Bool}
      hclamp
    case Succ{Succ{+kk}}:
      +per = Budget.div(u, 2n+kk)
      +raw = Budget.raw_heap(per)
      h_ml_le = no_oversubscribe.ml(kk, ml, hl_ml)
      h_ml_div = Equal.trans(Bool, Nat.is_le(2n+kk, Budget.div(u, 24n)), Nat.is_le(2n+kk, ml), True{},
        Equal.sym(Bool, Nat.is_le(2n+kk, ml), Nat.is_le(2n+kk, Budget.div(u, 24n)),
          Equal.cong(Nat, Bool, x => Nat.is_le(2n+kk, x), ml, Budget.div(u, 24n), h_ml)),
        h_ml_le)
      h_prod = nat_le_trans(Nat.mul(2n+kk, 24n), Nat.mul(Budget.div(u, 24n), 24n), u,
        nat_mul_le_l(2n+kk, Budget.div(u, 24n), 24n, h_ml_div), div_mul_le(u, 23n))
      h_comm = Equal.trans(Bool, Nat.is_le(Nat.mul(24n, 2n+kk), u), Nat.is_le(Nat.mul(2n+kk, 24n), u), True{},
        Equal.sym(Bool, Nat.is_le(Nat.mul(2n+kk, 24n), u), Nat.is_le(Nat.mul(24n, 2n+kk), u),
          Equal.cong(Nat, Bool, x => Nat.is_le(x, u), Nat.mul(2n+kk, 24n), Nat.mul(24n, 2n+kk),
            nat_mul_comm(2n+kk, 24n))),
        h_prod)
      h_per_ge = div_ge_of_mul_le(24n, u, 1n+kk, h_comm)
      h_raw_ge = div_ge_of_mul_le(18n, Nat.mul(3n, per), 3n, nat_mul_le_r(3n, 24n, per, h_per_ge))
      h_8_le_raw = nat_le_trans(8n, 18n, raw, {==}, h_raw_ge)
      h_max_le = nat_max_le(8n, raw, per, nat_le_trans(8n, raw, per, h_8_le_raw, raw_heap_le(per)),
        raw_heap_le(per))
      h_heap_le = nat_le_trans(Budget.clamp_heap(raw), Nat.max(8n, raw), per,
        nat_min_le_r(64n, Nat.max(8n, raw)), h_max_le)
      nat_le_trans(Nat.mul(2n+kk, Budget.clamp_heap(raw)), Nat.mul(2n+kk, per), u,
        nat_mul_le_r(2n+kk, Budget.clamp_heap(raw), per, h_heap_le), mul_div_le(u, 1n+kk))

# Proof of Laws.no_oversubscribe.
def Laws.no_oversubscribe(a, cpus, max_lanes, files, h):
  +l = Budget.plan_lanes(1n+a, cpus, max_lanes, files)
  +ml = Budget.mem_lanes(1n+a)
  hl_ge = Nat.max_ge_l(1n, Nat.min(ml, Nat.min(cpus, Nat.min(max_lanes, files))))
  hl_ml = nat_max_mono_r(1n, Nat.min(ml, Nat.min(cpus, Nat.min(max_lanes, files))), ml,
    nat_min_le_l(ml, Nat.min(cpus, Nat.min(max_lanes, files))))
  no_oversubscribe.arm(Budget.usable(1n+a), l, ml, hl_ge, hl_ml, {==}, h)

# Proof of Laws.usable_monotone.
def Laws.usable_monotone(a, b, h):
  usable_mono.go(b, a, h)

# Proof of Laws.lanes_monotone_avail.
def Laws.lanes_monotone_avail(a, b, cpus, max_lanes, files, h):
  match a b:
    case 0n 0n:
      {==}
    case 0n Succ{+bp}:
      nat_ge_to_le(Budget.plan_lanes(1n+bp, cpus, max_lanes, files), 1n,
        Nat.max_ge_l(1n, Nat.min(Budget.mem_lanes(1n+bp), Nat.min(cpus, Nat.min(max_lanes, files)))))
    case Succ{+ap} 0n:
      Empty.absurd({Nat.is_le(Budget.plan_lanes(1n+ap, cpus, max_lanes, files), 1n) == True{} : Bool},
        M1.false_true(h))
    case Succ{+ap} Succ{+bp}:
      hu = usable_mono.go(1n+bp, 1n+ap, h)
      hml = div_mono(Budget.usable(1n+ap), Budget.usable(1n+bp), 24n, hu)
      hmin = nat_min_mono_l(Budget.mem_lanes(1n+ap), Budget.mem_lanes(1n+bp),
        Nat.min(cpus, Nat.min(max_lanes, files)), hml)
      nat_max_mono_r(1n,
        Nat.min(Budget.mem_lanes(1n+ap), Nat.min(cpus, Nat.min(max_lanes, files))),
        Nat.min(Budget.mem_lanes(1n+bp), Nat.min(cpus, Nat.min(max_lanes, files))), hmin)

# Proof of Laws.backoff_at_least_one.
def Laws.backoff_at_least_one(lanes):
  Nat.max_ge_l(1n, Budget.div(lanes, 2n))

# Helper: div(2+k, 2) <= 1+k.
def div2_lt(+k: Nat) -> {Nat.is_le(Budget.div(2n+k, 2n), 1n+k) == True{} : Bool}:
  e1 = Equal.trans(Nat, Nat.mul(2n+k, 2n), Nat.mul(2n, 2n+k), 2n+Nat.add(k, 2n+Nat.add(k, 0n)),
    nat_mul_comm(2n+k, 2n), {==})
  h_add = nat_add_le(2n+k, 2n+k, 1n, 2n+k, nat_le_refl(2n+k), {==})
  h_sum = Equal.trans(Bool,
    Nat.is_le(Nat.add(2n+k, 1n), 2n+Nat.add(k, 2n+Nat.add(k, 0n))),
    Nat.is_le(Nat.add(2n+k, 1n), 2n+Nat.add(k, 2n+k)),
    True{},
    Equal.cong(Nat, Bool, x => Nat.is_le(Nat.add(2n+k, 1n), 2n+Nat.add(k, 2n+x)),
      Nat.add(k, 0n), k, nat_add_zero(k)),
    h_add)
  e_swap = nat_add_comm(2n+k, 1n)
  h_lhs = Equal.trans(Bool,
    Nat.is_le(3n+k, 2n+Nat.add(k, 2n+Nat.add(k, 0n))),
    Nat.is_le(Nat.add(2n+k, 1n), 2n+Nat.add(k, 2n+Nat.add(k, 0n))),
    True{},
    Equal.sym(Bool,
      Nat.is_le(Nat.add(2n+k, 1n), 2n+Nat.add(k, 2n+Nat.add(k, 0n))),
      Nat.is_le(3n+k, 2n+Nat.add(k, 2n+Nat.add(k, 0n))),
      Equal.cong(Nat, Bool, x => Nat.is_le(x, 2n+Nat.add(k, 2n+Nat.add(k, 0n))),
        Nat.add(2n+k, 1n), 3n+k, e_swap)),
    h_sum)
  h_fin = Equal.trans(Bool,
    Nat.is_le(3n+k, Nat.mul(2n+k, 2n)),
    Nat.is_le(3n+k, 2n+Nat.add(k, 2n+Nat.add(k, 0n))),
    True{},
    Equal.cong(Nat, Bool, x => Nat.is_le(3n+k, x), Nat.mul(2n+k, 2n), 2n+Nat.add(k, 2n+Nat.add(k, 0n)), e1),
    h_lhs)
  div_le_of_lt_mul(2n+k, 1n+k, 1n, h_fin)

# Proof of Laws.backoff_shrinks.
def Laws.backoff_shrinks(k):
  nat_le_to_lt(Budget.backoff(2n+k), 2n+k,
    nat_max_le(1n, Budget.div(2n+k, 2n), 1n+k, nat_zero_le(k), div2_lt(k)))

# Proof of Laws.can_backoff_above_one.
def Laws.can_backoff_above_one(_k):
  {==}

# Proof of Laws.signal_is_oom.
def Laws.signal_is_oom(ok, _output):
  match ok:
    case True{}:
      {==}
    case False{}:
      {==}

# Proof of Laws.success_not_oom.
def Laws.success_not_oom(_output):
  {==}

# Proof of Laws.v8_heap_oom_detected.
def Laws.v8_heap_oom_detected(_suffix):
  {==}

# Proof of Laws.plan_zero_mib_defaults.
def Laws.plan_zero_mib_defaults(_cpus, _max_lanes, _files):
  {==}

# Proof of Laws.single_heap_zero_defaults.
def Laws.single_heap_zero_defaults(_cpus):
  {==}

# Proof of Laws.effective_max_lanes_zero.
def Laws.effective_max_lanes_zero(_cpus):
  {==}

# Proof of Laws.heap_arg_format.
def Laws.heap_arg_format(_h):
  {==}

# Proof of Laws.u32_backoff_contract.
def Laws.u32_backoff_contract(_lanes):
  {==}

# Proof of Laws.u32_can_backoff_contract.
def Laws.u32_can_backoff_contract(_lanes):
  {==}

# Proof of Laws.parse_probe_two_fields.
def Laws.parse_probe_two_fields(sa, sc, a, c, ha, hc):
  ea = Equal.sym(Maybe<&2, U32>, U32.read(String.trim(sa)), Some{a}, ha)
  ec = Equal.sym(Maybe<&2, U32>, U32.read(String.trim(sc)), Some{c}, hc)
  %ea : {Budget.Probe{Maybe.default(&2, U32, _, 0), Budget.parse_u32(sc)} == Budget.Probe{a, c} : Budget.Probe}
  %ec : {Budget.Probe{a, Maybe.default(&2, U32, _, 0)} == Budget.Probe{a, c} : Budget.Probe}
  {==}

# Proof of Laws.parse_probe_single_field.
def Laws.parse_probe_single_field(_s):
  {==}

# Proof of Laws.parse_probe_splits.
def Laws.parse_probe_splits(_raw):
  {==}
