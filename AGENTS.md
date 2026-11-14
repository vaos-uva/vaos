# AGENTS.md

## Scope
- Minimal VAOS base repo: root holds `vaos-cli.sh`, `LICENSE`, `README.md`; main bundle is `vaos-portable/`.
- Primary config/registry sources: `vaos-portable/vaos-manifest.yaml`, `vaos-portable/vaos-self-definition.yaml`, `vaos-portable/vaos-portable-registry/registry.yaml`, `vaos-portable/vaos-common-tools/base-tools.yaml`.
- Core areas in `vaos-portable/`: `vaos-common-{skills,tools,runners,rules,schemas,specs,templates,standards,patterns,installers}`.

## Commands (run from repo root unless noted)
- Repo health/inspection: `./vaos-cli.sh inspect` (checks essentials, registry→tool file presence, every skill has `SKILL.md`; exits non-zero on MISS).
- List registered tools/skills: `./vaos-cli.sh tools` · `./vaos-cli.sh skills`.
- Tests (selftest suites): `./vaos-cli.sh test` → runs `vaos-portable/vaos-common-tools/tools/kstar-tests.sh` and `sh vaos-portable/vaos-common-tools/tools/glagol.sh selftest`.
- Portable bundle CLI: `vaos-portable/vaos-portable-cli.sh <command>`  
  - Useful: `init`, `list`, `patterns`, `rules`, `check` (scans `.yaml` for `$schema` refs; returns 1 if any missing), `validate` (uses `ajv` or `python3+jsonschema+pyyaml` if available; may only hint), `schema`, `pattern-linear <file|->`, `pattern-multiline <file|->`.

## Conventions / gotchas
- Scripts are POSIX `sh` oriented (see shebangs/headers, e.g. `glagol.sh`, `kstar*.sh`); prefer POSIX-compatible changes over bashisms.
- Tool/skill definitions are registry-driven: update `base-tools.yaml` and/or `vaos-portable-registry/registry.yaml` alongside adding/moving tool or skill files so `./vaos-cli.sh inspect` stays consistent.
- VA tooling conventions (from manifests/tools): Lambda-style signatures `Lambda<Ctx,Usr,Cfg,R>`, unit-based/deterministic/schema-oriented outputs; see `vaos-common-rules/rules.yaml`, `vaos-common-schemas/`, `vaos-common-standards/naming-standards.yaml` before adding components.
- No root `package.json`/CI workflows detected; do not assume Node/CI tasks exist. Use the CLIs/tests above as executable sources of truth.
- If `AGENTS.md` guidance conflicts with scripts/config, trust the executable config/scripts in `vaos-portable/`.
