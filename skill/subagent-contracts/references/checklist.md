# Subagent Contract Checklist & Template

## Delegation Readiness Checklist

- [ ] **SK026-R01**: Both `purpose` and `when_to_delegate` are present and non-empty.
- [ ] **SK026-R02**: `output.format` (`json`, `markdown`, `yaml`, or `text`) and `output.schema` (`type`, `required`, `properties`) are defined.
- [ ] **SK026-R03**: `acceptance_criteria` contains at least one concrete, verifiable condition.
- [ ] **SK026-R04**: `budget.max_tokens` and `budget.max_steps` are positive integers.
- [ ] **SK026-R05**: `tools` is an explicit allowlist and does not contain `*`, `all`, or `any`.
- [ ] **SK026-R06**: No two subagent contracts share the same `purpose`.

## Contract YAML Template

```yaml
name: code-reviewer
purpose: Review pull request diffs for security and correctness defects
when_to_delegate: When a change modifies more than 3 files or touches security-sensitive modules
inputs:
  diff_path: string
  base_branch: string
output:
  format: json
  schema:
    type: object
    required:
      - summary
      - issues
    properties:
      summary:
        type: string
      issues:
        type: array
acceptance_criteria:
  - Returns valid JSON matching output.schema
  - Reports file and line for every identified defect
budget:
  max_tokens: 8000
  max_steps: 10
tools:
  - read_file
  - search_code
```
