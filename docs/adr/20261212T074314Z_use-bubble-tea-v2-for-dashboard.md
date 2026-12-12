# Use Bubble Tea v2 for the dashboard

- Status: Accepted
- Created: 2026-12-12T07:43:14Z

## Context

[20260730T112612Z_use-bubbletea-for-dashboard-tui.md](20260730T112612Z_use-bubbletea-for-dashboard-tui.md) selected Bubble Tea v1 as the terminal runtime for the read-only dashboard. The dependency dashboard in [issue #143](https://github.com/tooppoo/git-kura/issues/143) lists a v2 upgrade. The new major uses a different module path and changes how models receive input and describe the terminal screen.

## Decision

- Use the MIT-licensed `charm.land/bubbletea/v2` module for `git kura dashboard`.
- Use `golang.org/x/term` for the interactive-terminal check on stdin and stdout. Keep `github.com/creack/pty` available for Unix pseudo-terminal tests.
- Keep the model, rendering, and snapshot logic in `internal/dashboard` free of terminal I/O. The Bubble Tea view requests the alternate screen, and the program runner delegates terminal setup and restoration to Bubble Tea.

## Alternatives Considered

### Keep Bubble Tea v1

The v1 patch update would preserve the existing model API and defer the major upgrade.

## Consequences

### Positive Consequences

- The dashboard can receive fixes and improvements from the v2 release line.

### Negative Consequences

- The migration changes the transitive dependency tree and requires adapting model tests to v2 input and view types.

### Neutral Consequences

- The dashboard remains read-only and keeps the existing navigation and filter controls.
