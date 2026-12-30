#!/usr/bin/env python3
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
import re
import select
import signal
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from contextlib import redirect_stdout
from pathlib import Path
from typing import Any

CAP = 380
CAP_TOLERANCE = 418
WATCHDOG_EXIT = 124
COMPARE_URL = (
    "https://api.github.com/repos/wmfmorgan/duo-planner/compare/{base}...{sha}"
)
FILE_LINE_RE = re.compile(
    r"^(?P<file>[^:\n]+\.swift):(?P<line>\d+):\s*(?P<text>.*)$", re.S
)
MAKE_CI_SWIFT_TESTING_RE = re.compile(
    r"Test run with (?P<n>\d+) tests?", re.I
)
MAKE_CI_XCTEST_RE = re.compile(
    r"Executed (?P<n>\d+) tests?", re.I
)
RUNTIME_VERSION_RE = re.compile(r"iOS[- ](\d+)[-.](\d+)", re.I)
SIMULATOR_NAME_RE = re.compile(r'SIMULATOR_NAME="([^"]+)"')
CI_RUNTIME_RE = re.compile(r"iOS-(\d+)-(\d+)")


def die(msg: str, code: int = 1) -> None:
    print(msg, file=sys.stderr)
    raise SystemExit(code)


def load_json(path: Path) -> Any:
    with path.open(encoding="utf-8") as fh:
        return json.load(fh)


def excluded_from_churn(path: str) -> bool:
    name = path.replace("\\", "/")
    if "Tests/" in name:
        return True
    if name.endswith("Tests.swift"):
        return True
    if name.endswith(".md"):
        return True
    if name.endswith(".pbxproj"):
        return True
    if name.endswith("ci.yml"):
        return True
    return False


def churn_from_compare(compare: dict[str, Any]) -> dict[str, Any]:
    files_out: list[dict[str, Any]] = []
    additions = 0
    deletions = 0
    for entry in compare.get("files") or []:
        filename = str(entry.get("filename") or "")
        if not filename or excluded_from_churn(filename):
            continue
        adds = int(entry.get("additions") or 0)
        dels = int(entry.get("deletions") or 0)
        additions += adds
        deletions += dels
        files_out.append(
            {"path": filename, "additions": adds, "deletions": dels, "churn": adds + dels}
        )
    files_out.sort(key=lambda row: row["path"])
    total = additions + deletions
    if total <= CAP:
        cap_status = f"within cap {CAP}"
    elif total <= CAP_TOLERANCE:
        cap_status = f"within 10% tolerance ({CAP_TOLERANCE})"
    else:
        cap_status = f"OVER CAP {CAP} (tolerance {CAP_TOLERANCE})"
    return {
        "additions": additions,
        "deletions": deletions,
        "total": total,
        "files": files_out,
        "cap_status": cap_status,
        "over_tolerance": total > CAP_TOLERANCE,
    }


def parse_make_ci_count(log_text: str) -> int | None:
    swift_hits = MAKE_CI_SWIFT_TESTING_RE.findall(log_text)
    if swift_hits:
        return int(swift_hits[-1])
    xctest_hits = MAKE_CI_XCTEST_RE.findall(log_text)
    if xctest_hits:
        return sum(int(n) for n in xctest_hits)
    return None


def _basename(path: str) -> str:
    return path.replace("\\", "/").rstrip("/").split("/")[-1]


def _location_from_node(node: dict[str, Any], fallback_name: str) -> tuple[str, str]:
    loc = node.get("sourceLocation")
    if isinstance(loc, dict):
        path = loc.get("filePath")
        line = loc.get("lineNumber")
        if isinstance(path, str) and path and type(line) is int:
            return f"{_basename(path)}:{line}", str(node.get("name") or fallback_name)
    match = FILE_LINE_RE.match(str(node.get("name") or fallback_name))
    if match:
        return f"{match.group('file')}:{match.group('line')}", match.group("text")
    return "", str(node.get("name") or fallback_name)


