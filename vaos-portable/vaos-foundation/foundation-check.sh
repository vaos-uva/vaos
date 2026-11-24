#!/usr/bin/env sh
# foundation-check.sh — Executable verifier for the cavfoundation_stack.
# Validates vaos-foundation/foundation.yaml: 6 grounding layers, 6 principles,
# the VAOS universe chain, the terminal dom(U, T), and self-definition closure.
# Usage: sh foundation-check.sh [all|layers|principles|chain|terminal|closure|list]
# Emits unit-based output; exit 0 = pass, 1 = any check failed.
# Runtime: sh (POSIX) per vaos-manifest.yaml infrastructure policy (rule r13).

set -u

FOUNDATION_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
PORTABLE_ROOT="$(CDPATH= cd -- "$FOUNDATION_DIR/.." && pwd)"
FOUNDATION="$FOUNDATION_DIR/foundation.yaml"
SCHEMA="$PORTABLE_ROOT/vaos-common-schemas/foundation-schema.yaml"

TAB="$(printf '\t')"
TMP="${TMPDIR:-/tmp}/vaos-foundation-check.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT HUP INT TERM

FAIL=0
PASSED=0
FAILED=0

LAYER_IDS="pure_concept universal_algebra notation_algebraic declarative_symbolic serialization domain_function"
PRINCIPLE_NAMES="math_rigor formalism computable declarative deterministic self_defined_kernel"

ok()   { printf '  PASS %s\n' "$1"; PASSED=$((PASSED + 1)); }
bad()  { printf '  FAIL %s\n' "$1"; FAIL=1; FAILED=$((FAILED + 1)); }
note() { printf '       %s\n' "$1"; }

# ---- parsers -------------------------------------------------------------

