# MacBook merge gate

`scripts/macbook-gate.sh` is the standing app-macos merge gate on Bill's MacBook. It replaces the hand-driven simulator procedure. The script never uses the working tree as source.

## Usage

```bash
scripts/macbook-gate.sh <commit-sha>
scripts/macbook-gate.sh <commit-sha> --base <base-sha> --out <dir>
scripts/macbook-gate.sh <commit-sha> --shots GoalsTreeUITests/testExample
scripts/macbook-gate.sh --self-test
make gate SHA=<commit-sha>
```

Default `--base` is `main`. GitHub's compare API then uses the merge-base with that ref. Default `--out` is `~/duo-planner-gates/<shortsha>-<timestamp>`.

`--self-test` runs the churn calculator and summary renderer against `scripts/fixtures/`. It does not need Xcode.

## What it does

1. Download `https://codeload.github.com/wmfmorgan/duo-planner/tar.gz/<sha>` into a fresh `mktemp -d` under `/tmp`.
2. Create a throwaway simulator named `gate-<shortsha>-<epoch>`. Device type and runtime come from `.github/workflows/ci.yml` (`iPhone Duo`, iOS 27.1). If that runtime is missing, the script uses the newest available iPhone on the newest iOS runtime.
3. Boot that simulator in portrait and use only its UDID.
4. Run `make ci` once, then `xcodebuild test` twice with `-parallel-testing-enabled NO`.
5. Kill a step that produces no output for 3 minutes and mark the gate `FAIL` with reason `WATCHDOG`.
6. Write `summary.md` and print it. Exit 0 only on `GATE PASS`.

`--shots` runs after a pass. It boots a second throwaway simulator, runs the named UI tests with `-only-testing:`, and exports xcresult attachments to `<out>/shots/`.

## Output

`<out>` keeps `commit.txt`, `make-ci.log`, `run1.log`, `run2.log`, `run1.xcresult`, `run2.xcresult`, `churn.txt`, `failures.txt`, and `summary.md`. The summary stays under 30 lines. It reports gate status, SHA, `make ci`, both test runs, each failure verbatim, production churn against the 380 cap, wall time, and the confirmation lines `no source edits (verified)`, `throwaway sim deleted`, and `Bill's sim untouched`. If a tarball file changed, the summary prints `SOURCE MODIFIED: <files>` and the gate fails.

Production churn is additions plus deletions from the GitHub compare. Paths that contain `Tests/`, end in `Tests.swift`, `.md`, `.pbxproj`, or `ci.yml` are excluded. Cap is 380. 418 is the 10% tolerance. Churn above 418 fails the gate.

Set `GH_TOKEN` if GitHub rate-limits the unauthenticated compare request.

## Guards

The script aborts if any command would target UDID `0AF516C9-9BE4-46D4-A1B9-403A0E52A083`. It never calls `simctl erase all`, `delete all`, or `shutdown all`. Cleanup shuts down and deletes only the throwaway simulator, then removes the temp dir. `<out>` stays.
