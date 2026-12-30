#!/bin/bash
# Builds the app once, then tests it on each device in PLAN. Runs on GitHub's Mac.
#   PLAN="iPhone 17 @ 26.2; iPad (A16) @ 26.2 : OntoPaperUITests/TracingStoryTests"
# LanguageTests and ArabicTests get their own build, with the translations that aren't released yet. Put them last.
# Without names after the colon, everything runs except the 15 minutes of random tapping.
set -uo pipefail
export DEVELOPER_DIR=$(ls -d /Applications/Xcode_"${XCODE}".app)
out=$RUNNER_TEMP/report; mkdir -p "$out"
common=(-project OntoPaper.xcodeproj -scheme OntoPaper -derivedDataPath "$RUNNER_TEMP/made")
leaveout=(-skip-testing:OntoPaperUITests/RandomTapsTests -skip-testing:OntoPaperUITests/LanguageTests -skip-testing:OntoPaperUITests/ArabicTests -skip-testing:OntoPaperUITests/StorePicturesTests)
xcrun simctl list runtimes > "$out/simulators.txt"
xcodegen generate
if ! xcodebuild build-for-testing "${common[@]}" -destination 'generic/platform=iOS Simulator' ARCHS=arm64 CODE_SIGNING_ALLOWED=NO > "$out/build.log" 2>&1; then
  grep -E 'error:' "$out/build.log" | sort -u; exit 1
fi
grep -E 'OntoPaper.*warning:' "$out/build.log" | sort -u
bad=0
# The simulator leaves out the real camera code. This is the app as customers get it, only unsigned.
if xcodebuild build "${common[@]}" -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO > "$out/device.log" 2>&1; then
  tools/look-inside.sh "$RUNNER_TEMP/made/Build/Products/Release-iphoneos/OntoPaper.app" | tee "$out/inside.log" || bad=1
else grep -E 'error:' "$out/device.log" | sort -u; bad=1; fi

while IFS= read -r line; do
  [[ -z ${line// } ]] && continue
  device=${line%%:*}; tests=; [[ $line == *:* ]] && tests=${line#*:}
  kind=$(xargs <<< "${device%@*}"); ios=$(xargs <<< "${device#*@}")
  name=${kind//[^A-Za-z0-9]/}-$ios
  # The same phone can come twice in one plan.
  [[ -e $out/$name ]] && name+=-again
  # Some phones, such as the iPhone Duo, come with an iOS of their own.
  phone=; for own in $(xcrun simctl list runtimes | grep -oE "com\.apple\.CoreSimulator\.SimRuntime\.iOS-${ios//./-}(-iPhone[0-9-]+)?$"); do
    phone=$(xcrun simctl create "$name" "$kind" "$own") && break
  done
  [[ -n $phone ]] || { echo "no $kind with iOS $ios"; bad=1; continue; }
  # A full battery and a tidy clock, as Apple wants on store pictures.
  xcrun simctl bootstatus "$phone" -b > /dev/null
  xcrun simctl status_bar "$phone" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
  picks=(); for t in $tests; do picks+=("-only-testing:$t"); done
  [[ -z ${tests// } ]] && picks=("${leaveout[@]}")
  echo "== $kind, iOS $ios"
  rm -rf /tmp/onto-paper-pictures; mkdir -p /tmp/onto-paper-pictures "$out/$name"
  if [[ $tests =~ LanguageTests|ArabicTests && ! -d $RUNNER_TEMP/languages ]]; then
    xcodegen generate --spec project-languages.yml
    common=(-project OntoPaper.xcodeproj -scheme OntoPaper -derivedDataPath "$RUNNER_TEMP/languages")
    xcodebuild build-for-testing "${common[@]}" -destination 'generic/platform=iOS Simulator' ARCHS=arm64 CODE_SIGNING_ALLOWED=NO > "$out/languages.log" 2>&1 \
      || { grep -E 'error:' "$out/languages.log" | sort -u; exit 1; }
  fi
  # In the first minutes after a simulator starts, Apple's test store often doesn't answer. A failed test gets one more try, and the list shows both.
  xcodebuild test-without-building "${common[@]}" -destination "id=$phone" "${picks[@]}" -retry-tests-on-failure -test-iterations 2 -test-timeouts-enabled YES -default-test-execution-time-allowance 480 -maximum-test-execution-time-allowance 1200 -resultBundlePath "$RUNNER_TEMP/$name.xcresult" > "$out/$name.log" 2>&1 || bad=1
  grep -E ' error: |^Test Case .*(passed|failed|skipped)' "$out/$name.log"
  xcrun xcresulttool export attachments --path "$RUNNER_TEMP/$name.xcresult" --output-path "$RUNNER_TEMP/$name" > /dev/null
  # The copies the tests made themselves, should Xcode have lost its own.
  cp /tmp/onto-paper-pictures/*.png "$out/$name/" 2>/dev/null
  # Our own pictures and what the app looked like at a failure. The films are far too large to keep.
  [[ -f $RUNNER_TEMP/$name/manifest.json ]] && python3 - "$RUNNER_TEMP/$name" "$out/$name" <<'PY'
import json, shutil, sys
start, end = sys.argv[1:]
for test in json.load(open(start + "/manifest.json")):
    for file in test["attachments"]:
        words = file["suggestedHumanReadableName"]
        story = test["testIdentifier"].split("/")[-1].strip("()")
        if words.startswith("step-"): shutil.copy(f"{start}/{file['exportedFileName']}", f"{end}/{words.split('_')[0]}.{words.split('.')[-1]}")
        elif words.startswith("App UI hierarchy") or (file.get("isAssociatedWithFailure") and words.endswith(".png")):
            shutil.copy(f"{start}/{file['exportedFileName']}", f"{end}/failed-{story}-{file['exportedFileName'][:8]}.{file['exportedFileName'].split('.')[-1]}")
PY
  xcrun simctl delete "$phone"
done <<< "${PLAN//;/$'\n'}"
exit $bad
