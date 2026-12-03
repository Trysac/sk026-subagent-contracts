# subagent-contracts

Define and validate subagent contracts: inputs, outputs, when to delegate, acceptance criteria and context budget. Use when designing delegation, writing subagent definitions or reviewing multi-agent workflows.

## Install

```bash
mix deps.get
mix compile
```

## Usage

Validate a directory of YAML subagent contracts, render a deterministic delegation prompt, or verify subagent output against the contract schema:

```elixir
# Elixir API example
{:ok, contract} = Trysac.SubagentContracts.parse_contract(yaml_text, "reviewer.yaml")
findings = Trysac.SubagentContracts.validate_contract(contract)
prompt = Trysac.SubagentContracts.render_prompt(contract, "md")
```

```bash
# CLI usage
subagent-contracts validate test/fixtures/contracts/ --format json
subagent-contracts render test/fixtures/contracts/valid_reviewer.yaml
subagent-contracts check-output contract.yaml output.json
```

## Exit codes

| Code | Meaning |
|---|---|
| `0` | Success: Valid contract(s) or output with zero findings |
| `1` | Findings: One or more validation violations (`SK026-R01`–`SK026-R07`) |
| `2` | Error: Usage failure (invalid flags, missing files, or YAML/JSON syntax errors) |
