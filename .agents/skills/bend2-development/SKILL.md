---
name: bend2-development
description: Use for Bend 2 (.bend) implementation, proof discovery, named holes, checker errors, Bolt lint and language server diagnostics, and native or JavaScript verification.
---

# Bend 2 development

## Establish the compiler and the check

Read the project's instructions and a neighboring implementation and proof.
Use the project's pinned Bend 2 compiler, Base revision, library store and build
environment. Run `bend guide` there. Older Bend tutorials can describe a
different language.

Check `bolt --help` before using optional commands. Some builds only provide
`check`, `format` and `lsp`. An unknown word can be treated as a lint path.
Two builds with the same release number can support different commands.

For a quick check, substitute the actual file in these commands.

```sh
bolt check example.bend
bolt format --check example.bend
bend example.bend --check-only
```

- Bolt lint follows the project's `bolt.bend`. Separate style findings from
  compiler failures. Check formatting before applying any rewrite.
- Use `--check-only` for inspection. A plain compiler invocation can run
  `main`. Check the proof entry point too when laws and proofs live apart.
- For a missing import, compare the exact package name, version and
  `BEND_LIB` with the project's lock or manifest. Inspect pinned libraries
  and existing callers before implementing a helper or changing a dependency.
  Check both environments if the same source targets two Base revisions.

## Work from the claim

1. Write down what must hold for every input and what hypotheses are needed.
   Preserve human-owned laws. A closed equality exercises one example. A
   quantified law can still miss a branch if its hypotheses exclude that case.
2. Search declarations and callers with `rg -n '^(law|def) ' -g '*.bend'`.
   Compare the complete result type, equality direction, binder quantities
   and argument order. Use the actual import alias at the call site.
3. Read the first compiler error in full. Reduce the goal to its smallest
   failing expression. Try `{==}` when both sides normalize to the same term.
   Otherwise match a constructor, apply a lemma or recurse on a smaller input.
   A named hole such as `?step` can expose the expected type and local context.
4. Recheck the edited source with the original dependencies and no temporary
   holes. Follow the project's proof and runtime gates. Explain any unverified
   boundary, including imports or execution targets the gate skipped.

For a worked example with a failing control, hypothesis search, and optional
`find`, `explain`, `goal` and `suggest` commands, read
[Proof workflow](references/proofs.md).

## Diagnose Bend-specific failures

The following checks apply to Bend 2.0.41. Confirm version-sensitive behavior
against the pinned guide.

- **Match rejected.** Match parameters or pattern-bound variables in binder
  order. Pass a computed value to a helper that matches its parameter.
  Match before introducing local bindings that would obstruct the pattern.
- **Value used twice.** Ordinary variables are affine. Mark reusable Data
  with `+` and erased proof or type inputs with `-`. Check quantities on
  function parameters too. Thread handles and callbacks through each step.
- **Termination rejected.** Put the shrinking argument first among live
  arguments. Define helpers before use. Replace mutual recursion with an
  explicit state, or pass a continuation for the smaller call. Use decreasing
  fuel when an external input controls the loop.
- **Unexpected work.** Arguments to `Bool.pick`, `Bool.and` and `Bool.or` are
  evaluated eagerly. Two recursive arguments can cause exponential work.
  Branch with `match` before recursion. For strings, prepend with `SCon` and
  reverse once to avoid repeated traversal of a growing prefix.
- **Compiler memory spikes.** A simultaneous match on a string literal and a
  record with fallback rows can expand dramatically. Compute `String.eq`,
  branch on the Bool in a helper, then destructure the record. Compare peak
  memory and compile the result again.

For native or JavaScript failures, parallelism, editor buffers, or changes to
Bolt itself, read [Runtime and editor checks](references/runtime.md).
