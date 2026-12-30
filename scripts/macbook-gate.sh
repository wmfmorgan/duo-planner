#!/usr/bin/env bash
set -euo pipefail

PROTECTED_SIMS="${DUO_GATE_PROTECTED_SIMS:-0AF516C9-9BE4-46D4-A1B9-403A0E52A083}"
WATCHDOG_IDLE=180
REPO_TARBALL="https://codeload.github.com/wmfmorgan/duo-planner/tar.gz"
PROJECT="Apps/DuoPlannerApp/DuoPlannerApp.xcodeproj"
SCHEME="DuoPlannerApp"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIB="${SCRIPT_DIR}/macbook-gate-lib.py"
SELFTEST="${SCRIPT_DIR}/macbook-gate-selftest.py"
FIXTURES="${SCRIPT_DIR}/fixtures"

SHA=""
BASE="main"
OUT=""
SELF_TEST=0
SHOTS=()

TMPDIR_GATE=""
SIM_UDID=""
SIM_DELETED=1
BILL_UNTOUCHED=1
WATCHDOG=0
MAKE_CI_RC=1
RUN1_RC=1
RUN2_RC=1
REASON=""
ERROR=""
START_EPOCH=0
FINALIZED=0
SRC_ROOT=""
SOURCE_VERIFIED=0
SOURCE_CHECKED=0
SOURCE_MODIFIED=""

usage() {
  cat <<'EOF'
Usage: scripts/macbook-gate.sh <commit-sha> [--base <base-sha>] [--out <dir>] [--shots <ui-test-identifier>...]
       scripts/macbook-gate.sh --self-test
EOF
}

die() {
  echo "ERROR: $*" >&2
  ERROR="$*"
  exit 1
}

is_protected_udid() {
  local udid="${1:-}"
  local upper item
  upper="$(printf '%s' "$udid" | tr '[:lower:]' '[:upper:]')"
  local IFS=','
  local -a items=()
  read -r -a items <<<"$PROTECTED_SIMS"
  for item in "${items[@]}"; do
    item="$(printf '%s' "$item" | tr -d '[:space:]' | tr '[:lower:]' '[:upper:]')"
    if [[ -n "$item" && "$upper" == "$item" ]]; then
      return 0
    fi
  done
  return 1
}

guard_udid() {
  local udid="${1:-}"
  if is_protected_udid "$udid"; then
    BILL_UNTOUCHED=0
    die "refusing to target protected simulator ${udid}"
  fi
}

refuse_all_devices() {
  local joined="$*"
  case "$joined" in
    *"erase all"*|*"delete all"*|*"shutdown all"*)
      die "refusing simctl command that touches every device: $joined"
      ;;
  esac
}

safe_simctl() {
  refuse_all_devices "$*"
  local arg
  for arg in "$@"; do
    if [[ "$arg" =~ ^[0-9A-Fa-f-]{36}$ ]]; then
      guard_udid "$arg"
    fi
  done
  xcrun simctl "$@"
}

write_meta() {
  local wall=0
  if [[ "$START_EPOCH" -gt 0 ]]; then
    wall=$(( $(date +%s) - START_EPOCH ))
  fi
  python3 - "$OUT" "$MAKE_CI_RC" "$RUN1_RC" "$RUN2_RC" "$WATCHDOG" "$SIM_DELETED" "$BILL_UNTOUCHED" "$wall" "$REASON" "$ERROR" "$SOURCE_VERIFIED" "$SOURCE_CHECKED" "$SOURCE_MODIFIED" <<'PY'
import json, sys
out, make_rc, run1, run2, watchdog, sim_deleted, bill, wall, reason, error, source_verified, source_checked, source_modified = sys.argv[1:]
meta = {
    "make_ci_rc": int(make_rc),
    "run1_rc": int(run1),
    "run2_rc": int(run2),
    "watchdog": bool(int(watchdog)),
    "sim_deleted": bool(int(sim_deleted)),
    "bill_untouched": bool(int(bill)),
    "wall_seconds": int(wall),
    "reason": reason,
    "error": error,
    "source_verified": bool(int(source_verified)),
    "source_checked": bool(int(source_checked)),
    "source_modified": [p for p in source_modified.split("\n") if p],
}
with open(out + "/gate-meta.json", "w", encoding="utf-8") as fh:
    json.dump(meta, fh, indent=2)
    fh.write("\n")
PY
}

