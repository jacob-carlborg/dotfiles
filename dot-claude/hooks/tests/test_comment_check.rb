# frozen_string_literal: true

require "json"
require "minitest/autorun"
require "open3"
require "rbconfig"

class CommentCheckTest < Minitest::Test
  HOOK = File.expand_path("../comment-check.rb", __dir__)
  PROJECT = "/work/project"
  SYSTEM_RUBY = "/usr/bin/ruby"
  WITHOUT_RVM = { "GEM_HOME" => nil, "GEM_PATH" => nil }.freeze
  REPORTED = 2

  def test_reports_added_ruby_comment
    assert_reported edit("a.rb", "x = 1\n", "# retry once\nx = 1\n"), "# retry once"
  end

  def test_reports_added_trailing_comment
    assert_reported edit("a.rb", "x = 1\n", "x = 60 # seconds\n"), "# seconds"
  end

  def test_ignores_comment_already_there
    assert_quiet edit("a.rb", "# keep\nx = 1\n", "# keep\nx = 2\n")
  end

  def test_reports_second_copy_of_existing_comment
    assert_reported edit("a.rb", "# same\n", "# same\n# same\n"), "# same"
  end

  def test_ignores_string_interpolation
    assert_quiet edit("a.rb", "x\n", "puts \"a \#{b}\"\n")
  end

  def test_ignores_interpolation_starting_a_heredoc_line
    assert_quiet edit("a.rb", "x\n", "<<~TEXT\n  \#{body}\nTEXT\n")
  end

  def test_ignores_shebang_and_magic_comment
    assert_quiet write("a.rb", "#!/usr/bin/env ruby\n# frozen_string_literal: true\n")
  end

  def test_reports_linter_suppression
    assert_reported edit("a.rb", "x\n", "x # rubocop:disable Metrics\n"), "rubocop:disable"
  end

  def test_reports_python_noqa
    assert_reported edit("a.py", "import os\n", "import os  # noqa\n"), "# noqa"
  end

  def test_reports_comment_in_new_typescript_file
    assert_reported write("a.ts", "// cache it\nconst a = 1;\n"), "// cache it"
  end

  def test_reports_jsdoc_continuation_line
    assert_reported write("a.ts", "/**\n * Adds numbers.\n */\n"), "* Adds numbers."
  end

  def test_ignores_url_in_string
    assert_quiet write("a.ts", "const u = \"https://example.com\";\n")
  end

  def test_ignores_comment_kept_when_file_rewritten
    assert_quiet write("a.ts", "// kept\nconst a = 2;\n", original: "// kept\nconst a = 1;\n")
  end

  def test_reports_d_nesting_comment
    assert_reported edit("a.d", "int a;\n", "/+ cache it +/\nint a;\n"), "/+ cache it +/"
  end

  def test_reports_trailing_d_nesting_comment
    assert_reported edit("a.d", "int a;\n", "int a; /+ cache it +/\n"), "/+ cache it +/"
  end

  def test_reports_d_ddoc_continuation_line
    assert_reported write("a.d", "/++\n + Adds numbers.\n +/\n"), "+ Adds numbers."
  end

  def test_reports_d_line_comment
    assert_reported write("a.di", "// cache it\nint a;\n"), "// cache it"
  end

  def test_ignores_d_code
    assert_quiet write("a.d", "int a = b + c;\nauto d = e / f;\n")
  end

  def test_ignores_css_universal_selector
    assert_quiet write("a.css", "* { margin: 0; }\n")
  end

  def test_reports_css_comment
    assert_reported write("a.css", "/* reset */\n"), "/* reset */"
  end

  def test_ignores_markdown_heading
    assert_quiet write("README.md", "# Title\n")
  end

  def test_reports_comment_in_gemfile
    assert_reported write("Gemfile", "# pinned\ngem 'x'\n"), "# pinned"
  end

  def test_reports_comment_in_dotenv_file
    assert_reported write(".env", "# local only\nA=1\n"), "# local only"
  end

  def test_ignores_file_outside_project
    assert_quiet write("a.rb", "# scratch\n", project: "/tmp/elsewhere")
  end

  def test_runs_on_system_ruby
    skip "no #{SYSTEM_RUBY}" unless File.executable?(SYSTEM_RUBY)

    assert_reported edit("a.rb", "x\n", "# old ruby\nx\n"), "# old ruby", ruby: SYSTEM_RUBY, env: WITHOUT_RVM
  end

  private

  def assert_reported(payload, comment, ruby: RbConfig.ruby, env: {})
    stderr, status = run_hook(payload, ruby, env)
    assert_equal REPORTED, status.exitstatus, stderr
    assert_includes stderr, comment
  end

  def assert_quiet(payload)
    stderr, status = run_hook(payload, RbConfig.ruby, {})
    assert_equal 0, status.exitstatus, stderr
  end

  def run_hook(payload, ruby, env)
    env = env.merge("CLAUDE_PROJECT_DIR" => PROJECT)
    _stdout, stderr, status = Open3.capture3(env, ruby, HOOK, stdin_data: JSON.generate(payload))
    [stderr, status]
  end

  def edit(name, old, new)
    { "tool_input" => { "file_path" => "#{PROJECT}/#{name}", "old_string" => old, "new_string" => new } }
  end

  def write(name, content, original: nil, project: PROJECT)
    {
      "tool_input" => { "file_path" => "#{project}/#{name}", "content" => content },
      "tool_response" => { "type" => original ? "update" : "create", "originalFile" => original }
    }
  end
end
