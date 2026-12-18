#!/usr/bin/env bash
# The App Check provider check: builds one app for an iOS simulator, starts it
# the real way and proves its App Check tokens come from the native
# OutmoreAppCheckProviderFactory in its AppDelegate, not from a default
# provider (the 18 Dec 2026 outage, when every iOS read was refused). The test
# is apps/<role>/integration_test/app_check_provider_test.dart; see
# packages/catch_test_support/lib/app_check/app_check_provider_check.dart.
#
# Usage: tool/ci/ios_app_check_provider_check.sh <dev|prod> <consumer|host>
#
# It uses an iPhone simulator that is already booted, or boots the newest
# available one and shuts it down afterwards. CATCH_IOS_SIMULATOR_UDID picks
# one. Mobile Beta runs it before every TestFlight upload; the merge queue's
# iOS simulator builds and the nightly run it too.
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: tool/ci/ios_app_check_provider_check.sh <dev|prod> <consumer|host>" >&2
  exit 64
fi
environment="$1"
role="$2"
case "$environment" in dev|prod) ;; *) echo "Unsupported environment: $environment" >&2; exit 64 ;; esac
case "$role" in consumer|host) ;; *) echo "Unsupported app role: $role" >&2; exit 64 ;; esac

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
scheme="$(node "$repo_root/tool/platform/resolve_app_target.mjs" \
  --role "$role" --environment "$environment" --fields ios.scheme)"

devices_json="$(xcrun simctl list devices available --json)"
udid="${CATCH_IOS_SIMULATOR_UDID:-}"
if [[ -z "$udid" ]]; then
  # A booted iPhone first, else an iPhone on the newest iOS runtime.
  udid="$(node -e '
    const {devices} = JSON.parse(require("fs").readFileSync(0, "utf8"));
    const version = (runtime) => (runtime.match(/iOS-(\d+)-(\d+)/u) ?? [0, 0, 0]).slice(1).map(Number);
    const phones = Object.entries(devices)
      .filter(([runtime]) => runtime.includes(".iOS-"))
      .flatMap(([runtime, list]) => list.filter((d) => d.name.startsWith("iPhone")).map((d) => ({...d, v: version(runtime)})))
      .sort((a, b) => b.v[0] - a.v[0] || b.v[1] - a.v[1]);
    const pick = phones.find((d) => d.state === "Booted") ?? phones[0];
    if (pick) process.stdout.write(pick.udid);
  ' <<<"$devices_json")"
fi
if [[ -z "$udid" ]]; then
  echo "No available iPhone simulator. Install an iOS simulator runtime in Xcode." >&2
  exit 1
fi

booted_here=false
if ! xcrun simctl list devices booted | grep -q "$udid"; then
  echo "Booting iPhone simulator $udid."
  xcrun simctl boot "$udid"
  booted_here=true
fi
cleanup() {
  if [[ "$booted_here" == true ]]; then
    xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT
xcrun simctl bootstatus "$udid" -b >/dev/null

echo "App Check provider check: $role ($environment, scheme $scheme) on simulator $udid."
"$repo_root/tool/flutter_with_env.sh" "$environment" --role "$role" \
  test integration_test/app_check_provider_test.dart \
  -d "$udid" --flavor "$scheme"
