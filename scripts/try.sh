#!/bin/sh
# Checks the last commit on GitHub before the commit lands, says at once what breaks, and shows the result. Three minutes for everything:
#   scripts/try.sh                       everything: all suites, the apps, and real apps that play together
#   scripts/try.sh edge carry            only some suites
#   TIMES=10 scripts/try.sh hangs        ten times, to find out how rare a failure is
set -e
cd "$(dirname "$0")/.."
[ -z "$(git status --porcelain --untracked-files=no)" ] || { echo "Commit first: GitHub only sees what is committed."; exit 1; }
SUITES="$*" TIMES="${TIMES:-1}" node test/groups.mjs > /dev/null # does every suite exist?
owner=$(git remote get-url origin | sed -E 's#.*[:/]([^:/]+)/[^/]+$#\1#') # with this account, when several accounts are logged in: in a script gh would take the active account, which may be the one for work
export GH_TOKEN="${GH_TOKEN:-$(gh auth token --user "$owner")}"
branch=try/$(git rev-parse --short HEAD)-$$
said=$(git push -q origin "HEAD:refs/heads/$branch" 2>&1) || { echo "$said"; exit 1; }
trap 'git push -q origin --delete "$branch"' EXIT
trap 'exit 1' INT TERM
run=$(gh workflow run check.yml --ref "$branch" -f suites="$*" -f times="${TIMES:-1}" 2>&1) || { echo "$run"; exit 1; }
echo "$run"
node scripts/report.mjs "$run" wait