def _walk_failures(node: Any, failures: list[dict[str, str]], parent_id: str) -> None:
    if isinstance(node, list):
        for child in node:
            _walk_failures(child, failures, parent_id)
        return
    if not isinstance(node, dict):
        return
    node_type = node.get("nodeType")
    identifier = str(
        node.get("nodeIdentifier")
        or node.get("testIdentifierString")
        or node.get("name")
        or parent_id
    )
    if node_type == "Test Case" and str(node.get("result") or "") == "Failed":
        kids = node.get("children") or []
        found = False
        for child in kids:
            if isinstance(child, dict) and child.get("nodeType") == "Failure Message":
                file_line, message = _location_from_node(child, identifier)
                failures.append(
                    {
                        "identifier": identifier,
                        "file_line": file_line,
                        "message": message,
                    }
                )
                found = True
        if not found:
            failures.append(
                {"identifier": identifier, "file_line": "", "message": ""}
            )
        return
    for child in node.get("children") or []:
        _walk_failures(child, failures, identifier)
    for child in node.get("testNodes") or []:
        _walk_failures(child, failures, identifier)


def _legacy_value(obj: Any) -> Any:
    if isinstance(obj, dict) and "_value" in obj:
        return obj.get("_value")
    return obj


def _legacy_failures(legacy: dict[str, Any]) -> list[dict[str, str]]:
    out: list[dict[str, str]] = []
    issues = legacy.get("issues") or {}
    summaries = issues.get("testFailureSummaries") or {}
    values = summaries.get("_values") if isinstance(summaries, dict) else None
    if not isinstance(values, list):
        return out
    for item in values:
        if not isinstance(item, dict):
            continue
        name = str(_legacy_value(item.get("testCaseName")) or "")
        message = str(_legacy_value(item.get("message")) or "")
        file_line = ""
        doc = item.get("documentLocationInCreatingWorkspace") or {}
        url = str(_legacy_value(doc.get("url")) or "")
        line = _legacy_value(item.get("lineNumber"))
        file_name = _legacy_value(item.get("fileName"))
        if isinstance(file_name, str) and file_name.strip():
            line_s = str(line) if line not in (None, "") else ""
            file_line = f"{_basename(file_name)}:{line_s}" if line_s else _basename(file_name)
        elif url:
            path = url.split("#", 1)[0]
            if path.startswith("file://"):
                path = path[7:]
            line_m = re.search(r"StartingLineNumber=(\d+)", url)
            if path:
                file_line = (
                    f"{_basename(path)}:{line_m.group(1)}" if line_m else _basename(path)
                )
        out.append({"identifier": name, "file_line": file_line, "message": message})
    return out


def parse_run(
    summary: dict[str, Any] | None,
    tests: dict[str, Any] | None,
    legacy: dict[str, Any] | None,
) -> dict[str, Any]:
    failures: list[dict[str, str]] = []
    if tests:
        _walk_failures(tests, failures, "")
    if not failures and legacy:
        failures = _legacy_failures(legacy)
    if summary:
        executed = int(summary.get("totalTestCount") or 0)
        passed = int(summary.get("passedTests") or 0)
        failed = int(summary.get("failedTests") or 0)
        skipped = int(summary.get("skippedTests") or 0)
        result = str(summary.get("result") or "")
        if not failures:
            for item in summary.get("testFailures") or []:
                if not isinstance(item, dict):
                    continue
                ident = str(
                    item.get("testIdentifierString")
                    or item.get("testName")
                    or ""
                )
                failures.append(
                    {
                        "identifier": ident,
                        "file_line": "",
                        "message": str(item.get("failureText") or ""),
                    }
                )
    elif legacy:
        metrics = ((legacy.get("metrics") or {}).get("testsCount") or {})
        executed = int(_legacy_value(metrics) or 0)
        failed_n = int(
            _legacy_value((legacy.get("metrics") or {}).get("testsFailedCount")) or 0
        )
        skipped = int(
            _legacy_value((legacy.get("metrics") or {}).get("testsSkippedCount")) or 0
        )
        passed = max(executed - failed_n - skipped, 0)
        failed = failed_n
        result = "Failed" if failed else "Passed"
    else:
        executed = passed = failed = skipped = 0
        result = "Unknown"
    return {
        "executed": executed,
        "passed": passed,
        "failed": failed,
        "skipped": skipped,
        "result": result,
        "failures": failures,
    }


