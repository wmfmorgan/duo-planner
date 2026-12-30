#!/usr/bin/env python3
from __future__ import annotations

import importlib.util
import io
import json
import sys
import tempfile
from contextlib import redirect_stdout
from pathlib import Path

LIB_PATH = Path(__file__).with_name("macbook-gate-lib.py")
SPEC = importlib.util.spec_from_file_location("macbook_gate_lib", LIB_PATH)
if SPEC is None or SPEC.loader is None:
    raise SystemExit("could not load macbook-gate-lib.py")
lib = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(lib)


def _assert(cond: bool, msg: str) -> None:
    if not cond:
        lib.die(f"SELF-TEST FAIL: {msg}")


def _write_finalize_out(
    out_dir: Path,
    fixtures: Path,
    failed: bool,
    zero_tests: bool = False,
    churn_adds: int | None = None,
    agents_text: str | None = None,
    make_ci_failed: bool = False,
    watchdog: bool = False,
) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "commit.txt").write_text(
        ("b" if failed or zero_tests or churn_adds else "a") * 40 + "\n",
        encoding="utf-8",
    )
    (out_dir / "make-ci.log").write_text(
        (fixtures / "make-ci-pass.log").read_text(encoding="utf-8"), encoding="utf-8"
    )
    if churn_adds is None:
        (out_dir / "compare.json").write_text(
            (fixtures / "compare.json").read_text(encoding="utf-8"), encoding="utf-8"
        )
    else:
        (out_dir / "compare.json").write_text(
            json.dumps(
                {
                    "files": [
                        {
                            "filename": "Apps/DuoPlannerApp/DuoPlannerApp/RootShellView.swift",
                            "additions": churn_adds,
                            "deletions": 0,
                            "status": "modified",
                        }
                    ]
                },
                indent=2,
            )
            + "\n",
            encoding="utf-8",
        )
    (out_dir / "AGENTS.md").write_text(
        agents_text
        if agents_text is not None
        else (fixtures / "AGENTS.md").read_text(encoding="utf-8"),
        encoding="utf-8",
    )
    if zero_tests:
        for prefix in ("run1", "run2"):
            (out_dir / f"{prefix}-summary.json").write_text(
                (fixtures / "run-summary-zero.json").read_text(encoding="utf-8"),
                encoding="utf-8",
            )
            (out_dir / f"{prefix}-tests.json").write_text(
                (fixtures / "run-tests-pass.json").read_text(encoding="utf-8"),
                encoding="utf-8",
            )
        run_rc = 0
    elif failed:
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
        "make_ci_rc": 1 if make_ci_failed else 0,
        "run1_rc": run_rc,
        "run2_rc": run_rc,
        "watchdog": watchdog,
        "sim_deleted": True,
        "bill_untouched": True,
        "wall_seconds": 1,
        "reason": "",
        "error": "",
        "source_verified": True,
        "source_checked": True,
        "source_modified": [],
    }
    (out_dir / "gate-meta.json").write_text(
        json.dumps(meta, indent=2) + "\n", encoding="utf-8"
    )


