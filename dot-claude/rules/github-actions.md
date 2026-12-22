---
paths:
  - "**/.github/workflows/**"
  - "**/.github/actions/**"
  - "**/action.yml"
  - "**/action.yaml"
  - "**/.github/dependabot.yml"
---

# GitHub Actions

Every workflow you add or change meets this target. Workflows you don't touch
stay as they are.

- **Name:** the main CI workflow is `ci.yml`, with one job per check.
- **Runner:** `runs-on: ubuntu-latest`. A small job, such as verifying the
  lockfile, runs on `ubuntu-slim`. That is a container without Docker, so a
  container action (`runs.using: docker` in its `action.yml`) fails there: run
  the tool directly (`pipx run <tool>==<version>`, `npx <tool>@<version>`), or
  use a JavaScript or composite action.
- **Versions:** each action at its newest release, written as the full tag
  (`actions/checkout@v7.0.1`). Look the release up with
  `gh release list -R <owner>/<repo> -L 1`, because versions you remember are
  out of date. Pin the version of every tool a step installs.
- **Downloads:** `curl --fail --retry 3`.
- **Checkout:** `persist-credentials: false`, unless a later step pushes.
- **Permissions:** a top-level `permissions:` block with the least the jobs
  need, usually `contents: read`.
- **Timeout:** `timeout-minutes` on every job.

When you set up CI for a repository, also add:

- **Lockfile:** `.github/workflows/actions.lock`, generated with the
  `gh-actions-lock` skill, and a `verify-lockfile.yml` workflow that runs
  `github/gh-actions-lock@verify/<version>` on pull requests and on pushes to
  the default branch.
- **Updates:** `.github/dependabot.yml` with the `github-actions` ecosystem,
  a weekly schedule and `cooldown: { default-days: 3 }`. Dependabot
  regenerates the `actions.lock` entries with each bump.
