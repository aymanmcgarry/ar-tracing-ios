#!/bin/bash
# Looks for things that must not be in the app: test switches, sample data, placeholders, strangers' code, secret uses of the phone.
#   tools/look-inside.sh [path to OntoPaper.app]     Without a path it only reads the source, which works on Linux too.
set -uo pipefail
cd "$(dirname "$0")/.."
bad=0
no() { echo "NOT OK: $1"; bad=1; }
ok() { echo "ok: $1"; }

# Apple wants these declared in PrivacyInfo.xcprivacy. The app only uses UserDefaults, and says so.
if grep -rnE 'systemUptime|mach_absolute_time|creationDate|modificationDate|volumeAvailableCapacity|systemFreeSize|activeInputModes' OntoPaper --include='*.swift'; then no "uses something the privacy file doesn't mention"; else ok "privacy file matches the code"; fi
# Nothing leaves the phone.
if grep -rnE 'URLSession|NWConnection|URLRequest|WKWebView|CloudKit|import Network' OntoPaper --include='*.swift'; then no "talks to the internet"; else ok "no code that talks to the internet"; fi
kits=$(grep -rhoE '^(@preconcurrency )?import [A-Za-z]+' OntoPaper --include='*.swift' | awk '{print $NF}' | sort -u | xargs)
for kit in $kits; do case $kit in AVFoundation|AVKit|CoreGraphics|CoreImage|CoreMotion|CryptoKit|Foundation|ImageIO|Observation|Photos|PhotosUI|StoreKit|SwiftUI|UIKit|Vision|simd|CoreVideo|CoreMedia) ;; *) no "imports $kit";; esac; done
ok "only Apple's own frameworks: $kits"
if grep -rniE 'example\.com|lorem|TODO|FIXME' OntoPaper --include='*.swift'; then no "a placeholder is left"; else ok "no placeholders"; fi
if grep -rnE '\$[0-9]+|4\.99' OntoPaper --include='*.swift' | grep -vE '\$0'; then no "a price is typed into the app"; else ok "no price typed into the app"; fi

# App Store Connect takes 30 letters for the plan's name and 45 for its description.
if python3 - <<'PY'
import json, sys
plans = [plan for group in json.load(open("OntoPaper.storekit"))["subscriptionGroups"] for plan in group["subscriptions"]]
sys.exit(any(len(text["displayName"]) > 30 or len(text["description"]) > 45 for plan in plans for text in plan["localizations"]))
PY
then ok "plan name and description fit"; else no "plan name or description is too long"; fi

python3 tools/words.py || bad=1
python3 tools/next-pictures.py || bad=1

app=${1:-}
if [[ -n $app ]]; then
  for word in freshStart cameraRefused noPlanPage DEMO_PAPER DEMO_DRAWN DEMO_PHOTO PretendPaper example.com; do
    if strings -a "$app/OntoPaper" | grep -q -- "$word"; then no "'$word' is in the finished app"; else ok "'$word' isn't in the finished app"; fi
  done
  if find "$app" -name '*.storekit' -o -name 'paper.jpg' -o -name 'drawn.jpg' -o -name 'toy-car.png' -o -name '*.xctest' | grep .; then no "test files are in the finished app"; else ok "no test files"; fi
  [[ -d $app/Frameworks ]] && ls "$app/Frameworks" && no "it carries other frameworks"
  [[ -f $app/PrivacyInfo.xcprivacy ]] && ok "privacy file is inside" || no "privacy file is missing"
  # The app holds the pictures it shows, and none that wait for a later update.
  shown=$(grep -c '"id"' OntoPaper/Resources/catalog.json); inside=$(find "$app/Pictures" -name '*.webp' | wc -l | xargs)
  if [[ $shown == "$inside" ]]; then ok "$inside pictures, all of them shown"; else no "$inside pictures inside, but $shown are shown"; fi
  # Translations wait until a fluent reader has checked them and the English page does well.
  if find "$app" -name '*.lproj' ! -name 'en.lproj' ! -name 'Base.lproj' | grep .; then no "unreleased languages are in the finished app"; else ok "only English"; fi
  # Every link in the app has to open.
  for link in $(grep -oE 'https://[^"]+' OntoPaper/Start/Facts.swift); do
    # Behind this one lies a sign-in page that only answers browsers, so it is enough that Apple leads there. A screen test opens it in Safari.
    if [[ $link == https://apps.apple.com/account/subscriptions ]]; then
      if curl -s -o /dev/null --max-time 30 -w '%{redirect_url}' "$link" | grep -q '^https://account.apple.com/.*subscriptions'; then ok "leads to Apple's list: $link"; else no "doesn't lead to Apple's list: $link"; fi
      continue
    fi
    if curl -sfL -o /dev/null --max-time 30 "$link"; then ok "opens: $link"; else no "doesn't open: $link"; fi
  done
  du -sh "$app"
fi
exit $bad
