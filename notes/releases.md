---
paths:
  - ".github/release-please-config.json"
  - ".github/.release-please-manifest.json"
  - ".github/workflows/release.yml"
---

# Versions and releases: how the game gets a new number and goes to the stores

The user (2026-12-27): a proper versioning system, a pull request that makes the tag and the release, and uploads to all active stores. The pull request is a draft with no action running, and the full suite of tests runs only once the user takes the pull request out of draft.

## How a release goes

1. Work lands on `main` as always. The workflow **Release the game** then writes one pull request, `chore: release 0.2.0`, with the next number and the list of what is new. The pull request is a draft, and nothing runs on a draft.
2. The user opens the pull request, reads the list and clicks **Ready for review**. Only now **Check the game** runs every suite, builds the three apps and lets real apps play together, and **Friends on all systems** does the same with a Mac. The checks take about five minutes, the Mac some seven, or longer when GitHub has no free Mac.
3. When everything is green, the user clicks **Merge**. All three ways to merge work.
4. **Release the game** makes the tag `v0.2.0` and the release on GitHub with the same list, builds the apps from the tag with nothing but the number as the version (`RELEASE=1`), and uploads the apps to every store, each store in a separate job (`Upload: itch`, `Upload: epic`). The Windows app gets the finished shaders from the check of the same code. If GitHub has no such shaders any more (after 30 days), a warning says so, and the first start on Windows takes longer. Before that the workflow waits until **Check the game** is green for exactly the released code, on the pull request or on `main`, so an early merge only means a later upload. A run with only some suites (`scripts/try.sh edge`) doesn't count, and neither does the run with the Mac. If a check is red, nothing is uploaded and the run is red.
5. On Epic the user then makes the new version public by hand, right after the upload (`store/epic/settings.md`).

So the user clicks twice on GitHub, and no agent ever clicks for the user: neither button is for Claude Code or Codex.

## The number, and what players read

- The first word of each commit decides ([AGENTS.md](../AGENTS.md)): `feat:` makes 0.2.0 out of 0.1.0, and `fix:` alone 0.1.1. With `!` behind the word (`feat!:`), what is there breaks: 1.0.0 becomes 2.0.0, but below 1.0.0 only the middle number goes up.
- The sentences behind `feat:` and `fix:` are the list of what is new, in the pull request, in `CHANGELOG.md` and on the page of the release, word for word. So write the sentence for a player. All other words leave the list alone, and with only such commits there is no pull request.
- **Another number**, for example 1.0.0: put the line `Release-As: 1.0.0` at the end of a commit's text.
- The number is in `project.godot` (`config/version`), between two comments that release-please looks for, and in `.github/.release-please-manifest.json`. Only release-please changes the number. There is no `version.txt`: the release type `simple` would raise the number there too, but only if the file existed.
- itch.io has no way in for texts, so the list doesn't get onto the page there: the user copies the list from the release on GitHub into a devlog.

## When something goes wrong

