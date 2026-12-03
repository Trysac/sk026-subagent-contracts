# Validation Rules (`SK026`)

Every finding produced by `subagent-contracts` has severity `error` and points to the exact file, 1-based line number, and field path.

## `SK026-R01` — Missing Purpose or Delegation Trigger

- **What**: Detects contracts where `purpose` or `when_to_delegate` is missing or blank.
- **Why**: Delegating without a clear purpose and explicit trigger condition causes premature delegation of trivial tasks and wasted orchestrator context.
- **Fix**: Populate both `purpose` (what the subagent accomplishes) and `when_to_delegate` (measurable trigger criteria such as file count or module boundary).
- **Heuristic caveat**: Checks non-empty text presence; does not judge semantic clarity.

## `SK026-R02` — Missing Output Format or Schema

- **What**: Detects contracts missing `output`, `output.format`, or a valid `output.schema` (including `object` schemas without `required` or `properties`).
- **Why**: Untyped subagent responses force the parent agent to parse free-form prose and guess whether the task succeeded.
- **Fix**: Set `output.format` (`json`, `markdown`, `yaml`, or `text`) and define `output.schema` with a valid `type` and structural constraints.
- **Heuristic caveat**: Validates schema structure statically against the documented JSON Schema subset.

## `SK026-R03` — Missing Verifiable Acceptance Criteria

- **What**: Detects contracts where `acceptance_criteria` is missing, empty, or contains entries shorter than 5 characters.
- **Why**: Without explicit acceptance criteria, neither the subagent nor the parent workflow can verify completion.
- **Fix**: Provide a non-empty `acceptance_criteria` list with concrete, checkable conditions.
- **Heuristic caveat**: Enforces non-empty list items of at least 5 characters.

## `SK026-R04` — Missing Context or Step Budget

- **What**: Detects contracts missing `budget.max_tokens` (positive integer) or `budget.max_steps` (positive integer).
- **Why**: Unbounded subagents can exhaust token budgets or loop indefinitely on tool calls.
- **Fix**: Add a `budget` block with positive integer values for `max_tokens` and `max_steps`.
- **Heuristic caveat**: Validates static budget declarations; runtime enforcement is handled by execution harnesses.

## `SK026-R05` — Unbounded or Missing Tool Allowlist

- **What**: Detects contracts where `tools` is missing, empty, or includes wildcards (`"*"`, `"all"`, `"any"`, `"unrestricted"`).
- **Why**: Subagents should operate under least privilege with only the tools required for their narrow task.
- **Fix**: Declare an explicit list of tool names under `tools`.
- **Heuristic caveat**: Checks tool identifiers syntactically against blank and wildcard tokens.

## `SK026-R06` — Overlapping Purpose Across Contracts

- **What**: Detects two or more contracts in a directory that share the same normalized `purpose`.
- **Why**: Overlapping subagents create ambiguous routing decisions and duplicate maintenance.
- **Fix**: Merge duplicate contracts or specialize each contract's `purpose` and `when_to_delegate` boundary.
- **Heuristic caveat**: Compares case-insensitive, whitespace-normalized `purpose` strings.

## `SK026-R07` — Subagent Output Violates Contract Schema

- **What**: Detects actual subagent JSON output (or embedded `sample_output`) that violates `output.schema` (`type`, `required`, `properties`, `additionalProperties`, `items`, `minLength`, `minimum`, `maximum`, `enum`).
- **Why**: Catching schema drift immediately after subagent execution prevents malformed payloads from corrupting downstream steps.
- **Fix**: Update the subagent output to conform to `output.schema`, or adjust the contract schema if requirements changed.
- **Heuristic caveat**: Evaluates structural and scalar constraints in the documented JSON Schema subset.
