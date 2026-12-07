---
name: fanout
description: Fan a parent issue out into parallel Claude Code sessions, one cmux workspace and git worktree per frontier ticket. Works on a Wayfinder map (`wayfinder:map`) and on any parent whose sub-issues are tickets. Use when the user gives a parent issue or map and asks to fan it out, work its tickets in parallel, or open a session per ticket.
---

# Fan a parent issue out into sessions

Take a parent issue, find its frontier tickets, and open one cmux workspace per
ticket, with a Claude Code session working that ticket in its own worktree. The
workspaces go in the parent's workspace group, created on the first fanout of
that parent. The user then drives every session from its own workspace.

The new sessions are **fully disconnected** from this one. Each gets
everything it needs from its initial prompt and from the tracker. This session
launches them, reports, and stops. Leave `ListAgents` and `SendMessage` alone:
`SendMessage` to a peer session subscribes this session to its replies, which
is the coupling this skill exists to avoid.

## Kinds of parent

The parent's **kind** decides the prompt, the name prefix, and who claims the
ticket:

| Kind | Parent | Initial prompt | Prefix | Claimed by |
|---|---|---|---|---|
| `wayfinder` | labelled `wayfinder:map` | `/mattpocock:wayfinder Work ticket <ticket-url> on map <parent-url>` | `wayfinder-` | the session, first thing |
| `tickets` | any other parent with sub-issues | `/mattpocock:implement Ticket <ticket-url>, part of <parent-url>` | `issue-` | this session, in step 5 |

Both prompts start with the slash command, so each session starts as if the
user had typed it; both skills are user-only and run no other way. A
`wayfinder` prompt names the map as well, since `/wayfinder` loads the map
first and could mistake a bare ticket URL for one.

## Steps

### 1. Find the checkout

The sessions branch from the parent repo's checkout. If this session is in that
repo (`gh repo view --json nameWithOwner` matches the parent's `owner/repo`),
use it. Otherwise ask the user where the repo is checked out. Run every `gh`
and script command below from that checkout, so `gh` uses the account mapped to
it.

### 2. List the frontier

```bash
<skill-dir>/scripts/frontier [--ready-label <label>] <parent-url>
```

It prints the parent (with its kind) and its open sub-issues, each with a
status; `--help` explains the statuses. For `tickets`, pass the repo's label
for the `ready-for-agent` role when `docs/agents/triage-labels.md` maps it to
something else.

Only `frontier` tickets get a session. The rest are listed back to the user in
step 6 with their status. Claiming makes the skill safe to re-run: a claimed
ticket is skipped next time. If there are no frontier tickets, say so with the
skipped list and stop.

### 3. Pick the names

- **Group:** `#<parent-number> <short parent name>`, e.g. `#1 AirDC++ Mac v1
  spec` for "Wayfinder: v1 spec for a Mac-native AirDC++ App". Drop a
  `Wayfinder:` prefix. Write it in English even when the parent isn't.
- **Workspace title:** `#<number> <short noun phrase>`, three to five words
  that tell the tickets apart in the sidebar, e.g. `#7 Daemon TLS trust`.
- **Session name:** the kind's prefix, the ticket number, then the same phrase
  in kebab-case, e.g. `wayfinder-7-daemon-tls-trust` or
  `issue-42-retry-failed-uploads`. It names the worktree, its branch, and the
  session.

The group and titles go into single quotes below, so leave `'` out of them.
Check `git worktree list` for clashes first.

### 4. Find or create the group

```bash
<skill-dir>/scripts/group --cwd <checkout> <parent-number> '<group>'
```

It prints `workspace_group:<g>`: the group an earlier fanout of this parent
made, else the group of the workspace running this session, else a new group
named `<group>`. `--help` gives the order. A new group gets a generated anchor
workspace, a plain shell that serves as the group header. That is how the
user's other groups look too, so leave it.

### 5. Launch one session per ticket

For each frontier ticket, in the order `frontier` printed them:

```bash
printf '%s' '<initial prompt>' | ~/.claude/bin/worktree-session --repo <checkout> \
  --title '<workspace title>' --group workspace_group:<g> --url <ticket-url> <session-name>
```

Give the Bash call a 600000 ms timeout: the script waits for the session to
boot, and worktree creation can clone a database. It prints the workspace ref
and the worktree path; `--help` covers the rest.

For a `tickets` parent, claim the ticket once its session has booted:

```bash
gh issue edit <ticket-url> --add-assignee @me
```

If the script exits non-zero, the session didn't boot: note which ticket and
the screen it printed, leave that ticket unclaimed, and move on to the next.
Retrying on a guess risks two sessions on one ticket.

### 6. Report back

Give the user the group ref and name, then a table with one row per launched
session: ticket (its title linked to its URL), workspace ref, and session name.
Then any session that failed to boot, with what its screen showed. Then the
skipped tickets with their status (blocked by which tickets, claimed by whom,
or which labels it has instead of the ready label). Then stop: the sessions
report to the user in their own workspaces.

## Related

- Re-run this skill as tickets close. The next frontier joins the same group.
- `cmux workspace-group delete workspace_group:<g> --close-workspaces` closes
  the group and every workspace in it once the sessions are done.
- `worktree done <session-name>` removes a session's worktree, its branch,
  and its database.
