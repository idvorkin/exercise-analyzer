#!/usr/bin/env bash
set -euo pipefail
[ "$#" -eq 3 ] || { echo "usage: stamp-build-number.sh <repo> <source plist> <output plist>" >&2; exit 64; }
repo=${1:?the repository}
source_plist=${2:?the source plist}
output_plist=${3:?the output plist}

version=${CURRENT_PROJECT_VERSION:-}
if [ -z "$version" ]; then
  shallow=$(git -C "$repo" rev-parse --is-shallow-repository)
  if [ "$shallow" = true ]; then
    version=1
    echo "stamp-build-number: a shallow clone uses CFBundleVersion 1"
  else
    version=$(git -C "$repo" rev-list --count HEAD)
  fi
fi

plutil -insert CFBundleVersion -string "$version" -o "$output_plist" "$source_plist"