def dedupe_failures(
    run1: dict[str, Any], run2: dict[str, Any]
) -> list[dict[str, Any]]:
    merged: dict[tuple[str, str, str], dict[str, Any]] = {}
    order: list[tuple[str, str, str]] = []
    for run_name, run in (("run1", run1), ("run2", run2)):
        for item in run.get("failures") or []:
            key = (
                str(item.get("identifier") or ""),
                str(item.get("file_line") or ""),
                str(item.get("message") or ""),
            )
            if key not in merged:
                merged[key] = {
                    "identifier": key[0],
                    "file_line": key[1],
                    "message": key[2],
                    "runs": [run_name],
                }
                order.append(key)
            elif run_name not in merged[key]["runs"]:
                merged[key]["runs"].append(run_name)
    return [merged[key] for key in order]


def format_wall(seconds: float) -> str:
    total = int(round(seconds))
    mins, secs = divmod(total, 60)
    hours, mins = divmod(mins, 60)
    if hours:
        return f"{hours}h {mins}m {secs}s"
    if mins:
        return f"{mins}m {secs}s"
    return f"{secs}s"


def render_summary(state: dict[str, Any]) -> str:
    status = "PASS" if state.get("pass") else "FAIL"
    lines = [
        f"GATE {status}",
        f"sha: {state.get('sha') or ''}",
    ]
    if state.get("reason"):
        lines.append(f"reason: {state['reason']}")
    make_ci = state.get("make_ci") or "failed"
    count = state.get("make_ci_tests")
    if count is None:
        lines.append(f"make ci: {make_ci}")
    else:
        lines.append(f"make ci: {make_ci} ({count} tests)")
    for label in ("run1", "run2"):
        run = state.get(label) or {}
        lines.append(
            "{label}: executed {executed} passed {passed} failed {failed} skipped {skipped}".format(
                label=label,
                executed=run.get("executed", 0),
                passed=run.get("passed", 0),
                failed=run.get("failed", 0),
                skipped=run.get("skipped", 0),
            )
        )
    failures = state.get("failures") or []
    budget = 29 - 8
    shown = failures[: max(budget, 0)]
    for item in shown:
        loc = item.get("file_line") or "?"
        runs = ",".join(item.get("runs") or [])
        ident = item.get("identifier") or ""
        message = item.get("message") or ""
        lines.append(f"FAIL {ident} {loc}: {message} [{runs}]")
    extra = len(failures) - len(shown)
    if extra > 0:
        lines.append(f"{extra} more failures in failures.txt")
    churn = state.get("churn") or {}
    lines.append(
        "churn: {total} (+{adds}/-{dels}) {status}".format(
            total=churn.get("total", 0),
            adds=churn.get("additions", 0),
            dels=churn.get("deletions", 0),
            status=churn.get("cap_status") or "",
        )
    )
    lines.append(f"wall: {state.get('wall') or '0s'}")
    modified = state.get("source_modified") or []
    if modified:
        lines.append("SOURCE MODIFIED: " + ", ".join(str(p) for p in modified))
    else:
        lines.append("no source edits (verified)")
    if state.get("sim_deleted"):
        lines.append("throwaway sim deleted")
    else:
        lines.append("throwaway sim delete FAILED")
    if state.get("bill_untouched"):
        lines.append("Bill's sim untouched")
    else:
        lines.append("Bill's sim guard FAILED")
    text = "\n".join(lines) + "\n"
    if text.count("\n") > 30:
        keep = text.splitlines()[:29]
        text = "\n".join(keep) + "\n"
    return text


