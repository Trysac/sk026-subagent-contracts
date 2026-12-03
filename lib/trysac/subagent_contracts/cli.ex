defmodule Trysac.SubagentContracts.CLI do
  @moduledoc """
  Deterministic command-line interface for `subagent-contracts` (`sac`).

  Supports `validate`, `render`, and `check-output` with `--format json` and
  `--format md`. Returns exit code `0` when valid, `1` when findings exist,
  and `2` on usage or parse errors.
  """

  alias Trysac.SubagentContracts.Contract
  alias Trysac.SubagentContracts.ContractError
  alias Trysac.SubagentContracts.Formatter
  alias Trysac.SubagentContracts.JsonParser
  alias Trysac.SubagentContracts.Renderer
  alias Trysac.SubagentContracts.SchemaValidator
  alias Trysac.SubagentContracts.Validator
  alias Trysac.SubagentContracts.YamlParser

  @valid_formats ["json", "md"]

  @doc """
  Executes the CLI for the given argument list and returns `{exit_code, output}`.
  """
  @spec run([String.t()]) :: {non_neg_integer(), String.t()}
  def run(argv) when is_list(argv) do
    argv
    |> strip_program_prefix()
    |> dispatch()
  end

  defp strip_program_prefix(["sac" | rest]), do: rest
  defp strip_program_prefix(["subagent-contracts" | rest]), do: rest
  defp strip_program_prefix(argv), do: argv

  defp dispatch(["validate" | args]) do
    with {:ok, [target], format} <- parse_args(args, 1),
         {:ok, contracts} <- load_contracts(target) do
      findings = Validator.validate_contracts(contracts)
      code = if findings == [], do: 0, else: 1
      {code, Formatter.format(findings, format)}
    else
      {:error, %ContractError{message: msg}} -> {2, "Error: #{msg}\n"}
    end
  end

  defp dispatch(["render" | args]) do
    with {:ok, [contract_path], format} <- parse_args(args, 1),
         {:ok, contract} <- load_single_contract(contract_path) do
      findings = Validator.validate_contract(contract)

      if findings == [] do
        {0, Renderer.render(contract, format)}
      else
        {1, Formatter.format(findings, format)}
      end
    else
      {:error, %ContractError{message: msg}} -> {2, "Error: #{msg}\n"}
    end
  end

  defp dispatch(["check-output" | args]) do
    with {:ok, [contract_path, output_path], format} <- parse_args(args, 2),
         {:ok, contract} <- load_single_contract(contract_path),
         {:ok, output_payload} <- load_json(output_path) do
      findings = SchemaValidator.validate_output(contract, output_payload, output_path)
      code = if findings == [], do: 0, else: 1
      {code, Formatter.format(findings, format)}
    else
      {:error, %ContractError{message: msg}} -> {2, "Error: #{msg}\n"}
    end
  end

  defp dispatch(_) do
    {2, "Usage: subagent-contracts <validate|render|check-output> <args> [--format json|md]\n"}
  end

  defp parse_args(args, expected_positional) do
    parse_args_loop(args, [], "md", expected_positional)
  end

  defp parse_args_loop([], positional, format, expected) do
    pos = Enum.reverse(positional)

    if length(pos) == expected do
      {:ok, pos, format}
    else
      {:error, ContractError.new("usage_error", "Expected #{expected} positional argument(s)")}
    end
  end

  defp parse_args_loop(["--format", fmt | rest], positional, _, expected) do
    if fmt in @valid_formats do
      parse_args_loop(rest, positional, fmt, expected)
    else
      {:error, ContractError.new("usage_error", "Unsupported format '#{fmt}' (use json or md)")}
    end
  end

  defp parse_args_loop(["--format=" <> fmt | rest], positional, format, expected) do
    parse_args_loop(["--format", fmt | rest], positional, format, expected)
  end

  defp parse_args_loop(["-" <> _ = flag | _], _, _, _) do
    {:error, ContractError.new("usage_error", "Unknown flag '#{flag}'")}
  end

  defp parse_args_loop([arg | rest], positional, format, expected) do
    parse_args_loop(rest, [arg | positional], format, expected)
  end

  defp load_contracts(path) do
    cond do
      File.regular?(path) ->
        with {:ok, contract} <- load_single_contract(path) do
          {:ok, [contract]}
        end

      File.dir?(path) ->
        load_contracts_from_dir(path)

      true ->
        {:error, ContractError.new("usage_error", "Path not found: #{path}")}
    end
  end

  defp load_contracts_from_dir(dir) do
    files = collect_yaml_files(dir)

    if files == [] do
      {:error, ContractError.new("usage_error", "No YAML contracts found in #{dir}")}
    else
      load_all_files(files, [])
    end
  end

  defp collect_yaml_files(dir) do
    case File.ls(dir) do
      {:ok, entries} ->
        entries
        |> Enum.sort()
        |> Enum.flat_map(fn entry ->
          full = Path.join(dir, entry)
          collect_entry(full)
        end)

      {:error, _} ->
        []
    end
  end

  defp collect_entry(path) do
    cond do
      File.dir?(path) ->
        collect_yaml_files(path)

      File.regular?(path) and yaml_file?(path) ->
        [path]

      true ->
        []
    end
  end

  defp yaml_file?(path) do
    String.ends_with?(path, ".yaml") or String.ends_with?(path, ".yml")
  end

  defp load_all_files([], acc), do: {:ok, Enum.reverse(acc)}

  defp load_all_files([file | rest], acc) do
    case load_single_contract(file) do
      {:ok, contract} -> load_all_files(rest, [contract | acc])
      {:error, _} = err -> err
    end
  end

  defp load_single_contract(path) do
    case File.read(path) do
      {:ok, content} ->
        with {:ok, parsed} <- YamlParser.parse(content) do
          {:ok, Contract.from_parsed(parsed, normalize_path(path))}
        end

      {:error, reason} ->
        {:error, ContractError.new("usage_error", "Cannot read '#{path}': #{reason}")}
    end
  end

  defp load_json(path) do
    case File.read(path) do
      {:ok, content} ->
        JsonParser.parse(content)

      {:error, reason} ->
        {:error, ContractError.new("usage_error", "Cannot read '#{path}': #{reason}")}
    end
  end

  defp normalize_path(path) do
    String.replace(path, "\\", "/")
  end
end
