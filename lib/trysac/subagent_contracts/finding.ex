defmodule Trysac.SubagentContracts.Finding do
  @moduledoc """
  Represents a validation finding tied to a contract file, line, field, and rule ID.
  """

  @enforce_keys [:rule_id, :severity, :file, :line, :field, :message]
  defstruct [:rule_id, :severity, :file, :line, :field, :message]

  @type t :: %__MODULE__{
          rule_id: String.t(),
          severity: String.t(),
          file: String.t(),
          line: pos_integer(),
          field: String.t(),
          message: String.t()
        }

  @doc """
  Creates a new `%Finding{}` with severity `"error"`.
  """
  @spec new(String.t(), String.t(), pos_integer(), String.t(), String.t()) :: t()
  def new(rule_id, file, line, field, message)
      when is_binary(rule_id) and is_binary(file) and is_integer(line) and line >= 1 and
             is_binary(field) and is_binary(message) do
    %__MODULE__{
      rule_id: rule_id,
      severity: "error",
      file: file,
      line: line,
      field: field,
      message: message
    }
  end

  @doc """
  Sorts findings deterministically by file, line, rule_id, field, and message.
  """
  @spec sort([t()]) :: [t()]
  def sort(findings) when is_list(findings) do
    Enum.sort_by(findings, fn %__MODULE__{} = f ->
      {f.file, f.line, f.rule_id, f.field, f.message}
    end)
  end
end
