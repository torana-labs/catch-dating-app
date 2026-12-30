#!/usr/bin/env bash

set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: bash tool/git/bootstrap_worktree.sh --target root|functions|flutter|all

Install only the dependencies needed by a fresh Catch Git worktree.
Select all explicitly only when all three families are needed, in this order:
  1. root npm workspace dependencies
  2. Firebase Functions npm dependencies
  3. Flutter/Dart packages
USAGE
}

if [[ ${1:-} == "--help" || ${1:-} == "help" ]]; then
  usage
  exit 0
fi

if [[ $# -eq 2 && $1 == "--target" ]]; then
  target=$2
else
  usage >&2
  exit 64
fi
case "$target" in
  all|root|functions|flutter) ;;
  *) usage >&2; exit 64 ;;
esac

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
repo_root="$(git -C "$script_dir/../.." rev-parse --show-toplevel)"

required_paths=()
if [[ $target == all || $target == root ]]; then
  required_paths+=(package.json package-lock.json)
fi
if [[ $target == all || $target == functions ]]; then
  required_paths+=(functions/package.json functions/package-lock.json)
fi
if [[ $target == all || $target == flutter ]]; then
  required_paths+=(pubspec.yaml pubspec.lock)
fi
for required_path in "${required_paths[@]}"; do
  if [[ ! -f "$repo_root/$required_path" ]]; then
    echo "Worktree bootstrap requires $required_path." >&2
    exit 1
  fi
done

# The Flutter this project pins, wherever this machine keeps it.
if [[ $target == all || $target == flutter ]]; then
  toolchain="$(cd "$repo_root" && node tool/env/pinned_toolchain.mjs --shell)"
  eval "$toolchain"
fi

# The schema contract outputs and the catch_ui export list aren't tracked, and
# every family reads them.
functions_installed=false
contracts_generated=false
generate_contracts() {
  $contracts_generated && return 0
  (
    cd "$repo_root"
    $functions_installed || npm --prefix functions ci
    npm run generate:contracts
    node tool/design/generate_catch_ui_barrel.mjs
  )
  functions_installed=true
  contracts_generated=true
}

if [[ $target == all || $target == root ]]; then
  echo "==> Installing root npm workspace dependencies"
  (
    cd "$repo_root"
    npm ci
  )
  generate_contracts
  (
    cd "$repo_root"
    npm --workspace catch-admin run generate
  )
fi

if [[ $target == all || $target == functions ]]; then
  echo "==> Installing Firebase Functions dependencies"
  if ! $functions_installed; then
    (
      cd "$repo_root/functions"
      npm ci
    )
    functions_installed=true
  fi
  generate_contracts
  (
    cd "$repo_root/functions"
    npm run generate
  )
fi

if [[ $target == all || $target == flutter ]]; then
  echo "==> Resolving Flutter dependencies"
  (
    cd "$repo_root"
    flutter pub get
    # Its own package, outside the workspace: the widget checks run from it.
    dart pub get -C tool/widget_dedupe
  )
  generate_contracts
fi

echo "Worktree bootstrap complete."
