---
paths:
  - "release-please-config.json"
  - ".release-please-manifest.json"
  - ".github/workflows/release.yml"
---

# Versions and releases: how the game gets a new number and goes to the stores

The user (2026-12-27): a proper versioning system, a pull request that makes the tag and the release, and uploads to all active stores. The pull request is a draft with no action running, and the full suite of tests runs only once the user takes the pull request out of draft.

## How a release goes

1. Work lands on `main` as always. The workflow **Release the game** then writes one pull request, `chore: release 0.2.0`, with the next number and the list of what is new. The pull request is a draft, and nothing runs on a draft.
2. The user opens the pull request, reads the list and clicks **Ready for review**. Only now **Run all tests** runs every suite, and **Build the game** builds the three apps and starts the Windows app.
3. When everything is green, the user clicks **Merge**. All three ways to merge work.
4. **Release the game** makes the tag `v0.2.0` and the release on GitHub with the same list, builds the apps from the tag with nothing but the number as the version (`RELEASE=1`), and uploads the apps to every store (`./upload.sh all`). Before that the workflow waits until all tests and builds of exactly the released code are green, on the pull request or on `main`, so an early merge only means a later upload. If a test is red, nothing is uploaded and the run is red.

So the user clicks twice, and no agent ever clicks for the user: neither button is for Claude Code or Codex.

## The number, and what players read

- The first word of each commit decides ([AGENTS.md](../AGENTS.md)): `feat:` makes 0.2.0 out of 0.1.0, and `fix:` alone 0.1.1. With `!` behind the word (`feat!:`), what is there breaks: 1.0.0 becomes 2.0.0, but below 1.0.0 only the middle number goes up.
- The sentences behind `feat:` and `fix:` are the list of what is new, in the pull request, in `CHANGELOG.md` and on the page of the release, word for word. So write the sentence for a player. All other words leave the list alone, and with only such commits there is no pull request.
- **Another number**, for example 1.0.0: put the line `Release-As: 1.0.0` at the end of a commit's text.
- The number is in `project.godot` (`config/version`), between two comments that release-please looks for, and in `.release-please-manifest.json`. Only release-please changes the number. There is no `version.txt`: the release type `simple` would raise the number there too, but only if the file existed.
- itch.io has no way in for texts, so the list doesn't get onto the page there: the user copies the list from the release on GitHub into a devlog.

## When something goes wrong

- **New work lands while the pull request is ready:** the pull request goes back to draft within a minute, because the checks don't know the new work. Click **Ready for review** again. If GitHub refuses the draft, the workflow closes the pull request, and release-please opens a new one. So click nothing on the pull request in the minute after a push. While the pull request is ready, Claude Code and Codex hold back every push that doesn't mend a red check ([AGENTS.md](../AGENTS.md)), or the pull request would keep falling back.
- **"test.yml is not green" after the merge:** there is a tag and a release on GitHub, and no store has the game. If only chance made a test fail, run the failed jobs of **Run all tests** again. Once green: `gh workflow run release.yml -f tag=v0.2.0`. An upload by hand asks nothing about tests. (The first release, 0.2.0, was merged while the tests were still running, and the workflow gave up instead of waiting. The user wanted the workflow to go on alone, 2026-12-27.)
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
- **`build.yml` and `test.yml` listen to `ready_for_review` and to nothing else about pull requests.** With `opened` or `synchronize`, GitHub puts runs that wait for an approval on every draft (GitHub's docs, 2026-12).
- `always-update`: release-please puts the pull request on top of the newest `main` after every push, also when the list stays the same. So the tests see exactly what `main` will be after the merge, and old checks stay behind on the old commit.
- `pull-request-header` ends with an empty line (`\n`), because release-please puts `---` right below, and GitHub makes a big bold headline out of a line with `---` below.
- `gh pr ready --undo` needs `contents: write`, and with less GitHub says "Resource not accessible by integration".
- `bootstrap-sha` is where the first list begins, and means nothing after the first release.
- `test/check_words.mjs` leaves out `CHANGELOG.md`, because release-please writes the file from the commits, and looks at the commits instead, while the commits can still be mended.
- Release-please ran against a made-up GitHub on 2026-12-27, with the real config: first release, pushes while draft and while ready, a refused draft, all three ways to merge, a push together with the merge, a breaking change, `Release-As`, and a release made by hand. All was as above, and all 667 commits so far could be read with a word in front. On a machine of GitHub the whole upload with `DRY=--dry-run` took half a minute. The first real pull request, #49, showed that the draft, the click, the way back to draft and the release work. The first real upload, 0.2.0, took a minute and a half, and an update costs players some 2 to 3 MB.

## Files

| File | What the file does |
|---|---|
| `release-please-config.json` | What the pull request is called and says, which words make which part of the list, and where the number is. |
| `.release-please-manifest.json` | The number of the last release, for release-please. |
| `.github/workflows/release.yml` | The workflow Release the game. |
| `CHANGELOG.md` | What was new in every version. There from the first release on, and only release-please writes the file. |
