# frozen_string_literal: true

require "fileutils"

class Baseline
  def initialize(work_tree, session)
    @work_tree = work_tree
    @path = work_tree.git_path("claude-turns/#{session}")
  end

  def record(tree)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, tree)
  end

  def tree
    recorded = File.exist?(path) && File.read(path)
    recorded if recorded && work_tree.holds?(recorded)
  end

  private

  attr_reader :work_tree, :path
end
