#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cat > "$work/main.swift" <<'SWIFT'
import Foundation
let host = "https://attunetion.nathanfennel.com"
let positive = [host+"/start.html", "dailyintentions://new"]
for link in positive { precondition(IntentionLink(url: URL(string: link)!) == .new, link) }
let id = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
precondition(IntentionLink(url: URL(string:"dailyintentions://intention/\(id.uuidString)")!) == .existing(id))
let negative = [host, host+"/", host+"/support.html", host+"/legal/privacy-policy.html",host+"/api/intentions/\(id)",host+"/intention/\(id)",host+"/start.html?text=private",host+"/start.html#fragment",host+"/start.html/",host+"/%73tart.html",host+"/Start.html", "http://attunetion.nathanfennel.com/start.html", "https://attunetion.nathanfennel.com:443/start.html", "https://attunetion.nathanfennel.com.evil.example/start.html", "https://evil@attunetion.nathanfennel.com/start.html", "https://attunetion%2enathanfennel.com/start.html", "https://attunetion.nathanfennel.com@evil.example/start.html", "dailyintentions://new?text=private", "dailyintentions://intention/not-a-uuid"]
for link in negative { precondition(IntentionLink(url: URL(string: link)!) == nil, link) }
print("Passed \(positive.count + negative.count + 1) pure parser cases")
SWIFT
swiftc Attunetion/Utilities/IntentionLink.swift "$work/main.swift" -o "$work/check"
"$work/check"
python3 - <<'PY'
import plistlib,pathlib
root=pathlib.Path('Attunetion'); base=plistlib.loads((root/'Attunetion.entitlements').read_bytes()); new=plistlib.loads((root/'AttunetionUniversalLinks.entitlements').read_bytes())
assert new.pop('com.apple.developer.associated-domains')==['applinks:attunetion.nathanfennel.com'];assert base==new
project=pathlib.Path('Attunetion.xcodeproj/project.pbxproj').read_text();assert project.count('"CODE_SIGN_ENTITLEMENTS[sdk=iphone*]" = Attunetion/AttunetionUniversalLinks.entitlements;')==2
print('iOS main target only; existing watch, widget and other platform entitlement paths unchanged')
PY