def pick_sim(ci_yml: str, devicetypes: dict[str, Any], runtimes: dict[str, Any]) -> dict[str, str]:
    preferred_name = "iPhone Duo"
    preferred_runtime = None
    name_m = SIMULATOR_NAME_RE.search(ci_yml)
    if name_m:
        preferred_name = name_m.group(1)
    runtime_m = CI_RUNTIME_RE.search(ci_yml)
    if runtime_m:
        preferred_runtime = (int(runtime_m.group(1)), int(runtime_m.group(2)))

    available_runtimes = []
    for runtime in runtimes.get("runtimes") or []:
        if not runtime.get("isAvailable", True):
            continue
        ident = str(runtime.get("identifier") or "")
        name = str(runtime.get("name") or "")
        platform = str(runtime.get("platform") or "")
        if platform and platform != "iOS":
            continue
        if "iOS" not in ident and "iOS" not in name and platform != "iOS":
            continue
        version = None
        vm = RUNTIME_VERSION_RE.search(ident) or RUNTIME_VERSION_RE.search(name)
        if vm:
            version = (int(vm.group(1)), int(vm.group(2)))
        elif runtime.get("version"):
            parts = str(runtime["version"]).split(".")
            if len(parts) >= 2 and parts[0].isdigit() and parts[1].isdigit():
                version = (int(parts[0]), int(parts[1]))
        available_runtimes.append((version or (0, 0), ident, name))
    if not available_runtimes:
        die("ERROR: no available iOS simulator runtime")
    available_runtimes.sort()
    chosen_runtime = available_runtimes[-1]
    if preferred_runtime:
        for item in available_runtimes:
            if item[0] == preferred_runtime:
                chosen_runtime = item
                break
        else:
            chosen_runtime = available_runtimes[-1]

    types = []
    for device in devicetypes.get("devicetypes") or []:
        name = str(device.get("name") or "")
        ident = str(device.get("identifier") or "")
        family = str(device.get("productFamily") or "")
        if family == "iPhone" or name.startswith("iPhone"):
            types.append((name, ident))
    if not types:
        die("ERROR: no iPhone simulator device type")
    chosen_type = None
    for name, ident in types:
        if name == preferred_name:
            chosen_type = (name, ident)
            break
    if chosen_type is None:
        chosen_type = types[-1]
    return {
        "device_name": chosen_type[0],
        "device_type": chosen_type[1],
        "runtime_id": chosen_runtime[1],
        "runtime_name": chosen_runtime[2],
    }


