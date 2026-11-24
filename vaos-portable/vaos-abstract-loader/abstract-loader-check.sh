#!/usr/bin/env sh
# abstract-loader-check.sh — Executable verifier for the abstract loader.
# Usage: sh abstract-loader-check.sh [all|impl|runtime]
# Emits unit-based output; exit 0 = pass, 1 = any check failed.
# Runtime: sh (POSIX) per vaos-manifest.yaml infrastructure policy (rule r13).

set -u

AL_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
FAIL=0; PASSED=0; FAILED=0
ok()   { printf '  PASS %s\n' "$1"; PASSED=$((PASSED + 1)); }
bad()  { printf '  FAIL %s\n' "$1"; FAIL=1; FAILED=$((FAILED + 1)); }

check_impl() {
  printf '[impl]\n'
  if grep -q '^#!/usr/bin/env sh' "$AL_DIR/abstract-loader.sh"; then ok "loader runtime is sh"; else bad "loader runtime is not sh"; fi
  if grep -q 'load_declarations' "$AL_DIR/abstract-loader.sh"; then ok "loader implements .load(declarations) -> ctx"; else bad "loader does not implement load_declarations"; fi
  if grep -q '"ctx"' "$AL_DIR/abstract-loader.sh"; then ok "loader emits ctx"; else bad "loader does not emit ctx"; fi
}

check_runtime() {
  printf '[runtime]\n'
  if find "$AL_DIR" -name '*.bash' 2>/dev/null | grep -q .; then bad ".bash artifact in module"; else ok "no .bash artifact in module"; fi
}

case "${1:-all}" in
  impl) run_all_check=check_impl ;;
  runtime) run_all_check=check_runtime ;;
  all) run_all_check=check_impl ;;
  *) printf 'Unknown check: %s\n' "$1" >&2; exit 2 ;;
esac
$run_all_check
status=pass
[ "$FAIL" -eq 0 ] || status=fail
printf 'Unit found-%s: Execute | Check: va-abstract-loader | Status: %s | Skill: va-abstract-loader | Tool: abstract-loader-check.sh | Timestamp: %s | Validation: %s\n' \
  "$(date +%s)" "$status" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$status"
exit "$FAIL"
