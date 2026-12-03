# Architecture

## Overview

`Trysac.SubagentContracts` (`sk026-subagent-contracts`) is a deterministic, zero-network static analyzer, prompt renderer, and output schema verifier for multi-agent subagent contracts.

## Module Layout

- `Trysac.SubagentContracts` (`lib/trysac/subagent_contracts.ex`): Public library entrypoint exposing `parse_contract/2`, `validate_contract/1`, `validate_contracts/1`, `check_output/3`, `render_prompt/2`, `format_findings/2`, and `run/1`.
- `Trysac.SubagentContracts.ContractError`: Single typed exception (`defexception [:code, :message]`) with snippet truncation (`<= 200` characters).
- `Trysac.SubagentContracts.YamlParser`: Bounded YAML contract parser (64 KiB max size, 16 max nesting depth) that records 1-based source line numbers for every field path.
- `Trysac.SubagentContracts.JsonParser`: Bounded JSON parser (via Erlang `:json.decode/1` with 64 KiB and 16-depth guards) and canonical encoder with lexicographically sorted object keys.
- `Trysac.SubagentContracts.Validator`: Implements static contract rules `SK026-R01` through `SK026-R06` and embedded `SK026-R07` checks.
- `Trysac.SubagentContracts.SchemaValidator`: Evaluates subagent outputs against the contract's `output.schema` JSON Schema subset (`SK026-R07`).
- `Trysac.SubagentContracts.Renderer`: Renders deterministic delegation prompts in Markdown or JSON.
- `Trysac.SubagentContracts.Formatter`: Formats sorted `%Finding{}` lists as Markdown or JSON.
- `Trysac.SubagentContracts.CLI`: Parses CLI arguments (`validate`, `render`, `check-output`, `--format json|md`) and maps outcomes to exit codes `0`, `1`, and `2`.
