#!/usr/bin/env bash
# The App Check provider check: builds one app for an iOS simulator, starts it
# the real way and proves its App Check tokens come from the native
# OutmoreAppCheckProviderFactory in its AppDelegate, not from a default
# provider (the 18 Dec 2026 outage, when every iOS read was refused). The test
# is apps/<role>/integration_test/app_check_provider_test.dart; see
# packages/catch_test_support/lib/app_check/app_check_provider_check.dart.
#
# Usage: tool/ci/ios_app_check_provider_check.sh <dev|prod> <consumer|host>
#        tool/ci/ios_app_check_provider_check.sh --self-test
#
# It uses an iPhone simulator that is already booted, or boots the newest
# available one and shuts it down afterwards. CATCH_IOS_SIMULATOR_UDID picks
# one. Mobile Beta runs it before every TestFlight upload; the merge queue's
# iOS simulator builds and the nightly run it too.
set -euo pipefail

# Prints the UDID of a booted iPhone simulator, else of an iPhone on the
# newest iOS runtime, from `xcrun simctl list devices available --json`.
pick_simulator() {
  node -e '
    const {devices} = JSON.parse(require("fs").readFileSync(0, "utf8"));
    const version = (runtime) => (runtime.match(/iOS-(\d+)-(\d+)/u) ?? [0, 0, 0]).slice(1).map(Number);
    const phones = Object.entries(devices)
      .filter(([runtime]) => runtime.includes(".iOS-"))
      .flatMap(([runtime, list]) => list.filter((d) => d.name.startsWith("iPhone")).map((d) => ({...d, v: version(runtime)})))
      .sort((a, b) => b.v[0] - a.v[0] || b.v[1] - a.v[1]);
    const pick = phones.find((d) => d.state === "Booted") ?? phones[0];
    if (pick) process.stdout.write(pick.udid);
  '
}

# Returns 64 with a usage message unless the arguments are
# <dev|prod> <consumer|host>.
validate_args() {
  if [[ $# -ne 2 ]]; then
    echo "Usage: tool/ci/ios_app_check_provider_check.sh <dev|prod> <consumer|host>" >&2
    return 64
  fi
  case "$1" in dev|prod) ;; *) echo "Unsupported environment: $1" >&2; return 64 ;; esac
  case "$2" in consumer|host) ;; *) echo "Unsupported app role: $2" >&2; return 64 ;; esac
}

if [[ "${1:-}" == --self-test ]]; then
  # Argument checks and simulator choice, without Xcode or a simulator.
  fail() { echo "self-test failed: $*" >&2; exit 1; }
  for args in "" "prod" "staging host" "prod web" "prod host extra"; do
    # shellcheck disable=SC2086
    if validate_args $args 2>/dev/null; then fail "accepted '$args'"; fi
  done
  validate_args prod host || fail "refused 'prod host'"
  devices='{"devices":{
    "com.apple.CoreSimulator.SimRuntime.iOS-18-6":[{"udid":"OLD","name":"iPhone 16","state":"Shutdown"}],
    "com.apple.CoreSimulator.SimRuntime.iOS-26-5":[{"udid":"IPAD","name":"iPad Pro","state":"Booted"},
      {"udid":"NEW","name":"iPhone 17","state":"Shutdown"}],
    "com.apple.CoreSimulator.SimRuntime.watchOS-26-0":[{"udid":"WATCH","name":"Apple Watch","state":"Booted"}]}}'
  [[ "$(pick_simulator <<<"$devices")" == NEW ]] || fail "did not pick the newest iPhone"
  booted="${devices/\"OLD\",\"name\":\"iPhone 16\",\"state\":\"Shutdown\"/\"OLD\",\"name\":\"iPhone 16\",\"state\":\"Booted\"}"
  [[ "$(pick_simulator <<<"$booted")" == OLD ]] || fail "did not prefer a booted iPhone"
  [[ -z "$(pick_simulator <<<'{"devices":{}}')" ]] || fail "picked a simulator from none"
  echo "ios_app_check_provider_check.sh self-test passed."
  exit 0
fi

validate_args "$@" || exit $?
environment="$1"
role="$2"

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
scheme="$(node "$repo_root/tool/platform/resolve_app_target.mjs" \
  --role "$role" --environment "$environment" --fields ios.scheme)"

devices_json="$(xcrun simctl list devices available --json)"
udid="${CATCH_IOS_SIMULATOR_UDID:-}"
if [[ -z "$udid" ]]; then
  # A booted iPhone first, else an iPhone on the newest iOS runtime.
  udid="$(pick_simulator <<<"$devices_json")"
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

# The build, install and test, with a deadline: a hung run fails here with the
# app's own log instead of using up the job.
deadline_seconds="${CATCH_PROVIDER_CHECK_DEADLINE_SECONDS:-1200}"
echo "App Check provider check: $role ($environment, scheme $scheme) on simulator $udid."
"$repo_root/tool/flutter_with_env.sh" "$environment" --role "$role" \
  test integration_test/app_check_provider_test.dart \
  -d "$udid" --flavor "$scheme" --reporter expanded &
test_pid=$!
waited=0
while kill -0 "$test_pid" 2>/dev/null && ((waited < deadline_seconds)); do
  sleep 5
  waited=$((waited + 5))
done
status=0
if kill -0 "$test_pid" 2>/dev/null; then
  echo "The App Check provider check did not finish within ${deadline_seconds}s; stopping it." >&2
  pkill -TERM -P "$test_pid" 2>/dev/null || true
  kill -TERM "$test_pid" 2>/dev/null || true
  sleep 5
  pkill -KILL -P "$test_pid" 2>/dev/null || true
  kill -KILL "$test_pid" 2>/dev/null || true
  status=124
else
  wait "$test_pid" || status=$?
fi

if ((status != 0)); then
  # The app's native log since the check started, for the failure: Firebase
  # App Check, Flutter and the app's own lines. Lines naming a token are left
  # out, so no debug token is ever printed.
  echo "::group::App log on simulator $udid during the check (token lines omitted)"
  xcrun simctl spawn "$udid" log show --style compact --last "$((waited / 60 + 2))m" \
    --predicate 'processImagePath CONTAINS "/Containers/Bundle/Application/"' 2>/dev/null |
    grep -v -i 'token' | tail -n 300 || true
  echo "::endgroup::"
fi
exit "$status"
