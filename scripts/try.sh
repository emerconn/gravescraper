#!/bin/sh
# Checks the last commit on GitHub before the commit lands, says at once what breaks, and shows the result. Five to seven minutes for everything:
#   scripts/try.sh                       everything: all suites, the apps, and real apps that play together
#   scripts/try.sh edge carry            only some suites
#   TIMES=10 scripts/try.sh hangs        ten times, to find out how rare a failure is
set -e
cd "$(dirname "$0")/.."
[ -z "$(git status --porcelain --untracked-files=no)" ] || { echo "Commit first: GitHub only sees what is committed."; exit 1; }
SUITES="$*" TIMES="${TIMES:-1}" node test/groups.mjs > /dev/null # does every suite exist?
owner=$(git remote get-url origin | sed -E 's#.*[:/]([^:/]+)/[^/]+$#\1#') # with this account, when several accounts are logged in: in a script gh would take the active account, which may be the one for work
export GH_TOKEN="${GH_TOKEN:-$(gh auth token --user "$owner")}"
work=$(basename "$(git rev-parse --show-toplevel)")
branch=try/$work-$(git rev-parse --short HEAD)-$$
# The same check of an older commit from this worktree says nothing any more, and holds up to 19 machines while newer checks wait (the user, 2026-12-29).
title="Check the game"; [ -z "$*" ] || title="Only $*, ${TIMES:-1} x"
gh run list --limit 60 --json databaseId,headBranch,status,displayTitle --jq '.[] | select(.status != "completed") | [.databaseId, .headBranch, .displayTitle] | @tsv' 2>/dev/null | while IFS="$(printf '\t')" read -r id from what; do
	case $from in try/$work-*) [ "$what" != "$title" ] || gh run cancel "$id" > /dev/null 2>&1 || true ;; esac
done
said=$(git push -q origin "HEAD:refs/heads/$branch" 2>&1) || { echo "$said"; exit 1; }
trap 'git push -q origin --delete "$branch"' EXIT
trap 'exit 1' INT TERM
run=$(gh workflow run check.yml --ref "$branch" -f suites="$*" -f times="${TIMES:-1}" 2>&1) || { echo "$run"; exit 1; }
echo "$run"
node scripts/report.mjs "$run" wait
