# ADR-0016: Gate CI on branch coverage of the logic a change adds or modifies

**Date:** 2026-11-16
**Status:** Accepted

## Context

A line or statement coverage percentage counts a statement as covered if it ran once. A `default:`
case, a missing `else`, or the untaken side of a ternary is one line, and it can sit inside a file
that is otherwise well covered. The percentage stays high while the one branch that decides a
feature goes untested.

`SearchView.FiltersView` is the case in this repository. Its category checkmark is
`if selectedCategory == category`, and nothing writes `selectedCategory` back to `SearchModel`.
The Search module's 33 tests all pass, and the snapshot suite renders the view in its default state,
where that branch never runs. `swift-coverage` (tools/swift-coverage) reports that branch at high
confidence, executed zero times, and reports 22 of 47 required logic branches covered across the
Search module as a whole.

A repository-wide gate that requires every branch to be covered fails today, on code this change
never touches. A gate that ignores branches and counts lines lets the `FiltersView` gap through.
Neither helps a reviewer decide whether the change they are reviewing is tested.

## Decision

CI runs `swift-coverage` on the branch, and the gate covers only the logic that the branch adds or
modifies relative to `origin/main`.

- **The tool is vendored.** The source is in `tools/swift-coverage`, at the same commit as the
  standalone repository, and CI builds it with `swift build -c release --package-path
  tools/swift-coverage`. This keeps CI self-contained and matches how `tools/GraphTool` is built.
- **The check is diff-based.** `scripts/check-coverage.sh` runs `swift-coverage --diff-base
  origin/main`, so the tool requires coverage only for branches that differ from the merge base.
  Pre-existing gaps stay visible in a local run but do not fail a change that doesn't touch them.
- **The check runs only for changed modules.** The script maps each changed Swift file to its module's
  test scheme (`Features/<Name>/…` → `<Name>Tests`, `Shop/…` → `ShopApp`) and runs each scheme once.
  A change that touches no Swift logic runs no tests and passes.
- **Micro-app code is excluded.** `Features/<Name>/App/**` is not compiled into any test target, so
  `swift-coverage` cannot measure it. It is excluded from the check, not treated as passing.
- **Modules without a CLI scheme are reported, not skipped silently.** The script prints a note for
  each changed file whose module has no `<Name>Tests.xcscheme`. Adding a scheme is what brings a
  module under the gate.
- **Locally, uncommitted edits count too.** The script includes uncommitted Swift changes, so a
  developer sees the result before committing. CI runs on a clean checkout, so only committed
  changes apply there.

## Consequences

**Positive**

- A change that adds logic must add tests that reach each new branch, or annotate the branch with
  `// swift-coverage:ignore-branch`. The annotation is visible in review, which a percentage hides.
- The `FiltersView` gap is measured and visible in the coverage output, without blocking unrelated
  work.
- The check is deterministic: the same diff and the same tests give the same result, with a
  machine-readable list of the uncovered paths for an agent to act on.

**Negative**

- The gate is only as good as the module schemes. A module without a CLI scheme is not checked,
  which the script reports on each run but does not fail on.
- `SearchScenario.swift` in `Features/Search/App` is not measured, because micro-app code is
  excluded and not compiled into a test target. A change to it is not covered by this gate.
- A diff-based gate does not fix an existing gap. `FiltersView` stays uncovered until someone changes
  it, or until a separate change adds its tests.
- CI builds the tool on each run, unless the cache is warm. The build takes about two minutes.

## Alternatives considered

- **Keep the SonarQube line-coverage gate.** Rejected: it counts `FiltersView` as covered, and the
  article's central example would pass.
- **Require full branch coverage across the repository now.** Rejected: it fails on `FiltersView`
  and other existing gaps this change doesn't touch, so it would block all work until those gaps
  were fixed.
- **Publish `swift-coverage` as a public GitHub repository and install it in CI.** Deferred: it makes
  the tool public, which the project has not decided. Vendoring keeps the repository self-contained
  and can be replaced later.
- **Fix `FiltersView` first, then add a full gate.** Deferred: a separate change. The gate doesn't
  depend on it, and the article can cite the gap as measured.
