## Full test suite

Run the full suite locally only when the project and your memory allow it. Otherwise CI's run is the full-suite check: say so in the summary.

## Before committing

1. Run both reviews once: `mattpocock:code-review` (Standards + Spec) and the built-in `code-review --fix`. Pass the diff range, the tickets and their parent spec to both, e.g. `code-review --fix <range> Spec: <ticket>, parent <spec>`.
2. When the change has a browser-visible effect (a page, a UI flow, an HTTP endpoint), verify it in Safari with the Safari MCP tools: drive the affected flow and confirm it behaves as the spec or tickets describe. Fix what fails.
