#!/bin/sh
set -eu

if [ "$#" -lt 1 ]; then
  echo "usage: validate.sh <file-or-dir>" >&2
  exit 2
fi

target="$1"
if [ ! -e "$target" ]; then
  echo "error: path not found: $target" >&2
  exit 2
fi

if [ -d "$target" ]; then
  files=$(find "$target" -type f \( -name '*.yaml' -o -name '*.yml' \) | sort)
else
  files="$target"
fi

if [ -z "$files" ]; then
  echo "error: no yaml files found in $target" >&2
  exit 2
fi

found=0
purpose_seen=""

check_file() {
  file="$1"
  if grep -q '^	' "$file"; then
    echo "error: tab indentation in $file" >&2
    exit 2
  fi

  purpose_line=$(grep -n '^purpose:' "$file" | head -n 1 | cut -d: -f1 || true)
  purpose_val=$(grep '^purpose:' "$file" | head -n 1 | sed 's/^purpose:[[:space:]]*//;s/"//g' || true)
  if [ -z "$purpose_line" ] || [ -z "$purpose_val" ]; then
    line="${purpose_line:-1}"
    echo "$file:$line: SK026-R01 Missing or blank purpose"
    found=1
  fi

  delegate_line=$(grep -n '^when_to_delegate:' "$file" | head -n 1 | cut -d: -f1 || true)
  delegate_val=$(grep '^when_to_delegate:' "$file" | head -n 1 | sed 's/^when_to_delegate:[[:space:]]*//;s/"//g' || true)
  if [ -z "$delegate_line" ] || [ -z "$delegate_val" ]; then
    line="${delegate_line:-1}"
    echo "$file:$line: SK026-R01 Missing or blank when_to_delegate"
    found=1
  fi

  format_line=$(grep -n '^[[:space:]]*format:' "$file" | head -n 1 | cut -d: -f1 || true)
  format_val=$(grep '^[[:space:]]*format:' "$file" | head -n 1 | sed 's/^[[:space:]]*format:[[:space:]]*//;s/"//g' || true)
  schema_line=$(grep -n '^[[:space:]]*schema:' "$file" | head -n 1 | cut -d: -f1 || true)
  if [ -z "$format_line" ] || [ -z "$format_val" ] || [ -z "$schema_line" ]; then
    line="${format_line:-1}"
    echo "$file:$line: SK026-R02 Missing output.format or output.schema"
    found=1
  fi

  ac_line=$(grep -n '^acceptance_criteria:' "$file" | head -n 1 | cut -d: -f1 || true)
  ac_empty=$(grep '^acceptance_criteria:[[:space:]]*\[\]' "$file" || true)
  if [ -z "$ac_line" ] || [ -n "$ac_empty" ]; then
    line="${ac_line:-1}"
    echo "$file:$line: SK026-R03 Missing verifiable acceptance_criteria"
    found=1
  fi

  tok_line=$(grep -n '^[[:space:]]*max_tokens:' "$file" | head -n 1 | cut -d: -f1 || true)
  step_line=$(grep -n '^[[:space:]]*max_steps:' "$file" | head -n 1 | cut -d: -f1 || true)
  if [ -z "$tok_line" ] || [ -z "$step_line" ]; then
    line="${tok_line:-1}"
    echo "$file:$line: SK026-R04 Missing budget.max_tokens or budget.max_steps"
    found=1
  fi

  tools_line=$(grep -n '^tools:' "$file" | head -n 1 | cut -d: -f1 || true)
  wildcard=$(grep '^[[:space:]]*-[[:space:]]*"\?\*"\?$' "$file" || true)
  if [ -z "$tools_line" ] || [ -n "$wildcard" ]; then
    line="${tools_line:-1}"
    echo "$file:$line: SK026-R05 Missing explicit tools list or wildcard tool used"
    found=1
  fi

  if [ -n "$purpose_val" ]; then
    norm=$(printf '%s' "$purpose_val" | tr '[:upper:]' '[:lower:]' | tr -s ' ')
    case "$purpose_seen" in
      *"|$norm|"*)
        echo "$file:${purpose_line:-1}: SK026-R06 Duplicate purpose overlaps with another contract"
        found=1
        ;;
      *)
        purpose_seen="$purpose_seen|$norm|"
        ;;
    esac
  fi
}

for item in $files; do
  check_file "$item"
done

if [ "$found" -ne 0 ]; then
  exit 1
fi
exit 0
