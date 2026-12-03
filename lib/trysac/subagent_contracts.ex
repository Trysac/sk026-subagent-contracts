defmodule Trysac.SubagentContracts do
  @moduledoc """
  Define and validate subagent contracts: inputs, outputs, when to delegate, acceptance criteria and context budget

  The entry point of the library: its public modules live under `Trysac.SubagentContracts`.
  """

  @doc """
  The library's version, read from the application specification (the release manager sets it in `mix.exs`).
  """
  @spec version() :: String.t()
  def version do
    :trysac_subagent_contracts |> Application.spec(:vsn) |> to_string()
  end
end
