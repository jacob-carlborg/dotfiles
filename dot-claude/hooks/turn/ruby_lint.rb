# frozen_string_literal: true

require "open3"

class RubyLint
  SCRIPT = File.expand_path("../ruby-lint.sh", __dir__)
  RUBY = /(?:\.rb|\.rake|\.gemspec|(?:\A|\/)(?:Rakefile|Gemfile))\z/
  CONFIGURATIONS = %w[.standard.yml .rubocop.yml].freeze

  def initialize(root)
    @root = root
  end

  def report(changes)
    files = changes.map(&:path).grep(RUBY).map { |path| File.join(root, path) }.select { |file| File.file?(file) }
    offenses = files.group_by { |file| project_of(file) }.map { |project, members| lint(project, members) }.compact
    message(offenses) if offenses.any?
  end

  private

  attr_reader :root

  def project_of(file)
    directory = File.dirname(file)
    directory = File.dirname(directory) until directory == root || configured?(directory)
    directory
  end

  def configured?(directory)
    CONFIGURATIONS.any? { |name| File.exist?(File.join(directory, name)) }
  end

  def lint(project, files)
    output, status = Open3.capture2(SCRIPT, project, *files)
    output unless status.success?
  end

  def message(offenses)
    "Lint offenses in files you changed. Fix those on lines you changed; list the rest in your summary:\n" +
      offenses.join("\n")
  end
end
