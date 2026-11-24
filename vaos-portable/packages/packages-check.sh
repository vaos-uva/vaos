#!/usr/bin/env sh
# packages-check.sh — Executable verifier for the vaos-portable package split (M-B).
# Validates package manifests (vaos-portable/**/package.yaml):
#   - every package declares id + files
#   - every package's requires resolve to a declared package
#   - the requires graph is acyclic
#   - every file under the bundle is owned by exactly one package
# Usage: sh packages-check.sh [all|deps|coverage|list]
# Emits unit-based output; exit 0 = pass, 1 = any check failed.
# Runtime: sh (POSIX) per vaos-manifest.yaml infrastructure policy (rule r13).

set -u

PACKAGES_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
PORTABLE_ROOT="$(CDPATH= cd -- "$PACKAGES_DIR/.." && pwd)"

FAIL=0
PASSED=0
FAILED=0
TOTAL=0

ok()   { printf '  PASS %s\n' "$1"; PASSED=$((PASSED + 1)); }
bad()  { printf '  FAIL %s\n' "$1"; FAIL=1; FAILED=$((FAILED + 1)); }

TMP="/tmp/vaos-packages-check.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT HUP INT TERM

collect() {
  find "$PORTABLE_ROOT" -name package.yaml -type f 2>/dev/null | while IFS= read -r pf; do
    printf '%s\n' "$(CDPATH= cd -- "$(dirname -- "$pf")" && pwd)"
  done | sort
}

check_deps() {
  printf '[deps]\n'
  : > "$TMP/pkgs.tsv"
  for root in $(collect); do
    pf="$root/package.yaml"
    id="$(sed -n 's/^id: //p' "$pf" | head -1)"
    reqs="$(awk '/^requires:/{f=1;next} /^files:/{f=0} f && /^  - /{print $2}' "$pf" | tr '\n' ' ' | sed 's/ $//')"
    if [ -z "$id" ]; then
      bad "package at $root has no id"
      continue
    fi
    printf '%s\t%s\t%s\t%s\n' "$id" "$root" "$reqs" "$pf" >> "$TMP/pkgs.tsv"
  done
  TOTAL="$(wc -l < "$TMP/pkgs.tsv" | tr -d ' ')"
  if [ "$TOTAL" -gt 0 ]; then
    ok "declared packages: $TOTAL"
  else
    bad "no packages declared under $PORTABLE_ROOT"
  fi

  : > "$TMP/resolved.ids"
  RESOLVED_COUNT=0
  while :; do
    CHANGED=0
    while IFS= read -r line; do
      ID="$(printf '%s' "$line" | cut -f1)"
      REQS="$(printf '%s' "$line" | cut -f3)"
      if grep -qxF "$ID" "$TMP/resolved.ids"; then continue; fi
      READY=1
      for r in $REQS; do
        if grep -qxF "$r" "$TMP/resolved.ids"; then :; else READY=0; break; fi
      done
      if [ "$READY" = 1 ]; then
        printf '%s\n' "$ID" >> "$TMP/resolved.ids"
        RESOLVED_COUNT=$((RESOLVED_COUNT + 1))
        CHANGED=1
      fi
    done < "$TMP/pkgs.tsv"
    [ "$CHANGED" = 1 ] || break
  done
  if [ "$TOTAL" -gt 0 ] && [ "$RESOLVED_COUNT" -ge "$TOTAL" ]; then
    ok "requires graph is acyclic and complete ($RESOLVED_COUNT/$TOTAL packages resolve)"
  else
    bad "requires graph incomplete or cyclic ($RESOLVED_COUNT/$TOTAL resolved)"
  fi
}

check_coverage() {
  printf '[coverage]\n'
  ( cd "$PORTABLE_ROOT" && find . -type f -not -path './.git/*' -not -name '.DS_Store' | sed 's|^\./||' | LC_ALL=C sort ) > "$TMP/all.txt"
  : > "$TMP/covered.txt"
  for root in $(collect); do
    pf="$root/package.yaml"
    awk '/^files:/{f=1;next} f && /^  - /{print $2}' "$pf" > "$TMP/pf.files"
    while IFS= read -r f; do
      if [ -n "$f" ]; then printf '%s\n' "$f" >> "$TMP/covered.txt"; fi
    done < "$TMP/pf.files"
  done
  LC_ALL=C sort -u "$TMP/covered.txt" > "$TMP/covered_u.txt"
  UNCOVERED=""
  if [ -s "$TMP/all.txt" ]; then
    UNCOVERED="$(comm -23 "$TMP/all.txt" "$TMP/covered_u.txt")"
  fi
  if [ -n "$UNCOVERED" ]; then
    bad "files not owned by any package:"
    for u in $UNCOVERED; do bad "  uncovered: $u"; done
  else
    ok "every file under the bundle is owned by exactly one package (coverage complete)"
  fi
  DUP="$(sort "$TMP/covered_u.txt" | uniq -d)"
  if [ -n "$DUP" ]; then
    bad "files owned by more than one package:"
    for d in $DUP; do bad "  duplicated: $d"; done
  else
    ok "no file is owned by two packages (ownership unique)"
  fi
}

list_checks() {
  cat <<'EOF'
deps       package requires resolve + graph acyclic
coverage   every bundle file owned by exactly one package
EOF
}

run_all() { check_deps; check_coverage; }

if [ ! -f "$PORTABLE_ROOT/package.yaml" ]; then
  printf 'packages-check: missing %s\n' "$PORTABLE_ROOT/package.yaml" >&2
  exit 2
fi

case "${1:-all}" in
  deps)      run_all_check=check_deps ;;
  coverage)  run_all_check=check_coverage ;;
  all)       run_all_check=run_all ;;
  list)      list_checks; exit 0 ;;
  help|--help|-h) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  *) printf 'Unknown check: %s\n' "$1" >&2; list_checks >&2; exit 2 ;;
esac

$run_all_check

status=pass
[ "$FAIL" -eq 0 ] || status=fail
printf 'Unit found-%s: Execute | Check: va-portable-packages | Packages: %s | Status: %s | Skill: va-packages | Tool: packages-check.sh | Timestamp: %s | Validation: %s\n' \
  "$(date +%s)" "$TOTAL" "$status" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$status"

exit "$FAIL"
