# Project record

## Objective

Define and validate subagent contracts: inputs, outputs, when to delegate, acceptance criteria and context budget. Use when designing delegation, writing subagent definitions or reviewing multi-agent workflows.

## Scope

- Implementing deterministic validation of subagent contract definitions.
- Enforcing rules `SK026-R01` through `SK026-R07` for contract integrity and output compliance.
- Providing a library for static analysis of subagent contracts.

## Out of scope

- Execution or launching of subagents.
- Runtime orchestration of agent flows.
- Evaluation of semantic quality of subagent responses.

## Effort metrics

| Metric | Value |
|---|---|
| Tokens (input / output) | 2537565 / 41615 |
| Hours (human) | pending measurement |
| Cost (USD) | 1.4157 |

## Factory run sk026 (measured from API usage)

| Date (UTC) | Phase | Model | Batch | Input | Output | Cache write | Cache read | Cost (USD) |
|---|---|---|---|---|---|---|---|---|
| 2026-12-03 | generation | google/gemini-4-argon | yes | 7706 | 33485 | 0 | 0 | 0.7005 |
| 2026-12-03 | fix-1 | google/gemini-3.8-flash | no | 396577 | 1802 | 0 | 485497 | 0.3406 |
| 2026-12-03 | fix-2 | google/gemini-3.8-flash | no | 201100 | 4036 | 0 | 744439 | 0.2218 |
| 2026-12-03 | fix-3 | google/gemini-3.8-flash | no | 57215 | 716 | 0 | 153897 | 0.0571 |
| 2026-12-03 | audit | google/gemini-3.8-flash | no | 78472 | 487 | 0 | 399207 | 0.0906 |
| 2026-12-03 | docs | google/gemini-3.1-flash-lite | no | 13455 | 1089 | 0 | 0 | 0.0050 |

Total: $1.4157. Prices: vertex line, as measured by its adapter. Providers serve the current version of each model id, so the date tells which version answered; versions, launch stages and price sources per line are in the factory's model register (docs/MODELS.md).
