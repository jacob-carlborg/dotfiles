#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"

class Syntax
  NEVER = "(?!)"

  EXEMPT = Regexp.union(
    /\A#!/,
    /\A#\s*(?:frozen_string_literal|encoding|coding|typed|warn_indent|shareable_constant_value):/,
    /-\*-.*-\*-/,
    %r{\A//go:},
    %r{\A/// <reference}
  )

  def initialize(line_start:, trailing: NEVER)
    @line_start = /\A\s*(?:#{line_start})/
    @trailing = /\s(?:#{trailing})\s.*\z/
  end

  def comments(text)
    text.lines(chomp: true).map { |line| comment(line) }.compact.grep_v(EXEMPT)
  end

  private

  attr_reader :line_start, :trailing

  def comment(line)
    return line.strip if line_start.match?(line)

    line[trailing]&.strip
  end
end

module Syntaxes
  HASH = Syntax.new(line_start: '#(?!\{)', trailing: "#")
  C_LIKE = Syntax.new(line_start: %q{//|/\*|\*(?:\s|/|\z)}, trailing: %q{//|/\*})
  D = Syntax.new(line_start: %q{//|/[*+]|[*+](?:\s|/|\z)}, trailing: %q{//|/[*+]})
  STYLESHEET = Syntax.new(line_start: %q{//|/\*}, trailing: %q{//|/\*})
  CSS = Syntax.new(line_start: %q{/\*}, trailing: %q{/\*})
  DASH = Syntax.new(line_start: "--", trailing: "--")
  SEMICOLON = Syntax.new(line_start: ";", trailing: ";")
  MARKUP = Syntax.new(line_start: "<!--|<%#", trailing: "<!--|<%#")
  HAML = Syntax.new(line_start: "-#|/")
  SLIM = Syntax.new(line_start: "/")
  NONE = Syntax.new(line_start: Syntax::NEVER)

  NAMES = {
    HASH => %w[
      .rb .rake .gemspec .ru .rbs .py .sh .bash .zsh .fish .pl .yml .yaml .toml
      .tf .nix .ex .exs .cr .r .jl .ps1 .mk .cmake .coffee .env
      Gemfile Rakefile Brewfile Podfile Vagrantfile Guardfile Dockerfile Makefile
    ],
    C_LIKE => %w[
      .js .jsx .mjs .cjs .ts .tsx .mts .cts .go .rs .java .kt .kts .swift .c .h
      .cc .cpp .cxx .hpp .hh .m .mm .cs .scala .dart .php .zig .groovy .gradle
      .proto .jsonc .json5
    ],
    D => %w[.d .di],
    STYLESHEET => %w[.scss .sass .less],
    CSS => %w[.css],
    DASH => %w[.sql .lua .hs .elm],
    SEMICOLON => %w[.el .clj .cljs .cljc .edn .lisp .scm .rkt],
    MARKUP => %w[.html .htm .xhtml .xml .svg .vue .erb],
    HAML => %w[.haml],
    SLIM => %w[.slim]
  }.flat_map { |syntax, names| names.map { |name| [name, syntax] } }.to_h.freeze

  def self.for(path)
    NAMES.fetch(File.basename(path)) { NAMES.fetch(File.extname(path), NONE) }
  end
end

class Change
  def initialize(payload)
    @tool_input = payload.fetch("tool_input", {})
    @response = Hash(payload["tool_response"])
  end

  def path
    tool_input.fetch("file_path", "")
  end

  def in?(project_dir)
    File.expand_path(path).start_with?(File.expand_path(project_dir) + File::SEPARATOR)
  end

  def added_comments(syntax)
    remaining = counts(syntax.comments(before))
    syntax.comments(after).reject { |comment| take(remaining, comment) }
  end

  private

  attr_reader :tool_input, :response

  def before
    tool_input.fetch("old_string") { response["originalFile"].to_s }
  end

  def after
    tool_input.fetch("new_string") { tool_input.fetch("content", "") }
  end

  def counts(comments)
    comments.each_with_object(Hash.new(0)) { |comment, count| count[comment] += 1 }
  end

  def take(counts, comment)
    return false if counts[comment].zero?

    counts[comment] -= 1
  end
end

class Report
  MAX_SHOWN_LENGTH = 120

  def initialize(path, comments)
    @path = path
    @comments = comments
  end

  def to_s
    <<~MESSAGE
      This change to #{path} added comments:
      #{comments.map { |comment| "  #{shorten(comment)}" }.join("\n")}

      Each one has to earn its place. Run it through the ladder in ~/.claude/rules/comments.md now: undo the workaround it justifies, delete it, say it in code, enforce it with a test, or move it to an ADR. Keep one only when the reason it records lives outside this codebase, and name that reason in your summary. Ignore any line above that is not a comment, such as a marker inside a string.
    MESSAGE
  end

  private

  attr_reader :path, :comments

  def shorten(comment)
    return comment if comment.length <= MAX_SHOWN_LENGTH

    "#{comment[0, MAX_SHOWN_LENGTH - 1]}…"
  end
end

change = Change.new(JSON.parse($stdin.read))
exit unless change.in?(ENV.fetch("CLAUDE_PROJECT_DIR", Dir.pwd))

comments = change.added_comments(Syntaxes.for(change.path))
exit if comments.empty?

warn Report.new(change.path, comments)
exit 2
