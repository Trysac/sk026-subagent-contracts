defmodule Trysac.SubagentContracts.SchemaValidator do
  @moduledoc """
  Validates subagent output payloads against the contract's `output.schema`
  JSON Schema subset (`SK026-R07`).
  """

  alias Trysac.SubagentContracts.Contract
  alias Trysac.SubagentContracts.Finding

  @doc """
  Validates a decoded JSON value against `contract.output["schema"]` and returns
  `SK026-R07` findings (or `SK026-R02` if the contract has no valid schema).
  """
  @spec validate_output(Contract.t(), term(), String.t()) :: [Finding.t()]
  def validate_output(%Contract{} = contract, payload, output_file) when is_binary(output_file) do
    case extract_schema(contract.output) do
      {:ok, schema} ->
        line = Contract.line_for(contract, "output.schema")

        schema
        |> check_value(payload, "output", output_file, line)
        |> Finding.sort()

      :error ->
        line = Contract.line_for(contract, "output")

        [
          Finding.new(
            "SK026-R02",
            contract.file,
            line,
            "output.schema",
            "Contract output.schema must be defined before checking subagent output"
          )
        ]
    end
  end

  defp extract_schema(%{"schema" => schema}) when is_map(schema) and map_size(schema) > 0 do
    {:ok, schema}
  end

  defp extract_schema(_), do: :error

  defp check_value(schema, value, path, file, line) when is_map(schema) do
    expected_type = Map.get(schema, "type")

    case check_type(expected_type, value, path, file, line) do
      [] -> check_constraints(expected_type, schema, value, path, file, line)
      type_findings -> type_findings
    end
  end

  defp check_type(nil, _, _, _, _), do: []

  defp check_type(type, value, path, file, line) do
    if matches_type?(type, value) do
      []
    else
      [
        Finding.new(
          "SK026-R07",
          file,
          line,
          path,
          "Field '#{path}' failed schema type check: expected #{type}, got #{type_name(value)}"
        )
      ]
    end
  end

  defp matches_type?("object", val), do: is_map(val)
  defp matches_type?("array", val), do: is_list(val)
  defp matches_type?("string", val), do: is_binary(val)
  defp matches_type?("integer", val), do: is_integer(val)
  defp matches_type?("number", val), do: is_integer(val) or is_float(val)
  defp matches_type?("boolean", val), do: is_boolean(val)
  defp matches_type?(_, _), do: false

  defp check_constraints("object", schema, value, path, file, line) when is_map(value) do
    req_findings = check_required(Map.get(schema, "required"), value, path, file, line)
    prop_findings = check_properties(Map.get(schema, "properties"), value, path, file, line)
    add_findings = check_additional(schema, value, path, file, line)
    req_findings ++ prop_findings ++ add_findings
  end

  defp check_constraints("array", schema, value, path, file, line) when is_list(value) do
    case Map.get(schema, "items") do
      item_schema when is_map(item_schema) ->
        value
        |> Enum.with_index()
        |> Enum.flat_map(fn {elem, idx} ->
          check_value(item_schema, elem, "#{path}[#{idx}]", file, line)
        end)

      _ ->
        []
    end
  end

  defp check_constraints("string", schema, value, path, file, line) when is_binary(value) do
    min_findings = check_min_length(Map.get(schema, "minLength"), value, path, file, line)
    enum_findings = check_enum(Map.get(schema, "enum"), value, path, file, line)
    min_findings ++ enum_findings
  end

  defp check_constraints(type, schema, value, path, file, line)
       when type in ["integer", "number"] and is_number(value) do
    min_f = check_minimum(Map.get(schema, "minimum"), value, path, file, line)
    max_f = check_maximum(Map.get(schema, "maximum"), value, path, file, line)
    enum_f = check_enum(Map.get(schema, "enum"), value, path, file, line)
    min_f ++ max_f ++ enum_f
  end

  defp check_constraints(_, schema, value, path, file, line) do
    check_enum(Map.get(schema, "enum"), value, path, file, line)
  end

  defp check_required(required, value, path, file, line) when is_list(required) do
    Enum.flat_map(required, fn req_key ->
      key_str = to_string(req_key)
      field_path = "#{path}.#{key_str}"

      if Map.has_key?(value, key_str) and not is_nil(Map.get(value, key_str)) do
        []
      else
        [
          Finding.new(
            "SK026-R07",
            file,
            line,
            field_path,
            "Missing required output field '#{field_path}'"
          )
        ]
      end
    end)
  end

  defp check_required(_, _, _, _, _), do: []

  defp check_properties(props, value, path, file, line) when is_map(props) do
    props
    |> Enum.sort_by(fn {k, _} -> k end)
    |> Enum.flat_map(fn {prop_name, prop_schema} ->
      validate_property(value, prop_name, prop_schema, path, file, line)
    end)
  end

  defp check_properties(_, _, _, _, _), do: []

  defp validate_property(value, prop_name, prop_schema, path, file, line) do
    case Map.fetch(value, prop_name) do
      {:ok, prop_val} when prop_val != nil and is_map(prop_schema) ->
        check_value(prop_schema, prop_val, "#{path}.#{prop_name}", file, line)

      _ ->
        []
    end
  end

  defp check_additional(%{"additionalProperties" => false} = schema, value, path, file, line) do
    allowed =
      schema
      |> Map.get("properties", %{})
      |> Map.keys()
      |> MapSet.new()

    value
    |> Map.keys()
    |> Enum.sort()
    |> Enum.reject(&MapSet.member?(allowed, &1))
    |> Enum.map(fn extra_key ->
      Finding.new(
        "SK026-R07",
        file,
        line,
        "#{path}.#{extra_key}",
        "Unexpected additional property '#{path}.#{extra_key}'"
      )
    end)
  end

  defp check_additional(_, _, _, _, _), do: []

  defp check_min_length(min_len, value, path, file, line) when is_integer(min_len) do
    if String.length(value) < min_len do
      [
        Finding.new(
          "SK026-R07",
          file,
          line,
          path,
          "Field '#{path}' is shorter than minLength #{min_len}"
        )
      ]
    else
      []
    end
  end

  defp check_min_length(_, _, _, _, _), do: []

  defp check_minimum(min_val, value, path, file, line)
       when is_number(min_val) and value < min_val do
    [
      Finding.new(
        "SK026-R07",
        file,
        line,
        path,
        "Field '#{path}' is less than minimum #{min_val}"
      )
    ]
  end

  defp check_minimum(_, _, _, _, _), do: []

  defp check_maximum(max_val, value, path, file, line)
       when is_number(max_val) and value > max_val do
    [
      Finding.new(
        "SK026-R07",
        file,
        line,
        path,
        "Field '#{path}' exceeds maximum #{max_val}"
      )
    ]
  end

  defp check_maximum(_, _, _, _, _), do: []

  defp check_enum(allowed, value, path, file, line) when is_list(allowed) do
    if value in allowed do
      []
    else
      [
        Finding.new(
          "SK026-R07",
          file,
          line,
          path,
          "Field '#{path}' value is not in allowed enum"
        )
      ]
    end
  end

  defp check_enum(_, _, _, _, _), do: []

  defp type_name(v) when is_map(v), do: "object"
  defp type_name(v) when is_list(v), do: "array"
  defp type_name(v) when is_binary(v), do: "string"
  defp type_name(v) when is_integer(v), do: "integer"
  defp type_name(v) when is_float(v), do: "number"
  defp type_name(v) when is_boolean(v), do: "boolean"
  defp type_name(nil), do: "null"
end
