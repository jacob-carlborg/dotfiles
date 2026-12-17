# frozen_string_literal: true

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

  def comments(lines)
    lines.map { |line| comment(line) }.compact.grep_v(EXEMPT)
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

class CommentCheck
  MAX_SHOWN_LENGTH = 120

  def report(changes)
    found = changes.map { |change| [change.path, added_comments(change)] }
    found.reject! { |_path, comments| comments.empty? }
    message(found) if found.any?
  end

  private

  def added_comments(change)
    syntax = Syntaxes.for(change.path)
    remaining = counts(syntax.comments(change.removed))
    syntax.comments(change.added).reject { |comment| take(remaining, comment) }
  end

  def counts(comments)
    comments.each_with_object(Hash.new(0)) { |comment, count| count[comment] += 1 }
  end

  def take(counts, comment)
    return false if counts[comment].zero?

    counts[comment] -= 1
  end

  def message(found)
    <<~MESSAGE
      This turn added comments:
      #{found.map { |path, comments| listing(path, comments) }.join("\n")}

      Each one has to earn its place. Run it through the ladder in ~/.claude/rules/comments.md now: undo the workaround it justifies, delete it, say it in code, enforce it with a test, or move it to an ADR. Keep one only when the reason it records lives outside this codebase, and name that reason in your summary. Ignore any line above that is not a comment, such as a marker inside a string, and any that you did not write, such as one from a merge or a checkout.
    MESSAGE
  end

  def listing(path, comments)
    ["#{path}:", *comments.map { |comment| "  #{shorten(comment)}" }].join("\n")
  end

  def shorten(comment)
    return comment if comment.length <= MAX_SHOWN_LENGTH

    "#{comment[0, MAX_SHOWN_LENGTH - 1]}…"
  end
end
