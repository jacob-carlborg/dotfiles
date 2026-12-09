---
name: comment-audit
description: Find an alternative to every comment in the just-changed code — undo the workaround it justifies, delete it, say it in code, enforce it with a test, or move it to an ADR.
argument-hint: "[commit, range, or path; defaults to the current changes]"
disable-model-invocation: true
---

# Comment audit

The goal is code that needs no comments. Go through every comment in the
changes made in this session, or in the working-tree diff if this session made
none. When `$ARGUMENTS` is given, look at that instead.

Treat every comment as a fig leaf until shown otherwise. An explanatory comment
is a safety valve: it makes a workaround look acceptable because "it's
explained". For each one, ask how the code would have been written if comments
were banned, and whether the workaround would have been taken at all.

Be aggressive. The comment has to earn its place, not the alternative.

For each comment, give your opinion on which alternative fits, using the
ladder in `~/.claude/rules/comments.md` (read it if it has not loaded): the
first rung that fits wins. Where the ladder says to write the fix or the test,
describe it instead. Say why for each comment kept.

Number the findings sequentially, starting at 1, one number per comment, so I
can refer to them by number (e.g. "apply 1, 3 and 5"). Give each finding's
`file:line`, the comment, the chosen alternative, and the reasoning.

Do not edit anything. Present the opinions and let me choose what to apply.
