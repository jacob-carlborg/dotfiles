#!/usr/bin/env ruby
# frozen_string_literal: true

require "json"

require_relative "turn/baseline"
require_relative "turn/comment_check"
require_relative "turn/conflict_marker_check"
require_relative "turn/ruby_lint"
require_relative "turn/work_tree"

class Turn
  def initialize(work_tree:, baseline:, checks:)
    @work_tree = work_tree
    @baseline = baseline
    @checks = checks
  end

  def start
    baseline.record(work_tree.snapshot)
    []
  end

  def finish
    from = baseline.snapshot
    to = work_tree.snapshot
    baseline.record(to)
    from ? reports(work_tree.changes(from, to)) : []
  end

  private

  attr_reader :work_tree, :baseline, :checks

  def reports(changes)
    checks.map { |check| check.report(changes) }.compact
  end
end

EVENTS = { "UserPromptSubmit" => :start, "Stop" => :finish }.freeze

payload = JSON.parse($stdin.read)

begin
  work_tree = WorkTree.containing(payload.fetch("cwd"))
rescue WorkTree::GitError
  exit
end

turn = Turn.new(
  work_tree: work_tree,
  baseline: Baseline.new(work_tree, payload.fetch("session_id")),
  checks: [CommentCheck.new, ConflictMarkerCheck.new, RubyLint.new(work_tree.root)]
)
reports = turn.public_send(EVENTS.fetch(payload.fetch("hook_event_name")))
exit if reports.empty?

warn reports.join("\n")
exit 2
