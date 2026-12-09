#!/usr/bin/env bash
# Smart build number:  max(manual build number, last build + 1)
#
#   manual  = the number after "+" in pubspec.yaml's `version: 1.0.0+N`
#   last    = the highest N among the git tags `build/N` (one is added after
#             every successful CI build, so it is the last number CI used)
#
# So the number never goes backwards or repeats, it only grows by one on its
# own, and raising the "+N" in pubspec.yaml jumps it ahead when you want.
#
# Usage:  build_number.sh [pubspec.yaml]   -> prints the number
# Needs the tags fetched (checkout with fetch-depth: 0).
set -euo pipefail

pubspec="${1:-pubspec.yaml}"

manual=$(sed -nE 's/^version:[[:space:]]*[^+[:space:]]+\+([0-9]+).*/\1/p' "$pubspec" | head -1)
manual="${manual:-0}"

last=$(git tag -l 'build/*' | sed -nE 's#^build/([0-9]+)$#\1#p' | sort -n | tail -1)
last="${last:-0}"

next=$((last + 1))
number=$((manual > next ? manual : next))

echo "manual=$manual last=$last -> $number" >&2
echo "$number"
