# Threat Model: exec-return-mouse-restore

## Verdict
no-trust-boundary

## Rationale
Inspected REQUIREMENTS.md, SPEC.md (FR1, FR2, FR3, NFR1) and the files of the single task (task0001): the two completion handlers in internal/ui/model_update.go, a new unit test file, and the E2E mouse tests and run list under test/e2e/scripts. Tier: full. The task's domains are `ui` only, so none of `auth`, `input-handling`, `external-io` or `data-persistence` deepens the analysis.

The change adds a fixed mouse-mode request to the command the two handlers return. The request carries no data from the external command, the user or the file system. The external commands (editor, pager, shell command, custom and MIME foreground applications) are started by the user and run as the same user; the only value they pass back is their exit error, whose handling (the status message) this feature leaves unchanged (FR3). No data or control crosses between parties of different trust because of this feature. The E2E tests read tmux pane flags inside the test container only.
