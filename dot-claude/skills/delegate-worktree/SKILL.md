---
name: delegate-worktree
description: Hand a piece of work to a fresh Claude Code session running in its own git worktree, driven from a new cmux workspace. Use when the user says "delegate this", "spin up a worktree and have it do X", "open a cmux workspace and implement Y there", or otherwise asks for work to be done by another session rather than in this one.
---

# Delegate to a worktree session

Open a new cmux workspace, start a Claude Code session in a fresh git worktree
inside it, and brief that session on the work. The current session stays free:
it hands off and reports the address, it does not implement the work itself.

The two sessions are **fully disconnected** after the handoff. The brief goes
in as the new session's initial prompt; nothing is sent to it afterwards, and
nothing comes back. If a live link were wanted, a subagent would do — the whole
point of this skill is that there is none. Leave `ListAgents` and `SendMessage`
alone: `SendMessage` to a peer session subscribes this session to its replies,
which is exactly the coupling this skill exists to avoid.

## Steps

### 1. Pick a name

One name serves as the cmux workspace title, the git branch, the worktree
directory, and the session name. Derive it from the work, kebab-case, in the
style of the repo's existing branches — `beam-tracking-numbers-guard`,
`fix-receipt-advice-5954`, `issue-5607-sales-order-response-line-idempotency`.
Include the issue number when there is one. Check `cmux workspace list` and
`git worktree list` first and pick something that isn't already taken.

### 2. Write the brief

The new session starts with **zero context** — it has none of this
conversation. Everything it needs goes in the brief. A brief that says
"implement 1-3" or "fix the thing we discussed" wastes the handoff.

Include:

- **The task**, stated outright.
- **The findings so far** — the diagnosis, the reasoning, the evidence. Tell it
  to trust the conclusions but verify the code details itself, and to tell the
  user about anything it finds to be wrong.
- **File paths with line numbers** for every place it needs to look, including
  paths in sibling repos when the reasoning spans them.
- **The numbered work items**, spelled out in full. Never carry over
  "1-3" — reproduce what those items actually were.
- **Out of scope** — anything the user is handling themselves, and any repo it
  must not touch.
- **How to work** — point at the applicable `CLAUDE.md` files, and restate the
  non-negotiables for that repo (TDD, the self-review pass, which lint and spec
  commands must pass, existing specs worth extending).
- **Where to stop** — commit on the branch, then ask the user *in its own
  session* before pushing or opening a PR unless the user said otherwise. Make
  clear that it reports to the user, not to the session that wrote the brief —
  that session is gone as far as it is concerned.

### 3. Launch the session

The initial prompt is what the user would have typed into the new session by
hand. Any slash command in the user's request (e.g. `/mattpocock:implement`)
goes first, verbatim, then a space, then the brief on the same line. Claude
Code runs it as a command with the brief as its arguments, which is the only
way a user-only skill runs. Inside the brief, describe the work rather than
telling the session to invoke a skill.

From the repo, pipe the prompt into the launcher with a quoted heredoc, so `$`
and backticks in the brief stay literal:

```bash
~/.claude/bin/worktree-session --group caller [--url <issue-url>] <name> <<'END_OF_PROMPT'
/mattpocock:implement <brief>
END_OF_PROMPT
```

- `--group caller` puts the workspace in the same workspace group as this
  session's. Leave it out if the user asked for no group, or pass
  `--group workspace_group:<g>` for a different one.
- `--url` opens the work's GitHub issue in a browser tab beside the second
  terminal. Leave it out when there is no issue.
- Add `--focus` if the user asked to be taken to the new session.

Give the Bash call a 600000 ms timeout: the script waits for the session to
boot, and worktree creation can clone a database. It prints the workspace ref
and the worktree path; `--help` covers the rest. If it exits non-zero, show
the user the screen it printed rather than relaunching.

### 4. Report back

Tell the user the workspace ref, the group it went into (if any), the session
name, the worktree path, and one line on what the session was asked to do.
Then stop: the session reports to the user in its own workspace.

## Related

`worktree done [name]` removes a worktree, its branch, and its database when
the work is finished.
