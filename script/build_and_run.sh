#!/usr/bin/env bash
set -euo pipefail

case "${1:-run}" in
  run|--verify|--debug|--logs|--telemetry) mode="${1:-run}" ;;
  *) echo "Usage: $0 [--verify|--debug|--logs|--telemetry]" >&2; exit 2 ;;
esac

cd "$(dirname "${BASH_SOURCE[0]}")/.."
derived_data="${ATTUNETION_MAC_DERIVED_DATA:-$HOME/Library/Developer/Xcode/DerivedData/Attunetion-macOS-local}"
app="$derived_data/Build/Products/Debug/Attunetion.app"
executable="$app/Contents/MacOS/Attunetion"

xcodebuild -project Attunetion.xcodeproj -scheme Attunetion \
  -configuration Debug -destination 'platform=macOS' -derivedDataPath "$derived_data" build

running_pids() {
  ps -axo pid=,comm= | awk -v executable="$executable" '
    { pid = $1; sub(/^[[:space:]]*[0-9]+[[:space:]]+/, "") }
    $0 == executable { print pid }
  '
}

while read -r pid; do
  if [[ -n "$pid" ]]; then kill -TERM "$pid"; fi
done < <(running_pids)

if [[ "$mode" == --debug ]]; then
  exec lldb -- "$executable"
fi

/usr/bin/open -n "$app"
case "$mode" in
  --verify)
    for attempt in {1..10}; do
      pids="$(running_pids)"
      if [[ -n "$pids" ]]; then
        echo "Attunetion is running (PID $pids)"
        exit 0
      fi
      sleep 1
    done
    echo "Attunetion did not stay running" >&2
    exit 1
    ;;
  --logs) exec /usr/bin/log stream --info --style compact --predicate 'process == "Attunetion"' ;;
  --telemetry)
    exec /usr/bin/log stream --info --style compact --predicate 'subsystem == "com.nathanfennel.Attunetion"'
    ;;
esac
