# Proof workflow

## Reproduce a goal without running a program

Use a disposable directory outside the project's proof aggregates. Save this
as `identity.bend`. The open goal is intentional.

```bend
import Base

law same:
  for n: Nat
  {n == n : Nat}

def same(n):
  ?step
```

Run `bend identity.bend --check-only`. Look for an expected equality over
`n`, the observed `?step` and a local `n : Nat`. Replace only the hole with
`{==}` in a scratch copy. Recheck it and require both a successful exit and
`ALL PROOFS CHECK`. As a negative control, change the right-hand `n` to
`0n` in another copy. The same proof must fail for this universal claim.

When `bolt --help` advertises the following actions, run them against the
original file with the hole still open.

```sh
bolt find '{x == x : Nat}' identity.bend --json
bolt goal identity.bend step --json
bolt explain identity.bend --json
bolt suggest identity.bend step --json
```

Expect a match for `same`, a goal named `step`, a report containing the hole,
and `{==}` in `data.solutions`. Repeat the suggestion on the false claim
with `?step` restored. Expect no solutions. A successful JSON request only
means the action ran. Check the returned data and verify the actual edit.

## Search with hypotheses

A conclusion alone can match a law whose premises are unavailable. For
example, save this proved law as `given.bend` in the same scratch directory.

```bend
import Base

law given_zero:
  for n: Nat
  for h: {n == 0n : Nat}
  {n == 0n : Nat}

def given_zero(n, h):
  h
```

In Bash, use real newlines between binders. Renaming `n` to `x` and `h` to
`p` should preserve the match. Change only the premise to `{x == 1n : Nat}`
and the match should disappear.

```bash
bolt find $'for x: Nat\n  for p: {x == 0n : Nat}\n  {x == 0n : Nat}' given.bend --json
```

The matcher compares syntax with consistent, capture-free binder renaming.
Keep binder order and quantities. It cannot infer arbitrary substitutions
or normalize two expressions to prove equivalence. Inspect the reported
signature and search for callers with `rg -n 'given_zero\(' -g '*.bend'`.
The imports shown belong to the declaring file. Derive the import needed
by the caller from its own location and module boundaries.

## When reflexivity gets stuck

Save this example as `double-negation.bend`. With an unknown `b`, the inner
negation cannot choose a constructor. A case split makes each side reduce
to the same Boolean.

```bend
import Base

# Negating twice preserves either input.
law double_negation:
  for b: Bool
  {Bool.not(Bool.not(b)) == b : Bool}

# Expose the input constructor before reducing.
def double_negation(b):
  match b:
    case False{}: {==}
    case True{}: {==}
```

Check it with `bend double-negation.bend --check-only`. In a scratch copy,
replace the entire match with a single indented `{==}` and compare the
diagnostic. When a recursive function blocks on an unknown list or number,
inspect the constructor it matches first. The recursive case may also need
a proof applied to the smaller value.

## Interpret missing or surprising results

- Read `data.raw` alongside the focused difference from `explain`. An
  argument path can narrow a mismatch inside a type. Inspect the original
  expression and the callee's signature before changing either.
- Give holes distinct names. Bend may stop at the first error. Fix an
  unrelated earlier error before interpreting an empty goal list. The
  special `?TODO` summary may lack a type and context.
- In builds with bounded discovery, earlier holes can be masked in private
  copies for up to 32 checks. Suggestions try reflexivity and up to 12
  local names against the original source with a single substitution.
  Other open holes, duplicate targets, unsafe code or failed imports can
  prevent a result. An empty list leaves the goal unresolved.

## Establish proof coverage

Trace the verifier's entry points and transitive imports. Compare them with
the modules containing the changed laws. A matching definition in source,
a passing proof aggregate and a required CI check are three separate claims.
Instantiate changed templates so the checker sees their bodies.

Keep foreign implementations and `@unsafe` code outside proof imports, even
when unused. Inject effects as services. Prove what the caller does with
their answers and test the actual process, filesystem or transport separately.
Report a separate kernel verdict only if `bend PROOF.bend --verdict` ran
successfully with the kernel available.