verify_source_tree() {
  if [[ -z "${SRC_ROOT}" ]]; then
    SOURCE_VERIFIED=0
    SOURCE_CHECKED=0
    SOURCE_MODIFIED=""
    echo "source edits: not checked"
    return 0
  fi
  if [[ ! -d "${SRC_ROOT}" || ! -f "${OUT}/source-before.json" ]]; then
    SOURCE_VERIFIED=0
    SOURCE_CHECKED=0
    SOURCE_MODIFIED="extracted tree missing"
    echo "source edits: not checked"
    return 0
  fi
  local check_out
  check_out="$(python3 "$LIB" check-tree --root "$SRC_ROOT" --before "${OUT}/source-before.json" --out "${OUT}/source-check.json")"
  SOURCE_CHECKED=1
  SOURCE_VERIFIED="${check_out%%$'\n'*}"
  if [[ "$check_out" == *$'\n'* ]]; then
    SOURCE_MODIFIED="${check_out#*$'\n'}"
  else
    SOURCE_MODIFIED=""
  fi
}

cleanup() {
  local rc=$?
  set +e
  if [[ -n "${OUT}" && -d "${OUT}" && "$SELF_TEST" -eq 0 ]]; then
    verify_source_tree
  fi
  if [[ -n "${SIM_UDID}" ]]; then
    local upper
    upper="$(printf '%s' "$SIM_UDID" | tr '[:lower:]' '[:upper:]')"
    if is_protected_udid "$SIM_UDID"; then
      BILL_UNTOUCHED=0
      SIM_DELETED=0
    else
      xcrun simctl shutdown "$SIM_UDID" >/dev/null 2>&1 || true
      if xcrun simctl delete "$SIM_UDID" >/dev/null 2>&1; then
        SIM_DELETED=1
      else
        SIM_DELETED=0
      fi
    fi
    SIM_UDID=""
  fi
  if [[ -n "${OUT}" && -d "${OUT}" && "$FINALIZED" -eq 0 && "$SELF_TEST" -eq 0 ]]; then
    write_meta
    local finalize_rc=0
    python3 "$LIB" finalize --out "$OUT" || finalize_rc=$?
    FINALIZED=1
    rc=$(( rc != 0 ? rc : finalize_rc ))
  fi
  if [[ -n "${TMPDIR_GATE}" && -d "${TMPDIR_GATE}" ]]; then
    rm -rf "${TMPDIR_GATE}"
  fi
  exit "$rc"
}

run_watched() {
  local log="$1"
  shift
  local rc=0
  python3 "$LIB" watchdog --idle "$WATCHDOG_IDLE" --log "$log" -- "$@" || rc=$?
  if [[ "$rc" -eq 124 ]]; then
    WATCHDOG=1
    REASON="WATCHDOG"
    rc=1
  fi
  return "$rc"
}

