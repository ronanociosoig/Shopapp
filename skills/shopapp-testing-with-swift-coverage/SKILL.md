---
name: shopapp-testing-with-swift-coverage
description: Write tests for new or changed logic in ShopApp and check that every changed branch is reached, using swift-coverage and scripts/check-coverage.sh. Use when adding or changing Swift logic in a feature module or the Shop composition root, when a CI coverage check fails, or before opening a PR that touches logic.
---

# Testing new code with swift-coverage

ShopApp gates CI on branch coverage of the logic a change adds or modifies (ADR-0016). A line
percentage is not the gate. A branch counts as covered only when a test runs the code path that
branch takes. This skill is how to meet that gate for new code.

The canonical rules are in `AGENTS.md` under "Test Coverage." If this skill and those disagree,
the rules win.

## What counts as a branch

`swift-coverage` checks each explicit alternative in changed logic:

- each `if` and `else` body, and each `guard`'s `else`
- each `switch` case, including `default:`
- each loop body, and the path where the loop doesn't run
- each `catch` clause
- each side of a ternary `?:` and each `??` alternative

Plain data types need no tests. A struct with only stored properties has no branches.

## Steps

1. **Find the branches your change adds.** Run the check against the base branch and read the
   uncovered list:
   ```bash
   COVERAGE_BASE=origin/main scripts/check-coverage.sh
   ```
   It prints each uncovered path as `file:line  function  construct`. Start from that list.

2. **Write a test that reaches each uncovered branch.** Put it in the module's own test target
   (`Features/<Name>/Tests/Sources/`), which the module's `<Name>Tests` scheme runs. Name each test
   for what it proves, not for the method it calls, following the failure-path naming rule in
   `AGENTS.md`.
   - For a model's state transitions, use a `*ModelTests` file with no simulator.
   - For a view's rendering in a state, use a `*SnapshotTests` file, and reach the state through
     `model.destination = .someCase(...)`.
   - For a deep link, add a case to the feature's decoding tests, and name the refusal it proves.

3. **Re-run the check** until it reports no uncovered paths for the changed logic:
   ```bash
   COVERAGE_BASE=origin/main scripts/check-coverage.sh
   ```
   Exit 0 means every changed branch is reached. Exit 1 means at least one isn't, or a module's
   tests failed to run. Read the output to see which.

4. **Before opening the PR,** make sure the change is committed or staged. The local run includes
   uncommitted Swift edits, but CI only sees committed changes.

## Exit codes

| Code | Meaning | What to do |
|---|---|---|
| `0` | Every changed branch is reached, or nothing relevant changed | Nothing |
| `1` | A changed branch is not reached, or a module's check failed | Add the test for the listed path, then re-run |
| `3` | The tool or the base ref is missing | Build the tool with `swift build -c release --package-path tools/swift-coverage`, or run `git fetch origin main` |

A test failure in a module's scheme is reported as a check failure. Fix the test, not the
coverage check.

## When a branch can't be reached

Some branches are truly unreachable in a test: a case that only a platform or a system API produces.
Annotate it, and say why in the comment:

```swift
// swift-coverage:ignore-branch — the system always returns a value on iOS 17+; this fallback is
// only for an older runtime that the minimum deployment target excludes.
guard let url = URL(string: raw) else { return nil }
```

Use `// swift-coverage:ignore` above a whole function or property only when the entire declaration
is untestable. A branch that a test could reach but you haven't written yet is not a reason to
annotate.

## Never

- Don't lower a threshold, exclude a file from `--include`, or remove a test to make the check pass.
- Don't add `// swift-coverage:ignore-branch` to a branch a test could reach.
- Don't count a snapshot or a line that merely ran as proof a branch works. A branch needs a test
  whose assertion depends on which way the branch went.

## Scope

The check covers the Swift logic in a module's `Features/<Name>/…` sources, and the composition
root's `Shop/…` sources. Micro-app code under `Features/<Name>/App` is excluded because no test
target compiles it. A module without a CLI test scheme is reported on each run and isn't checked.
Adding that scheme is the step that brings the module under the gate.
