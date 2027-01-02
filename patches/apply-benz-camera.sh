#!/bin/sh
# Run from the ROM root after repo sync, before starting the build.
set -eu
patch="$(dirname "$(realpath "$0")")/benz-camera-v3.patch"
cd frameworks/native
test "$(git rev-parse --show-toplevel)" = "$(pwd -P)"
if git apply --reverse --check "$patch" 2>/dev/null; then
    echo "Benz camera V3 already applied"
    exit 0
fi
git apply --check --whitespace=error "$patch"
git apply --whitespace=error "$patch"
echo "Applied Benz camera V3"
