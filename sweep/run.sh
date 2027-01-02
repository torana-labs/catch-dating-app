#!/usr/bin/env bash
# run.sh <checkout> : takes the standard words (copy:, fieldCopy:, validationCopy:) and the data
# contracts of what can't hold a wrong value (switches, choices, chips, searches) out of every call,
# then the imports nobody reads any more. Run it after a merge, as often as you like.
set -e
here=$(cd "$(dirname "$0")" && pwd); cd "$1"
[ -f .dart_tool/package_config.json ] || { echo "run flutter pub get first"; exit 1; }
folders=$(git ls-files '*.dart' | grep -E '^(apps|packages|widgetbook|test)/' | grep -vE '^packages/catch_ui_lints/' \
  | sed -E 's#^((apps|packages)/[^/]+/[^/]+|widgetbook/[^/]+|test/[^/]+)/.*#\1#' | grep -v '\.dart$' | sort -u)
dart --packages="$PWD/.dart_tool/package_config.json" "$here/drop_args.dart" "$PWD" "$here/plan.json" --write $folders
git diff --name-only --diff-filter=d -- '*.dart' | xargs -r dart format | tail -1
for d in $(git diff --name-only --diff-filter=d -- '*.dart' | sed -E 's#^((apps|packages)/[^/]+|widgetbook|test)/.*#\1#' | sort -u); do
  [ "$d" = test ] && d=.
  echo "== unused imports in $d"; (cd "$d" && dart fix --apply --code=unused_import | tail -1)
done
echo "SWEEP DONE. Left for you: constants and locals nothing reads (_exempt, copy), which the analysis names."
