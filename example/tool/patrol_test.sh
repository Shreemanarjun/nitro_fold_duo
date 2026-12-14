#!/usr/bin/env bash
# Runs the Patrol device tests and fails when none ran.
#
# `patrol test` exits 0 with "Total: 0" when the native runner is not wired
# into the platform project, which reads as a pass. It prints the same for an
# iOS run that did pass, because it cannot read Xcode 27 result bundles, so
# there the bundle is asked instead.
#
#   tool/patrol_test.sh -d emulator-5554
set -euo pipefail
cd "$(dirname "$0")/.."

log=$(mktemp)
started=$(mktemp)
trap 'rm -f "$log" "$started"' EXIT

patrol test -t integration_test/patrol_test.dart "$@" | tee "$log"

if grep -q 'Total: 0$' "$log"; then
  bundle=$(find build -maxdepth 1 -name 'ios_results_*.xcresult' -newer "$started" | tail -1)
  summary=$([ -n "$bundle" ] && xcrun xcresulttool get test-results summary --path "$bundle" || true)
  if ! grep -Eq '"passedTests" *: *[1-9]' <<<"$summary"; then
    echo 'No Patrol test ran.' >&2
    exit 1
  fi
  if ! grep -Eq '"failedTests" *: *0' <<<"$summary"; then
    echo "Patrol tests failed; see $bundle" >&2
    exit 1
  fi
  echo "The result bundle has the real totals: $bundle"
  grep -E '"(passed|failed|skipped)Tests"' <<<"$summary" | tr -d ' ,' | sort -u
fi
