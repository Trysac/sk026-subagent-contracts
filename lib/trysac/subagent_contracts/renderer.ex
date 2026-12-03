defmodule Trysac.SubagentContracts.Renderer do
  @moduledoc """
  Renders a deterministic delegation prompt from a `%Contract{}` in Markdown or JSON.
  """

  alias Trysac.SubagentContracts.Contract
  alias Trysac.SubagentContracts.JsonParser

  @doc """
  Renders a delegation prompt in `"md"` or `"json"` format.
  """
  @spec render(Contract.t(), String.t()) :: String.t()
  def render(%Contract{} = contract, "json") do
    payload = %{
      "name" => contract.name || "subagent",
      "purpose" => contract.purpose || "",
      "when_to_delegate" => contract.when_to_delegate || "",
      "inputs" => contract.inputs || %{},
      "output" => contract.output || %{},
      "acceptance_criteria" => contract.acceptance_criteria || [],
      "budget" => contract.budget || %{},
      "tools" => contract.tools || []
    }

    JsonParser.encode(payload) <> "\n"
  end

  def render(%Contract{} = contract, _) do
    name = contract.name || "subagent"
    purpose = contract.purpose || ""
    when_to_delegate = contract.when_to_delegate || ""
    inputs_section = render_inputs(contract.inputs)
    criteria_section = render_list(contract.acceptance_criteria)
    tools_section = render_list(contract.tools)
    output_schema = JsonParser.encode(get_in_map(contract.output, "schema"))
    output_format = get_in_map(contract.output, "format") || "json"
    max_tokens = get_in_map(contract.budget, "max_tokens") || 0
    max_steps = get_in_map(contract.budget, "max_steps") || 0

    [
      "# Subagent Delegation Contract: #{name}",
      "",
      "## Purpose",
      purpose,
      "",
      "## When to Delegate",
      when_to_delegate,
      "",
      "## Inputs",
      inputs_section,
      "",
      "## Allowed Tools",
      tools_section,
      "",
      "## Budget",
      "- Max context tokens: #{max_tokens}",
      "- Max steps: #{max_steps}",
      "",
      "## Output Format (#{output_format})",
      "```json",
      output_schema,
      "```",
      "",
      "## Acceptance Criteria",
      criteria_section,
      ""
    ]
    |> Enum.join("\n")
  end

  defp render_inputs(inputs) when is_map(inputs) and map_size(inputs) > 0 do
    inputs
    |> Enum.sort_by(fn {k, _} -> to_string(k) end)
    |> Enum.map_join("\n", fn {k, v} -> "- `#{k}`: #{v}" end)
  end

  defp render_inputs(inputs) when is_list(inputs) and inputs != [] do
    render_list(inputs)
  end

  defp render_inputs(_), do: "- None"

  defp render_list(items) when is_list(items) and items != [] do
    Enum.map_join(items, "\n", fn item -> "- #{item}" end)
  end

  defp render_list(_), do: "- None"

  defp get_in_map(map, key) when is_map(map), do: Map.get(map, key)
  defp get_in_map(_, _), do: nil
end
