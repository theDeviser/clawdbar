#!/bin/bash
# Post Claude's drafts of a requested mascot into its issue. The maintainer
# runs it locally after drawing (make mascot-post ISSUE=42), signed in to gh.
#
#   scripts/post-mascot-preview.sh <issue> [dir]
#
# [dir] (default build/mascot-request/<issue>/variants) holds v1.json, v2.json,
# …. Each is cut down to its drawing plus the issue's name and credit, checked
# with check-mascot.py (failures are left out), and rendered with
# make mascot-preview. gh can't upload images to a comment, so this commits
# them to the orphan branch "mascot-previews" as <issue>/<stamp>/…, pushes it,
# and comments with every variant embedded. The comment carries a hidden
# marker with the commit, which is where "LGTM v2" later takes the drawing
# from. Works in a temporary git worktree: your branch and files are untouched.
#
#   REMOTE=name  push to this remote (default: origin)
#   DRY_RUN=1    print the push and the comment instead of sending them
set -euo pipefail

[ $# -ge 1 ] && [ $# -le 2 ] || { echo "usage: $0 <issue-number> [dir]" >&2; exit 2; }
issue=$1
[[ $issue =~ ^[0-9]+$ ]] || { echo "error: issue must be a number, got '$issue'" >&2; exit 2; }
cd "$(dirname "$0")/.."
dir=${2:-build/mascot-request/$issue/variants}
remote=${REMOTE:-origin}
branch=mascot-previews

# 1. Clean, check and render the drafts.
shopt -s nullglob
drafts=("$dir"/v[1-9].json)
[ ${#drafts[@]} -gt 0 ] || { echo "error: no drafts (v1.json …) in $dir" >&2; exit 1; }
if [ -s "$dir/../meta.json" ]; then python3 scripts/mascot-request.py clean "$dir/.." "${drafts[@]}"; fi
ok=()
for j in "${drafts[@]}"; do
  if python3 scripts/check-mascot.py "$j"; then ok+=("$j"); else echo "leaving out $j" >&2; fi
done
[ ${#ok[@]} -gt 0 ] || { echo "error: no draft passes the mascot check" >&2; exit 1; }
make -s --no-print-directory mascot-preview OUT="$dir" SPRITE="${ok[*]}"

variants=()
for j in "${ok[@]}"; do
  v=$(basename "$j" .json)
  [ -s "$dir/$v.png" ] && [ -s "$dir/$v.gif" ] && variants+=("$v")
done
[ ${#variants[@]} -gt 0 ] || { echo "error: no rendered variants in $dir" >&2; exit 1; }

repo=${GH_REPO:-$(gh repo view --json nameWithOwner -q .nameWithOwner)}
[[ $repo =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || { echo "error: unexpected repo '$repo'" >&2; exit 1; }
stamp=$(date -u +%Y%m%d-%H%M%S)

tmp=$(mktemp -d "${TMPDIR:-/tmp}/mascot-previews.XXXXXX")
body=$tmp.md
cleanup() { git worktree remove --force "$tmp" 2>/dev/null || true; rm -rf "$tmp" "$body"; }
trap cleanup EXIT

parent=$(git ls-remote --heads "$remote" "refs/heads/$branch" | cut -f1)
[ -z "$parent" ] || git fetch --quiet "$remote" "refs/heads/$branch"
git worktree add --quiet --detach --no-checkout "$tmp" HEAD
if [ -n "$parent" ]; then git -C "$tmp" read-tree "$parent"; else git -C "$tmp" read-tree --empty; fi
dest="$issue/$stamp"
mkdir -p "$tmp/$dest"
for v in "${variants[@]}"; do
  for ext in json png gif; do
    cp "$dir/$v.$ext" "$tmp/$dest/$v.$ext"
    git -C "$tmp" add -- "$dest/$v.$ext"
  done
done
tree=$(git -C "$tmp" write-tree)
msg="Mascot drafts for #$issue"
if [ -n "$parent" ]; then
  commit=$(git -C "$tmp" -c user.name="github-actions[bot]" -c user.email="41898282+github-actions[bot]@users.noreply.github.com" commit-tree "$tree" -p "$parent" -m "$msg")
else
  commit=$(git -C "$tmp" -c user.name="github-actions[bot]" -c user.email="41898282+github-actions[bot]@users.noreply.github.com" commit-tree "$tree" -m "$msg")
fi

raw="https://raw.githubusercontent.com/$repo/$commit/$dest"
list=""
for v in "${variants[@]}"; do list+="\`$v\`, "; done
list=${list%, }
{
  echo "<!-- clawdbar-mascot-drafts commit=$commit dir=$dest -->"
  echo "### Mascot drafts"
  echo
  echo "Here are ${#variants[@]} pixel versions of your character, drawn by Claude from your image. Each GIF plays all eight moods, 2 s each, at Touch Bar scale ×4 on black; the sheet below it shows every mood frame by frame and the Reduce motion still."
  echo
  for v in "${variants[@]}"; do
    echo "#### $v"
    echo
    echo "![$v, every mood]($raw/$v.gif)"
    echo
    echo "<details><summary>Every mood, frame by frame</summary>"
    echo
    echo "![$v, mood sheet]($raw/$v.png)"
    echo
    echo "</details>"
    echo
  done
  echo "**Which one do you like?** Reply with its name ($list) and anything you'd change."
  echo
  echo "<sub>Maintainer: reply \`LGTM v1\` (or v2, v3) to open a pull request with that version, or \`/redraw\` plus notes for another round.</sub>"
} > "$body"

if [ -n "${DRY_RUN:-}" ]; then
  echo "DRY RUN: $repo, issue #$issue"
  echo "would run: git push $remote $commit:refs/heads/$branch"
  git ls-tree -r --name-only "$commit" | grep "^$dest/" | sed 's/^/    /'
  sed 's/^/  | /' "$body"
  exit 0
fi
git push --quiet "$remote" "$commit:refs/heads/$branch"
gh issue comment "$issue" --repo "$repo" --body-file "$body"
gh label create "mascot: drafts" --repo "$repo" --color 5E5CE6 --description "Drafts posted; waiting for a pick" 2>/dev/null || true
gh issue edit "$issue" --repo "$repo" --add-label "mascot: drafts" --remove-label "mascot: draw" >/dev/null || true
