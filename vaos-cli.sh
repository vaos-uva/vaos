#!/bin/sh
# vaos-cli.sh — VAOS repository CLI: provides agent tools & skills, inspects repo health.
# Commands: inspect | foundation | formalisms | tools | skills | test | help
# Entry pattern: <id>-cli.sh | POSIX-sh portable (vaos-portable-cli.sh style).

set -u

VAOS_REPO="$(CDPATH= cd "$(dirname "$0")" && pwd)"
PORTABLE="$VAOS_REPO/vaos-portable"
TOOLS_DIR="$PORTABLE/vaos-common-tools/tools"
BASE_TOOLS="$PORTABLE/vaos-common-tools/base-tools.yaml"
SKILLS_DIR="$PORTABLE/vaos-common-skills"
FOUNDATION="$PORTABLE/vaos-foundation/foundation.yaml"
FOUNDATION_CHECK="$PORTABLE/vaos-foundation/foundation-check.sh"
FORMALISM="$PORTABLE/vaos-formalism/formalism.yaml"
FORMALISM_CHECK="$PORTABLE/vaos-formalism/formalism-check.sh"
DECLARATIVE_DEFINITIONS="$PORTABLE/vaos-base-declarative-definitions/declarative-definitions.yaml"
DECLARATIVE_DEFINITIONS_CHECK="$PORTABLE/vaos-base-declarative-definitions/declarative-definitions-check.sh"
ABSTRACT_LOADER="$PORTABLE/vaos-abstract-loader/abstract-loader.sh"
ABSTRACT_LOADER_CHECK="$PORTABLE/vaos-abstract-loader/abstract-loader-check.sh"
PACKAGES_CHECK="$PORTABLE/packages/packages-check.sh"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

out() { printf '%b\n' "$*"; }

usage() {
  cat <<EOF
${GREEN}vaos-cli${NC} — VAOS repository CLI

Usage: $(basename "$0") <command>

Commands:
  inspect   Inspect repo structure + tool registry consistency; shows OK when healthy
  foundation, Verify the cavfoundation_stack (6 layers, 6 principles, chain, dom)
  formalisms Verify the cavformalism set (5 layer formalisms + K* kernel, BNF grammar, r01..r13 bindings)
  packages   Verify the vaos-portable package split (19 packages, deps, coverage)
  declarations Verify the base declarative definitions (declarative-only items, no formal defs)
  abstract-loader Verify the abstract loader (.load(declarations) -> ctx)
  package-formalism Verify the packages-as-lambda-terms formalism (λ · requires → provides)
  base-module   Verify the base module (level L, abstract string S_L, primitives, symbol)
  tools     List agent tools registered in base-tools.yaml (with file status)
  skills    List agent skills under vaos-common-skills/ (with SKILL.md status)
  test      Run tool selftest suites (kstar-tests + glagol selftest)
  help      Show this help

Repo: $VAOS_REPO
EOF
}

