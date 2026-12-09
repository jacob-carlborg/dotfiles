# Comments

The goal is code that needs no comments. A comment explaining *why* is a sign
of a workaround: it makes the workaround look acceptable because "it's
explained". Write the code as if comments were banned, and ask whether you
would have taken the workaround at all.

This overrides any default that allows a comment when the reason is
non-obvious. It applies to every language, including tests, shell scripts and
configuration.

## The ladder

Before writing a comment, find its alternative. Try these in order; the first
that fits wins:

1. **Undo the workaround.** The comment justifies code that isn't the
   straightforward way to do it. Write the proper fix, which removes both the
   workaround and the need to explain it.
2. **Delete it.** It says nothing the code doesn't already say, or the reader
   can infer it from the code, the tests, or the commit history.
3. **Say it in code.** A better name, an extracted method, or a type carries
   the meaning.
4. **Enforce it with a test.** The comment states an invariant or expected
   behavior. Write the test that fails if it is broken.
5. **Move it to an ADR.** The comment records a decision and why it was made,
   with alternatives that were rejected. Record it where the project keeps its
   ADRs; if it keeps none, propose one in your summary. A comment justifying a
   workaround lands here only after undoing it has been ruled out, and the ADR
   records why.

Keep a comment only when none of these fit and the reason it records lives
outside this codebase, such as a bug in a dependency or a quirk of an external
API. Then say exactly that, briefly.

Never put history in a comment: no dates, no issue or pull request backstory,
no "changed from X", "previously" or "as discussed", and no record of who asked
for what. That belongs in the commit message, the pull request and the issue.

Linter and type-checker suppressions (`rubocop:disable`, `eslint-disable`,
`@ts-ignore`, `# noqa`, `# type: ignore`) are comments too. Fix the offense
instead.

## Before presenting

Re-read every comment your change adds or rewrites, and every existing comment
on a line you change, and run it through the ladder again. List each one you
kept in your summary with its `file:line` and the reason outside the codebase.
Leave comments on lines you didn't change alone.
