#!/usr/bin/env sh
# declarative-definitions-check.sh — Executable verifier for the base declarative
# definitions module: base items are declarative-only (no formal definitions).
# Usage: sh declarative-definitions-check.sh [all|items|formal]
# Emits unit-based output; exit 0 = pass, 1 = any check failed.
# Runtime: sh (POSIX) per vaos-manifest.yaml infrastructure policy (rule r13).

set -u

DD_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
PORTABLE_ROOT="$(CDPATH= cd -- "$DD_DIR/.." && pwd)"
DD="$DD_DIR/declarative-definitions.yaml"

FAIL=0; PASSED=0; FAILED=0
ok()   { printf '  PASS %s\n' "$1"; PASSED=$((PASSED + 1)); }
bad()  { printf '  FAIL %s\n' "$1"; FAIL=1; FAILED=$((FAILED + 1)); }

check_items() {
  printf '[items]\n'
  if grep -q '^kind: DeclarativeDefinitions$' "$DD"; then ok "kind is DeclarativeDefinitions"; else bad "kind is not DeclarativeDefinitions"; fi
  if grep -q '^  base_items_without_definitions: true$' "$DD"; then ok "base items are declarative-only (no formal definition required)"; else bad "base_items_without_definitions is not true"; fi
  if grep -q '^  formal_definitions: \[\]$' "$DD"; then ok "formal_definitions is empty (base items carry no formal def)"; else bad "formal_definitions is not empty"; fi
  n="$(grep -c '^    - id: ' "$DD")"
  if [ "$n" -ge 1 ]; then ok "declarative items declared: $n"; else bad "no declarative items declared"; fi
}

check_runtime() {
  printf '[runtime]\n'
  if grep -q '^#!/usr/bin/env sh' "$0"; then ok "module runtime is sh"; else bad "module runtime is not sh"; fi
  if find "$DD_DIR" -name '*.bash' 2>/dev/null | grep -q .; then bad ".bash artifact in module"; else ok "no .bash artifact in module"; fi
}

case "${1:-all}" in
  items) run_all_check=check_items ;;
  runtime) run_all_check=check_runtime ;;
  all) run_all_check=check_items ;;
  *) printf 'Unknown check: %s\n' "$1" >&2; exit 2 ;;
esac
$run_all_check

status=pass
[ "$FAIL" -eq 0 ] || status=fail
printf 'Unit found-%s: Execute | Check: va-base-declarative-definitions | Status: %s | Skill: va-declarative-defs | Tool: declarative-definitions-check.sh | Timestamp: %s | Validation: %s\n' \
  "$(date +%s)" "$status" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$status"
exit "$FAIL"

