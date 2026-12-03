# Usage Guide

`subagent-contracts` (`sac`) validates YAML subagent definitions before delegation, renders deterministic delegation prompts, and checks subagent JSON outputs against the declared contract schema.

## Commands

### `validate`

```bash
subagent-contracts validate <dir-or-file> [--format json|md]
```

Scans a single YAML contract file or all `.yaml` / `.yml` files in a directory and evaluates rules `SK026-R01` through `SK026-R06` (plus `SK026-R07` when a contract includes `sample_output`).

### `render`

```bash
subagent-contracts render <contract.yaml> [--format md|json]
```

Validates `<contract.yaml>` and renders a deterministic delegation prompt containing purpose, delegation trigger, inputs, allowed tools, token/step budget, output JSON schema, and acceptance criteria.

### `check-output`

```bash
subagent-contracts check-output <contract.yaml> <output.json> [--format json|md]
```

Checks `<output.json>` against `output.schema` in `<contract.yaml>` and reports any violations under rule `SK026-R07`.

## Flags

- `--format md` (default): human-readable Markdown report or prompt.
- `--format json`: canonical JSON report with sorted keys.

## Supported JSON Schema Subset (`output.schema`)

- `type`: `"object"`, `"array"`, `"string"`, `"integer"`, `"number"`, `"boolean"`
- `required`: list of required property names on an object
- `properties`: map of property schemas
- `additionalProperties`: boolean (`false` rejects undeclared keys)
- `items`: schema applied to every element of an `array`
- `minLength`: minimum character length for `string`
- `minimum` / `maximum`: inclusive bounds for `integer` and `number`
- `enum`: list of allowed scalar values

## Exit Codes

- `0`: Zero findings (or prompt rendered cleanly).
- `1`: One or more validation findings of severity `error`.
- `2`: Usage error (missing path, unknown flag, invalid YAML/JSON, or input exceeds the 64 KiB / 16-depth limits).
