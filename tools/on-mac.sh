#!/bin/bash
# Builds the app once, then tests it on each kind of device named. Runs on GitHub's Mac.
#   tools/on-mac.sh "iPhone 17" "iPad (A16)"
# TESTS can hold names of single tests. On an iPad only the walk through the screens is repeated.
set -uo pipefail
# Apple only takes apps made with this Xcode or newer.
export DEVELOPER_DIR=/Applications/Xcode_26.2.app
out=$RUNNER_TEMP/report; mkdir -p "$out"
# Paying in the test store is broken on iOS 26.3 to 26.5.
ios=com.apple.CoreSimulator.SimRuntime.iOS-26-2
common=(-project OntoPaper.xcodeproj -scheme OntoPaper -derivedDataPath "$RUNNER_TEMP/made")
xcodegen generate
if ! xcodebuild build-for-testing "${common[@]}" -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO > "$out/build.log" 2>&1; then
  grep -E 'error:' "$out/build.log" | sort -u; exit 1
fi
# The simulator leaves out the real camera code, so build that once too.
if ! xcodebuild build "${common[@]}" -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO > "$out/device.log" 2>&1; then
  grep -E 'error:' "$out/device.log" | sort -u; exit 1
fi
grep -E 'OntoPaper.*warning:' "$out/build.log" | sort -u
bad=0
for kind in "$@"; do
  name=${kind//[^A-Za-z0-9]/}
  phone=$(xcrun simctl create "$name" "$kind" $ios) || { bad=1; continue; }
  picks=(); for t in ${TESTS:-}; do picks+=("-only-testing:$t"); done
  [[ $kind == iPad* && -z ${TESTS:-} ]] && picks=(-only-testing:OntoPaperUITests)
  xcodebuild test-without-building "${common[@]}" -destination "id=$phone" ${picks[@]+"${picks[@]}"} -resultBundlePath "$RUNNER_TEMP/$name.xcresult" > "$out/$name.log" 2>&1 || bad=1
  grep -E ' error: |^Test Case .*(passed|failed)' "$out/$name.log"
  xcrun xcresulttool export attachments --path "$RUNNER_TEMP/$name.xcresult" --output-path "$out/$name"
done
exit $bad