- **New work lands while the pull request is ready:** the pull request goes back to draft within a minute, because the checks don't know the new work. Click **Ready for review** again. If GitHub refuses the draft, the workflow closes the pull request, and release-please opens a new one. So click nothing on the pull request in the minute after a push. While the pull request is ready, Claude Code and Codex hold back every push that doesn't mend a red check ([AGENTS.md](../AGENTS.md)), or the pull request would keep falling back.
- **"Check the game is not green" after the merge:** there is a tag and a release on GitHub, and no store has the game. If only chance made a test fail, run the failed jobs of **Check the game** again. Once green: `gh workflow run release.yml -f tag=v0.2.0`. An upload by hand asks nothing about tests. (The user, 2026-12-27: after an early merge the workflow has to wait and go on alone.)
- **A test or a build is red:** the fix lands on `main` as always, the pull request is a draft again and has the fix, and the user clicks **Ready for review** again. If only chance made a test fail: open the red run, **Re-run failed jobs**.
- **The upload is red:** tag and release are there already, and only the upload is missing. Open the run, **Re-run failed jobs**, and never "Re-run all jobs": the first job finds nothing to release the second time, so nothing is uploaded, and the run is green all the same. Or, also later and for one store alone: `gh workflow run release.yml -f tag=v0.2.0 -f store=itch`. Only the newest release can be uploaded, so no older game ever replaces a newer game. A store that gets the same apps twice comes to no harm. If one store is red, the others have the game all the same.
- **The upload script is broken:** the tag keeps the broken script, so mend the script on `main` and make the next release.
- **After the merge the first job is red with "Not Found" or "Resource not accessible by integration":** a change to a workflow landed on `main` before the job made the release, and GitHub's own token may not release a commit whose workflows differ from `main` (GitHub's docs). Make the release by hand, `gh release create v0.2.0 --target <the commit of the merge> --title v0.2.0 --notes "..."`, then only the upload, as above. The next run is red once more, because the release is there already, and from then on all is well.
- **The first job is red for another reason, and the release is there already:** GitHub failed in the middle, and the upload never began. Only the upload is missing: `gh workflow run release.yml -f tag=v0.2.0`.
- **"GitHub Actions is not permitted to create or approve pull requests":** the box under Settings, Actions, General, Workflow permissions isn't ticked.
- **Two pushes at once:** one push at a time, and only the newest push waits in line. That run does everything the skipped runs would have done, a release too. Uploads wait in a separate line, so a push never holds up or drops an upload.
- **A bad version is out:** there's no way back. Mend the game, and make the next release.

## Set up once

- Settings, Actions, General, Workflow permissions: **Allow GitHub Actions to create and approve pull requests**.
- The secret `BUTLER_API_KEY`, the key butler has on this Mac since the first login: `gh secret set BUTLER_API_KEY < ~/Library/Application\ Support/itch/butler_creds`. Or the key with the source `wharf` on <https://itch.io/user/settings/api-keys>.

## Why the workflow is built this way

- What a workflow does with GitHub's own token starts no other workflow. So the upload is a job in **Release the game**, and not a workflow that waits for the release.
- The apps are built once and kept for 30 days (`Apps for the stores`), and each store has a separate job on a machine with an Intel processor, because Epic's tool doesn't run on the ARM machine where Godot builds (2026-12-30). A store that is down holds up no other store.
- **`check.yml` and `friends.yml` listen to `ready_for_review` and to nothing else about pull requests.** With `opened` or `synchronize`, GitHub puts runs that wait for an approval on every draft (GitHub's docs, 2026-12).
- `always-update`: release-please puts the pull request on top of the newest `main` after every push, also when the list stays the same. So the tests see exactly what `main` will be after the merge, and old checks stay behind on the old commit.
- **The text of a pull request holds 65,536 letters at most** (GitHub), and the 284 lines for 0.4.0 took 61,962 on 2026-12-30. So release before some 300 commits with `feat:` or `fix:` have piled up, or the end of the list is missing in the pull request.
- `commit-search-depth`: release-please looks at only 500 commits without this line, and with more commits since the last release the oldest lines are missing in the list of what is new.
- `pull-request-header` ends with an empty line (`\n`), because release-please puts `---` right below, and GitHub makes a big bold headline out of a line with `---` below.
- `gh pr ready --undo` needs `contents: write`, and with less GitHub says "Resource not accessible by integration".
- `bootstrap-sha` is where the first list begins, and means nothing after the first release.
- `test/check_words.mjs` leaves out `CHANGELOG.md`, because release-please writes the file from the commits, and looks at the commits instead, while the commits can still be mended.
- `DRY=--dry-run` tries the whole upload without sending anything. A real upload takes a minute and a half, and an update costs players some 2 to 3 MB.

## Files

| File | What the file does |
|---|---|
| `.github/release-please-config.json` | What the pull request is called and says, which words make which part of the list, and where the number is. |
| `.github/.release-please-manifest.json` | The number of the last release, for release-please. |
| `.github/workflows/release.yml` | The workflow Release the game. |
| `CHANGELOG.md` | What was new in every version. There from the first release on, and only release-please writes the file. |
