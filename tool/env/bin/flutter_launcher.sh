#!/bin/bash
# Catch Flutter launcher 1
# Installed as `flutter` and `dart`, ahead of any SDK on PATH, so a bare command
# opens the Flutter that the current checkout's tool/ci/toolchain.env pins.
# Outside a project with a pin it opens the machine's default, as before.
#
#   node tool/env/check_setup.mjs --launchers   # install or update it
#
# It runs before every flutter and dart command, so the usual path starts no
# other program. tool/env/pinned_toolchain.mjs has the same rules for Node; it
# knows this file by the second line.

set -f
name=${0##*/}

is_launcher() {
  local line=
  { IFS= read -r -n 200 line; IFS= read -r -n 200 line; } <"$1" 2>/dev/null
  [[ $line == "# Catch Flutter launcher "* ]]
}

# The machine's default: the first command of this name that isn't a launcher.
default=
IFS=:
for folder in $PATH; do
  file=$folder/$name
  if [[ -n $folder && -f $file && -x $file ]] && ! is_launcher "$file"; then
    default=$file
    break
  fi
done
unset IFS

# The nearest pin, from this folder up.
version=
folder=$(pwd -P 2>/dev/null)
while :; do
  if [[ -f $folder/tool/ci/toolchain.env ]]; then
    while read -r line || [[ -n $line ]]; do
      if [[ $line == FLUTTER_VERSION=* ]]; then
        version=${line#*=}
        version=${version%$'\r'}
      fi
    done <"$folder/tool/ci/toolchain.env"
  fi
  [[ -n $version || -z $folder ]] && break
  folder=${folder%/*}
done

if [[ -z $version ]]; then
  if [[ -z $default ]]; then
    echo "There is no default $name on this machine's PATH, and this folder isn't in a project that pins one." >&2
    exit 127
  fi
  exec "$default" "$@"
fi

# A folder's name is no proof of its version, so its files are read.
has_version() {
  local line pattern='"frameworkVersion": *"([^"]+)"'
  [[ -n $1 && -x $1/bin/$name ]] || return 1
  if [[ -f $1/bin/cache/flutter.version.json ]]; then
    while read -r line || [[ -n $line ]]; do
      if [[ $line =~ $pattern ]]; then
        [[ ${BASH_REMATCH[1]} == "$version" ]]
        return
      fi
    done <"$1/bin/cache/flutter.version.json"
  fi
  if [[ -s $1/version ]]; then
    read -r line <"$1/version"
    [[ $line == "$version" ]]
    return
  fi
  # Both files are gone after Flutter ran inside a Git hook; the tag remains.
  [[ -e $1/.git ]] || return 1
  [[ $(unset "${!GIT_@}"; git -C "$1" describe --tags --exact-match HEAD 2>/dev/null) == "$version" ]]
}

find_sdk() {
  for sdk in "$@"; do
    has_version "$sdk" && return 0
  done
  return 1
}

# The SDK folder a command belongs to, through any links.
sdk_folder() {
  local file=$1 target
  while [[ -h $file ]]; do
    target=$(readlink "$file")
    [[ $target == /* ]] || target=${file%/*}/$target
    file=$target
  done
  (cd -P "${file%/*}/.." 2>/dev/null && pwd -P)
}

named=${default%/bin/*}
if ! find_sdk "$CATCH_FLUTTER_ROOT" "$FLUTTER_ROOT" "$named" "${named%/*}/flutter-$version" \
  "$HOME/fvm/versions/$version" "$HOME/.fvm/versions/$version"; then
  beside=$(sdk_folder "$0")
  linked=
  [[ -n $default ]] && linked=$(sdk_folder "$default")
  if ! find_sdk "${beside%/*}/flutter-$version" "$linked" "${linked%/*}/flutter-$version"; then
    echo "This project needs Flutter $version, which isn't on this machine: install it in" \
      "${beside%/*}/flutter-$version, or set CATCH_FLUTTER_ROOT to its folder." >&2
    exit 127
  fi
fi

# Inside a Git hook these point at this project, and Flutter would read its
# commit as the SDK's own. Git finds the project from the folder without them.
unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR

# What machineSettings() in pinned_toolchain.mjs corrects on a Mac.
if [[ $OSTYPE == darwin* ]]; then
  [[ -z $LC_ALL$LC_CTYPE$LANG ]] && export LANG=en_US.UTF-8
  [[ $TMPDIR == /var/* && -d /private$TMPDIR ]] && export TMPDIR=/private${TMPDIR%/}
fi

# What this command starts uses the same SDK, in whatever folder it runs.
[[ $PATH == "$sdk/bin:"* ]] || export PATH="$sdk/bin:$PATH"
exec "$sdk/bin/$name" "$@"
