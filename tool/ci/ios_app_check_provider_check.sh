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
probe_app=""
probe_log=""
cleanup() {
  if [[ -n "$probe_log" ]]; then
    rm -f -- "$probe_log"
  fi
  if [[ -n "$probe_app" ]]; then
    rm -rf -- "$probe_app"
  fi
  if [[ "$booted_here" == true ]]; then
    xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT
xcrun simctl bootstatus "$udid" -b >/dev/null

probe="integration_test/app_check_provider_probe.dart"
result_file="app_check_provider_probe.json"
project_root="$(node "$repo_root/tool/platform/resolve_app_target.mjs" \
  --role "$role" --environment "$environment" --fields projectRoot)"

echo "App Check provider check: $role ($environment, scheme $scheme) on simulator $udid."
# A debug simulator build of the probe: the app's real entrypoint, then a
# forced App Check refresh (packages/catch_test_support/lib/app_check/).
# tool/flutter_with_env.sh names the probe in XCODE_XCCONFIG_FILE, so the
# flavor configuration's own FLUTTER_TARGET (main_<env>.dart) does not win.
"$repo_root/tool/flutter_with_env.sh" "$environment" --role "$role" \
  build ios --debug --simulator --no-codesign -t "$probe"

# The newest app there is the one just built; it is removed on exit so the
# probe is never mistaken for the app.
app_path="$(ls -td "$repo_root/$project_root/build/ios/iphonesimulator/"*.app 2>/dev/null | head -n 1)"
if [[ -z "$app_path" ]]; then
  echo "The probe build left no simulator app in $project_root/build/ios/iphonesimulator." >&2
  exit 1
fi
probe_app="$app_path"
bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app_path/Info.plist")"

xcrun simctl terminate "$udid" "$bundle_id" >/dev/null 2>&1 || true
xcrun simctl install "$udid" "$app_path"
container="$(xcrun simctl get_app_container "$udid" "$bundle_id" data)"
rm -f "$container/tmp/$result_file"
# The probe's own lines (progress and result, never a token) from the app's
# log, in case the result file is not written.
probe_log="$(mktemp)"
xcrun simctl spawn "$udid" log stream --style compact --level info \
  --predicate 'eventMessage CONTAINS "App Check provider probe:"' >"$probe_log" 2>/dev/null &
log_pid=$!
sleep 2
xcrun simctl launch "$udid" "$bundle_id" >/dev/null

# The probe allows itself a minute for Firebase and 45 s for the refresh.
deadline_seconds="${CATCH_PROVIDER_CHECK_DEADLINE_SECONDS:-240}"
waited=0
result=""
while ((waited < deadline_seconds)); do
  if [[ -s "$container/tmp/$result_file" ]]; then
    result="$(<"$container/tmp/$result_file")"
    break
  fi
  logged="$(sed -n 's/.*App Check provider probe: result //p' "$probe_log" | tail -n 1)"
  if [[ -n "$logged" ]]; then
    result="$logged"
    break
  fi
  sleep 2
  waited=$((waited + 2))
done
xcrun simctl terminate "$udid" "$bundle_id" >/dev/null 2>&1 || true
kill "$log_pid" 2>/dev/null || true
wait "$log_pid" 2>/dev/null || true
echo "Probe lines from the app's log:"
sed -n 's/.*\(App Check provider probe: .*\)/  \1/p' "$probe_log"

status=0
if [[ -z "$result" ]] &&
  ! grep -q 'App Check provider probe: launching the app' "$probe_log"; then
  # Only the probe writes a result or these lines: the app ran another
  # entrypoint than the one it was built with, which is what happens when a
  # flavor's FLUTTER_TARGET wins (see tool/flutter_with_env.sh).
  echo "The simulator app did not run the probe target $probe; it ran another entrypoint." >&2
  status=1
elif [[ -z "$result" ]]; then
  echo "The App Check provider probe gave no result within ${deadline_seconds}s." >&2
  status=1
else
  echo "Probe result: $result"
  if ! node -e '
    const r = JSON.parse(process.argv[1]);
    process.exit(!r.error && Number.isInteger(r.before) && Number.isInteger(r.after) && r.after > r.before ? 0 : 1);
  ' "$result"; then
    cat >&2 <<'MESSAGE'
The App Check token requests Dart forced after activate() did not reach
OutmoreSimulatorAppCheckProvider, so the App Check instance in use was not made
by OutmoreAppCheckProviderFactory. Check that the app's AppDelegate still calls
AppCheck.setAppCheckProviderFactory first in didFinishLaunching, and whether a
Flutter or Firebase upgrade now creates the App Check instance before it. A
device build like this would use DeviceCheck and every Firestore read would be
refused (18 Dec 2026).
MESSAGE
    status=1
  fi
fi

if ((status != 0)); then
  # The app's own native lines (Flutter, Firebase, the app) since launch.
  # Lines naming a token are left out, so no debug token is ever printed.
  echo "::group::App log on simulator $udid (token lines omitted)"
  xcrun simctl spawn "$udid" log show --style compact --last "$((waited / 60 + 2))m" \
    --predicate "processImagePath CONTAINS \"/Containers/Bundle/Application/\" AND NOT (subsystem BEGINSWITH \"com.apple.\")" \
    2>/dev/null | grep -v -i 'token' | tail -n 200 || true
  echo "::endgroup::"
fi
exit "$status"
