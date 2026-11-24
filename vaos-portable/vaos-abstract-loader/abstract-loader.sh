#!/usr/bin/env sh
# va-abstract-loader.sh — Abstract VA loader: .load(declarations) -> ctx
# Usage: sh abstract-loader.sh <declarations-file>
# Declarations file: one declaration id per line. Emits ctx deterministically.

set -u

DEC_FILE="${1:-}"

load_declarations() {
  printf '{"ctx":{"declarations":['
  first=1
  if [ -n "$DEC_FILE" ] && [ -f "$DEC_FILE" ]; then
    while IFS= read -r id; do
      [ -n "$id" ] || continue
      if [ "$first" = 1 ]; then first=0; else printf ','; fi
      printf '"%s":true' "$id"
    done < "$DEC_FILE"
  fi
  printf ']}}'
}

if [ -z "$DEC_FILE" ]; then
  printf 'Unit load-0: Execute | Loader: va-abstract-loader | Status: fail | Reason: missing declarations file\n'
  exit 1
fi
if [ ! -f "$DEC_FILE" ]; then
  printf 'Unit load-0: Execute | Loader: va-abstract-loader | Status: fail | Reason: declarations file not found\n'
  exit 1
fi
load_declarations
exit 0
