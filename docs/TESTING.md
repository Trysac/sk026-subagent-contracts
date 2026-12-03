# Testing Guide

## Test Tiers

- **Unit & End-to-End CLI Tests** (`test/trysac/subagent_contracts/cli_test.exs`): Exercises all rules (`SK026-R01` through `SK026-R07`) using positive and negative fixtures. Tests cover exit codes 0, 1, and 2, and verify byte-identical output stability across multiple runs.
- **Property Tests** (`test/trysac/subagent_contracts/contract_properties_test.exs`): Uses `StreamData` to ensure valid contracts always produce zero findings and deterministic prompts. Verifies JSON canonical encoding is invariant to map key order.
- **Text Normalization Tests** (`test/trysac/subagent_contracts/text_properties_test.exs`): Validates string normalization invariants (idempotency, whitespace trimming, case handling).

## Running Tests

```bash
mix test --cover
```
