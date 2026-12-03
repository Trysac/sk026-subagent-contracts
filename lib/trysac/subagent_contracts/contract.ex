defmodule Trysac.SubagentContracts.Contract do
  @moduledoc """
  Structured representation of a subagent contract and its source line map.
  """

  defstruct [
    :file,
    :name,
    :purpose,
    :when_to_delegate,
    :inputs,
    :output,
    :acceptance_criteria,
    :budget,
    :tools,
    :sample_output,
    :lines,
    :raw
  ]

  @type t :: %__MODULE__{
          file: String.t(),
          name: term(),
          purpose: term(),
          when_to_delegate: term(),
          inputs: term(),
          output: term(),
          acceptance_criteria: term(),
          budget: term(),
          tools: term(),
          sample_output: term(),
          lines: %{optional(String.t()) => pos_integer()},
          raw: map()
        }

  @doc """
  Constructs a `%Contract{}` from a parsed `{data_map, line_map}` tuple.
  """
  @spec from_parsed({map(), %{optional(String.t()) => pos_integer()}}, String.t()) :: t()
  def from_parsed({data, lines}, file) when is_map(data) and is_map(lines) and is_binary(file) do
    %__MODULE__{
      file: file,
      name: Map.get(data, "name"),
      purpose: Map.get(data, "purpose"),
      when_to_delegate: Map.get(data, "when_to_delegate"),
      inputs: Map.get(data, "inputs"),
      output: Map.get(data, "output"),
      acceptance_criteria: Map.get(data, "acceptance_criteria"),
      budget: Map.get(data, "budget"),
      tools: Map.get(data, "tools"),
      sample_output: Map.get(data, "sample_output"),
      lines: lines,
      raw: data
    }
  end

  @doc """
  Looks up the 1-based line number for a field path, defaulting to line 1.
  """
  @spec line_for(t(), String.t()) :: pos_integer()
  def line_for(%__MODULE__{lines: lines}, field_path) when is_binary(field_path) do
    case Map.get(lines, field_path) do
      line when is_integer(line) and line >= 1 -> line
      _ -> parent_line(lines, field_path)
    end
  end

  defp parent_line(lines, field_path) do
    case String.split(field_path, ".") do
      [root | _] -> Map.get(lines, root, 1)
      _ -> 1
    end
  end
end
