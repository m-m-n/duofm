# Verification Document: exec-return-mouse-restore

## Overview
**Feature**: exec-return-mouse-restore / **SPEC.md**: `feature-docs/exec-return-mouse-restore/SPEC.md` / **IMPLEMENTATION.md**: `feature-docs/exec-return-mouse-restore/IMPLEMENTATION.md`

## Build Verification
- Command: workflow.yaml `project.components.duofm.build_command`:
  `podman run --rm --userns=keep-id -v "$PWD":"$PWD" -w "$PWD" -v "$HOME/go/src/duofm/.git":"$HOME/go/src/duofm/.git":ro -v duofm-gomod:/gomod:U -v duofm-gocache:/gocache:U -e GOMODCACHE=/gomod -e GOCACHE=/gocache -e GOTOOLCHAIN=local -e DISPLAY=:0 -e GIT_CONFIG_COUNT=2 -e GIT_CONFIG_KEY_0=init.defaultBranch -e GIT_CONFIG_VALUE_0=main -e GIT_CONFIG_KEY_1=safe.directory -e GIT_CONFIG_VALUE_1="$HOME/go/src/duofm" docker.io/library/golang:1.25.5-trixie make build`
- Expected: exit code 0, no errors

## Test Verification
- Command: workflow.yaml `project.components.duofm.test_command`:
  `podman run --rm --userns=keep-id -v "$PWD":"$PWD" -w "$PWD" -v "$HOME/go/src/duofm/.git":"$HOME/go/src/duofm/.git":ro -v duofm-gomod:/gomod:U -v duofm-gocache:/gocache:U -e GOMODCACHE=/gomod -e GOCACHE=/gocache -e GOTOOLCHAIN=local -e DISPLAY=:0 -e GIT_CONFIG_COUNT=2 -e GIT_CONFIG_KEY_0=init.defaultBranch -e GIT_CONFIG_VALUE_0=main -e GIT_CONFIG_KEY_1=safe.directory -e GIT_CONFIG_VALUE_1="$HOME/go/src/duofm" docker.io/library/golang:1.25.5-trixie go test ./...`
- Runner self-test: workflow.yaml `project.components.runner-self-test.test_command`: `bash test/e2e/scripts/runner_self_test.sh`
- Coverage target: no percentage gate for this feature; each of the four changed return paths (exec / shell completion, with and without an error) is exercised by one of TS-1 to TS-4.

### Test Scenarios from SPEC.md
| ID | Scenario | Expected Result | Test Type |
|----|----------|-----------------|-----------|
| TS-1 | Exec-completion message without an error passed to Update | Executing the returned command yields the cell-motion mouse-enable message | Unit |
| TS-2 | Exec-completion message with an error passed to Update | The returned command yields a batch holding the mouse-enable command; the status-clear command is not executed; the status message holds the error text | Unit |
| TS-3 | Shell-command-completion message without an error passed to Update | Same as TS-1 | Unit |
| TS-4 | Shell-command-completion message with an error passed to Update | Same as TS-2 | Unit |
| TS-5 | Start duofm, open a file with the viewer (`v`, less), quit with `q` | Pane mouse flags read `1 1` after startup, `0 0` while less runs, `1 1` after returning (bounded waits); a click then moves the cursor | E2E |
| TS-6 | Start duofm, run a foreground shell command (`!`) that waits for input, end it | Pane mouse flags read `1 1` after startup, `0 0` while the command runs, `1 1` after returning (bounded waits); a click then moves the cursor | E2E |
| TS-7 | Run-list check and full regression run | `run_all_tests.sh --check-list` succeeds; all existing unit and E2E tests pass | E2E |

The pane mouse flags are tmux `display-message` format variables `#{mouse_button_flag} #{mouse_sgr_flag}` (SPEC.md Test Scenarios).

## Code Quality Verification
- Format: workflow.yaml `project.components.duofm.format_command` (`gofmt -w .` in the same container) leaves no change in the working tree.
- Static analysis: `go vet ./...`, run with the same container invocation as the test command in place of `go test ./...`; exit code 0.

## SPEC.md Compliance

### Success Criteria
| ID | Criterion | How to Verify |
|----|-----------|---------------|
| AC1 | After viewing a file with `v` (less) and returning, a mouse click moves the cursor | TS-5; manual M-3 |
| AC2 | After running a foreground shell command with `!` and returning, a mouse click moves the cursor | TS-6; manual M-2 |
| AC3 | When an external command fails (non-zero exit), the error message is shown and the mouse is enabled again | TS-2, TS-4; manual M-2 |
| AC4 | Unit tests check that the command returned for both completion messages, on success and on error (including inside the batch), carries the mouse-enable message | TS-1 to TS-4 exist and pass |
| AC5 | E2E tests for the viewer and foreground shell paths check the flag pair `1 1` / `0 0` / `1 1` with bounded waits and are registered in the full-run list | TS-5, TS-6; TS-7 check-list |
| AC6 | Existing unit and E2E tests pass, including `run_all_tests.sh --check-list` | TS-7 |

### Functional Requirements Coverage
| Requirement | Tasks | Verification |
|-------------|-------|--------------|
| FR1 | task0001 | TS-1, TS-2, TS-5, TS-7 |
| FR2 | task0001 | TS-3, TS-4, TS-6, TS-7 |
| FR3 | task0001 | TS-7 (existing tests unchanged and passing); TS-2 and TS-4 also check the existing failure text in the status message |
| NFR1 | task0001 | TS-7; go.mod and go.sum show no diff against the base commit |

## E2E Testing
- Build and run: workflow.yaml `project.components.duofm.e2e_test_command`: `make test-e2e-build && make test-e2e` (the container runs the runner self-test, then `run_all_tests.sh`).
- Run-list check without tmux: `bash test/e2e/scripts/run_all_tests.sh --check-list`
- [ ] TS-5: viewer return restores the mouse flags and a click moves the cursor
- [ ] TS-6: foreground shell return restores the mouse flags and a click moves the cursor
- [ ] TS-7: `--check-list` succeeds and the full run reports no failure (existing tests pass without regression)

## Manual Testing (E2E Not Possible)
- [ ] M-1: In a real terminal emulator with `$EDITOR` set to nvim: start duofm, confirm a click moves the cursor, open a file with Edit, quit nvim; a click then moves the cursor. After that return, drag marks a range, double-click enters a directory and the wheel works as right after startup.
- [ ] M-2: In a real terminal emulator, run a foreground shell command with `!` that exits non-zero: the failure message appears and clears after about 5 seconds, and a click moves the cursor after returning.
- [ ] M-3: In a real terminal emulator, view a file with `v`, quit the pager; a click then moves the cursor.

## Performance / Security Verification (if applicable)
- Not applicable: THREAT-MODEL.md verdict is `no-trust-boundary` (no TM-n), and SPEC.md lists no performance requirement.

## Verification Summary
| Category | Items | Automated | E2E | Manual |
|----------|-------|-----------|-----|--------|
| Build | 1 | 1 | 0 | 0 |
| Unit tests (TS-1 to TS-4) | 4 | 4 | 0 | 0 |
| E2E tests (TS-5 to TS-7) | 3 | 0 | 3 | 0 |
| Code quality (format, vet) | 2 | 2 | 0 | 0 |
| Manual (M-1 to M-3) | 3 | 0 | 0 | 3 |
| Performance / Security | 0 | 0 | 0 | 0 |
| **Total** | 13 | 7 | 3 | 3 |
