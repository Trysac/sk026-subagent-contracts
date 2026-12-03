defmodule Trysac.SubagentContracts do
  @moduledoc """
  Defines and validates verifiable subagent contracts (`SK026`).

  Provides contract parsing, static validation across rules `SK026-R01` through
  `SK026-R07`, deterministic delegation prompt rendering, output JSON schema
  verification, and the command-line interface.
  """

  alias Trysac.SubagentContracts.CLI
  alias Trysac.SubagentContracts.Contract
  alias Trysac.SubagentContracts.Finding
  alias Trysac.SubagentContracts.Formatter
  alias Trysac.SubagentContracts.JsonParser
  alias Trysac.SubagentContracts.Renderer
  alias Trysac.SubagentContracts.SchemaValidator
  alias Trysac.SubagentContracts.Validator
  alias Trysac.SubagentContracts.YamlParser

  @version Mix.Project.config()[:version]

  @doc """
  Returns the semantic version of the package.
  """
  @spec version() :: String.t()
  def version, do: @version

  @doc """
  Parses a YAML contract string into a `%Contract{}` struct.
  """
  @spec parse_contract(String.t(), String.t()) :: {:ok, Contract.t()} | {:error, Exception.t()}
  def parse_contract(yaml_text, file \\ "contract.yaml") when is_binary(yaml_text) do
    with {:ok, parsed} <- YamlParser.parse(yaml_text) do
      {:ok, Contract.from_parsed(parsed, file)}
    end
  end

  @doc """
  Validates a single `%Contract{}` struct and returns sorted findings.
  """
  @spec validate_contract(Contract.t()) :: [Finding.t()]
  def validate_contract(%Contract{} = contract) do
    Validator.validate_contract(contract)
  end

  @doc """
  Validates a list of `%Contract{}` structs including cross-contract overlap (`SK026-R06`).
  """
  @spec validate_contracts([Contract.t()]) :: [Finding.t()]
  def validate_contracts(contracts) when is_list(contracts) do
    Validator.validate_contracts(contracts)
  end

  @doc """
  Checks a JSON output payload string against a `%Contract{}` output schema (`SK026-R07`).
  """
  @spec check_output(Contract.t(), String.t(), String.t()) ::
          {:ok, [Finding.t()]} | {:error, Exception.t()}
  def check_output(%Contract{} = contract, json_text, output_file \\ "output.json")
      when is_binary(json_text) do
    with {:ok, payload} <- JsonParser.parse(json_text) do
      {:ok, SchemaValidator.validate_output(contract, payload, output_file)}
    end
  end

  @doc """
  Renders a deterministic delegation prompt from a validated `%Contract{}`.
  """
  @spec render_prompt(Contract.t(), String.t()) :: String.t()
  def render_prompt(%Contract{} = contract, format \\ "md") when is_binary(format) do
    Renderer.render(contract, format)
  end

  @doc """
  Formats a list of findings as deterministic `"json"` or `"md"`.
  """
  @spec format_findings([Finding.t()], String.t()) :: String.t()
  def format_findings(findings, format \\ "md") when is_list(findings) and is_binary(format) do
    Formatter.format(findings, format)
  end

  @doc """
  Runs the CLI with the provided argument list and returns `{exit_code, output}`.
  """
  @spec run([String.t()]) :: {non_neg_integer(), String.t()}
  def run(argv) when is_list(argv) do
    CLI.run(argv)
  end
end
