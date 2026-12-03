defmodule Trysac.SubagentContracts.JsonParser do
  @moduledoc """
  Deterministic, bounded JSON parser and canonical encoder.

  Enforces a 64 KiB payload size limit and a maximum nesting depth of 16, and
  serializes maps with sorted keys for byte-identical output across runs.
  """

  alias Trysac.SubagentContracts.ContractError

  @max_bytes 65_536
  @max_depth 16

  @doc """
  Parses a JSON string with size and depth limits.
  """
  @spec parse(String.t()) :: {:ok, term()} | {:error, ContractError.t()}
  def parse(text) when is_binary(text) do
    cond do
      byte_size(text) > @max_bytes ->
        {:error, ContractError.new("input_too_large", "JSON input exceeds 65536 bytes")}

      String.trim(text) == "" ->
        {:error, ContractError.new("blank_input", "JSON input is blank")}

      true ->
        decode_bounded(text)
    end
  end

  @doc """
  Encodes an Elixir term into canonical, deterministically sorted JSON.
  """
  @spec encode(term()) :: String.t()
  def encode(term) do
    encode_value(term)
  end

  defp decode_bounded(text) do
    case :json.decode(text) do
      value ->
        if depth_of(value, 1) > @max_depth do
          {:error, ContractError.new("max_depth_exceeded", "JSON nesting exceeds depth #{@max_depth}")}
        else
          {:ok, value}
        end
    end
  rescue
    e ->
      {:error, ContractError.new("invalid_json", "Invalid JSON: #{Exception.message(e)}")}
  end

  defp depth_of(value, current)
       when current > @max_depth or (not is_map(value) and not is_list(value)) do
    current
  end

  defp depth_of(map, current) when is_map(map) do
    map
    |> Map.values()
    |> Enum.reduce(current, fn v, acc -> max(acc, depth_of(v, current + 1)) end)
  end

  defp depth_of(list, current) when is_list(list) do
    Enum.reduce(list, current, fn v, acc -> max(acc, depth_of(v, current + 1)) end)
  end

  defp encode_value(nil), do: "null"
  defp encode_value(true), do: "true"
  defp encode_value(false), do: "false"
  defp encode_value(val) when is_integer(val), do: Integer.to_string(val)
  defp encode_value(val) when is_float(val), do: Float.to_string(val)
  defp encode_value(val) when is_atom(val), do: encode_string(Atom.to_string(val))
  defp encode_value(val) when is_binary(val), do: encode_string(val)

  defp encode_value(list) when is_list(list) do
    inner = Enum.map_join(list, ",", &encode_value/1)
    "[" <> inner <> "]"
  end

  defp encode_value(map) when is_map(map) do
    inner =
      map
      |> Enum.map(fn {k, v} -> {to_string(k), v} end)
      |> Enum.sort_by(fn {k, _} -> k end)
      |> Enum.map_join(",", fn {k, v} -> encode_string(k) <> ":" <> encode_value(v) end)

    "{" <> inner <> "}"
  end

  defp encode_string(str) do
    escaped =
      str
      |> String.replace("\\", "\\\\")
      |> String.replace("\"", "\\\"")
      |> String.replace("\n", "\\n")
      |> String.replace("\r", "\\r")
      |> String.replace("\t", "\\t")

    "\"" <> escaped <> "\""
  end
end