create_throwaway_sim() {
  local shortsha="$1"
  local epoch name pick device_type runtime_id
  epoch="$(date +%s)"
  name="gate-${shortsha}-${epoch}"
  xcrun simctl list devicetypes -j >"${TMPDIR_GATE}/devicetypes.json"
  xcrun simctl list runtimes -j >"${TMPDIR_GATE}/runtimes.json"
  pick="$(python3 "$LIB" pick-sim \
    --ci-yml "${SRC_ROOT}/.github/workflows/ci.yml" \
    --devicetypes "${TMPDIR_GATE}/devicetypes.json" \
    --runtimes "${TMPDIR_GATE}/runtimes.json")"
  device_type="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["device_type"])' <<<"$pick")"
  runtime_id="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["runtime_id"])' <<<"$pick")"
  echo "Creating throwaway simulator ${name} (${device_type} ${runtime_id})"
  SIM_UDID="$(safe_simctl create "$name" "$device_type" "$runtime_id")"
  SIM_UDID="$(printf '%s' "$SIM_UDID" | tr -d '[:space:]')"
  guard_udid "$SIM_UDID"
  SIM_DELETED=0
  echo "Throwaway simulator UDID=${SIM_UDID}"
  safe_simctl boot "$SIM_UDID"
  safe_simctl bootstatus "$SIM_UDID" -b
}

delete_throwaway_sim() {
  if [[ -z "${SIM_UDID}" ]]; then
    return 0
  fi
  guard_udid "$SIM_UDID"
  safe_simctl shutdown "$SIM_UDID" >/dev/null 2>&1 || true
  safe_simctl delete "$SIM_UDID"
  SIM_DELETED=1
  SIM_UDID=""
}

dump_xcresult() {
  local bundle="$1"
  local prefix="$2"
  if [[ ! -d "$bundle" ]]; then
    echo "ERROR: missing result bundle ${bundle}" >&2
    return 1
  fi
  if xcrun xcresulttool get test-results summary --path "$bundle" >"${OUT}/${prefix}-summary.json"; then
    xcrun xcresulttool get test-results tests --path "$bundle" >"${OUT}/${prefix}-tests.json" || true
  else
    echo "Modern xcresulttool summary failed; trying legacy" >&2
    xcrun xcresulttool get --legacy --format json --path "$bundle" >"${OUT}/${prefix}-legacy.json" \
      || xcrun xcresulttool get --format json --path "$bundle" >"${OUT}/${prefix}-legacy.json"
  fi
}

run_xcodebuild_test() {
  local prefix="$1"
  shift
  local dest="platform=iOS Simulator,id=${SIM_UDID}"
  local derived="${TMPDIR_GATE}/DerivedData-${prefix}"
  guard_udid "$SIM_UDID"
  mkdir -p "$derived"
  run_watched "${OUT}/${prefix}.log" \
    xcodebuild test \
      -project "${SRC_ROOT}/${PROJECT}" \
      -scheme "$SCHEME" \
      -destination "$dest" \
      -sdk iphonesimulator \
      -derivedDataPath "$derived" \
      -parallel-testing-enabled NO \
      -resultBundlePath "${OUT}/${prefix}.xcresult" \
      CODE_SIGNING_ALLOWED=NO \
      "$@"
}

