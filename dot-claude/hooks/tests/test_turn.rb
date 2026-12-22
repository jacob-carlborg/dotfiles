# frozen_string_literal: true

require "fileutils"
require "json"
require "minitest/autorun"
require "open3"
require "rbconfig"
require "tmpdir"

class TurnTest < Minitest::Test
  HOOK = File.expand_path("../turn.rb", __dir__)
  SYSTEM_RUBY = "/usr/bin/ruby"
  WITHOUT_RVM = { "GEM_HOME" => nil, "GEM_PATH" => nil }.freeze
  REPORTED = 2

  def setup
    @directory = File.realpath(Dir.mktmpdir)
    @repository = File.join(@directory, "repository")
    @ruby = RbConfig.ruby
    @environment = {
      "HOME" => @directory,
      "PATH" => "#{@directory}:#{ENV.fetch("PATH")}",
      "GIT_AUTHOR_NAME" => "A", "GIT_AUTHOR_EMAIL" => "a@example.com",
      "GIT_COMMITTER_NAME" => "A", "GIT_COMMITTER_EMAIL" => "a@example.com"
    }
    install_fake_linter(@directory)
    FileUtils.mkdir(@repository)
    git("init", "--quiet")
  end

  def teardown
    FileUtils.remove_entry(@directory)
  end

  def test_reports_added_ruby_comment
    edit("a.rb", "x = 1\n", "# retry once\nx = 1\n")

    assert_reported "# retry once"
  end

  def test_reports_added_trailing_comment
    edit("a.rb", "x = 1\n", "x = 60 # seconds\n")

    assert_reported "# seconds"
  end

  def test_ignores_comment_already_there
    edit("a.rb", "# keep\nx = 1\n", "# keep\nx = 2\n")

    assert_quiet
  end

  def test_reports_second_copy_of_existing_comment
    edit("a.rb", "# same\n", "# same\n# same\n")

    assert_reported "# same"
  end

  def test_ignores_string_interpolation
    edit("a.rb", "x\n", "puts \"a \#{b}\"\n")

    assert_quiet
  end

  def test_ignores_interpolation_starting_a_heredoc_line
    edit("a.rb", "x\n", "<<~TEXT\n  \#{body}\nTEXT\n")

    assert_quiet
  end

  def test_ignores_shebang_and_magic_comment
    write("a.rb", "#!/usr/bin/env ruby\n# frozen_string_literal: true\n")

    assert_quiet
  end

  def test_reports_linter_suppression
    edit("a.rb", "x\n", "x # rubocop:disable Metrics\n")

    assert_reported "rubocop:disable"
  end

  def test_reports_python_noqa
    edit("a.py", "import os\n", "import os  # noqa\n")

    assert_reported "# noqa"
  end

  def test_reports_comment_in_new_typescript_file
    write("a.ts", "// cache it\nconst a = 1;\n")

    assert_reported "// cache it"
  end

  def test_reports_jsdoc_continuation_line
    write("a.ts", "/**\n * Adds numbers.\n */\n")

    assert_reported "* Adds numbers."
  end

  def test_ignores_url_in_string
    write("a.ts", "const u = \"https://example.com\";\n")

    assert_quiet
  end

  def test_ignores_comment_kept_when_file_rewritten
    edit("a.ts", "// kept\nconst a = 1;\n", "// kept\nconst a = 2;\n")

    assert_quiet
  end

  def test_reports_d_nesting_comment
    edit("a.d", "int a;\n", "/+ cache it +/\nint a;\n")

    assert_reported "/+ cache it +/"
  end

  def test_reports_trailing_d_nesting_comment
    edit("a.d", "int a;\n", "int a; /+ cache it +/\n")

    assert_reported "/+ cache it +/"
  end

  def test_reports_d_ddoc_continuation_line
    write("a.d", "/++\n + Adds numbers.\n +/\n")

    assert_reported "+ Adds numbers."
  end

  def test_reports_d_line_comment
    write("a.di", "// cache it\nint a;\n")

    assert_reported "// cache it"
  end

  def test_ignores_d_code
    write("a.d", "int a = b + c;\nauto d = e / f;\n")

    assert_quiet
  end

  def test_ignores_css_universal_selector
    write("a.css", "* { margin: 0; }\n")

    assert_quiet
  end

  def test_reports_css_comment
    write("a.css", "/* reset */\n")

    assert_reported "/* reset */"
  end

  def test_ignores_markdown_heading
    write("README.md", "# Title\n")

    assert_quiet
  end

  def test_reports_comment_in_gemfile
    write("Gemfile", "# pinned\ngem 'x'\n")

    assert_reported "# pinned"
  end

  def test_reports_comment_in_dotenv_file
    write(".env", "# local only\nA=1\n")

    assert_reported "# local only"
  end

  def test_reports_comment_committed_during_the_turn
    turn do
      put("a.rb", "# retry once\n")
      commit
    end

    assert_reported "a.rb:\n  # retry once"
  end

  def test_reports_comment_in_subdirectory
    turn { put("lib/with space.rb", "# retry once\n") }

    assert_reported "lib/with space.rb:"
  end

  def test_ignores_uncommitted_comment_from_before_the_turn
    put("a.rb", "# mine\n")
    turn { put("b.rb", "x = 1\n") }

    assert_quiet
  end

  def test_reports_a_comment_once
    turn { put("a.rb", "# retry once\n") }
    finish_turn

    assert_quiet
  end

  def test_ignores_moved_file
    put("a.rb", "# keep\nx = 1\ny = 2\n")
    turn { FileUtils.mv(File.join(@repository, "a.rb"), File.join(@repository, "b.rb")) }

    assert_quiet
  end

  def test_ignores_git_ignored_file
    put(".gitignore", "*.log.rb\n")
    turn { put("a.log.rb", "# noise\n") }

    assert_quiet
  end

  def test_ignores_comment_merged_from_upstream
    commit
    git("switch", "--quiet", "--create", "upstream")
    put("a.rb", "# theirs\n")
    commit
    git("update-ref", "refs/remotes/origin/HEAD", "HEAD")
    git("switch", "--quiet", "-")
    turn { git("merge", "--quiet", "upstream") }

    assert_quiet
  end

  def test_ignores_comment_rebased_from_upstream
    branch_behind_upstream_comment

    turn { git("rebase", "--quiet", "origin/HEAD") }

    assert_quiet
  end

  def test_reports_own_comment_after_rebasing_onto_upstream
    branch_behind_upstream_comment

    turn do
      git("rebase", "--quiet", "origin/HEAD")
      put("a.rb", "# mine\n#{File.read(File.join(@repository, "a.rb"))}")
    end

    assert_reported "# mine"
    refute_includes @stderr, "# theirs"
  end

  def test_lints_no_file_changed_only_by_upstream
    put(".rubocop.yml", "")
    branch_behind_upstream_comment

    turn { git("rebase", "--quiet", "origin/HEAD") }

    assert_quiet
  end

  def test_leaves_the_index_alone
    put("a.rb", "x = 1\n")
    turn { put("b.rb", "y = 1\n") }

    assert_equal "?? a.rb\n?? b.rb\n", git("status", "--porcelain")
  end

  def test_ignores_turn_without_recorded_start
    put("a.rb", "# retry once\n")
    finish_turn

    assert_quiet
  end

  def test_ignores_directory_without_repository
    Dir.mktmpdir do |directory|
      run_hook("Stop", cwd: directory)
    end

    assert_quiet
  end

  def test_reports_ruby_offenses_from_the_nearest_project
    put("app/.rubocop.yml", "")
    turn { put("app/lib/a.rb", "x = 1\n") }

    assert_reported "app/lib/a.rb:1:1: C: offense"
  end

  def test_lints_no_ruby_file_without_configuration
    turn { put("a.rb", "x = 1\n") }

    assert_quiet
  end

  def test_lints_only_files_changed_during_the_turn
    put(".rubocop.yml", "")
    put("a.rb", "x = 1\n")
    turn { put("b.ts", "const x = 1;\n") }

    assert_quiet
  end

  def test_runs_on_system_ruby
    skip "no #{SYSTEM_RUBY}" unless File.executable?(SYSTEM_RUBY)

    @ruby = SYSTEM_RUBY
    @environment.merge!(WITHOUT_RVM)
    edit("a.rb", "x\n", "# old ruby\nx\n")

    assert_reported "# old ruby"
  end

  def test_reports_leftover_conflict_marker
    edit("README.md", "a\nb\n", "a\n||||||| parent of 1234567\nb\n")

    assert_reported "README.md:\n  ||||||| parent of 1234567"
  end

  def test_reports_every_kind_of_conflict_marker
    write("a.txt", "<<<<<<< HEAD\nours\n=======\ntheirs\n>>>>>>> topic\n")

    %w[<<<<<<< ======= >>>>>>>].each { |marker| assert_reported marker }
  end

  def test_reports_conflict_marker_committed_during_the_turn
    turn do
      put("a.txt", "a\n>>>>>>> topic\n")
      commit
    end

    assert_reported ">>>>>>> topic"
  end

  def test_ignores_longer_run_of_marker_characters
    write("a.md", "Title\n========\n<<<<<<<< not a marker\n")

    assert_quiet
  end

  def test_ignores_marker_characters_followed_by_text
    write("a.md", "=======text\n>>>>>>>text\n")

    assert_quiet
  end

  private

  def branch_behind_upstream_comment
    put("a.rb", "a\nb\nc\nd\ne\n")
    commit
    git("switch", "--quiet", "--create", "feature")
    put("a.rb", "A\nb\nc\nd\ne\n")
    commit
    git("switch", "--quiet", "-")
    put("a.rb", "a\nb\nc\nd\n# theirs\ne\n")
    commit
    git("update-ref", "refs/remotes/origin/HEAD", "HEAD")
    git("switch", "--quiet", "feature")
  end

  def edit(name, old, new)
    put(name, old)
    turn { put(name, new) }
  end

  def write(name, content)
    turn { put(name, content) }
  end

  def turn
    run_hook("UserPromptSubmit")
    assert_quiet
    yield
    finish_turn
  end

  def finish_turn
    run_hook("Stop")
  end

  def run_hook(event, cwd: @repository)
    payload = JSON.generate("hook_event_name" => event, "session_id" => "a-session", "cwd" => cwd)
    @stdout, @stderr, @status = Open3.capture3(@environment, @ruby, HOOK, stdin_data: payload)
  end

  def assert_reported(text)
    assert_equal REPORTED, @status.exitstatus, @stderr
    assert_includes @stderr, text
  end

  def assert_quiet
    assert_equal 0, @status.exitstatus, @stderr
    assert_empty @stdout + @stderr
  end

  def put(name, content)
    path = File.join(@repository, name)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, content)
  end

  def commit
    git("add", "--all")
    git("commit", "--quiet", "--allow-empty", "--message", "A commit")
  end

  def git(*arguments)
    output, status = Open3.capture2e(@environment, "git", *arguments, chdir: @repository)
    assert_predicate status, :success?, output
    output
  end

  def install_fake_linter(directory)
    path = File.join(directory, "bundle")
    File.write(path, <<~'SH')
      #!/bin/sh
      for file; do case $file in *.rb) echo "$file:1:1: C: offense" ;; esac; done
      exit 1
    SH
    File.chmod(0o755, path)
  end
end
