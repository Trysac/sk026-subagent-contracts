---
name: subagent-contracts
description: "Define and validate subagent contracts: inputs, outputs, when to delegate, acceptance criteria and context budget. Use when designing delegation, writing subagent definitions or reviewing multi-agent workflows."
metadata:
  version: "1.0.0"
---

# Subagent Contracts (Lite)

Design verifiable contracts before delegating work to subagents so every delegation has a clear purpose, explicit trigger criteria, typed output schema, verifiable acceptance criteria, bounded token/step budgets, and an explicit tool allowlist.

## When to Use

- Defining when a parent agent should delegate a task to a subagent vs. keeping it local.
- Writing or reviewing a YAML subagent contract definition.
- Specifying the exact JSON output schema and acceptance criteria a subagent must satisfy.
- Auditing existing multi-agent workflows for missing budgets, wildcard tools, or overlapping subagents.

## When NOT to use

- A single agent with no delegation: there is no contract to write; tighten its instructions with agents-md-by-stack or agent-docs-compressor.
- Evaluating how a delegated run actually went: use agent-trajectory-evals on the exported transcript.
- Designing the tool surface a subagent calls: use mcp-tool-design.
- Isolation and permissions of a subagent that runs unattended: use agent-sandbox-policy.
- Running or orchestrating the agents: the validator checks contract files; it does not launch or route subagents.

## Agent Workflow

1. **Filter Delegation Candidates**: Delegate only tasks that are isolatable, high-volume in intermediate context, or parallelizable.
2. **Draft the Contract YAML**: Use the template in `references/checklist.md` to declare `name`, `purpose`, `when_to_delegate`, `inputs`, `output` (`format` and `schema`), `acceptance_criteria`, `budget` (`max_tokens`, `max_steps`), and `tools`.
3. **Validate Locally**: Run the dependency-free POSIX validation script:
   ```sh
   sh skill/subagent-contracts/scripts/validate.sh path/to/contracts
   ```
4. **Fix Findings**: Resolve every `SK026-R01`..`SK026-R06` finding reported as `file:line: RULE message` until the script exits with `0`.

## Exit Codes

- `0`: All checked contracts satisfy required fields.
- `1`: One or more validation findings detected.
- `2`: Usage error (missing argument or unreadable path).
