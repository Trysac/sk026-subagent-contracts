defmodule Trysac.SubagentContracts.Validator do
  @moduledoc """
  Implements subagent contract validation rules `SK026-R01` through `SK026-R07`.
  """

  alias Trysac.SubagentContracts.Contract
  alias Trysac.SubagentContracts.Finding
  alias Trysac.SubagentContracts.SchemaValidator

  @valid_formats ["json", "markdown", "md", "yaml", "text"]
  @valid_schema_types ["object", "array", "string", "integer", "number", "boolean"]
  @wildcard_tools ["*", "all", "any", "unrestricted"]

  @doc """
  Validates a single `%Contract{}` against rules `SK026-R01`..`SK026-R05` and
  optional embedded `sample_output` against `SK026-R07`.
  """
  @spec validate_contract(Contract.t()) :: [Finding.t()]
  def validate_contract(%Contract{} = contract) do
    [
      check_r01(contract),
      check_r02(contract),
      check_r03(contract),
      check_r04(contract),
      check_r05(contract),
      check_embedded_r07(contract)
    ]
    |> List.flatten()
    |> Finding.sort()
  end

  @doc """
  Validates a collection of `%Contract{}` structs including `SK026-R06` overlap checks.
  """
  @spec validate_contracts([Contract.t()]) :: [Finding.t()]
  def validate_contracts(contracts) when is_list(contracts) do
    single_findings = Enum.flat_map(contracts, &validate_contract/1)
    overlap_findings = check_r06(contracts)
    Finding.sort(single_findings ++ overlap_findings)
  end

  defp check_r01(%Contract{} = contract) do
    purpose_f =
      if non_blank_string?(contract.purpose) do
        []
      else
        [
          Finding.new(
            "SK026-R01",
            contract.file,
            Contract.line_for(contract, "purpose"),
            "purpose",
            "Missing or blank 'purpose' describing why this subagent exists"
          )
        ]
      end

    delegate_f =
      if non_blank_string?(contract.when_to_delegate) do
        []
      else
        [
          Finding.new(
            "SK026-R01",
            contract.file,
            Contract.line_for(contract, "when_to_delegate"),
            "when_to_delegate",
            "Missing or blank 'when_to_delegate' delegation trigger criteria"
          )
        ]
      end

    purpose_f ++ delegate_f
  end

  defp check_r02(%Contract{output: output} = contract) when is_map(output) do
    format = Map.get(output, "format")
    schema = Map.get(output, "schema")

    format_f =
      if is_binary(format) and String.downcase(String.trim(format)) in @valid_formats do
        []
      else
        [
          Finding.new(
            "SK026-R02",
            contract.file,
            Contract.line_for(contract, "output.format"),
            "output.format",
            "Missing or unsupported 'output.format' (expected json, markdown, yaml, or text)"
          )
        ]
      end

    schema_f = validate_output_schema(schema, contract)
    format_f ++ schema_f
  end

  defp check_r02(%Contract{} = contract) do
    [
      Finding.new(
        "SK026-R02",
        contract.file,
        Contract.line_for(contract, "output"),
        "output",
        "Missing 'output' block with defined format and schema"
      )
    ]
  end

  defp validate_output_schema(%{"type" => type} = schema, %Contract{} = contract)
       when type in @valid_schema_types do
    if type == "object" and not has_object_shape?(schema) do
      [
        Finding.new(
          "SK026-R02",
          contract.file,
          Contract.line_for(contract, "output.schema"),
          "output.schema",
          "Object 'output.schema' must declare 'required' or 'properties'"
        )
      ]
    else
      []
    end
  end

  defp validate_output_schema(_, %Contract{} = contract) do
    [
      Finding.new(
        "SK026-R02",
        contract.file,
        Contract.line_for(contract, "output.schema"),
        "output.schema",
        "Missing or invalid 'output.schema' (must specify a valid JSON Schema type)"
      )
    ]
  end

  defp has_object_shape?(schema) do
    req = Map.get(schema, "required")
    props = Map.get(schema, "properties")
    (is_list(req) and req != []) or (is_map(props) and map_size(props) > 0)
  end

  defp check_r03(%Contract{acceptance_criteria: criteria} = contract) when is_list(criteria) do
    if criteria != [] and Enum.all?(criteria, &verifiable_criterion?/1) do
      []
    else
      [
        Finding.new(
          "SK026-R03",
          contract.file,
          Contract.line_for(contract, "acceptance_criteria"),
          "acceptance_criteria",
          "Contract must define at least one verifiable acceptance criterion"
        )
      ]
    end
  end

  defp check_r03(%Contract{} = contract) do
    [
      Finding.new(
        "SK026-R03",
        contract.file,
        Contract.line_for(contract, "acceptance_criteria"),
        "acceptance_criteria",
        "Missing 'acceptance_criteria' list"
      )
    ]
  end

  defp check_r04(%Contract{budget: budget} = contract) when is_map(budget) do
    max_tokens = Map.get(budget, "max_tokens") || Map.get(budget, "context_tokens")
    max_steps = Map.get(budget, "max_steps")

    tokens_f =
      if positive_integer?(max_tokens) do
        []
      else
        [
          Finding.new(
            "SK026-R04",
            contract.file,
            Contract.line_for(contract, "budget.max_tokens"),
            "budget.max_tokens",
            "Missing or non-positive 'budget.max_tokens' context budget"
          )
        ]
      end

    steps_f =
      if positive_integer?(max_steps) do
        []
      else
        [
          Finding.new(
            "SK026-R04",
            contract.file,
            Contract.line_for(contract, "budget.max_steps"),
            "budget.max_steps",
            "Missing or non-positive 'budget.max_steps' step budget"
          )
        ]
      end

    tokens_f ++ steps_f
  end

  defp check_r04(%Contract{} = contract) do
    [
      Finding.new(
        "SK026-R04",
        contract.file,
        Contract.line_for(contract, "budget"),
        "budget",
        "Missing 'budget' block with 'max_tokens' and 'max_steps'"
      )
    ]
  end

  defp check_r05(%Contract{tools: tools} = contract) when is_list(tools) do
    if tools != [] and Enum.all?(tools, &explicit_tool?/1) do
      []
    else
      [
        Finding.new(
          "SK026-R05",
          contract.file,
          Contract.line_for(contract, "tools"),
          "tools",
          "Field 'tools' must be a non-empty explicit allowlist without wildcards"
        )
      ]
    end
  end

  defp check_r05(%Contract{} = contract) do
    [
      Finding.new(
        "SK026-R05",
        contract.file,
        Contract.line_for(contract, "tools"),
        "tools",
        "Missing explicit 'tools' allowlist"
      )
    ]
  end

  defp check_r06(contracts) do
    contracts
    |> Enum.filter(&non_blank_string?(&1.purpose))
    |> Enum.group_by(&normalize_purpose(&1.purpose))
    |> Enum.flat_map(fn {_, group} -> build_overlap_findings(group) end)
  end

  defp build_overlap_findings([_]), do: []

  defp build_overlap_findings(group) when is_list(group) do
    sorted = Enum.sort_by(group, & &1.file)
    [primary | duplicates] = sorted

    Enum.map(duplicates, fn %Contract{} = dup ->
      Finding.new(
        "SK026-R06",
        dup.file,
        Contract.line_for(dup, "purpose"),
        "purpose",
        "Duplicate subagent purpose overlaps with '#{primary.file}'"
      )
    end)
  end

  defp check_embedded_r07(%Contract{sample_output: nil}), do: []

  defp check_embedded_r07(%Contract{sample_output: sample} = contract) do
    SchemaValidator.validate_output(contract, sample, contract.file)
  end

  defp non_blank_string?(val) when is_binary(val), do: String.trim(val) != ""
  defp non_blank_string?(_), do: false

  defp verifiable_criterion?(val) when is_binary(val) do
    trimmed = String.trim(val)
    String.length(trimmed) >= 5
  end

  defp verifiable_criterion?(_), do: false

  defp positive_integer?(val) when is_integer(val) and val > 0, do: true
  defp positive_integer?(_), do: false

  defp explicit_tool?(val) when is_binary(val) do
    trimmed = String.downcase(String.trim(val))
    trimmed != "" and trimmed not in @wildcard_tools
  end

  defp explicit_tool?(_), do: false

  defp normalize_purpose(purpose) do
    purpose
    |> String.trim()
    |> String.downcase()
    |> String.replace(~r/\s+/, " ")
  end
end
