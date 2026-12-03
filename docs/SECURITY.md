# Security & Threat Model

## Defended

- **Resource Exhaustion (DoS)**: `YamlParser` and `JsonParser` enforce a 65,536-byte input ceiling and a maximum nesting depth of 16. Attempts to exceed these limits return `input_too_large` or `max_depth_exceeded` errors.
- **Unsafe Code Execution**: The utility performs no `String.to_atom` conversions and does not execute the analyzed code or YAML contents.
- **Data Privacy**: No network calls, environment variable reads, or external requests are performed. All processing is strictly local.
- **Information Leakage**: `ContractError` truncates error snippets to at most 120 characters, preventing sensitive data from leaking into logs.

## Not defended

- **Host compromise**: Users are responsible for the security of their workspace where YAML contracts are stored.
