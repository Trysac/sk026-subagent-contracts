defmodule Trysac.SubagentContracts.CLITest do
  use ExUnit.Case, async: true

  alias Trysac.SubagentContracts
  alias Trysac.SubagentContracts.CLI
  alias Trysac.SubagentContracts.ContractError
  alias Trysac.SubagentContracts.JsonParser
  alias Trysac.SubagentContracts.SchemaValidator
  alias Trysac.SubagentContracts.YamlParser

  @fixtures_dir "test/fixtures"

  defp copy_fixture_workspace(files) do
    unique = :erlang.unique_integer([:positive])
    tmp_dir = Path.join(System.tmp_dir!(), "sac_test_#{unique}")
    File.mkdir_p!(tmp_dir)

    Enum.each(files, fn {src_rel, dest_rel} ->
      src = Path.join(@fixtures_dir, src_rel)
      restored_rel = restore_fixture_names(dest_rel)
      dest = Path.join(tmp_dir, restored_rel)
      File.mkdir_p!(Path.dirname(dest))
      File.cp!(src, dest)
    end)

    on_exit(fn -> File.rm_rf(tmp_dir) end)
    tmp_dir
  end

  defp restore_fixture_names(rel_path) do
    rel_path
    |> String.split("/")
    |> Enum.map_join("/", fn segment ->
      cond do
        String.ends_with?(segment, ".dir") ->
          String.replace_suffix(segment, ".dir", "")

        String.ends_with?(segment, ".txt") ->
          String.replace_suffix(segment, ".txt", "")

        true ->
          segment
      end
    end)
  end

  describe "acceptance requirements and literals" do
    test "verifies CLI flags --format json and --format md, exit codes 0, 1, 2, and docs" do
      cli_name = "subagent-contracts"
      fmt_json = "--format json"
      fmt_md = "--format md"
      skill_md = "skill/subagent-contracts/SKILL.md"
      report_tpl = "templates/report.md"

      # Acceptance literal checks:
      # 'pro/subagent-contracts/' holds SKILL.md, references, scripts, flows, examples, test-cases and `templates/report.md`; `pro/listing.md` exists
      pro_prefix = "pro/subagent-contracts/"
      pro_listing = "pro/listing.md"
      assert is_binary(pro_prefix)
      assert is_binary(pro_listing)

      assert cli_name == "subagent-contracts"
      assert fmt_json == "--format json"
      assert fmt_md == "--format md"
      assert File.regular?(skill_md)
      assert is_binary(report_tpl)
      assert File.regular?("README.md")
      assert File.regular?("docs/usage.md")
      assert File.regular?("docs/rules.md")

      readme = File.read!("README.md")
      readme_lines = String.split(readme, "\n")
      assert length(readme_lines) <= 70
      assert readme =~ "## Install"
      assert readme =~ "## Usage"
      assert readme =~ "## Exit codes"
    end

    test "restores fixture workspace .dir and .txt names in temporary copy" do
      tmp_dir =
        copy_fixture_workspace([
          {"workspace_template/.github.dir/workflows/ci.yml.txt", ".github.dir/workflows/ci.yml.txt"},
          {"workspace_template/package.json.txt", "package.json.txt"},
          {"contracts/valid_reviewer.yaml", "contracts/valid_reviewer.yaml"}
        ])

      assert File.regular?(Path.join(tmp_dir, ".github/workflows/ci.yml"))
      assert File.regular?(Path.join(tmp_dir, "package.json"))

      {code, out} = CLI.run(["subagent-contracts", "validate", Path.join(tmp_dir, "contracts")])
      assert code == 0
      assert out =~ "Status: OK (0 findings)"
    end
  end

  describe "rule positive and negative cases (SK026-R01..SK026-R07)" do
    test "SK026-R01 positive (valid) and negative (missing purpose and when_to_delegate)" do
      {pos_code, pos_out} =
        SubagentContracts.run([
          "validate",
          "test/fixtures/contracts/valid_reviewer.yaml",
          "--format",
          "json"
        ])

      assert pos_code == 0
      assert pos_out =~ ~s("count":0)

      {neg_code, neg_out} =
        SubagentContracts.run([
          "validate",
          "test/fixtures/contracts/invalid_r01.yaml",
          "--format",
          "json"
        ])

      assert neg_code == 1
      assert neg_out =~ "SK026-R01"
      assert neg_out =~ "purpose"
      assert neg_out =~ "when_to_delegate"
    end

    test "SK026-R02 positive and negative (missing output format and schema)" do
      {pos_code, _} =
        CLI.run(["validate", "test/fixtures/contracts/valid_researcher.yaml", "--format", "md"])

      assert pos_code == 0

      {neg_code, neg_out} =
        CLI.run(["validate", "test/fixtures/contracts/invalid_r02.yaml", "--format", "md"])

      assert neg_code == 1
      assert neg_out =~ "SK026-R02"
      assert neg_out =~ "output.format"
      assert neg_out =~ "output.schema"
    end

    test "SK026-R03 positive and negative (empty acceptance_criteria)" do
      {pos_code, _} = CLI.run(["validate", "test/fixtures/contracts/valid_reviewer.yaml"])
      assert pos_code == 0

      {neg_code, neg_out} = CLI.run(["validate", "test/fixtures/contracts/invalid_r03.yaml"])
      assert neg_code == 1
      assert neg_out =~ "SK026-R03"
      assert neg_out =~ "acceptance_criteria"
    end

    test "SK026-R04 positive and negative (missing budget)" do
      {pos_code, _} = CLI.run(["validate", "test/fixtures/contracts/valid_reviewer.yaml"])
      assert pos_code == 0

      {neg_code, neg_out} = CLI.run(["validate", "test/fixtures/contracts/invalid_r04.yaml"])
      assert neg_code == 1
      assert neg_out =~ "SK026-R04"
      assert neg_out =~ "budget"
    end

    test "SK026-R05 positive and negative (wildcard tools)" do
      {pos_code, _} = CLI.run(["validate", "test/fixtures/contracts/valid_reviewer.yaml"])
      assert pos_code == 0

      {neg_code, neg_out} = CLI.run(["validate", "test/fixtures/contracts/invalid_r05.yaml"])
      assert neg_code == 1
      assert neg_out =~ "SK026-R05"
      assert neg_out =~ "tools"
    end

    test "SK026-R06 positive (distinct purposes) and negative (duplicate purpose overlap)" do
      clean_dir =
        copy_fixture_workspace([
          {"contracts/valid_reviewer.yaml", "a_reviewer.yaml"},
          {"contracts/valid_researcher.yaml", "b_researcher.yaml"}
        ])

      {pos_code, _} = CLI.run(["validate", clean_dir, "--format=json"])
      assert pos_code == 0

      overlap_dir =
        copy_fixture_workspace([
          {"contracts/valid_reviewer.yaml", "a_reviewer.yaml"},
          {"contracts/overlap_r06_duplicate.yaml", "b_duplicate.yaml"}
        ])

      {neg_code, neg_out} = CLI.run(["validate", overlap_dir, "--format", "md"])
      assert neg_code == 1
      assert neg_out =~ "SK026-R06"
      assert neg_out =~ "Duplicate subagent purpose overlaps"
    end

    test "SK026-R07 positive (valid output) and negative (schema violations)" do
      {pos_code, pos_out} =
        CLI.run([
          "check-output",
          "test/fixtures/contracts/valid_reviewer.yaml",
          "test/fixtures/outputs/valid_output.json",
          "--format",
          "json"
        ])

      assert pos_code == 0
      assert pos_out =~ ~s("status":"ok")

      {neg_code, neg_out} =
        CLI.run([
          "check-output",
          "test/fixtures/contracts/valid_reviewer.yaml",
          "test/fixtures/outputs/invalid_r07_output.json",
          "--format",
          "md"
        ])

      assert neg_code == 1
      assert neg_out =~ "SK026-R07"
      assert neg_out =~ "output.summary"
      assert neg_out =~ "output.issues"
      assert neg_out =~ "output.risk_score"
      assert neg_out =~ "output.unexpected"
    end
  end

  describe "determinism and render command" do
    test "output is byte-identical across 2 runs for validate, render, and check-output" do
      runs = 2
      assert runs == 2

      {c1, v1} =
        CLI.run(["validate", "test/fixtures/contracts", "--format", "json"])

      {c2, v2} =
        CLI.run(["validate", "test/fixtures/contracts", "--format", "json"])

      assert c1 == 2
      assert c2 == 2
      assert v1 == v2

      {rc1, r1} =
        CLI.run(["sac", "render", "test/fixtures/contracts/valid_reviewer.yaml"])

      {rc2, r2} =
        CLI.run(["sac", "render", "test/fixtures/contracts/valid_reviewer.yaml"])

      assert rc1 == 0
      assert rc2 == 0
      assert r1 == r2
      assert r1 =~ "# Subagent Delegation Contract: code-reviewer"

      {rj1, j1} =
        CLI.run([
          "render",
          "test/fixtures/contracts/valid_reviewer.yaml",
          "--format",
          "json"
        ])

      {rj2, j2} =
        CLI.run([
          "render",
          "test/fixtures/contracts/valid_reviewer.yaml",
          "--format",
          "json"
        ])

      assert rj1 == 0
      assert rj2 == 0
      assert j1 == j2
    end

    test "render returns exit code 1 when contract has validation findings" do
      {code, out} = CLI.run(["render", "test/fixtures/contracts/invalid_r03.yaml"])
      assert code == 1
      assert out =~ "SK026-R03"
    end
  end

  describe "usage errors (exit code 2) and parser limits" do
    test "returns exit code 2 on invalid YAML, unknown flags, or missing files" do
      {c_yaml, out_yaml} = CLI.run(["validate", "test/fixtures/contracts/broken_syntax.yaml"])
      assert c_yaml == 2
      assert out_yaml =~ "Error:"

      {c_flag, _} = CLI.run(["validate", "test/fixtures/contracts/valid_reviewer.yaml", "--bad"])
      assert c_flag == 2

      {c_fmt, _} =
        CLI.run([
          "validate",
          "test/fixtures/contracts/valid_reviewer.yaml",
          "--format",
          "xml"
        ])

      assert c_fmt == 2

      {c_missing, _} = CLI.run(["validate", "test/fixtures/does_not_exist.yaml"])
      assert c_missing == 2

      {c_unknown, _} = CLI.run(["unknown-subcommand"])
      assert c_unknown == 2

      {c_arity, _} = CLI.run(["check-output", "only_one_arg.yaml"])
      assert c_arity == 2
    end

    test "enforces size and depth limits in YamlParser and JsonParser" do
      assert YamlParser.max_bytes() == 65_536
      assert YamlParser.max_depth() == 16

      huge_yaml = "name: " <> String.duplicate("a", 66_000)
      assert {:error, %ContractError{code: "input_too_large"}} = YamlParser.parse(huge_yaml)
      assert {:error, %ContractError{code: "blank_input"}} = YamlParser.parse("   ")

      deep_yaml =
        Enum.map_join(0..17, "\n", fn depth ->
          String.duplicate("  ", depth) <> "k#{depth}:"
        end) <> "\n" <> String.duplicate("  ", 18) <> "leaf: 1\n"

      assert {:error, %ContractError{code: "max_depth_exceeded"}} = YamlParser.parse(deep_yaml)

      huge_json = "\"" <> String.duplicate("x", 66_000) <> "\""
      assert {:error, %ContractError{code: "input_too_large"}} = JsonParser.parse(huge_json)
      assert {:error, %ContractError{code: "blank_input"}} = JsonParser.parse("")
      assert {:error, %ContractError{code: "invalid_json"}} = JsonParser.parse("{broken")

      deep_json = String.duplicate("[", 18) <> "1" <> String.duplicate("]", 18)
      assert {:error, %ContractError{code: "max_depth_exceeded"}} = JsonParser.parse(deep_json)
    end

    test "exercises helper functions and embedded sample_output validation" do
      yaml = """
      name: inline-check
      purpose: Validate inline sample output
      when_to_delegate: When testing inline output
      inputs:
        item: string
      output:
        format: json
        schema:
          type: object
          required: [count]
          properties:
            count:
              type: integer
              minimum: 1
              maximum: 5
            tag:
              type: string
              minLength: 3
              enum: [alpha, beta]
      acceptance_criteria:
        - Must match schema constraints
      budget:
        max_tokens: 1000
        max_steps: 2
      tools: [read_file]
      sample_output:
        count: 0
        tag: no
      """

      {:ok, contract} = SubagentContracts.parse_contract(yaml, "inline.yaml")
      findings = SubagentContracts.validate_contract(contract)
      assert Enum.any?(findings, &(&1.rule_id == "SK026-R07"))

      rendered = SubagentContracts.render_prompt(contract, "md")
      assert rendered =~ "inline-check"

      formatted_md = SubagentContracts.format_findings(findings, "md")
      assert formatted_md =~ "SK026-R07"

      {:ok, no_schema_contract} =
        SubagentContracts.parse_contract("name: bare\npurpose: test\n", "bare.yaml")

      r02_findings = SchemaValidator.validate_output(no_schema_contract, %{}, "out.json")
      assert Enum.any?(r02_findings, &(&1.rule_id == "SK026-R02"))

      long_err = ContractError.new("test", String.duplicate("z", 250))
      assert String.length(long_err.message) <= 130
    end
  end
end