def self_test(fixtures: Path) -> int:
    agents = (fixtures / "AGENTS.md").read_text(encoding="utf-8")
    rules = lib.parse_agents_rules(agents)
    _assert(rules["cap"] == 380, "cap parsed from AGENTS.md fixture")
    try:
        lib.parse_agents_rules("no cap here\n")
        _assert(False, "missing cap must raise")
    except ValueError as exc:
        _assert("could not parse production churn cap" in str(exc), "parse failure message")

    compare = lib.load_json(fixtures / "compare.json")
    churn = lib.churn_from_compare(compare, rules)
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
    for path in (
        "Apps/DuoPlannerApp/DuoPlannerApp.xcodeproj/xcshareddata/xcschemes/DuoPlannerApp.xcscheme",
        "Apps/DuoPlannerApp/DuoPlannerApp/Assets.xcassets/Contents.json",
        "Apps/DuoPlannerApp/DuoPlannerApp/DuoPlannerApp.entitlements",
        "Apps/DuoPlannerApp/DuoPlannerAppTests/GoalsTreeTests.swift",
        "Packages/DuoPlannerCore/Tests/DuoPlannerCoreTests/GoalTests.swift",
        "docs/ux/duo-planner-v2.md",
        "Apps/DuoPlannerApp/DuoPlannerApp.xcodeproj/project.pbxproj",
        ".github/workflows/ci.yml",
    ):
        _assert(lib.excluded_from_churn(path), f"excluded path counted: {path}")
    _assert(
        not lib.excluded_from_churn(
            "Apps/DuoPlannerApp/DuoPlannerApp/RootShellView.swift"
        ),
        "production file excluded",
    )

    over = lib.churn_from_compare(
        {
            "files": [
                {
                    "filename": "Apps/DuoPlannerApp/DuoPlannerApp/RootShellView.swift",
                    "additions": 381,
                    "deletions": 0,
                }
            ]
        },
        rules,
    )
    _assert(over["over_cap"] is True, "381 must exceed cap 380")
    _assert(over["cap_status"] == "over cap by 1", "over cap status")

    pass_dir_state = {
        "pass": True,
        "sha": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
        "reason": "",
        "make_ci": "passed",
        "make_ci_tests": lib.parse_make_ci_count(
            (fixtures / "make-ci-pass.log").read_text(encoding="utf-8")
        ),
        "run1": lib.parse_run(
            lib.load_json(fixtures / "run-summary-pass.json"),
            lib.load_json(fixtures / "run-tests-pass.json"),
            None,
        ),
        "run2": lib.parse_run(
            lib.load_json(fixtures / "run-summary-pass.json"),
            lib.load_json(fixtures / "run-tests-pass.json"),
            None,
        ),
        "failures": [],
        "churn": churn,
        "wall": "12m 3s",
        "sim_deleted": True,
        "bill_untouched": True,
        "source_modified": [],
        "source_checked": True,
    }
    _assert(pass_dir_state["make_ci_tests"] == 42, "make ci pass count")
    pass_summary = lib.render_summary(pass_dir_state)
    expected_pass = (fixtures / "expected-summary-pass.md").read_text(encoding="utf-8")
    _assert(pass_summary == expected_pass, "pass summary mismatch\n" + pass_summary)
    _assert(pass_summary.count("\n") < 30, "pass summary over 30 lines")

    run1 = lib.parse_run(
        lib.load_json(fixtures / "run1-summary-fail.json"),
        lib.load_json(fixtures / "run1-tests-fail-prefix.json"),
        None,
    )
    run2 = lib.parse_run(
        lib.load_json(fixtures / "run2-summary-fail.json"),
        lib.load_json(fixtures / "run2-tests-fail-sourceLocation.json"),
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
    failures = lib.dedupe_failures(run1, run2)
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
            "cap_status": "over cap by 40",
        },
        "wall": "9m 1s",
        "sim_deleted": True,
        "bill_untouched": True,
        "source_modified": [],
        "source_checked": True,
    }
    fail_summary = lib.render_summary(fail_state)
    expected_fail = (fixtures / "expected-summary-fail.md").read_text(encoding="utf-8")
    _assert(fail_summary == expected_fail, "fail summary mismatch\n" + fail_summary)
    _assert(fail_summary.count("\n") < 30, "fail summary over 30 lines")

    fail_count = lib.parse_make_ci_count(
        (fixtures / "make-ci-fail.log").read_text(encoding="utf-8")
    )
    _assert(fail_count == 42, "make ci fail count")

    legacy_run = lib.parse_run(None, None, lib.load_json(fixtures / "legacy-fail.json"))
    _assert(legacy_run["failed"] == 1, "legacy failed count")
    _assert(
        legacy_run["failures"][0]["file_line"] == "GoalsTreeTests.swift:12",
        "legacy file:line",
    )

    picked = lib.pick_sim(
        (fixtures / "ci.yml").read_text(encoding="utf-8"),
        lib.load_json(fixtures / "devicetypes.json"),
        lib.load_json(fixtures / "runtimes.json"),
    )
    _assert(picked["device_name"] == "iPhone Duo", "pick iPhone Duo")
    _assert(picked["runtime_id"].endswith("iOS-27-1"), "prefer ci.yml runtime when present")

    picked_fallback = lib.pick_sim(
        (fixtures / "ci.yml").read_text(encoding="utf-8"),
        lib.load_json(fixtures / "devicetypes.json"),
        lib.load_json(fixtures / "runtimes-fallback.json"),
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
        before = lib.snapshot_tree(root)
        (root / "DerivedData").mkdir()
        (root / "DerivedData" / "Build.log").write_text("built\n", encoding="utf-8")
        clean = lib.check_tree(root, before)
        _assert(clean["verified"] is True, "build outputs must not fail source check")
        (root / "Apps" / "Foo.swift").write_text("let x = 2\n", encoding="utf-8")
        dirty = lib.check_tree(root, before)
        _assert(dirty["verified"] is False, "edited source must fail source check")
        _assert(dirty["modified"] == ["Apps/Foo.swift"], "modified path listed")

        pass_out = Path(tmp) / "pass-out"
        fail_out = Path(tmp) / "fail-out"
        cap_out = Path(tmp) / "cap-out"
        zero_out = Path(tmp) / "zero-out"
        parse_out = Path(tmp) / "parse-out"
        make_ci_out = Path(tmp) / "make-ci-out"
        watchdog_out = Path(tmp) / "watchdog-out"
        _write_finalize_out(pass_out, fixtures, failed=False)
        _write_finalize_out(fail_out, fixtures, failed=True)
        _write_finalize_out(cap_out, fixtures, failed=False, churn_adds=381)
        _write_finalize_out(zero_out, fixtures, failed=False, zero_tests=True)
        _write_finalize_out(
            parse_out, fixtures, failed=False, agents_text="no cap in this file\n"
        )
        _write_finalize_out(make_ci_out, fixtures, failed=False, make_ci_failed=True)
        _write_finalize_out(
            watchdog_out,
            fixtures,
            failed=False,
            make_ci_failed=True,
            watchdog=True,
        )
        for name in (
            "run1-summary.json",
            "run1-tests.json",
            "run2-summary.json",
            "run2-tests.json",
        ):
            path = watchdog_out / name
            if path.exists():
                path.unlink()
        watchdog_meta = json.loads((watchdog_out / "gate-meta.json").read_text(encoding="utf-8"))
        watchdog_meta["run1_rc"] = 1
        watchdog_meta["run2_rc"] = 1
        watchdog_meta["reason"] = "WATCHDOG"
        (watchdog_out / "gate-meta.json").write_text(
            json.dumps(watchdog_meta, indent=2) + "\n", encoding="utf-8"
        )
        with redirect_stdout(io.StringIO()):
            pass_rc = lib.finalize(pass_out)
            fail_rc = lib.finalize(fail_out)
            cap_rc = lib.finalize(cap_out)
            zero_rc = lib.finalize(zero_out)
            parse_rc = lib.finalize(parse_out)
            make_ci_rc = lib.finalize(make_ci_out)
            watchdog_rc = lib.finalize(watchdog_out)
        _assert(pass_rc == 0, "finalize PASS must exit 0")
        _assert(fail_rc != 0, "finalize FAIL must exit non-zero")
        _assert(cap_rc != 0, "381 churn must FAIL")
        _assert(zero_rc != 0, "zero executed tests must FAIL")
        _assert(parse_rc != 0, "unparsed cap must FAIL")
        _assert(make_ci_rc != 0, "make ci failure must FAIL")
        fail_summary_text = (fail_out / "summary.md").read_text(encoding="utf-8")
        _assert(fail_summary_text.startswith("GATE FAIL\n"), "finalize FAIL summary")
        _assert("reason: run1 failed" in fail_summary_text, "run1 fail reason")
        make_ci_summary = (make_ci_out / "summary.md").read_text(encoding="utf-8")
        _assert("reason: make ci failed" in make_ci_summary, "make ci fail reason")
        _assert(watchdog_rc != 0, "make ci watchdog must FAIL")
        watchdog_summary = (watchdog_out / "summary.md").read_text(encoding="utf-8")
        _assert("reason: WATCHDOG" in watchdog_summary, "watchdog reason")
        _assert("run1: executed 0" in watchdog_summary, "watchdog skips run1")
        _assert("run2: executed 0" in watchdog_summary, "watchdog skips run2")
        gate_sh = Path(__file__).with_name("macbook-gate.sh").read_text(encoding="utf-8")
        _assert(
            'run_watched "${OUT}/make-ci.log" make -C "$SRC_ROOT" ci' in gate_sh,
            "make ci uses make -C in the parent shell",
        )
        _assert('(cd "$SRC_ROOT"' not in gate_sh, "run_watched must not run in a subshell")
        for line in gate_sh.splitlines():
            stripped = line.strip()
            if "run_watched" in stripped and not stripped.startswith("run_watched()"):
                _assert(" | " not in stripped, f"run_watched in pipeline: {stripped}")
                _assert(not stripped.startswith("("), f"run_watched in subshell: {stripped}")
        cap_summary = (cap_out / "summary.md").read_text(encoding="utf-8")
        _assert("over cap by 1" in cap_summary, "381 summary names over cap")
        zero_summary = (zero_out / "summary.md").read_text(encoding="utf-8")
        _assert("zero tests executed" in zero_summary, "zero tests reason")
        parse_summary = (parse_out / "summary.md").read_text(encoding="utf-8")
        _assert(
            "could not parse production churn cap from AGENTS.md" in parse_summary,
            "parse failure reason",
        )

    print("SELF-TEST PASS")
    return 0


def main(argv: list[str]) -> int:
    fixtures = Path(argv[1]) if len(argv) > 1 else Path(__file__).with_name("fixtures")
    return self_test(fixtures)


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
