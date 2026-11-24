#!/usr/bin/env sh
# package-formalism-check.sh — Executable verifier for packages-as-lambda-terms.
# Usage: sh package-formalism-check.sh [all|terms|runtime]
# Emits unit-based output; exit 0 = pass, 1 = any check failed.
# Runtime: sh (POSIX) per vaos-manifest.yaml infrastructure policy (rule r13).

set -u

PM_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
FAIL=0; PASSED=0; FAILED=0
ok()   { printf '  PASS %s\n' "$1"; PASSED=$((PASSED + 1)); }
bad()  { printf '  FAIL %s\n' "$1"; FAIL=1; FAILED=$((FAILED + 1)); }

check_terms() {
  printf '[terms]\n'
  PF="$PM_DIR/package-formalism.yaml"
  if grep -q '^kind: PackageFormalism$' "$PF"; then ok "kind is PackageFormalism"; else bad "kind is not PackageFormalism"; fi
  n="$(grep -c '^    - package_id: ' "$PF")"
  if [ "$n" -ge 1 ]; then ok "lambda terms declared: $n (one per package)"; else bad "no lambda terms declared"; fi
  bad_count=0
  for pid in $(grep -o 'package_id: .*' "$PF" | awk '{print $2}' | sort -u); do
    term="$(awk -v pid="$pid" '
      /^    - package_id: / { cur = $0; sub(/^    - package_id: /, "", cur) }
      cur == pid && /^      lambda:/ { v = $0; sub(/^      lambda: /, "", v); print v; exit }
    ' "$PF")"
    if printf '%s' "$term" | grep -q 'λ'; then :; else bad "lambda term for $pid lacks λ"; bad_count=$((bad_count+1)); fi
    if printf '%s' "$term" | grep -q '→'; then :; else bad "lambda term for $pid lacks → (requires -> provides)"; bad_count=$((bad_count+1)); fi
  done
  if [ "$bad_count" -eq 0 ]; then ok "every package is defined as a lambda term (λ · requires → provides)"; fi
}

check_runtime() {
  printf '[runtime]\n'
  if grep -q '^#!/usr/bin/env sh' "$0"; then ok "module runtime is sh"; else bad "module runtime is not sh"; fi
  if find "$PM_DIR" -name '*.bash' 2>/dev/null | grep -q .; then bad ".bash artifact in module"; else ok "no .bash artifact in module"; fi
}

case "${1:-all}" in
  terms) run_all_check=check_terms ;;
  runtime) run_all_check=check_runtime ;;
  all) run_all_check=check_terms ;;
  *) printf 'Unknown check: %s\n' "$1" >&2; exit 2 ;;
esac
$run_all_check
status=pass
[ "$FAIL" -eq 0 ] || status=fail
printf 'Unit found-%s: Execute | Check: va-package-formalism | Status: %s | Skill: va-package-formalism | Tool: package-formalism-check.sh | Timestamp: %s | Validation: %s\n' \
  "$(date +%s)" "$status" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$status"
exit "$FAIL"