def fetch_compare(base: str, sha: str, dest: Path) -> None:
    url = COMPARE_URL.format(base=base, sha=sha)
    headers = {
        "Accept": "application/vnd.github+json",
        "User-Agent": "duo-planner-macbook-gate",
    }
    token = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(url, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            payload = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        die(f"ERROR: GitHub compare failed ({exc.code}) for {base}...{sha}")
    except urllib.error.URLError as exc:
        die(f"ERROR: GitHub compare failed: {exc.reason}")
    dest.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
    merge = ((payload.get("merge_base_commit") or {}).get("sha")) or ""
    if merge:
        (dest.parent / "merge-base.txt").write_text(merge + "\n", encoding="utf-8")


def run_watchdog(idle: int, log_path: Path, cmd: list[str]) -> int:
    log_path.parent.mkdir(parents=True, exist_ok=True)
    with log_path.open("wb") as log:
        proc = subprocess.Popen(
            cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            start_new_session=True,
        )
        assert proc.stdout is not None
        fd = proc.stdout.fileno()
        last = time.monotonic()
        while True:
            if proc.poll() is not None:
                leftover = proc.stdout.read()
                if leftover:
                    log.write(leftover)
                    sys.stdout.buffer.write(leftover)
                    sys.stdout.buffer.flush()
                break
            ready, _, _ = select.select([fd], [], [], 1.0)
            now = time.monotonic()
            if ready:
                chunk = os.read(fd, 8192)
                if chunk:
                    log.write(chunk)
                    log.flush()
                    sys.stdout.buffer.write(chunk)
                    sys.stdout.buffer.flush()
                    last = now
                    continue
            if now - last >= idle:
                try:
                    os.killpg(proc.pid, signal.SIGTERM)
                except ProcessLookupError:
                    pass
                time.sleep(1)
                if proc.poll() is None:
                    try:
                        os.killpg(proc.pid, signal.SIGKILL)
                    except ProcessLookupError:
                        pass
                msg = f"\nWATCHDOG: no output for {idle}s, killed: {' '.join(cmd)}\n"
                log.write(msg.encode())
                sys.stdout.write(msg)
                sys.stdout.flush()
                proc.wait()
                return WATCHDOG_EXIT
        return int(proc.returncode or 0)


def file_digest(path: Path) -> str:
    digest = hashlib.sha256()
    if path.is_symlink():
        digest.update(b"symlink:")
        digest.update(os.readlink(path).encode("utf-8", "surrogateescape"))
        return digest.hexdigest()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def snapshot_tree(root: Path) -> dict[str, str]:
    files: dict[str, str] = {}
    for path in sorted(root.rglob("*")):
        if path.is_symlink() or path.is_file():
            rel = path.relative_to(root).as_posix()
            files[rel] = file_digest(path)
    return files


def check_tree(root: Path, before: dict[str, str]) -> dict[str, Any]:
    modified: list[str] = []
    for rel, digest in before.items():
        path = root / rel
        if not path.exists() and not path.is_symlink():
            modified.append(rel)
            continue
        if file_digest(path) != digest:
            modified.append(rel)
    modified.sort()
    return {"verified": not modified, "modified": modified}


def _read_optional_json(path: Path) -> dict[str, Any] | None:
    if path.is_file():
        data = load_json(path)
        if isinstance(data, dict):
            return data
    return None


def finalize(out_dir: Path) -> int:
    meta = load_json(out_dir / "gate-meta.json")
    sha = (out_dir / "commit.txt").read_text(encoding="utf-8").strip()
    make_log = ""
    make_log_path = out_dir / "make-ci.log"
    if make_log_path.is_file():
        make_log = make_log_path.read_text(encoding="utf-8", errors="replace")
    make_rc = int(meta.get("make_ci_rc", 1))
    make_ci = "passed" if make_rc == 0 else "failed"
    run1 = parse_run(
        _read_optional_json(out_dir / "run1-summary.json"),
        _read_optional_json(out_dir / "run1-tests.json"),
        _read_optional_json(out_dir / "run1-legacy.json"),
    )
    run2 = parse_run(
        _read_optional_json(out_dir / "run2-summary.json"),
        _read_optional_json(out_dir / "run2-tests.json"),
        _read_optional_json(out_dir / "run2-legacy.json"),
    )
    compare = _read_optional_json(out_dir / "compare.json") or {"files": []}
    churn = churn_from_compare(compare)
    churn_lines = [
        f"{row['path']}\t+{row['additions']}/-{row['deletions']}\t{row['churn']}"
        for row in churn["files"]
    ]
    (out_dir / "churn.txt").write_text(
        "\n".join(churn_lines) + ("\n" if churn_lines else ""), encoding="utf-8"
    )
    failures = dedupe_failures(run1, run2)
    fail_lines = []
    for item in failures:
        loc = item.get("file_line") or "?"
        runs = ",".join(item.get("runs") or [])
        fail_lines.append(
            f"{item.get('identifier')} {loc}: {item.get('message')} [{runs}]"
        )
    (out_dir / "failures.txt").write_text(
        "\n".join(fail_lines) + ("\n" if fail_lines else ""), encoding="utf-8"
    )
    watchdog = bool(meta.get("watchdog"))
    run1_rc = int(meta.get("run1_rc", 1))
    run2_rc = int(meta.get("run2_rc", 1))
    reason = str(meta.get("reason") or "")
    if watchdog and not reason:
        reason = "WATCHDOG"
    passed = (
        not watchdog
        and make_rc == 0
        and run1_rc == 0
        and run2_rc == 0
        and int(run1.get("failed") or 0) == 0
        and int(run2.get("failed") or 0) == 0
        and not churn["over_tolerance"]
        and bool(meta.get("sim_deleted"))
        and bool(meta.get("bill_untouched"))
        and bool(meta.get("source_verified"))
        and not meta.get("error")
    )
    if not passed and not reason:
        if meta.get("error"):
            reason = str(meta["error"])
        elif make_rc != 0:
            reason = "make ci failed"
        elif run1_rc != 0 or int(run1.get("failed") or 0):
            reason = "run1 failed"
        elif run2_rc != 0 or int(run2.get("failed") or 0):
            reason = "run2 failed"
        elif churn["over_tolerance"]:
            reason = "churn over cap"
        elif not meta.get("sim_deleted"):
            reason = "throwaway sim not deleted"
        elif not meta.get("bill_untouched"):
            reason = "Bill's sim guard failed"
        elif not meta.get("source_verified"):
            reason = "SOURCE MODIFIED"
    state = {
        "pass": passed,
        "sha": sha,
        "reason": reason if not passed else "",
        "make_ci": make_ci,
        "make_ci_tests": parse_make_ci_count(make_log),
        "run1": run1,
        "run2": run2,
        "failures": failures,
        "churn": churn,
        "wall": format_wall(float(meta.get("wall_seconds") or 0)),
        "sim_deleted": bool(meta.get("sim_deleted")),
        "bill_untouched": bool(meta.get("bill_untouched")),
        "source_modified": list(meta.get("source_modified") or []),
    }
    summary = render_summary(state)
    (out_dir / "summary.md").write_text(summary, encoding="utf-8")
    sys.stdout.write(summary)
    return 0 if passed else 1


def _assert(cond: bool, msg: str) -> None:
    if not cond:
        die(f"SELF-TEST FAIL: {msg}")


def self_test(fixtures: Path) -> int:
    compare = load_json(fixtures / "compare.json")
    churn = churn_from_compare(compare)
    expected_churn = (fixtures / "expected-churn.json").read_text(encoding="utf-8")
    got_churn = json.dumps(
        {
            "additions": churn["additions"],
            "deletions": churn["deletions"],
            "total": churn["total"],
            "cap_status": churn["cap_status"],
            "files": churn["files"],
        },
        indent=2,
    ) + "\n"
    _assert(got_churn == expected_churn, "churn calculator mismatch\n" + got_churn)

    pass_dir_state = {
        "pass": True,
        "sha": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
        "reason": "",
        "make_ci": "passed",
        "make_ci_tests": parse_make_ci_count(
            (fixtures / "make-ci-pass.log").read_text(encoding="utf-8")
        ),
        "run1": parse_run(
            load_json(fixtures / "run-summary-pass.json"),
            load_json(fixtures / "run-tests-pass.json"),
            None,
        ),
        "run2": parse_run(
            load_json(fixtures / "run-summary-pass.json"),
            load_json(fixtures / "run-tests-pass.json"),
            None,
        ),
        "failures": [],
        "churn": churn,
        "wall": "12m 3s",
        "sim_deleted": True,
        "bill_untouched": True,
        "source_modified": [],
    }
    _assert(pass_dir_state["make_ci_tests"] == 42, "make ci pass count")
    pass_summary = render_summary(pass_dir_state)
    expected_pass = (fixtures / "expected-summary-pass.md").read_text(encoding="utf-8")
    _assert(pass_summary == expected_pass, "pass summary mismatch\n" + pass_summary)
    _assert(pass_summary.count("\n") < 30, "pass summary over 30 lines")

    run1 = parse_run(
        load_json(fixtures / "run1-summary-fail.json"),
        load_json(fixtures / "run1-tests-fail-prefix.json"),
        None,
    )
    run2 = parse_run(
        load_json(fixtures / "run2-summary-fail.json"),
        load_json(fixtures / "run2-tests-fail-sourceLocation.json"),
        None,
    )
    _assert(run1["failed"] == 1, "run1 fail count")
    _assert(run1["failures"][0]["file_line"] == "GoalsTreeTests.swift:12", "prefix file:line")
    _assert(
        run1["failures"][0]["message"] == 'Expectation failed: "a" == "b"',
        "prefix message verbatim",
    )
    _assert(
        run2["failures"][0]["file_line"] == "GoalsTreeTests.swift:12",
        "sourceLocation file:line",
    )
    failures = dedupe_failures(run1, run2)
    _assert(len(failures) == 1, "failures deduped across runs")
    _assert(failures[0]["runs"] == ["run1", "run2"], "dedupe notes both runs")

    fail_state = {
        "pass": False,
        "sha": "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
        "reason": "run1 failed",
        "make_ci": "passed",
        "make_ci_tests": 42,
        "run1": run1,
        "run2": run2,
        "failures": failures,
        "churn": {
            "additions": 400,
            "deletions": 20,
            "total": 420,
            "cap_status": f"OVER CAP {CAP} (tolerance {CAP_TOLERANCE})",
        },
        "wall": "9m 1s",
        "sim_deleted": True,
        "bill_untouched": True,
        "source_modified": [],
    }
    fail_summary = render_summary(fail_state)
    expected_fail = (fixtures / "expected-summary-fail.md").read_text(encoding="utf-8")
    _assert(fail_summary == expected_fail, "fail summary mismatch\n" + fail_summary)
    _assert(fail_summary.count("\n") < 30, "fail summary over 30 lines")

    fail_count = parse_make_ci_count(
        (fixtures / "make-ci-fail.log").read_text(encoding="utf-8")
    )
    _assert(fail_count == 42, "make ci fail count")

    legacy_run = parse_run(None, None, load_json(fixtures / "legacy-fail.json"))
    _assert(legacy_run["failed"] == 1, "legacy failed count")
    _assert(
        legacy_run["failures"][0]["file_line"] == "GoalsTreeTests.swift:12",
        "legacy file:line",
    )

    picked = pick_sim(
        (fixtures / "ci.yml").read_text(encoding="utf-8"),
        load_json(fixtures / "devicetypes.json"),
        load_json(fixtures / "runtimes.json"),
    )
    _assert(picked["device_name"] == "iPhone Duo", "pick iPhone Duo")
    _assert(picked["runtime_id"].endswith("iOS-27-1"), "prefer ci.yml runtime when present")

    picked_fallback = pick_sim(
        (fixtures / "ci.yml").read_text(encoding="utf-8"),
        load_json(fixtures / "devicetypes.json"),
        load_json(fixtures / "runtimes-fallback.json"),
    )
    _assert(
        picked_fallback["runtime_id"].endswith("iOS-27-3"),
        "fall back to newest iOS runtime",
    )

    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp) / "src"
        root.mkdir()
        (root / "Makefile").write_text("ci:\n", encoding="utf-8")
        (root / "Apps").mkdir()
        (root / "Apps" / "Foo.swift").write_text("let x = 1\n", encoding="utf-8")
        before = snapshot_tree(root)
        (root / "DerivedData").mkdir()
        (root / "DerivedData" / "Build.log").write_text("built\n", encoding="utf-8")
        clean = check_tree(root, before)
        _assert(clean["verified"] is True, "build outputs must not fail source check")
        (root / "Apps" / "Foo.swift").write_text("let x = 2\n", encoding="utf-8")
        dirty = check_tree(root, before)
        _assert(dirty["verified"] is False, "edited source must fail source check")
        _assert(dirty["modified"] == ["Apps/Foo.swift"], "modified path listed")

        pass_out = Path(tmp) / "pass-out"
        fail_out = Path(tmp) / "fail-out"
        _write_finalize_out(pass_out, fixtures, failed=False)
        _write_finalize_out(fail_out, fixtures, failed=True)
        with redirect_stdout(io.StringIO()):
            pass_rc = finalize(pass_out)
            fail_rc = finalize(fail_out)
        _assert(pass_rc == 0, "finalize PASS must exit 0")
        _assert(fail_rc != 0, "finalize FAIL must exit non-zero")
        fail_summary_text = (fail_out / "summary.md").read_text(encoding="utf-8")
        _assert(fail_summary_text.startswith("GATE FAIL\n"), "finalize FAIL summary")

    print("SELF-TEST PASS")
    return 0


