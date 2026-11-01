#!/bin/sh
# va-shell-runner.sh — Generic shell command runner with VA unit output.
# Registered as va-shell-runner in base-tools.yaml (entry: tools/va-shell-runner.sh).
# Usage: sh va-shell-runner.sh "<command>"
# Conforms to unit-based output + agent identity conventions.

set -eu

CMD="${1:-}"

if [ -z "$CMD" ]; then
  printf 'Unit sh-%s: Run | Command: - | ExitCode: - | Status: fail | Error: no command given | Agent: va-shell-runner-tool-1 | Validation: fail\n' "$(date +%s)"
  exit 2
fi

UID="sh-$(date +%s)"

set +e
OUT="$(sh -c "$CMD" 2>&1)"
RC=$?
set -e

if [ -n "$OUT" ]; then
  printf '%s\n' "$OUT"
fi

if [ "$RC" -eq 0 ]; then
  ST="ok"; VAL="pass"
else
  ST="fail"; VAL="fail"
fi

printf 'Unit %s: Run | Command: %s | ExitCode: %s | Status: %s | Agent: va-shell-runner-tool-1 | Validation: %s\n' \
  "$UID" "$CMD" "$RC" "$ST" "$VAL"
printf 'Skill: va-shell-runner | Tool: va-shell-runner.sh | Timestamp: %s | Validation: %s\n' \
  "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$VAL"

exit "$RC"
