package ui

import (
	"errors"
	"reflect"
	"testing"

	tea "github.com/charmbracelet/bubbletea"
)

// task0001: after a foreground external command or shell command hands the
// terminal back, the completion handlers return Bubble Tea's cell-motion
// mouse-enable command (SPEC FR1, FR2). The failure path returns it together
// with the existing status-clear command in a batch (FR3).
//
// The status-clear command waits 5 seconds when executed, so these tests only
// execute the returned top-level command (which, for a batch, yields the
// member list without running any member) and identify the mouse-enable
// member by its function identity. No status-clear command is executed.

// execMouseCompletionCase describes one completion message kind and the
// status text the failure path is expected to show.
type execMouseCompletionCase struct {
	name       string
	successMsg tea.Msg
	failureMsg func(err error) tea.Msg
	failurePfx string
}

func execMouseCompletionCases() []execMouseCompletionCase {
	return []execMouseCompletionCase{
		{
			name:       "exec completion",
			successMsg: execFinishedMsg{},
			failureMsg: func(err error) tea.Msg { return execFinishedMsg{err: err} },
			failurePfx: "Command failed: ",
		},
		{
			name:       "shell command completion",
			successMsg: shellCommandFinishedMsg{},
			failureMsg: func(err error) tea.Msg { return shellCommandFinishedMsg{err: err} },
			failurePfx: "Shell command failed: ",
		},
	}
}

// isMouseEnableCmd reports whether cmd is Bubble Tea's own cell-motion
// mouse-enable command, placed as is (not wrapped in another command).
func isMouseEnableCmd(cmd tea.Cmd) bool {
	if cmd == nil {
		return false
	}
	return reflect.ValueOf(cmd).Pointer() == reflect.ValueOf(tea.EnableMouseCellMotion).Pointer()
}

// AC-1 (TS-1, FR1) and AC-3 (TS-3, FR2): a completion message without an
// error makes Update return a command that yields the same message as
// Bubble Tea's cell-motion mouse-enable command.
func TestHandleExecCompletion_Success_ReturnsMouseEnableCmd(t *testing.T) {
	for _, c := range execMouseCompletionCases() {
		t.Run(c.name, func(t *testing.T) {
			model := newDragRefreshTestModel(t, 5, 5)

			updated, cmd := model.Update(c.successMsg)
			if cmd == nil {
				t.Fatal("Update returned a nil command, want the mouse-enable command")
			}
			got := cmd()
			want := tea.EnableMouseCellMotion()
			if !reflect.DeepEqual(got, want) {
				t.Fatalf("command yielded %T(%v), want %T(%v) from tea.EnableMouseCellMotion", got, got, want, want)
			}

			after := updated.(Model)
			if after.statusMessage != "" || after.isStatusError {
				t.Errorf("status after success = %q (error=%v), want empty and not an error", after.statusMessage, after.isStatusError)
			}
		})
	}
}

// AC-2 (TS-2, FR1, FR3) and AC-4 (TS-4, FR2, FR3): a completion message with
// an error makes Update return a command that yields a batch of exactly two
// members, one of which is the mouse-enable command; the status message holds
// the existing failure text and the error flag is set.
func TestHandleExecCompletion_Failure_BatchesMouseEnableCmd(t *testing.T) {
	for _, c := range execMouseCompletionCases() {
		t.Run(c.name, func(t *testing.T) {
			model := newDragRefreshTestModel(t, 5, 5)
			cmdErr := errors.New("exit status 1")

			updated, cmd := model.Update(c.failureMsg(cmdErr))

			after := updated.(Model)
			wantStatus := c.failurePfx + cmdErr.Error()
			if after.statusMessage != wantStatus {
				t.Errorf("statusMessage = %q, want %q", after.statusMessage, wantStatus)
			}
			if !after.isStatusError {
				t.Error("isStatusError = false, want true")
			}

			if cmd == nil {
				t.Fatal("Update returned a nil command, want a batch holding the mouse-enable command")
			}
			batch, ok := cmd().(tea.BatchMsg)
			if !ok {
				t.Fatalf("command did not yield a tea.BatchMsg, want a batch of the mouse-enable and status-clear commands")
			}
			if len(batch) != 2 {
				t.Fatalf("batch has %d members, want exactly 2", len(batch))
			}

			mouseMembers := 0
			for _, member := range batch {
				if isMouseEnableCmd(member) {
					mouseMembers++
				}
			}
			if mouseMembers != 1 {
				t.Errorf("batch has %d mouse-enable members, want exactly 1", mouseMembers)
			}
		})
	}
}
