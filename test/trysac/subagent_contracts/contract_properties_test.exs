defmodule Trysac.SubagentContracts.ContractPropertiesTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Trysac.SubagentContracts
  alias Trysac.SubagentContracts.JsonParser

  property "valid contracts always produce zero findings and deterministic prompts" do
    check all(
            name <- StreamData.string(:alphanumeric, min_length: 3, max_length: 16),
            purpose <- StreamData.string(:alphanumeric, min_length: 8, max_length: 40),
            delegate <- StreamData.string(:alphanumeric, min_length: 8, max_length: 40),
            criterion <- StreamData.string(:alphanumeric, min_length: 6, max_length: 30),
            max_tokens <- StreamData.positive_integer(),
            max_steps <- StreamData.positive_integer(),
            tool <- StreamData.member_of(["read_file", "search_code", "list_files"])
          ) do
      yaml = """
      name: #{name}
      purpose: #{purpose}
      when_to_delegate: #{delegate}
      inputs:
        target: string
      output:
        format: json
        schema:
          type: object
          required:
            - status
          properties:
            status:
              type: string
      acceptance_criteria:
        - #{criterion}
      budget:
        max_tokens: #{max_tokens}
        max_steps: #{max_steps}
      tools:
        - #{tool}
      """

      {:ok, contract} = SubagentContracts.parse_contract(yaml, "prop.yaml")
      assert SubagentContracts.validate_contract(contract) == []

      prompt_1 = SubagentContracts.render_prompt(contract, "md")
      prompt_2 = SubagentContracts.render_prompt(contract, "md")
      assert prompt_1 == prompt_2
    end
  end

  property "JsonParser.encode/1 is deterministic regardless of map insertion order" do
    check all(
            pairs <-
              StreamData.uniq_list_of(
                StreamData.tuple({
                  StreamData.string(:alphanumeric, min_length: 1, max_length: 10),
                  StreamData.integer()
                }),
                uniq_fun: fn {k, _} -> k end,
                max_length: 10
              )
          ) do
      map_a = Map.new(pairs)
      map_b = Map.new(Enum.reverse(pairs))
      assert JsonParser.encode(map_a) == JsonParser.encode(map_b)
    end
  end
end
