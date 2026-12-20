#!/usr/bin/env bash
#
# Checks branch coverage of the logic changed since a base ref, using swift-coverage
# (tools/swift-coverage). See docs/adr/0016-branch-coverage-gate-for-changed-logic.md.
#
# Only changed Swift sources are checked. For each module with a changed file, the
# module's test scheme runs once, and swift-coverage requires every logic branch added
# or changed since the base ref to be reached by that scheme's tests. Untouched code is
# not checked, so an existing gap (for example FiltersView) does not fail a change that
# never touches it.
#
# Usage:
#   scripts/check-coverage.sh
#
# Environment:
#   COVERAGE_BASE         Ref to diff against. Default: origin/main
#   COVERAGE_DESTINATION  xcodebuild destination. Default: iPhone 17 on iOS 27.2.
#                         It must match exactly one simulator, or xcodebuild refuses.
#   SWIFT_COVERAGE        Path to the swift-coverage binary.
#                         Default: tools/swift-coverage/.build/release/swift-coverage
#
# Exit codes:
#   0  every changed logic branch is covered, or nothing relevant changed
#   1  a changed logic branch was not reached by tests, or a module's check failed
#   3  tool or usage error
#
# Compatible with macOS's default bash 3.2 (no associative arrays).

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

BASE="${COVERAGE_BASE:-origin/main}"
DESTINATION="${COVERAGE_DESTINATION:-platform=iOS Simulator,name=iPhone 17,OS=27.2}"
TOOL="${SWIFT_COVERAGE:-$REPO_ROOT/tools/swift-coverage/.build/release/swift-coverage}"
SCHEMES_DIR="$REPO_ROOT/.swiftpm/xcode/xcshareddata/xcschemes"

if [[ ! -x "$TOOL" ]]; then
    echo "error: swift-coverage not found at $TOOL" >&2
    echo "build it with: swift build -c release --package-path tools/swift-coverage" >&2
    exit 3
fi

if ! git rev-parse --verify --quiet "$BASE" >/dev/null; then
    echo "error: base ref '$BASE' not found. In CI, run 'git fetch origin main' first." >&2
    exit 3
fi

# Parallel arrays: SCHEMES[i] is checked with the include glob INCLUDES[i]. Micro-app code
# under Features/<Name>/App is excluded everywhere: it isn't compiled into any test target.
SCHEMES=()
INCLUDES=()

add_target() {
    local scheme="$1" include="$2" i
    for i in "${!SCHEMES[@]}"; do
        if [[ "${SCHEMES[$i]}" == "$scheme" ]]; then
            return 0
        fi
    done
    SCHEMES+=("$scheme")
    INCLUDES+=("$include")
}

# Committed changes on this branch, plus uncommitted edits, so a local run sees
# work in progress. CI runs on a clean checkout, so only the first part applies there.
changed_files() {
    {
        git diff --name-only --diff-filter=ACMR "$BASE"...HEAD -- '*.swift'
        git diff --name-only --diff-filter=ACMR -- '*.swift'
    } | sort -u
}

while IFS= read -r file; do
    [[ -n "$file" ]] || continue
    case "$file" in
        Features/*/App/*) continue ;;
        Features/*/*)
            module="$(echo "$file" | cut -d/ -f2)"
            scheme="${module}Tests"
            if [[ -f "$SCHEMES_DIR/$scheme.xcscheme" ]]; then
                add_target "$scheme" "Features/$module/**"
            else
                echo "note: $file changed, but module '$module' has no CLI test scheme; not checked"
            fi
            ;;
        Shop/*)
            add_target "ShopApp" "Shop/**"
            ;;
    esac
done < <(changed_files)

if [[ ${#SCHEMES[@]} -eq 0 ]]; then
    echo "No changed Swift logic in a module with a test scheme; nothing to check."
    exit 0
fi

echo "Base: $BASE"
echo "Destination: $DESTINATION"
echo "Schemes to check: ${SCHEMES[*]}"
echo

failed=()
for i in "${!SCHEMES[@]}"; do
    scheme="${SCHEMES[$i]}"
    include="${INCLUDES[$i]}"
    echo "=== $scheme (include: $include) ==="
    set +e
    "$TOOL" "$REPO_ROOT" \
        --scheme "$scheme" \
        --destination "$DESTINATION" \
        --include "$include" \
        --exclude "Features/*/App/**" \
        --diff-base "$BASE" \
        --derived-data-path "$REPO_ROOT/.build/swift-coverage-$scheme"
    status=$?
    set -e
    echo "--- $scheme exit status: $status"
    echo
    if [[ $status -ne 0 ]]; then
        failed+=("$scheme (status $status)")
    fi
done

if [[ ${#failed[@]} -gt 0 ]]; then
    echo "Coverage check failed: ${failed[*]}"
    exit 1
fi
echo "Coverage check passed for: ${SCHEMES[*]}"