# ---- inspect ----
cmd_inspect() {
  FAIL=0
  out "${YELLOW}[inspect]${NC} structure + registry consistency..."

  ok()   { out "  ${GREEN}OK  ${NC} $1"; }
  miss() { out "  ${RED}MISS${NC} $1"; FAIL=1; }

  # 1. repo essentials
  for f in LICENSE README.md; do
    if [ -f "$VAOS_REPO/$f" ]; then ok "$f"; else miss "$f"; fi
  done

  # 2. portable bundle entrypoints
  for f in vaos-portable/vaos-portable-cli.sh vaos-portable/vaos-portable-install.sh vaos-portable/vaos-portable-registry/registry.yaml; do
    if [ -f "$VAOS_REPO/$f" ]; then ok "$f"; else miss "$f"; fi
  done

  # 3. every tool registered in base-tools.yaml must exist on disk
  if [ ! -f "$BASE_TOOLS" ]; then
    miss "vaos-common-tools/base-tools.yaml"
  else
    ok "vaos-common-tools/base-tools.yaml"
    TOTAL=0; PRESENT=0
    # entry paths are relative to vaos-common-tools/
    for entry in $(sed -n 's/^ *entry: *//p' "$BASE_TOOLS"); do
      TOTAL=$((TOTAL + 1))
      if [ -f "$PORTABLE/vaos-common-tools/$entry" ]; then
        PRESENT=$((PRESENT + 1))
      else
        miss "registered tool file: $entry"
      fi
    done
    if [ "$TOTAL" -gt 0 ] && [ "$PRESENT" -eq "$TOTAL" ]; then
      ok "base-tools.yaml: $PRESENT/$TOTAL registered tool files present"
    fi
  fi

  # 4. every agent skill must carry SKILL.md
  if [ -d "$SKILLS_DIR" ]; then
    SKILLS=0; GOOD=0
    for d in "$SKILLS_DIR"/*/; do
      [ -d "$d" ] || continue
      SKILLS=$((SKILLS + 1))
      SDIR="${d%/}"; SDIR="${SDIR##*/}"
      if [ -f "$d/SKILL.md" ]; then
        GOOD=$((GOOD + 1))
      else
        miss "skill SKILL.md: $SDIR"
      fi
    done
    if [ "$SKILLS" -gt 0 ] && [ "$GOOD" -eq "$SKILLS" ]; then
      ok "vaos-common-skills: $GOOD/$SKILLS skills with SKILL.md"
    else
      [ "$SKILLS" -gt 0 ] || miss "vaos-common-skills/ has no skills"
    fi
  else
    miss "vaos-common-skills/"
  fi

  # 5. foundation stack: 6 layers, grounded end to end
  if [ -f "$FOUNDATION" ] && [ -f "$FOUNDATION_CHECK" ]; then
    if sh "$FOUNDATION_CHECK" >/dev/null 2>&1; then
      ok "vaos-foundation: cavfoundation_stack valid (6 layers, 6 principles)"
    else
      miss "vaos-foundation: foundation-check.sh failed (run: ./vaos-cli.sh foundation)"
    fi
  else
    miss "vaos-foundation/foundation.yaml"
  fi

  # 6. formalism: cavformalism set + BNF grammar + r01..r13 bindings
  if [ -f "$FORMALISM" ] && [ -f "$FORMALISM_CHECK" ]; then
    if sh "$FORMALISM_CHECK" >/dev/null 2>&1; then
      ok "vaos-formalism: cavformalism valid (6 formalisms, BNF grammar, r01..r13 bindings)"
    else
      miss "vaos-formalism: formalism-check.sh failed (run: ./vaos-cli.sh formalisms)"
    fi
  else
    miss "vaos-formalism/formalism.yaml"
  fi

  # 7. packages: package split (19 packages, requires acyclic, coverage complete)
  if [ -f "$PACKAGES_CHECK" ]; then
    if sh "$PACKAGES_CHECK" >/dev/null 2>&1; then
      ok "vaos-portable/packages: package split valid (19 packages)"
    else
      miss "vaos-portable/packages: packages-check.sh failed (run: ./vaos-cli.sh packages)"
    fi
  else
    miss "vaos-portable/packages/packages-check.sh"
  fi

  # 8. base declarative definitions + abstract loader
  if [ -f "$DECLARATIVE_DEFINITIONS" ] && [ -f "$DECLARATIVE_DEFINITIONS_CHECK" ]; then
    if sh "$DECLARATIVE_DEFINITIONS_CHECK" >/dev/null 2>&1; then
      ok "vaos-base-declarative-definitions: declarative-only base items valid"
    else
      miss "vaos-base-declarative-definitions: declarative-definitions-check.sh failed (run: ./vaos-cli.sh declarations)"
    fi
  else
    miss "vaos-base-declarative-definitions/declarative-definitions.yaml"
  fi
  if [ -f "$ABSTRACT_LOADER" ] && [ -f "$ABSTRACT_LOADER_CHECK" ]; then
    if sh "$ABSTRACT_LOADER_CHECK" >/dev/null 2>&1; then
      ok "vaos-abstract-loader: abstract loader (.load -> ctx) valid"
    else
      miss "vaos-abstract-loader: abstract-loader-check.sh failed (run: ./vaos-cli.sh abstract-loader)"
    fi
  else
    miss "vaos-abstract-loader/abstract-loader.sh"
  fi

  # 9. packages-as-lambda-terms
  if [ -f "$PORTABLE/vaos-package-formalism/package-formalism.yaml" ] && [ -f "$PORTABLE/vaos-package-formalism/package-formalism-check.sh" ]; then
    if sh "$PORTABLE/vaos-package-formalism/package-formalism-check.sh" >/dev/null 2>&1; then
      ok "vaos-package-formalism: packages-as-lambda-terms valid (17 lambda terms)"
    else
      miss "vaos-package-formalism: package-formalism-check.sh failed (run: ./vaos-cli.sh package-formalism)"
    fi
  else
    miss "vaos-package-formalism/package-formalism.yaml"
  fi

  # 10. base module (level L, abstract string S_L, formal/symbolic/computation, symbol)
  if [ -f "$PORTABLE/vaos-base-module/base-module.yaml" ] && [ -f "$PORTABLE/vaos-base-module/base-module-check.sh" ]; then
    if sh "$PORTABLE/vaos-base-module/base-module-check.sh" >/dev/null 2>&1; then
      ok "vaos-base-module: base module valid (level L, abstract string S_L, primitives, symbol)"
    else
      miss "vaos-base-module: base-module-check.sh failed (run: ./vaos-cli.sh base-module)"
    fi
  else
    miss "vaos-base-module/base-module.yaml"
  fi

  if [ "$FAIL" -eq 0 ]; then
    out "${GREEN}[inspect] OK${NC} vaos repo healthy (structure + registry consistent)"
    return 0
  fi
  out "${RED}[inspect] FAIL${NC} see MISS lines above"
  return 1
}

