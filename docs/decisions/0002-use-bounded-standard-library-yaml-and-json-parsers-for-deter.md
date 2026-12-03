# Use bounded standard-library YAML and JSON parsers for deterministic subagent contract validation

Status: accepted (generated, pending human review)

## Context

Subagent contracts require line-accurate YAML parsing, JSON Schema subset validation, and byte-identical JSON/Markdown output across runs without external runtime dependencies or network access.

## Decision

Implement a bounded YAML contract parser with 1-based line tracking and a canonical JSON encoder/decoder on top of Erlang's built-in :json module, enforcing 64 KiB size limits and 16-level nesting caps.

## Consequences

Validation findings always report exact file and line numbers, JSON output has deterministic lexicographical key ordering across runs, and the package requires zero external runtime dependencies.
