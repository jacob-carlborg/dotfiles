# frozen_string_literal: true

require "fileutils"
require "open3"
require "tmpdir"

Change = Struct.new(:path, :removed, :added) do
  def self.none(path)
    new(path, [], [])
  end

  def without(other)
    Change.new(path, subtract(removed, other.removed), subtract(added, other.added))
  end

  def empty?
    removed.empty? && added.empty?
  end

  private

  def subtract(lines, others)
    remaining = others.each_with_object(Hash.new(0)) { |line, count| count[line] += 1 }
    lines.reject { |line| (remaining[line] -= 1) >= 0 }
  end
end

Snapshot = Struct.new(:tree, :base) do
  def self.parse(text)
    tree, base = text.split
    new(tree.to_s, base)
  end

  def to_s
    [tree, base].compact.join(" ")
  end
end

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
    Snapshot.new(tree, base)
  end

  def changes(from, to)
    arrived = arrived_from_upstream(from, to)
    own_changes(from.tree, to.tree).map do |change|
      change.without(arrived.fetch(change.path) { Change.none(change.path) })
    end.reject(&:empty?)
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

  def tree
    Dir.mktmpdir do |directory|
      index = { "GIT_INDEX_FILE" => copy_of_index(directory) }
      git("add", "--all", env: index)
      git("write-tree", env: index).chomp
    end
  end

  def base
    git("merge-base", "HEAD", UPSTREAM).chomp
  rescue GitError
    nil
  end

  def own_changes(from, to)
    own = paths_unlike_upstream(to)
    diff(from, to).select { |change| own.include?(change.path) }
  end

  def arrived_from_upstream(from, to)
    return {} unless from.base && to.base

    diff(from.base, to.base).map { |change| [change.path, change] }.to_h
  end

  def diff(from, to)
    Patch.new(git("diff-tree", "-r", "-p", "-M", "--unified=0", "--diff-filter=d", from, to)).changes
  end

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
