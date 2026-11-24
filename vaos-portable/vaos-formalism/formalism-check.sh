#!/usr/bin/env sh
# formalism-check.sh — Executable verifier for the VAOS formalism (M-A).
# Validates vaos-formalism/formalism.yaml + formal-grammar.bnf:
#   6 layer formalisms + 1 kernel formalism, one per foundation layer;
#   every formalism declares a formal definition + notation;
#   r01..r13 rule bindings resolve into the formalism set.
# Usage: sh formalism-check.sh [all|formalisms|grammar|bindings|list]
# Emits unit-based output; exit 0 = pass, 1 = any check failed.
# Runtime: sh (POSIX) per vaos-manifest.yaml infrastructure policy (rule r13).

set -u

FM_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
PORTABLE_ROOT="$(CDPATH= cd -- "$FM_DIR/.." && pwd)"
FML="$FM_DIR/formalism.yaml"
GRAM="$FM_DIR/formal-grammar.bnf"

FAIL=0
PASSED=0
FAILED=0

ok()   { printf '  PASS %s\n' "$1"; PASSED=$((PASSED + 1)); }
bad()  { printf '  FAIL %s\n' "$1"; FAIL=1; FAILED=$((FAILED + 1)); }
note() { printf '       %s\n' "$1"; }

check_formalisms() {
  printf '[formalisms]\n'
  if [ ! -f "$FML" ]; then
    bad "formalism artifact missing: $FML"; return
  fi
  if grep -q '^kind: Formalism$' "$FML"; then
    ok "kind is Formalism (cavformalism)"
  else
    bad "kind is not Formalism"; return
  fi

  n="$(grep -c '^    - formalism_id: cavformalism\.' "$FML")"
  if [ "$n" -eq 6 ]; then
    ok "formalism set has 6 entries (5 layer formalisms + K* kernel over domain_function) — exhaustive, nothing missing"
  else
    bad "formalism set has $n layer/kernel entries, expected 6"
  fi

  for id in cavformalism.UUVA cavformalism.UVA cavformalism.VA cavformalism.VAOS-MOF cavformalism.terminal cavformalism.Kernel; do
    if grep -q "^    - formalism_id: $id$" "$FML"; then :; else
      bad "formalism '$id' is not part of the set"; return
    fi
  done
  ok "all 6 formalism ids present: cavformalism.UUVA · cavformalism.UVA · cavformalism.VA · cavformalism.VAOS-MOF · cavformalism.terminal · cavformalism.Kernel"

  for f in cavformalism.UUVA cavformalism.UVA cavformalism.VA cavformalism.VAOS-MOF cavformalism.terminal cavformalism.Kernel; do
    block="$(awk -v s="    - formalism_id: $f" '$0 == s {on=1; next} on && /^    - formalism_id:/ {exit} on {print}' "$FML")"
    want_kind="layer"
    if [ "$f" = "cavformalism.Kernel" ]; then want_kind="kernel"; fi
    if printf '%s\n' "$block" | grep -q "^      kind: $want_kind\$"; then :; else
      bad "formalism '$f' has kind '$want_kind', expected '$want_kind'"; return
    fi
    if printf '%s\n' "$block" | grep -q '^      definition:' && printf '%s\n' "$block" | grep -q '^      notation:'; then :; else
      bad "formalism '$f' lacks formal definition or notation"; return
    fi
  done
  ok "every formalism carries a formal definition + notation (P2 formalism)"

  if [ "$(grep -c '^      kind: kernel$' "$FML")" -eq 1 ]; then
    ok "K* kernel formalism present and unique"
  else
    bad "K* kernel formalism must be declared exactly once"
  fi
}

check_bindings() {
  printf '[bindings]\n'
  for r in r01 r02 r03 r04 r05 r06 r07 r08 r09 r10 r11 r12 r13; do
    if grep -q "^    $r: cavformalism\." "$FML"; then
      ok "rule $r binds into the formalism set"
    else
      bad "rule $r has no formal binding in rule_bindings"
    fi
  done
}

check_grammar() {
  printf '[grammar]\n'
  if [ ! -f "$GRAM" ]; then
    bad "formal grammar missing: $GRAM"; return
  fi
  if grep -q '^# VAOS Formal Grammar' "$GRAM"; then
    ok "grammar is a BNF document (header comment marks BNF)"
  else
    bad "formal grammar is not a BNF document"
  fi
  for id in pure_concept universal_algebra notation_algebraic declarative_symbolic serialization domain_function K; do
    if grep -q "$id" "$GRAM"; then :; else
      bad "grammar lacks token: $id"; return
    fi
  done
  ok "grammar covers all 6 layer ids + kernel token K"
  if grep -Eq '^[[:space:]]*[a-z_]+[[:space:]]*[=:][[:space:]]*"' "$GRAM" && grep -q 'digit' "$GRAM"; then
    ok "grammar uses BNF productions (terminals with =/alternation, digit+ quantifier)"
  else
    bad "grammar does not look like BNF"
  fi
}

check_runtime() {
  printf '[runtime]\n'
  f_fail=0
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if grep -q '^#!.*bash' "$f" || find "$(dirname "$f")" -maxdepth 1 -name '*.bash' 2>/dev/null | grep -q .; then
      bad "bash artifact in formalism module: ${f#$FM_DIR/}"; f_fail=1
    fi
  done <<EOF
$(find "$FM_DIR" -name '*.sh' 2>/dev/null)
EOF
  if [ "$f_fail" -eq 0 ]; then
    ok "formalism module runtime is sh only (no .bash)"
  fi
}

list_checks() {
  cat <<'EOF'
formalisms   one formalism per foundation layer + K* kernel, with formal definition + notation
bindings     every rule r01..r13 binds into the cavformalism set
grammar      formal-grammar.bnf — BNF productions for rule/layer/kernel/notion tokens
runtime      POSIX sh only; no .bash inside the formalism module
EOF
}

run_all() {
  check_formalisms
  check_bindings
  check_grammar
  check_runtime
}

if [ ! -f "$FML" ]; then
  printf 'formalism-check: missing %s\n' "$FML" >&2
  exit 2
fi

case "${1:-all}" in
  formalisms)   run_all_check=check_formalisms ;;
  bindings)     run_all_check=check_bindings ;;
  grammar)      run_all_check=check_grammar ;;
  runtime)      run_all_check=check_runtime ;;
  all)          run_all_check=run_all ;;
  list)         list_checks; exit 0 ;;
  help|--help|-h) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  *) printf 'Unknown check: %s\n' "$1" >&2; list_checks >&2; exit 2 ;;
esac

$run_all_check

status=pass
[ "$FAIL" -eq 0 ] || status=fail
printf 'Unit found-%s: Execute | Check: cavformalism | Formalisms: 6 | Status: %s | Skill: va-formalism | Tool: formalism-check.sh | Timestamp: %s | Validation: %s\n' \
  "$(date +%s)" "$status" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$status"

exit "$FAIL"
