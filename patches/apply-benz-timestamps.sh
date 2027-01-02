#!/bin/sh
# PixelOS-AOSP/android_frameworks_av, @realahnet. Keep the original author with -x.
set -eu
cd frameworks/av
test "$(git rev-parse --show-toplevel)" = "$(pwd -P)"
src=3ceeff811ea905a158a01558a5ceec6fa233ce7f
bp=services/camera/libcameraservice/Android.bp
cpp=services/camera/libcameraservice/device3/Camera3Stream.cpp
git diff --quiet HEAD -- "$bp" "$cpp" || { echo "Local camera changes found. Stopping."; exit 1; }
if grep -q 'DALLOW_NONINCREASING_TIMESTAMPS' "$bp" && grep -q '#ifdef ALLOW_NONINCREASING_TIMESTAMPS' "$cpp"; then
    echo "Camera timestamp support already present"
    exit 0
fi
git diff --cached --quiet || { echo "Staged changes in frameworks/av. Stopping."; exit 1; }
base=$(git rev-parse HEAD)
git fetch --no-tags --depth=2 https://github.com/PixelOS-AOSP/android_frameworks_av.git "$src"
tmp=$(mktemp -d)
trap 'git worktree remove --force "$tmp/av" 2>/dev/null || true; rmdir "$tmp" 2>/dev/null || true' EXIT
git worktree add --detach "$tmp/av" "$base"
(
    cd "$tmp/av"
    if ! git cherry-pick -x "$src"; then
        test "$(git rev-parse CHERRY_PICK_HEAD)" = "$src"
        test "$(git diff --name-only --diff-filter=U)" = "$bp"
        test "$(git rev-parse "HEAD:$bp")" = 9d412fc1368da8d72817f9ef322d93caccd92f06
        git restore --source=HEAD --staged --worktree -- "$bp"
        # Insert the original select after DerpFest's existing camera flags.
        git show "$src:$bp" | grep -F -A2 'select(soong_config_variable("camera", "allow_nonincreasing_timestamps")' > "$tmp/flags"
        test "$(wc -l < "$tmp/flags")" = 3
        sed -i "147r $tmp/flags" "$bp"
        git add -- "$bp"
        GIT_EDITOR=true git cherry-pick --continue
    fi
    grep -q 'DALLOW_NONINCREASING_TIMESTAMPS' "$bp"
    grep -q '#ifdef ALLOW_NONINCREASING_TIMESTAMPS' "$cpp"
    git diff --check "$base" HEAD
)
test "$(git rev-parse HEAD)" = "$base"
git merge --ff-only "$(git -C "$tmp/av" rev-parse HEAD)"
