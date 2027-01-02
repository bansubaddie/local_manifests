#!/bin/sh
# From the ROM root: sh .repo/local_manifests/patches/apply-benz-camera.sh
# PixelOS-AOSP/android_frameworks_native
# @inferno0230: legacy GraphicBuffer layout and QCOM P010 Venus
# @bheatleyyy: reject incomplete P010 plane layouts
set -eu
patch="$(dirname "$(realpath "$0")")/benz-camera.patch"
sh "$(dirname "$patch")/apply-benz-timestamps.sh"
cd frameworks/native
test "$(git rev-parse --show-toplevel)" = "$(pwd -P)"
remote=https://github.com/PixelOS-AOSP/android_frameworks_native.git
gb=6340cab07107715f694e59d20702d6bfd023542b
venus=8a26ad8ed3a66a6bdb0bf2bfd8405353f081766d
validation=f4c4257d141e544db6975ae677bfe87bed4ba361
base=$(git rev-parse HEAD)
if git log -3 --format=%B | grep -Fq "(cherry picked from commit $validation)" &&
   git apply --reverse --check "$patch" 2>/dev/null; then
    echo "Benz camera already cherry-picked"
    exit 0
fi
git diff --cached --quiet || { echo "Stop: staged changes in frameworks/native"; exit 1; }
git apply --cached --check "$patch" || { echo "Check the native base before picking"; exit 1; }
dirty=false
if ! git diff --quiet; then
    git apply --reverse --check "$patch" || { echo "Stop: local changes"; exit 1; }
    if git show-ref --verify --quiet refs/heads/benz-camera; then
        test "$(git rev-parse refs/heads/benz-camera~3)" = "$base"
        git log -3 --format=%B refs/heads/benz-camera | grep -Fq "(cherry picked from commit $validation)"
        git log -3 --format='%h %an %s' refs/heads/benz-camera
        echo "Existing benz-camera branch preserved."
        exit 0
    fi
    dirty=true
fi
git fetch --no-tags --depth=2 "$remote" "$gb" "$venus" "$validation"
tmp=$(mktemp -d "$(realpath ../../..)/benz-pick.XXXXXXXX")
trap 'git worktree remove "$tmp/native" 2>/dev/null || true; rmdir "$tmp" 2>/dev/null || true' EXIT
git worktree add --detach "$tmp/native" "$base"
(
    cd "$tmp/native"
    if ! git cherry-pick -x "$gb"; then
        # Only resolve the known Android.bp context difference on the tested base.
        test "$(git rev-parse CHERRY_PICK_HEAD)" = "$gb"
        test "$(git diff --name-only --diff-filter=U)" = libs/ui/Android.bp
        test "$(git rev-parse HEAD:libs/ui/Android.bp)" = b2ba9ae5cdc2a550c83baf8752f28efa8e066508
        git restore --source=HEAD --staged --worktree -- libs/ui/Android.bp
        git apply --index --include=libs/ui/Android.bp "$patch"
        GIT_EDITOR=true git cherry-pick --continue
    fi
    git cherry-pick -x "$venus"
    git cherry-pick -x "$validation"
    git apply --reverse --check "$patch"
    git diff --check "$base" HEAD
    GIT_INDEX_FILE="$tmp/check" git read-tree "$base"
    GIT_INDEX_FILE="$tmp/check" git apply --cached "$patch"
    test "$(GIT_INDEX_FILE="$tmp/check" git write-tree)" = "$(git rev-parse HEAD^{tree})"
)
tip=$(git -C "$tmp/native" rev-parse HEAD)
git log -3 --format='%h %an %s' "$tip"
if [ "$dirty" = true ]; then
    git branch benz-camera "$tip"
    echo "Created benz-camera. Existing worktree changes preserved."
else
    test "$(git rev-parse HEAD)" = "$base"
    git merge --ff-only "$tip"
fi
