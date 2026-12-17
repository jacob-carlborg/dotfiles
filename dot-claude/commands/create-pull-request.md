---
description: Creates a pull request and monitors CI
---

First review every commit on the branch that no review has seen. Run both
reviews locally, as `/mattpocock:implement` does: `mattpocock:code-review`
(Standards + Spec) and the built-in `code-review --fix`. Pass the range of
unreviewed commits, the tickets and their parent spec to both, e.g.
`code-review --fix <range> Spec: <ticket>, parent <spec>`. Commit the fixes.

Create a pull request for the current branch, with the body written by the
`/mattpocock:pr` skill, then watch its CI checks in the background
(`gh pr checks --watch`). When a check fails, fix the cause, push, and watch
again.

Review later commits the same way before you push them to the pull request,
except those that only fix a failing check.

Stop when every check passes, or when the same check has failed twice for a
reason you can't fix on this branch. Finish by reporting which checks passed
and which failed, and why.
