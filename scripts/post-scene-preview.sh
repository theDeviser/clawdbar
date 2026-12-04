#!/bin/bash
# Post a scene's preview into its pitch issue, so the pitcher can watch it.
#
#   scripts/post-scene-preview.sh <issue> <scene-id>     (or: make scene-post ISSUE=42 SCENE=fishing)
#
# gh can't upload images to a comment, so this renders the scene
# (make scene-preview), commits build/scene-preview/<id>.gif and .png to the
# orphan branch "scene-previews" as <issue>/<id>.gif and .png, pushes it, and
# comments on the issue with the GIF embedded, a link to the key frames and
# the bubble/beat/sound listing. It works in a temporary git worktree, so your
# current branch, index and working tree are never touched.
#
#   SEED=n       render that ending (as in make scene-preview)
#   NO_RENDER=1  post what's already in build/scene-preview/ (the listing comes
#                from <id>.txt there, if present)
#   REMOTE=name  push to this remote (default: origin)
#   DRY_RUN=1    do everything locally, but print the push and the comment
#                instead of sending them
set -euo pipefail

usage() { echo "usage: $0 <issue-number> <scene-id>" >&2; exit 2; }
[ $# -eq 2 ] || usage
issue=$1 id=$2
[[ $issue =~ ^[0-9]+$ ]] || { echo "error: issue must be a number, got '$issue'" >&2; exit 2; }
[[ $id =~ ^[a-z0-9-]+$ ]] || { echo "error: scene id must match ^[a-z0-9-]+\$, got '$id'" >&2; exit 2; }
seed=${SEED:-}
[[ -z $seed || $seed =~ ^[0-9]+$ ]] || { echo "error: SEED must be a number, got '$seed'" >&2; exit 2; }
remote=${REMOTE:-origin}
dry=${DRY_RUN:-}
branch=scene-previews

cd "$(dirname "$0")/.."
out=build/scene-preview
gif=$out/$id.gif png=$out/$id.png listing=$out/$id.txt

# 1. Render, keeping the printed listing for the comment.
if [ "${NO_RENDER:-}" != 1 ]; then
  mkdir -p "$out"
  CI=1 make -s --no-print-directory scene-preview SCENE="$id" ${seed:+"SEED=$seed"} > "$listing"
fi
for f in "$gif" "$png"; do
  [ -s "$f" ] || { echo "error: $f is missing; run: make scene-preview SCENE=$id" >&2; exit 1; }
done

# 2. Where it's going.
repo=${GH_REPO:-$(gh repo view --json nameWithOwner -q .nameWithOwner)}
[[ $repo =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || { echo "error: unexpected repo '$repo'" >&2; exit 1; }

# 3. Commit to the orphan branch in a throwaway worktree (no checkout of your files).
tmp=$(mktemp -d "${TMPDIR:-/tmp}/scene-previews.XXXXXX")
cleanup() { git worktree remove --force "$tmp" 2>/dev/null || true; rm -rf "$tmp"; }
trap cleanup EXIT

# The branch tip, if it exists yet; fetch it (into FETCH_HEAD only, no refs).
parent=$(git ls-remote --heads "$remote" "refs/heads/$branch" | cut -f1)
if [ -n "$parent" ]; then
  git fetch --quiet "$remote" "refs/heads/$branch"
fi
git worktree add --quiet --detach --no-checkout "$tmp" HEAD
if [ -n "$parent" ]; then
  git -C "$tmp" read-tree "$parent"
else
  git -C "$tmp" read-tree --empty
fi
mkdir -p "$tmp/$issue"
cp "$gif" "$tmp/$issue/$id.gif"
cp "$png" "$tmp/$issue/$id.png"
git -C "$tmp" add -- "$issue/$id.gif" "$issue/$id.png"
tree=$(git -C "$tmp" write-tree)
msg="Preview $id for #$issue"
if [ -n "$parent" ]; then
  commit=$(git -C "$tmp" commit-tree "$tree" -p "$parent" -m "$msg")
else
  commit=$(git -C "$tmp" commit-tree "$tree" -m "$msg")
fi

# 4. The comment. Links pin the commit, so a later preview never changes this one.
raw="https://raw.githubusercontent.com/$repo/$commit/$issue"
body=$tmp.md
{
  echo "### Scene preview: \`$id\`"
  echo
  echo "Here's how the scene plays right now (30 s, silent; the bar's beats and sounds are listed below). Reply here if you'd like anything changed."
  echo
  echo "![$id scene preview]($raw/$id.gif)"
  echo
  echo "[Key frames and the Reduce motion still]($raw/$id.png)"
  if [ -s "$listing" ]; then
    echo
    echo '```text'
    # Drop the "wrote <local path>" line: it would put your home folder in a public comment.
    grep -v '^wrote ' "$listing" | sed 's/```/` ` `/g'
    echo '```'
  fi
} > "$body"
trap 'cleanup; rm -f "$body"' EXIT

if [ -n "$dry" ]; then
  echo "DRY RUN: $repo, issue #$issue, scene $id"
  echo "would run: git push $remote $commit:refs/heads/$branch"
  echo "  commit $commit (parent ${parent:-none, new orphan branch}) contains:"
  git ls-tree -r --name-only "$commit" | sed 's/^/    /'
  echo "would run: gh issue comment $issue --repo $repo --body-file <<"
  sed 's/^/  | /' "$body"
  exit 0
fi

git push --quiet "$remote" "$commit:refs/heads/$branch"
gh issue comment "$issue" --repo "$repo" --body-file "$body"