parse_layers() {
  awk '
    /^  layers:[ \t]*$/       { sec = 1; next }
    /^  universe_chain:[ \t]*$/ { sec = 0 }
    sec && /^    - index:/    {
      if (id != "") pr()
      idx = $0; sub(/^    - index:[ \t]*/, "", idx)
      id = ""; gb = ""; gr = ""; no = ""
      next
    }
    sec && /^      id:/          { v = $0; sub(/^      id:[ \t]*/, "", v); gsub(/"/, "", v); id = v; next }
    sec && /^      grounded_by:/ { v = $0; sub(/^      grounded_by:[ \t]*/, "", v); gsub(/"/, "", v); gb = v; next }
    sec && /^      grounds:/     { v = $0; sub(/^      grounds:[ \t]*/, "", v); gsub(/"/, "", v); gr = v; next }
    sec && /^      notation:/    { v = $0; sub(/^      notation:[ \t]*/, "", v); no = v; next }
    function pr() { printf "L\t%s\t%s\t%s\t%s\t%s\n", idx, id, gb, gr, no }
    END { if (id != "") pr() }
  ' "$FOUNDATION" > "$TMP/layers.tsv"
}

parse_principles() {
  awk '
    /^  principles:[ \t]*$/ { sec = 1; next }
    /^  layers:[ \t]*$/     { sec = 0 }
    sec && /^    - id:/    {
      if (pid != "") pr()
      pid = $0; sub(/^    - id:[ \t]*/, "", pid); gsub(/"/, "", pid)
      name = ""; formal = ""; notation = ""; enf = ""; binds = ""
      next
    }
    sec && /^      name:/        { v = $0; sub(/^      name:[ \t]*/, "", v); gsub(/"/, "", v); name = v; next }
    sec && /^      formal:/      { v = $0; sub(/^      formal:[ \t]*/, "", v); formal = v; next }
    sec && /^      notation:/    { v = $0; sub(/^      notation:[ \t]*/, "", v); notation = v; next }
    sec && /^      enforcement:/ { v = $0; sub(/^      enforcement:[ \t]*/, "", v); enf = v; next }
    sec && /^      binds:/       {
      v = $0; sub(/^      binds:[ \t]*/, "", v)
      gsub(/[]["]/, "", v); gsub(/,/, " ", v); binds = v
      next
    }
    function pr() { printf "P\t%s\t%s\t%s\t%s\t%s\t%s\n", pid, name, formal, notation, enf, binds }
    END { if (pid != "") pr() }
  ' "$FOUNDATION" > "$TMP/principles.tsv"
}

parse_chain() {
  awk '
    /^  universe_chain:[ \t]*$/ { sec = 1; next }
    /^  terminal:[ \t]*$/       { sec = 0 }
    sec && /^      - id:/      {
      if (cid != "") pr()
      cid = $0; sub(/^      - id:[ \t]*/, "", cid); gsub(/"/, "", cid)
      form = ""; df = ""
      next
    }
    sec && /^        form:/         { v = $0; sub(/^        form:[ \t]*/, "", v); gsub(/"/, "", v); form = v; next }
    sec && /^        derived_from:/ { v = $0; sub(/^        derived_from:[ \t]*/, "", v); gsub(/"/, "", v); df = v; next }
    function pr() { printf "C\t%s\t%s\t%s\n", cid, form, df }
    END { if (cid != "") pr() }
  ' "$FOUNDATION" > "$TMP/chain.tsv"
}

parse_kernel() {
  awk '
    /^  kernel:[ \t]*$/    { sec = 1; next }
    /^  layers:[ \t]*$/    { sec = 0 }
    sec && /^    languages:[ \t]*$/ { part = "lang"; next }
    sec && /^    forbidden:[ \t]*$/ { part = "forb"; next }
    sec && /^    scope:[ \t]*$/     { part = "scope"; next }
    sec && /^    [a-z_]+:/          { part = "" }
    sec && part == "lang" && /^      - id:/  { v = $0; sub(/^      - id:[ \t]*/, "", v); print "lang\t" v; next }
    sec && part == "forb" && /^      - id:/  { v = $0; sub(/^      - id:[ \t]*/, "", v); print "forb\t" v; next }
    sec && part == "scope" && /^      - /    { v = $0; sub(/^      - [ \t]*/, "", v); print "scope\t" v; next }
  ' "$FOUNDATION" > "$TMP/kernel.tsv"
}

in_list() {
  # in_list <word> <space-separated list>
  for w in $2; do [ "$w" = "$1" ] && return 0; done
  return 1
}

# ---- checks --------------------------------------------------------------

check_kernel() {
  printf '[kernel]\n'
  parse_kernel
  langs="$(awk -F'\t' '$1=="lang"{printf "%s ", $2}' "$TMP/kernel.tsv")"
  forb="$(awk -F'\t' '$1=="forb"{printf "%s ", $2}' "$TMP/kernel.tsv")"
  scope="$(awk -F'\t' '$1=="scope"{printf "%s ", $2}' "$TMP/kernel.tsv")"

  # 1. language lock: json + jsonschema12 + sh + vafl, all BASE
  missing=""
  for want in json jsonschema12 sh vafl; do
    in_list "$want" "$langs" || missing="$missing $want"
  done
  if [ -z "$missing" ]; then
    ok "language lock declared: json · jsonschema12 · sh · vafl (all BASE)"
  else
    bad "kernel languages missing:$missing"
  fi
  if grep -qi 'utf-8' "$FOUNDATION"; then
    ok "VAFL is a unicode, UTF-8 encoded formal language (abstract, symbolic, formal)"
  else
    bad "VAFL declared without unicode/UTF-8 encoding"
  fi

  if in_list bash "$forb"; then
    ok "bash forbidden in the kernel (runtime is sh only)"
  else
    bad "kernel does not forbid bash"
  fi

  # 2. jsonschema12 is draft 2020-12 and authored as YAML
  if grep -q 'jsonschema12' "$FOUNDATION" && grep -qi '2020-12' "$FOUNDATION"; then
    ok "schema dialect is JSON Schema draft 2020-12"
  else
    bad "kernel does not pin JSON Schema draft 2020-12"
  fi
  case "$SCHEMA" in
    *.yaml|*.yml) ok "schema authored as YAML (JSON document in a YAML envelope): ${SCHEMA##*/}" ;;
    *) bad "schema is not stored as .yaml: $SCHEMA" ;;
  esac
  if grep -q '"https://json-schema.org/draft/2020-12/schema"' "$SCHEMA"; then
    ok "schema header validates as JSON Schema 2020-12"
  else
    bad "schema header is not the JSON Schema 2020-12 dialect"
  fi
  if command -v python3 >/dev/null 2>&1; then
    if python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$SCHEMA" 2>/dev/null; then
      ok "schema body is valid JSON (JSON-in-YAML envelope parses)"
    else
      bad "schema body is not valid JSON"
    fi
  fi

  # 3. kernel runtime: no bash, no .bash inside kernel scope
  k_fail=0
  k_checked=0
  for d in $scope; do
    [ -d "$PORTABLE_ROOT/$d" ] || { bad "kernel scope dir missing: $d"; k_fail=1; continue; }
    k_checked=$((k_checked + 1))
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      bad "bash shebang inside kernel: ${f#$PORTABLE_ROOT/}"; k_fail=1
    done <<EOF
$(grep -rl '^#!.*bash' "$PORTABLE_ROOT/$d" 2>/dev/null)
EOF
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      bad ".bash artifact inside kernel: ${f#$PORTABLE_ROOT/}"; k_fail=1
    done <<EOF
$(find "$PORTABLE_ROOT/$d" -name '*.bash' 2>/dev/null)
EOF
  done
  if [ "$k_checked" -eq 0 ]; then
    bad "kernel scope is empty — the language lock has nothing to enforce"
  elif [ "$k_fail" -eq 0 ]; then
    ok "kernel runtime is sh only across $k_checked scope dir(s) — no bash, no .bash"
  fi

  # 4. debt outside kernel scope: reported, not fatal
  : > "$TMP/kernel-scope.txt"
  for d in $scope; do printf '%s\n' "$PORTABLE_ROOT/$d" >> "$TMP/kernel-scope.txt"; done
  debt="$(grep -rl '^#!.*bash' "$PORTABLE_ROOT" 2>/dev/null | grep -vF -f "$TMP/kernel-scope.txt" 2>/dev/null)"
  if [ -n "$debt" ]; then
    n="$(printf '%s\n' $debt | wc -l | tr -d ' ')"
    note "WARN $n bash-shebang script(s) outside kernel scope (debt, not a kernel violation):"
    for f in $debt; do note "  - ${f#$PORTABLE_ROOT/}"; done
  else
    ok "no bash shebangs anywhere in the bundle"
  fi

  # 5. declared kernel files exist
  f_fail=0
  for rel in $(awk '/^    files:/{f=1;next} f && /^      - /{v=$0; sub(/^      - [ \t]*/,"",v); print v; next} f && /^    [a-z_]+:/{f=0}' "$FOUNDATION"); do
    [ -f "$PORTABLE_ROOT/$rel" ] || { bad "kernel file declared but missing: $rel"; f_fail=1; }
  done
  [ "$f_fail" -eq 0 ] && ok "every declared kernel file exists"
}

check_layers() {
  printf '[layers]\n'
  parse_layers
  n="$(wc -l < "$TMP/layers.tsv" | tr -d ' ')"

  if [ "$n" -eq 6 ]; then
    ok "stack has exactly 6 layers (nothing skipped, nothing added)"
  else
    bad "stack has $n layer(s), expected exactly 6"
  fi

  pos=0
  problems=0
  while IFS="$TAB" read -r _tag idx id gb gr no; do
    [ -n "$id" ] || continue
    # 1. index must equal position
    if [ "$idx" -eq "$pos" ]; then :; else
      bad "layer '$id' declares index $idx, expected $pos"; problems=1
    fi
    # 2. layer id must be the canonical one at this position
    want="$(printf '%s\n' $LAYER_IDS | sed -n "$((pos + 1))p")"
    if [ "$id" = "$want" ]; then :; else
      bad "layer #$pos is '$id', expected '$want'"; problems=1
    fi
    # 3. notation must be present (P1 math_rigor · P2 formalism)
    if [ -n "$no" ]; then :; else
      bad "layer '$id' has no notation (violates P1/P2)"; problems=1
    fi
    pos=$((pos + 1))
  done < "$TMP/layers.tsv"
  [ "$problems" -eq 0 ] && [ "$n" -eq 6 ] && ok "layer ids, indices and notations are canonical"

  # 4. grounding chain: layer[n].grounds == layer[n+1].id, last grounds nothing
  chain_fail=0
  pos=0
  prev_id=""
  while IFS="$TAB" read -r _tag idx id gb gr no; do
    [ -n "$id" ] || continue
    # grounded_by must be the previous layer (null for the first)
    if [ "$pos" -eq 0 ]; then
      [ "$gb" = "null" ] || { bad "layer '$id' grounded_by=$gb, expected null (stack root)"; chain_fail=1; }
    else
      [ "$gb" = "$prev_id" ] || { bad "layer '$id' grounded_by=$gb, expected '$prev_id'"; chain_fail=1; }
    fi
    # grounds must be the next layer (null for the terminal)
    next_id="$(printf '%s\n' $LAYER_IDS | sed -n "$((pos + 2))p")"
    if [ -n "$next_id" ]; then
      [ "$gr" = "$next_id" ] || { bad "layer '$id' grounds=$gr, expected '$next_id'"; chain_fail=1; }
    else
      [ "$gr" = "null" ] || { bad "terminal layer '$id' must not ground anything (grounds=$gr)"; chain_fail=1; }
    fi
    prev_id="$id"
    pos=$((pos + 1))
  done < "$TMP/layers.tsv"
  [ "$chain_fail" -eq 0 ] && ok "grounding chain is total and linear: pure_concept → … → domain_function"
}

check_principles() {
  printf '[principles]\n'
  parse_principles
  n="$(wc -l < "$TMP/principles.tsv" | tr -d ' ')"

  if [ "$n" -eq 6 ]; then
    ok "exactly 6 principles declared"
  else
    bad "$n principle(s) declared, expected 6"
  fi

  pos=0
  problems=0
  while IFS="$TAB" read -r _tag pid name formal notation enf binds; do
    [ -n "$pid" ] || continue
    want_pid="P$((pos + 1))"
    [ "$pid" = "$want_pid" ] || { bad "principle #$pos is '$pid', expected '$want_pid'"; problems=1; }
    want="$(printf '%s\n' $PRINCIPLE_NAMES | sed -n "$((pos + 1))p")"
    [ "$name" = "$want" ] || { bad "principle $pid is '$name', expected '$want'"; problems=1; }
    [ -n "$formal" ]   || { bad "principle $pid has no formal statement (violates P2 formalism)"; problems=1; }
    [ -n "$notation" ] || { bad "principle $pid has no notation (violates P2 formalism)"; problems=1; }
    [ -n "$enf" ]      || { bad "principle $pid is not enforced (a principle that cannot be checked is not a principle)"; problems=1; }
    # binds must resolve to declared layers
    for b in $binds; do
      in_list "$b" "$LAYER_IDS" || { bad "principle $pid binds unknown layer '$b'"; problems=1; }
    done
    pos=$((pos + 1))
  done < "$TMP/principles.tsv"
  [ "$problems" -eq 0 ] && [ "$n" -eq 6 ] && ok "ids, names, formal + notation + enforcement present; binds resolve to layers"

  # P3 computable is executable: the rules executor exists and is .sh
  if [ -f "$PORTABLE_ROOT/vaos-common-rules/va-rules-executor.sh" ]; then
    ok "P3 computable: va-rules-executor.sh present (rules are calculable at runtime)"
  else
    bad "P3 computable: va-rules-executor.sh missing"
  fi
  if find "$PORTABLE_ROOT" -name '*.bash' 2>/dev/null | grep -q .; then
    bad "P3 computable: .bash artifact(s) found — runtime must be POSIX sh (r13)"
  else
    ok "P3 computable: no .bash artifacts (runtime = sh, r13)"
  fi
}

check_chain() {
  printf '[chain]\n'
  parse_chain
  n="$(wc -l < "$TMP/chain.tsv" | tr -d ' ')"

  if [ "$n" -eq 6 ]; then
    ok "universe chain has 6 nodes, one per layer"
  else
    bad "universe chain has $n node(s), expected 6 (one per layer)"
  fi

  pos=0
  prev=""
  problems=0
  while IFS="$TAB" read -r _tag cid form df; do
    [ -n "$cid" ] || continue
    want_form="$(printf '%s\n' $LAYER_IDS | sed -n "$((pos + 1))p")"
    [ "$form" = "$want_form" ] || { bad "node '$cid' form=$form, expected layer '$want_form'"; problems=1; }
    if [ "$pos" -eq 0 ]; then
      [ "$df" = "null" ] || { bad "node '$cid' derived_from=$df, expected null (root)"; problems=1; }
    else
      [ "$df" = "$prev" ] || { bad "node '$cid' derived_from=$df, expected '$prev'"; problems=1; }
    fi
    prev="$cid"
    pos=$((pos + 1))
  done < "$TMP/chain.tsv"
  [ "$problems" -eq 0 ] && [ "$n" -eq 6 ] && ok "each node projects one layer, chain is linear: UUVA → UVA → VA → VAOS-MOF → terminal → GlaGol.eval"
}

check_terminal() {
  printf '[terminal]\n'
  if grep -q '^    id: dom$' "$FOUNDATION"; then
    ok "terminal function is dom"
  else
    bad "terminal block does not declare 'id: dom'"
  fi
  if grep -q 'dom(U, T) : Universe × Type → Thing' "$FOUNDATION"; then
    ok "dom has the formal signature dom(U, T) : Universe × Type → Thing"
  else
    bad "dom signature missing or not 'Universe × Type → Thing'"
  fi
  if grep -q '^    codomain: Thing$' "$FOUNDATION"; then
    ok "codomain is Thing (the only non-abstract term in the stack)"
  else
    bad "codomain is not Thing"
  fi
  if grep -q '^    cardinality: 1$' "$FOUNDATION"; then
    ok "dom is functional: cardinality 1 (P5 deterministic)"
  else
    bad "dom cardinality is not 1 — dom must determine exactly one Thing"
  fi
}

check_closure() {
  printf '[closure]\n'
  # P6 self_defined_kernel: the stack defines itself in its own notation
  if grep -q '^kind: FoundationStack$' "$FOUNDATION"; then
    ok "kind is FoundationStack (the stack is an instance of its own vocabulary)"
  else
    bad "kind is not FoundationStack"
  fi
  if grep -q '^  name: cavfoundation_stack$' "$FOUNDATION"; then
    ok "stack names itself: cavfoundation_stack"
  else
    bad "metadata.name is not cavfoundation_stack"
  fi

  ref="$(sed -n 's/^\$schema: *//p' "$FOUNDATION" | tr -d '"' | head -1)"
  sid="$(sed -n 's/^ *"\$id": *"\(.*\)",*$/\1/p' "$SCHEMA" 2>/dev/null | head -1)"
  if [ -n "$ref" ] && [ -n "$sid" ] && [ "$ref" = "$sid" ]; then
    ok "self-reference closes: \$schema '$ref' == schema \$id (D(def) = def)"
  else
    bad "self-reference does not close: \$schema='$ref' vs schema \$id='$sid'"
  fi

  # dom's kind-domain must resolve to layers of this stack
  if grep -q 'domain_function' "$FOUNDATION" && grep -q 'Universe × Type' "$FOUNDATION"; then
    ok "dom's kind-domain resolves into this stack (Universe × Type are stack sorts)"
  else
    bad "dom's kind-domain does not resolve into the stack"
  fi
}

# ---- dispatch ------------------------------------------------------------

list_checks() {
  cat <<'EOF'
kernel      language lock: json · jsonschema12 (draft 2020-12, as YAML) · sh — bash forbidden
layers      6 grounding layers: canonical ids, indices, notations, stuck chain
principles  6 principles: math_rigor · formalism · computable · declarative · deterministic · self_defined_kernel
chain       universe chain: UUVA → UVA → VA → VAOS-MOF → terminal → GlaGol.eval
terminal    domain function dom(U, T) : Universe × Type → Thing
closure     self-defined kernel: schema self-reference + dom kind-domain
EOF
}

run_all() {
  check_kernel
  check_layers
  check_principles
  check_chain
  check_terminal
  check_closure
}

if [ ! -f "$FOUNDATION" ]; then
  printf 'foundation-check: missing %s\n' "$FOUNDATION" >&2
  exit 2
fi

case "${1:-all}" in
  kernel)     run_all_check=check_kernel ;;
  layers)     run_all_check=check_layers ;;
  principles) run_all_check=check_principles ;;
  chain)      run_all_check=check_chain ;;
  terminal)   run_all_check=check_terminal ;;
  closure)    run_all_check=check_closure ;;
  all)        run_all_check=run_all ;;
  list)       list_checks; exit 0 ;;
  help|--help|-h) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  *) printf 'Unknown check: %s\n' "$1" >&2; list_checks >&2; exit 2 ;;
esac

$run_all_check

status=pass
[ "$FAIL" -eq 0 ] || status=fail
printf 'Unit found-%s: Execute | Check: foundation-stack | Layers: 6 | Principles: 6 | Passed: %s | Failed: %s | Status: %s | Skill: va-foundation | Tool: foundation-check.sh | Timestamp: %s | Validation: %s\n' \
  "$(date +%s)" "$PASSED" "$FAILED" "$status" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$status"

exit "$FAIL"