def _write_finalize_out(out_dir: Path, fixtures: Path, failed: bool) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "commit.txt").write_text(
        ("b" if failed else "a") * 40 + "\n", encoding="utf-8"
    )
    (out_dir / "make-ci.log").write_text(
        (fixtures / "make-ci-pass.log").read_text(encoding="utf-8"), encoding="utf-8"
    )
    (out_dir / "compare.json").write_text(
        (fixtures / "compare.json").read_text(encoding="utf-8"), encoding="utf-8"
    )
    if failed:
        (out_dir / "run1-summary.json").write_text(
            (fixtures / "run1-summary-fail.json").read_text(encoding="utf-8"),
            encoding="utf-8",
        )
        (out_dir / "run1-tests.json").write_text(
            (fixtures / "run1-tests-fail-prefix.json").read_text(encoding="utf-8"),
            encoding="utf-8",
        )
        (out_dir / "run2-summary.json").write_text(
            (fixtures / "run2-summary-fail.json").read_text(encoding="utf-8"),
            encoding="utf-8",
        )
        (out_dir / "run2-tests.json").write_text(
            (fixtures / "run2-tests-fail-sourceLocation.json").read_text(encoding="utf-8"),
            encoding="utf-8",
        )
        run_rc = 1
    else:
        for prefix in ("run1", "run2"):
            (out_dir / f"{prefix}-summary.json").write_text(
                (fixtures / "run-summary-pass.json").read_text(encoding="utf-8"),
                encoding="utf-8",
            )
            (out_dir / f"{prefix}-tests.json").write_text(
                (fixtures / "run-tests-pass.json").read_text(encoding="utf-8"),
                encoding="utf-8",
            )
        run_rc = 0
    meta = {
        "make_ci_rc": 0,
        "run1_rc": run_rc,
        "run2_rc": run_rc,
        "watchdog": False,
        "sim_deleted": True,
        "bill_untouched": True,
        "wall_seconds": 1,
        "reason": "",
        "error": "",
        "source_verified": True,
        "source_modified": [],
    }
    (out_dir / "gate-meta.json").write_text(
        json.dumps(meta, indent=2) + "\n", encoding="utf-8"
    )


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(prog="macbook-gate-lib.py")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_self = sub.add_parser("self-test")
    p_self.add_argument("--fixtures", required=True)

    p_churn = sub.add_parser("churn")
    p_churn.add_argument("--compare-json", required=True)

    p_final = sub.add_parser("finalize")
    p_final.add_argument("--out", required=True)

    p_fetch = sub.add_parser("fetch-compare")
    p_fetch.add_argument("--base", required=True)
    p_fetch.add_argument("--sha", required=True)
    p_fetch.add_argument("--out", required=True)

    p_pick = sub.add_parser("pick-sim")
    p_pick.add_argument("--ci-yml", required=True)
    p_pick.add_argument("--devicetypes", required=True)
    p_pick.add_argument("--runtimes", required=True)

    p_watch = sub.add_parser("watchdog")
    p_watch.add_argument("--idle", type=int, default=180)
    p_watch.add_argument("--log", required=True)
    p_watch.add_argument("command", nargs=argparse.REMAINDER)

    p_hash = sub.add_parser("hash-tree")
    p_hash.add_argument("--root", required=True)
    p_hash.add_argument("--out", required=True)

    p_check = sub.add_parser("check-tree")
    p_check.add_argument("--root", required=True)
    p_check.add_argument("--before", required=True)
    p_check.add_argument("--out", required=True)

    args = parser.parse_args(argv)
    if args.cmd == "self-test":
        return self_test(Path(args.fixtures))
    if args.cmd == "churn":
        churn = churn_from_compare(load_json(Path(args.compare_json)))
        json.dump(churn, sys.stdout, indent=2)
        sys.stdout.write("\n")
        return 0
    if args.cmd == "finalize":
        return finalize(Path(args.out))
    if args.cmd == "fetch-compare":
        fetch_compare(args.base, args.sha, Path(args.out))
        return 0
    if args.cmd == "pick-sim":
        picked = pick_sim(
            Path(args.ci_yml).read_text(encoding="utf-8"),
            load_json(Path(args.devicetypes)),
            load_json(Path(args.runtimes)),
        )
        json.dump(picked, sys.stdout)
        sys.stdout.write("\n")
        return 0
    if args.cmd == "watchdog":
        cmd = list(args.command)
        if cmd and cmd[0] == "--":
            cmd = cmd[1:]
        if not cmd:
            die("ERROR: watchdog needs a command")
        return run_watchdog(args.idle, Path(args.log), cmd)
    if args.cmd == "hash-tree":
        snap = snapshot_tree(Path(args.root))
        Path(args.out).write_text(json.dumps(snap, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        return 0
    if args.cmd == "check-tree":
        before = load_json(Path(args.before))
        if not isinstance(before, dict):
            die("ERROR: source-before.json must be an object")
        result = check_tree(Path(args.root), {str(k): str(v) for k, v in before.items()})
        Path(args.out).write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
        return 0
    die(f"ERROR: unknown command {args.cmd}")
    return 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
