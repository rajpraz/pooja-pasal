#!/usr/bin/env bash
# Checks the formula in a throw-away git repository: bash .github/scripts/build_number_test.sh
set -euo pipefail
script="$(cd "$(dirname "$0")" && pwd)/build_number.sh"
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
cd "$dir"; git init -q; git -c user.email=t@t -c user.name=t commit -q --allow-empty -m x

check() { # name expected pubspec-build [last-tags...]
  local name=$1 expected=$2 manual=$3; shift 3
  git tag -l 'build/*' | xargs -r git tag -d >/dev/null
  for t in "$@"; do git tag "build/$t"; done
  printf 'version: 1.0.0+%s\n' "$manual" > pubspec.yaml
  got=$("$script" pubspec.yaml 2>/dev/null)
  [ "$got" = "$expected" ] && echo "ok   $name -> $got" || { echo "FAIL $name: expected $expected, got $got"; exit 1; }
}
check "first ever build"                  1  0
check "first build, manual 1"             1  1
check "manual behind last: last+1"        58 1  57
check "manual equals last: last+1"        58 57 57
check "manual one ahead: manual wins"     58 58 57
check "manual jumps ahead: manual wins"   100 100 57
check "after the jump continues from it"  101 100 100
check "numbers sort numerically, not text" 101 5 100 99 9
echo "all good"