parse_args() {
  if [[ $# -eq 0 ]]; then
    usage
    exit 2
  fi
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --self-test)
        SELF_TEST=1
        shift
        ;;
      --base)
        [[ $# -ge 2 ]] || die "--base needs a value"
        BASE="$2"
        shift 2
        ;;
      --out)
        [[ $# -ge 2 ]] || die "--out needs a value"
        OUT="$2"
        shift 2
        ;;
      --shots)
        shift
        while [[ $# -gt 0 && "$1" != --* ]]; do
          SHOTS+=("$1")
          shift
        done
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      --*)
        die "unknown flag $1"
        ;;
      *)
        if [[ -z "$SHA" ]]; then
          SHA="$1"
          shift
        else
          die "unexpected argument $1"
        fi
        ;;
    esac
  done
}

self_test() {
  python3 "$SELFTEST" "$FIXTURES"
}

main_gate() {
  local shortsha timestamp src_entry
  if [[ ! "$SHA" =~ ^[0-9A-Fa-f]{7,40}$ ]]; then
    die "commit sha must be 7 to 40 hex characters"
  fi
  shortsha="$(printf '%s' "$SHA" | cut -c1-7 | tr '[:upper:]' '[:lower:]')"
  timestamp="$(date +%Y%m%d-%H%M%S)"
  if [[ -z "$OUT" ]]; then
    OUT="${HOME}/duo-planner-gates/${shortsha}-${timestamp}"
  fi
  mkdir -p "$OUT"
  printf '%s\n' "$SHA" >"${OUT}/commit.txt"
  START_EPOCH="$(date +%s)"
  trap cleanup EXIT
  trap 'ERROR="line $LINENO: $BASH_COMMAND"' ERR

  TMPDIR_GATE="$(mktemp -d /tmp/duo-planner-gate.XXXXXX)"
  echo "Fetching ${REPO_TARBALL}/${SHA}"
  run_watched "${OUT}/fetch.log" \
    curl -fL --retry 3 --progress-bar -o "${TMPDIR_GATE}/src.tar.gz" "${REPO_TARBALL}/${SHA}"
  tar -xzf "${TMPDIR_GATE}/src.tar.gz" -C "${TMPDIR_GATE}"
  src_entry=""
  local dir
  for dir in "${TMPDIR_GATE}"/*/; do
    [[ -d "$dir" ]] || continue
    src_entry="${dir%/}"
    break
  done
  [[ -n "$src_entry" ]] || die "tarball did not contain a source directory"
  SRC_ROOT="$src_entry"
  python3 "$LIB" hash-tree --root "$SRC_ROOT" --out "${OUT}/source-before.json"
  cp "${SRC_ROOT}/AGENTS.md" "${OUT}/AGENTS.md"

  echo "Resolving production churn against ${BASE}"
  python3 "$LIB" fetch-compare --base "$BASE" --sha "$SHA" --out "${OUT}/compare.json"

  create_throwaway_sim "$shortsha"

  echo "Running make ci"
  local prev_dir
  prev_dir="$(pwd)"
  cd "$SRC_ROOT"
  set +e
  run_watched "${OUT}/make-ci.log" make ci
  MAKE_CI_RC=$?
  set -e
  cd "$prev_dir"

  if [[ "$WATCHDOG" -eq 0 ]]; then
    echo "Running xcodebuild test run1"
    set +e
    run_xcodebuild_test run1
    RUN1_RC=$?
    set -e
    dump_xcresult "${OUT}/run1.xcresult" run1 || true
  fi

  if [[ "$WATCHDOG" -eq 0 ]]; then
    echo "Running xcodebuild test run2"
    set +e
    run_xcodebuild_test run2
    RUN2_RC=$?
    set -e
    dump_xcresult "${OUT}/run2.xcresult" run2 || true
  fi

  if [[ "$WATCHDOG" -eq 0 && ${#SHOTS[@]} -gt 0 && "$MAKE_CI_RC" -eq 0 && "$RUN1_RC" -eq 0 && "$RUN2_RC" -eq 0 ]]; then
    echo "Capturing shots for: ${SHOTS[*]}"
    delete_throwaway_sim
    create_throwaway_sim "$shortsha"
    mkdir -p "${OUT}/shots"
    local shot only_args=()
    for shot in "${SHOTS[@]}"; do
      if [[ "$shot" == *"/"* ]]; then
        only_args+=("-only-testing:${shot}")
      else
        only_args+=("-only-testing:DuoPlannerAppUITests/${shot}")
      fi
    done
    set +e
    run_xcodebuild_test shots "${only_args[@]}"
    local shots_rc=$?
    set -e
    if [[ -d "${OUT}/shots.xcresult" ]]; then
      xcrun xcresulttool export attachments --path "${OUT}/shots.xcresult" --output-path "${OUT}/shots" || true
    fi
    if [[ "$shots_rc" -ne 0 ]]; then
      REASON="shots failed"
      ERROR="shots failed"
    fi
  fi

  delete_throwaway_sim
}

parse_args "$@"

if [[ "$SELF_TEST" -eq 1 ]]; then
  self_test
  exit $?
fi

if [[ -z "$SHA" ]]; then
  usage
  exit 2
fi

main_gate