# ---- tools ----
cmd_tools() {
  if [ ! -f "$BASE_TOOLS" ]; then
    out "${RED}[tools]${NC} not found: $BASE_TOOLS" >&2
    return 1
  fi
  out "${GREEN}[tools]${NC} registered in base-tools.yaml:"
  awk -v toolsdir="$PORTABLE/vaos-common-tools" '
    /^ *- identity:/ { id = $NF }
    /^ *entry:/ {
      entry = $NF
      cmd = "test -f \"" toolsdir "/" entry "\" && echo yes || echo no"
      cmd | getline present; close(cmd)
      if (present == "yes") status = "OK  "; else status = "MISS"
      printf "  %s %s -> %s\n", status, id, entry
      n++
    }
    END { printf "%d tool(s)\n", n }key:
  ' "$BASE_TOOLS"
}

# ---- skills ----
cmd_skills() {
  if [ ! -d "$SKILLS_DIR" ]; then
    out "${RED}[skills]${NC} not found: $SKILLS_DIR" >&2
    return 1
  fi
  out "${GREEN}[skills]${NC} agent skills under vaos-common-skills/:"
  COUNT=0
  for d in "$SKILLS_DIR"/*/; do
    [ -d "$d" ] || continue
    COUNT=$((COUNT + 1))
    SDIR="${d%/}"; SDIR="${SDIR##*/}"
    if [ -f "$d/SKILL.md" ]; then
      NAME="$(sed -n 's/^name: *//p' "$d/SKILL.md" | head -1)"
      out "  OK   $SDIR  ${NAME:-}"
    else
      out "  ${RED}MISS${NC} $SDIR (no SKILL.md)"
    fi
  done
  out "$COUNT skill(s)"
}

# ---- foundation ----
cmd_foundation() {
  if [ ! -f "$FOUNDATION_CHECK" ]; then
    out "${RED}[foundation]${NC} not found: $FOUNDATION_CHECK" >&2
    return 1
  fi
  out "${GREEN}[foundation]${NC} cavfoundation_stack — 6 layers · 6 principles · dom(U, T)"
  sh "$FOUNDATION_CHECK" "${1:-all}"
}

# ---- formalisms ----
cmd_formalisms() {
  if [ ! -f "$FORMALISM_CHECK" ]; then
    out "${RED}[formalisms]${NC} not found: $FORMALISM_CHECK" >&2
    return 1
  fi
  out "${GREEN}[formalisms]${NC} cavformalism — 6 formalisms · BNF grammar · r01..r13 bindings"
  sh "$FORMALISM_CHECK" "${1:-all}"
}

