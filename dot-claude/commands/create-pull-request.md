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

Before each later push, review the unpushed commits the same way, as one
range. A commit that only applies findings from the review just run gets the
built-in `code-review --fix` alone; one that only fixes a failing check gets
no review.

Stop when every check passes, or when the same check has failed twice for a
reason you can't fix on this branch. Finish by reporting which checks passed
and which failed, and why.
