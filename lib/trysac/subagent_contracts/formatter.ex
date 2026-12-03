defmodule Trysac.SubagentContracts.Formatter do
  @moduledoc """
  Formats validation findings deterministically as Markdown (`md`) or JSON (`json`).
  """

  alias Trysac.SubagentContracts.Finding
  alias Trysac.SubagentContracts.JsonParser

  @doc """
  Formats a list of `%Finding{}` structs into `"json"` or `"md"` output.
  """
  @spec format([Finding.t()], String.t()) :: String.t()
  def format(findings, "json") when is_list(findings) do
    sorted = Finding.sort(findings)

    payload = %{
      "status" => if(sorted == [], do: "ok", else: "findings"),
      "count" => length(sorted),
      "findings" =>
        Enum.map(sorted, fn %Finding{} = f ->
          %{
            "field" => f.field,
            "file" => f.file,
            "line" => f.line,
            "message" => f.message,
            "rule_id" => f.rule_id,
            "severity" => f.severity
          }
        end)
    }

    JsonParser.encode(payload) <> "\n"
  end

  def format(findings, _) when is_list(findings) do
    sorted = Finding.sort(findings)

    if sorted == [] do
      "# Subagent Contracts Report\n\nStatus: OK (0 findings)\n"
    else
      rows =
        Enum.map_join(sorted, "\n", fn %Finding{} = f ->
          "- `#{f.file}:#{f.line}` [#{f.rule_id}] (`#{f.field}`): #{f.message}"
        end)

      "# Subagent Contracts Report\n\nStatus: FAILED (#{length(sorted)} findings)\n\n" <>
        rows <> "\n"
    end
  end
end