# ---- packages ----
cmd_packages() {
  if [ ! -f "$PACKAGES_CHECK" ]; then
    out "${RED}[packages]${NC} not found: $PACKAGES_CHECK" >&2
    return 1
  fi
  out "${GREEN}[packages]${NC} vaos-portable package split — 19 packages · deps acyclic · coverage complete"
  sh "$PACKAGES_CHECK" "${1:-all}"
}

# ---- declarative definitions ----
cmd_declarations() {
  if [ ! -f "$DECLARATIVE_DEFINITIONS_CHECK" ]; then
    out "${RED}[declarations]${NC} not found: $DECLARATIVE_DEFINITIONS_CHECK" >&2
    return 1
  fi
  out "${GREEN}[declarations]${NC} va-base-declarative-definitions — declarative-only base items (no formal defs)"
  sh "$DECLARATIVE_DEFINITIONS_CHECK" "${1:-all}"
}

# ---- abstract loader ----
cmd_abstract_loader() {
  if [ ! -f "$ABSTRACT_LOADER_CHECK" ]; then
    out "${RED}[abstract-loader]${NC} not found: $ABSTRACT_LOADER_CHECK" >&2
    return 1
  fi
  out "${GREEN}[abstract-loader]${NC} va-abstract-loader — .load(declarations) -> ctx"
  sh "$ABSTRACT_LOADER_CHECK" "${1:-all}"
}

# ---- package formalism ----
cmd_package_formalism() {
  if [ ! -f "$PORTABLE/vaos-package-formalism/package-formalism-check.sh" ]; then
    out "${RED}[package-formalism]${NC} not found: $PORTABLE/vaos-package-formalism/package-formalism-check.sh" >&2
    return 1
  fi
  out "${GREEN}[package-formalism]${NC} va-package-formalism — packages as lambda terms (λ · requires → provides)"
  sh "$PORTABLE/vaos-package-formalism/package-formalism-check.sh" "${1:-all}"
}

# ---- base module ----
cmd_base_module() {
  if [ ! -f "$PORTABLE/vaos-base-module/base-module-check.sh" ]; then
    out "${RED}[base-module]${NC} not found: $PORTABLE/vaos-base-module/base-module-check.sh" >&2
    return 1
  fi
  out "${GREEN}[base-module]${NC} va-base-module — level L, abstract string S_L, formal/symbolic/computation, symbol"
  sh "$PORTABLE/vaos-base-module/base-module-check.sh" "${1:-all}"
}

# ---- test ----
cmd_test() {
  FAIL=0
  out "${YELLOW}[test]${NC} selftest suites..."
  if sh "$TOOLS_DIR/kstar-tests.sh"; then
    out "  ${GREEN}OK  ${NC} kstar-tests.sh"
  else
    out "  ${RED}FAIL${NC} kstar-tests.sh"; FAIL=1
  fi
  if sh "$TOOLS_DIR/glagol.sh" selftest >/dev/null; then
    out "  ${GREEN}OK  ${NC} glagol.sh selftest"
  else
    out "  ${RED}FAIL${NC} glagol.sh selftest"; FAIL=1
  fi
  if [ "$FAIL" -eq 0 ]; then
    out "${GREEN}[test] OK${NC} all suites pass"
    return 0
  fi
  out "${RED}[test] FAIL${NC} see FAIL lines above"
  return 1
}

# --- dispatch ---
COMMAND="${1:-}"
case "$COMMAND" in
  inspect)         cmd_inspect ;;
  foundation)      shift; cmd_foundation "${1:-all}" ;;
  formalisms)      shift; cmd_formalisms "${1:-all}" ;;
  packages)        shift; cmd_packages "${1:-all}" ;;
  declarations)    shift; cmd_declarations "${1:-all}" ;;
  abstract-loader)  shift; cmd_abstract_loader "${1:-all}" ;;
  package-formalism) shift; cmd_package_formalism "${1:-all}" ;;
  base-module)      shift; cmd_base_module "${1:-all}" ;;
  tools)           cmd_tools ;;
  skills)          cmd_skills ;;
  test)            cmd_test ;;
  help|--help|-h)  usage ;;
  '')              usage >&2; exit 1 ;;
  *)  out "${RED}Unknown command:${NC} $COMMAND" >&2; usage >&2; exit 1 ;;
esac
