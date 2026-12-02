# Implementation Plan: exec-return-mouse-restore

## Overview

duofm re-enables its startup mouse mode whenever it handles the completion of a foreground external command or shell command, and unit and tmux-based E2E tests guard this. The feature is one task (task0001).

## Technology Stack

- **Language**: Go (component duofm); Bash for the E2E tests under test/e2e/scripts.
- **Framework**: Bubble Tea, version unchanged (v1.3.10, NFR1).
- **E2E harness**: tmux in the existing E2E container (test/e2e/Dockerfile).
- **New dependencies**: none (NFR1). No license to record; the project license (MIT) is unaffected.

## Layer Structure

- UI layer (internal/ui): the Update completion handlers own the command returned after an external command completes. No other layer changes.
- E2E tests (test/e2e/scripts): drive duofm in tmux and read the pane's mouse flags. They depend only on the built binary.

## Shared Components

None. The feature has one task; no component is built by one task and used by another.

## Conventions

- Error handling stays as it is: a failed external or shell command shows the existing failure text in the status bar and clears it after 5 seconds (FR3). The mouse-enable command is returned whether or not the command failed.
- Mouse-test helpers stay local to test/e2e/scripts/tests/mouse_tests.sh; helpers.sh is not changed.
- E2E waits on terminal state are deadline-bound polls with a sleep between reads.

## Cross-task Design Decisions

None (single-task feature).

## Risk Assessment

| Risk | Likelihood | Impact | Mitigation |
|------|-----------|--------|------------|
| SPEC.md A3 (the pane's tmux mouse flags reflect the mouse mode duofm sets) does not hold for tmux 3.3a in the E2E container | Unknown (not yet run in the container) | Medium: TS-5 and TS-6 cannot observe the regression | task0001 checks the flags right after startup first; a failure there is reported as a plan deviation, not worked around |
| Timing flakiness of the E2E flag checks | Low | Low | Bounded waits on the flag pair instead of fixed sleeps |

## Open Questions

- None.
