defmodule Trysac.SubagentContracts.ContractError do
  @moduledoc """
  Base error raised or returned by `Trysac.SubagentContracts` when input fails
  size limits, depth limits, syntax parsing, or CLI usage validation.
  """

  @max_snippet_length 120

  @type t :: %__MODULE__{
          code: String.t(),
          message: String.t()
        }

  defexception [:code, :message]

  @doc """
  Builds a `%ContractError{}` with a stable machine-readable code and safe message.
  """
  @spec new(String.t(), String.t()) :: t()
  def new(code, message) when is_binary(code) and is_binary(message) do
    %__MODULE__{
      code: code,
      message: truncate(message)
    }
  end

  @doc """
  Truncates untrusted text snippets so error messages never exceed 200 characters.
  """
  @spec truncate(String.t()) :: String.t()
  def truncate(text) when is_binary(text) do
    clean = String.replace(text, ~r/[\r\n\t]+/, " ")

    if String.length(clean) > @max_snippet_length do
      String.slice(clean, 0, @max_snippet_length) <> "..."
    else
      clean
    end
  end
end
