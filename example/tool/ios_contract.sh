#!/usr/bin/env bash
# Walks an iPhone Duo simulator through its poses and runs the native contract
# tests (ios/RunnerTests) in each one.
#
# The hinge can only be moved from the host, so each pose is its own test run,
# told what the system has to report there.
#
#   tool/ios_contract.sh <simulator-udid>
set -euo pipefail
cd "$(dirname "$0")/.."

device=${1:?usage: tool/ios_contract.sh <simulator-udid>}
hinge=${HINGE:-../.claude/skills/hinge/scripts/hinge}

xcode=(
  xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner
  -configuration Debug -destination "id=$device"
  -derivedDataPath build/ios_contract -only-testing:RunnerTests
  # A parallel run tests a clone of the simulator, which is not in the pose
  # that was just set.
  -parallel-testing-enabled NO
)

# Patrol's UI-test target shares the scheme, and only compiles with the flags
# Patrol's own CLI passes.
"${xcode[@]}" 'OTHER_CFLAGS=$(inherited) -DCLEAR_PERMISSIONS=0 -DFULL_ISOLATION=0' \
  build-for-testing -quiet

# Degrees, and the status the system reports there. Ends where it began, so a
# layout that does not recover the cover display fails the last run.
for pose in '0 closed' '90 partiallyOpen' '135 partiallyOpen' '180 fullyOpen' '0 closed'; do
  read -r angle status <<<"$pose"
  "$hinge" -d "$device" "$angle"
  sleep 3
  TEST_RUNNER_DUO_ANGLE=$angle TEST_RUNNER_DUO_STATUS=$status \
    "${xcode[@]}" test-without-building 2>&1 |
    grep -E "DuoContractTests checked|: error: |\*\* TEST"
  echo "ok    ${angle}° → $status"
done
