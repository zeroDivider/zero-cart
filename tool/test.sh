#!/usr/bin/env bash
# Run the test suite once, then re-run only the files that failed.
#   tool/test.sh            full suite in 4 parallel bundles (no coverage);
#                           records failing files
#   tool/test.sh --failed   re-run only the files recorded as failing
#                           (each in its own isolate, as in CI)
# Failing files are kept in build/failed_tests.txt (build/ is git-ignored).
# The full gate before the final commit is still tool/check.sh.
set -uo pipefail

cd "$(dirname "$0")/.."
mkdir -p build
LOG=build/test_run.json
FAILED=build/failed_tests.txt

mode=full
[[ "${1:-}" == "--failed" ]] && mode=failed

# Generated bundles must not stay behind: `dart format .` would flag them.
trap 'rm -rf build/bundles' EXIT

targets=()
if [[ "$mode" == failed ]]; then
  if [[ ! -s "$FAILED" ]]; then
    echo "No recorded failures. Run tool/test.sh (full) first."
    exit 0
  fi
  while IFS= read -r f; do [[ -n "$f" ]] && targets+=("$f"); done < "$FAILED"
  echo "==> re-running ${#targets[@]} failed file(s)"
else
  # Bundles compile once instead of once per file (see gen_test_bundles.dart).
  while IFS= read -r f; do [[ -n "$f" ]] && targets+=("$f"); done \
    < <(dart run tool/gen_test_bundles.dart build/bundles 4 | tr -d '\r')
fi

flutter test "${targets[@]}" --reporter failures-only --file-reporter "json:$LOG"
status=$?

dart run tool/failed_tests.dart "$LOG" > "$FAILED"

if [[ -s "$FAILED" ]]; then
  echo
  echo "==> failing files (saved to $FAILED):"
  cat "$FAILED"
  echo "Fix them, then run: tool/test.sh --failed"
  exit 1
fi

if [[ "$mode" == failed ]]; then
  echo "==> previously failing files pass. Run tool/test.sh once more for a full green run."
fi
exit "$status"
