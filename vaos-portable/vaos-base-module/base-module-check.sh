#!/usr/bin/env sh
# base-module-check.sh — Executable verifier for the base module.
# Usage: sh base-module-check.sh [all|module|string|primitives]
# Emits unit-based output; exit 0 = pass, 1 = any check failed.
# Runtime: sh (POSIX) per vaos-manifest.yaml infrastructure policy (rule r13).

set -u

BM_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
FAIL=0; PASSED=0; FAILED=0
ok()   { printf '  PASS %s\n' "$1"; PASSED=$((PASSED + 1)); }
bad()  { printf '  FAIL %s\n' "$1"; FAIL=1; FAILED=$((FAILED + 1)); }

check_module() {
  printf '[module]\n'
  BM="$BM_DIR/base-module.yaml"
  if grep -q '^kind: BaseModule$' "$BM"; then ok "kind is BaseModule"; else bad "kind is not BaseModule"; fi
  if grep -q '^  level: 0$' "$BM"; then ok "base module grounds at level L=0"; else bad "level is not 0"; fi
}

check_string() {
  printf '[string]\n'
  if grep -q '^  abstract_string: "S_L"$' "$BM_DIR/base-module.yaml"; then ok "abstract string on L is S_L"; else bad "abstract string on L is not S_L"; fi
  if grep -q '^  symbol: ' "$BM_DIR/base-module.yaml"; then ok "base module symbol declared"; else bad "base module symbol missing"; fi
}

check_primitives() {
  printf '[primitives]\n'
  if grep -q '^    formal: true$' "$BM_DIR/base-module.yaml"; then ok "formal primitive enabled"; else bad "formal primitive not enabled"; fi
  if grep -q '^    symbolic: true$' "$BM_DIR/base-module.yaml"; then ok "symbolic primitive enabled"; else bad "symbolic primitive not enabled"; fi
  if grep -q '^    computation: true$' "$BM_DIR/base-module.yaml"; then ok "computation primitive enabled"; else bad "computation primitive not enabled"; fi
}

case "${1:-all}" in
  module) run_all_check=check_module ;;
  string) run_all_check=check_string ;;
  primitives) run_all_check=check_primitives ;;
  all) run_all_check=check_module ;;
  *) printf 'Unknown check: %s\n' "$1" >&2; exit 2 ;;
esac
$run_all_check
status=pass
[ "$FAIL" -eq 0 ] || status=fail
printf 'Unit found-%s: Execute | Check: va-base-module | Status: %s | Skill: va-base-module | Tool: base-module-check.sh | Timestamp: %s | Validation: %s\n' \
  "$(date +%s)" "$status" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$status"
exit "$FAIL"
