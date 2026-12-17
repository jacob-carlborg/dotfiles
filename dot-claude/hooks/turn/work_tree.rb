# frozen_string_literal: true

require "fileutils"
require "open3"
require "tmpdir"

Change = Struct.new(:path, :removed, :added)

class WorkTree
  GitError = Class.new(StandardError)
  UPSTREAM = "origin/HEAD"

  attr_reader :root

  def self.containing(directory)
    new(new(directory).git("rev-parse", "--show-toplevel").chomp)
  end

  def initialize(root)
    @root = root
  end

  def snapshot
    Dir.mktmpdir do |directory|
      index = { "GIT_INDEX_FILE" => copy_of_index(directory) }
      git("add", "--all", env: index)
      git("write-tree", env: index).chomp
    end
  end

  def changes(from, to)
    patch = git("diff-tree", "-r", "-p", "-M", "--unified=0", "--diff-filter=d", from, to)
    own = paths_unlike_upstream(to)
    Patch.new(patch).changes.select { |change| own.include?(change.path) }
  end

  def holds?(tree)
    git("cat-file", "-e", tree)
    true
  rescue GitError
    false
  end

  def git_path(name)
    File.expand_path(git("rev-parse", "--git-path", name).chomp, root)
  end

  def git(*arguments, env: {})
    output, error, status = Open3.capture3(env, "git", "-c", "core.quotePath=false", *arguments, chdir: root)
    raise GitError, error unless status.success?

    output.force_encoding(Encoding::UTF_8).scrub
  end

  private

  def copy_of_index(directory)
    copy = File.join(directory, "index")
    index = git_path("index")
    FileUtils.cp(index, copy, preserve: true) if File.exist?(index)
    copy
  end

  def paths_unlike_upstream(tree)
    git("diff-tree", "-r", "-z", "--name-only", holds?(UPSTREAM) ? UPSTREAM : empty_tree, tree).split("\0")
  end

  def empty_tree
    git("hash-object", "-t", "tree", File::NULL).chomp
  end
end

class Patch
  def initialize(text)
    @files = text.split(/^diff --git .*\n/).drop(1)
  end

  def changes
    files.map { |file| change(*file.split(/^(?=@@ )/, 2)) }.compact
  end

  private

  attr_reader :files

  def change(header, hunks = nil)
    return unless hunks

    lines = hunks.lines(chomp: true)
    Change.new(header[%r{^\+\+\+ b/([^\t\n]*)}, 1], starting_with("-", lines), starting_with("+", lines))
  end

  def starting_with(sign, lines)
    lines.select { |line| line.start_with?(sign) }.map { |line| line[1..-1] }
  end
end
