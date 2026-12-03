defmodule Trysac.SubagentContracts.YamlParser do
  @moduledoc """
  Deterministic, bounded parser for the YAML subset used by subagent contracts.

  Enforces a 64 KiB input size limit and a maximum nesting depth of 16, tracking
  1-based source line numbers for every field path.
  """

  alias Trysac.SubagentContracts.ContractError

  @max_bytes 65_536
  @max_depth 16

  @type parsed :: {map(), %{optional(String.t()) => pos_integer()}}

  @doc """
  Returns the maximum allowed YAML input size in bytes.
  """
  @spec max_bytes() :: pos_integer()
  def max_bytes, do: @max_bytes

  @doc """
  Returns the maximum allowed nesting depth.
  """
  @spec max_depth() :: pos_integer()
  def max_depth, do: @max_depth

  @doc """
  Parses YAML text into `{data_map, line_map}` or returns `{:error, %ContractError{}}`.
  """
  @spec parse(String.t()) :: {:ok, parsed()} | {:error, ContractError.t()}
  def parse(text) when is_binary(text) do
    with :ok <- check_size(text),
         {:ok, tokens} <- tokenize(text),
         {:ok, data, lines} <- build_root(tokens) do
      {:ok, {data, lines}}
    end
  end

  defp check_size(text) do
    cond do
      byte_size(text) > @max_bytes ->
        {:error, ContractError.new("input_too_large", "YAML input exceeds 65536 bytes")}

      String.trim(text) == "" ->
        {:error, ContractError.new("blank_input", "YAML input is blank")}

      true ->
        :ok
    end
  end

  defp tokenize(text) do
    lines =
      text
      |> String.replace("\r\n", "\n")
      |> String.split("\n")
      |> Enum.with_index(1)

    tokenize_lines(lines, [])
  end

  defp tokenize_lines([], acc), do: {:ok, Enum.reverse(acc)}

  defp tokenize_lines([{raw_line, line_no} | rest], acc) do
    trimmed = String.trim(raw_line)

    if trimmed == "" or String.starts_with?(trimmed, "#") or trimmed == "---" do
      tokenize_lines(rest, acc)
    else
      case parse_line(raw_line, line_no) do
        {:ok, token} -> tokenize_lines(rest, [token | acc])
        {:error, _} = err -> err
      end
    end
  end

  defp parse_line(raw_line, line_no) do
    if String.contains?(raw_line, "\t") do
      {:error, ContractError.new("invalid_yaml", "Tabs are not allowed on line #{line_no}")}
    else
      indent = count_indent(raw_line)
      depth = div(indent, 2) + 1

      if depth > @max_depth do
        {:error, ContractError.new("max_depth_exceeded", "YAML nesting exceeds depth #{@max_depth}")}
      else
        parse_content(String.trim(raw_line), indent, line_no)
      end
    end
  end

  defp parse_content("- " <> item_text, indent, line_no) do
    {:ok, {:list_item, indent, line_no, String.trim(item_text)}}
  end

  defp parse_content("-", indent, line_no) do
    {:ok, {:list_item, indent, line_no, ""}}
  end

  defp parse_content(content, indent, line_no) do
    case String.split(content, ":", parts: 2) do
      [raw_key, raw_val] ->
        key = String.trim(raw_key)
        val = strip_inline_comment(String.trim(raw_val))
        validate_key_token(key, val, indent, line_no)

      _ ->
        {:error, ContractError.new("invalid_yaml", "Invalid YAML syntax on line #{line_no}")}
    end
  end

  defp validate_key_token(key, val, indent, line_no) do
    if key =~ ~r/\A[A-Za-z0-9_\-]+\z/ do
      {:ok, {:kv, indent, line_no, key, val}}
    else
      {:error, ContractError.new("invalid_yaml", "Invalid key '#{key}' on line #{line_no}")}
    end
  end

  defp build_root([]) do
    {:error, ContractError.new("invalid_yaml", "YAML document contains no fields")}
  end

  defp build_root([{:kv, indent, _, _, _} | _] = tokens) do
    case parse_map(tokens, indent, [], %{}, %{}) do
      {:ok, map, lines, []} ->
        {:ok, map, lines}

      {:ok, _, _, [{_, _, line_no, _} | _]} ->
        {:error, ContractError.new("invalid_yaml", "Unexpected indentation on line #{line_no}")}

      {:ok, _, _, [{_, _, line_no, _, _} | _]} ->
        {:error, ContractError.new("invalid_yaml", "Unexpected indentation on line #{line_no}")}

      {:error, _} = err ->
        err
    end
  end

  defp build_root([{:list_item, _, line_no, _} | _]) do
    {:error, ContractError.new("invalid_yaml", "Root YAML value must be a map on line #{line_no}")}
  end

  defp parse_map([], _, _, map, lines) do
    {:ok, map, lines, []}
  end

  defp parse_map([token | _] = tokens, base_indent, path, map, lines) do
    token_indent = elem(token, 1)

    cond do
      token_indent < base_indent ->
        {:ok, map, lines, tokens}

      token_indent > base_indent ->
        line_no = elem(token, 2)
        {:error, ContractError.new("invalid_yaml", "Invalid indentation on line #{line_no}")}

      true ->
        parse_map_entry(tokens, base_indent, path, map, lines)
    end
  end

  defp parse_map_entry([{:kv, indent, line_no, key, ""} | rest], base_indent, path, map, lines) do
    next_path = [key | path]
    path_str = next_path |> Enum.reverse() |> Enum.join(".")
    lines_with_key = Map.put_new(lines, path_str, line_no)

    case parse_nested(rest, indent, next_path, lines_with_key) do
      {:ok, child_val, updated_lines, remaining} ->
        parse_map(remaining, base_indent, path, Map.put(map, key, child_val), updated_lines)

      {:error, _} = err ->
        err
    end
  end

  defp parse_map_entry([{:kv, _, line_no, key, val} | rest], base_indent, path, map, lines) do
    next_path = [key | path]
    path_str = next_path |> Enum.reverse() |> Enum.join(".")
    lines_with_key = Map.put_new(lines, path_str, line_no)

    case parse_scalar_or_inline(val, line_no) do
      {:ok, parsed_val} ->
        parse_map(rest, base_indent, path, Map.put(map, key, parsed_val), lines_with_key)

      {:error, _} = err ->
        err
    end
  end

  defp parse_map_entry([{:list_item, _, line_no, _} | _], _, _, _, _) do
    {:error, ContractError.new("invalid_yaml", "Unexpected list item on line #{line_no}")}
  end

  defp parse_nested([], _, _, lines) do
    {:ok, nil, lines, []}
  end

  defp parse_nested([next | _] = tokens, parent_indent, path, lines) do
    child_indent = elem(next, 1)

    if child_indent <= parent_indent do
      {:ok, nil, lines, tokens}
    else
      case next do
        {:list_item, _, _, _} ->
          parse_list(tokens, child_indent, lines, [])

        {:kv, _, _, _, _} ->
          parse_map(tokens, child_indent, path, %{}, lines)
      end
    end
  end

  defp parse_list([], _, lines, acc) do
    {:ok, Enum.reverse(acc), lines, []}
  end

  defp parse_list([token | rest] = tokens, base_indent, lines, acc) do
    token_indent = elem(token, 1)

    cond do
      token_indent < base_indent ->
        {:ok, Enum.reverse(acc), lines, tokens}

      token_indent > base_indent ->
        line_no = elem(token, 2)
        {:error, ContractError.new("invalid_yaml", "Invalid list indent on line #{line_no}")}

      true ->
        parse_list_token(token, rest, base_indent, lines, acc)
    end
  end

  defp parse_list_token({:list_item, _, line_no, item_text}, rest, base_indent, lines, acc) do
    case parse_scalar_or_inline(item_text, line_no) do
      {:ok, val} -> parse_list(rest, base_indent, lines, [val | acc])
      {:error, _} = err -> err
    end
  end

  defp parse_list_token({:kv, _, line_no, _, _}, _, _, _, _) do
    {:error, ContractError.new("invalid_yaml", "Expected list item on line #{line_no}")}
  end

  defp parse_scalar_or_inline("[]", _), do: {:ok, []}
  defp parse_scalar_or_inline("{}", _), do: {:ok, %{}}

  defp parse_scalar_or_inline("[" <> rest, line_no) do
    if String.ends_with?(rest, "]") do
      inner = String.slice(rest, 0, byte_size(rest) - 1)
      items = parse_inline_items(inner, line_no)
      {:ok, items}
    else
      {:error, ContractError.new("invalid_yaml", "Unclosed bracket on line #{line_no}")}
    end
  end

  defp parse_scalar_or_inline("{" <> _, line_no) do
    {:error, ContractError.new("invalid_yaml", "Unclosed brace on line #{line_no}")}
  end

  defp parse_scalar_or_inline(val, line_no) do
    if unbalanced_quotes?(val) do
      {:error, ContractError.new("invalid_yaml", "Unclosed quote on line #{line_no}")}
    else
      {:ok, coerce_scalar(val)}
    end
  end

  defp parse_inline_items(inner, line_no) do
    trimmed = String.trim(inner)

    if trimmed == "" do
      []
    else
      trimmed
      |> String.split(",")
      |> Enum.map(fn part ->
        {:ok, scalar} = parse_scalar_or_inline(String.trim(part), line_no)
        scalar
      end)
    end
  end

  defp coerce_scalar("true"), do: true
  defp coerce_scalar("false"), do: false
  defp coerce_scalar("null"), do: nil
  defp coerce_scalar("~"), do: nil

  defp coerce_scalar(val) do
    cond do
      quoted_with?(val, "\"") or quoted_with?(val, "'") ->
        String.slice(val, 1, byte_size(val) - 2)

      val =~ ~r/\A-?\d+\z/ ->
        String.to_integer(val)

      val =~ ~r/\A-?\d+\.\d+\z/ ->
        String.to_float(val)

      true ->
        val
    end
  end

  defp unbalanced_quotes?(val) do
    (String.starts_with?(val, "\"") and not quoted_with?(val, "\"")) or
      (String.starts_with?(val, "'") and not quoted_with?(val, "'"))
  end

  defp quoted_with?(val, quote_char) do
    byte_size(val) >= 2 and String.starts_with?(val, quote_char) and
      String.ends_with?(val, quote_char)
  end

  defp strip_inline_comment(val) do
    if String.starts_with?(val, "\"") or String.starts_with?(val, "'") do
      val
    else
      case String.split(val, " #", parts: 2) do
        [head | _] -> String.trim(head)
        [] -> ""
      end
    end
  end

  defp count_indent(line) do
    trimmed = String.trim_leading(line, " ")
    byte_size(line) - byte_size(trimmed)
  end
end
