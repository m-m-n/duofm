#!/bin/bash
# Mouse Tests for duofm
#
# Description: Tests for left-button mouse interaction: click moves the
#              cursor, drag marks a contiguous range, and double-click
#              enters a directory. Mouse input is injected as SGR-encoded
#              escape sequences sent as literal terminal input. Two more
#              tests check that the mouse mode is enabled again after a
#              foreground external command (pager) or shell command hands
#              the terminal back, by reading the pane's tmux mouse flags.
# Tests: 5

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/../helpers.sh"

# ===========================================
# Mouse sequence helpers (SGR encoding)
#
# All coordinates are 1-based column;row, matching the terminal wire
# format. These helpers are local to this test file; helpers.sh stays
# unchanged.
# ===========================================

# Build an SGR left-button press sequence.
# Usage: mouse_press_seq <col> <row>
mouse_press_seq() {
    printf '\x1b[<0;%d;%dM' "$1" "$2"
}

# Build an SGR motion-with-left-button-held sequence.
# Usage: mouse_motion_seq <col> <row>
mouse_motion_seq() {
    printf '\x1b[<32;%d;%dM' "$1" "$2"
}

# Build an SGR left-button release sequence.
# Usage: mouse_release_seq <col> <row>
mouse_release_seq() {
    printf '\x1b[<0;%d;%dm' "$1" "$2"
}

# Send one or more raw SGR mouse sequences to the session as literal input
# (tmux's literal send mode, so the escape byte is not reinterpreted as a
# key name).
# Usage: send_mouse_sequences <session_name> <sequence...>
send_mouse_sequences() {
    local session_name="${SESSION_PREFIX}_$1"
    shift

    for seq in "$@"; do
        tmux send-keys -t "$session_name" -l "$seq"
        sleep 0.1
    done

    # Wait for UI to update
    sleep 0.3
}

# Find the 1-based screen row of the line containing an entry name.
# Usage: find_entry_row <screen_text> <entry_name>
find_entry_row() {
    local screen="$1"
    local name="$2"
    echo "$screen" | grep -n -F -- "$name" | head -1 | cut -d: -f1
}

# A column safely inside the left pane (which spans columns 1-60).
LEFT_PANE_COL=10

# ===========================================
# Mouse flag helpers (tmux per-pane mouse mode flags)
#
# tmux tracks the mouse mode the application inside a pane has set. The pair
# "<mouse_button_flag> <mouse_sgr_flag>" reads "1 1" while duofm has its
# mouse mode enabled and "0 0" while the terminal is released to an external
# command. These helpers are local to this test file; helpers.sh stays
# unchanged.
# ===========================================

# Reads of the flag pair per second of deadline, and the sleep between two
# reads (1 / MOUSE_FLAGS_READS_PER_SECOND seconds).
MOUSE_FLAGS_READS_PER_SECOND=5
MOUSE_FLAGS_READ_INTERVAL=0.2

# Deadline, in seconds, of every wait on the flag pair. It allows for
# container startup and exceeds the 2-second pause the foreground shell
# execution keeps after its command ends.
MOUSE_FLAGS_DEADLINE=10

# Print the pane's flag pair as "B S".
# Usage: read_mouse_flags <session_name>
read_mouse_flags() {
    local session_name="${SESSION_PREFIX}_$1"
    tmux display-message -p -t "$session_name" \
        '#{mouse_button_flag} #{mouse_sgr_flag}' 2>/dev/null || true
}

# Wait until the pane's flag pair equals the expected pair, reading it at a
# fixed interval with a sleep between reads. Counts as one assertion through
# the shared counters of helpers.sh: a pass as soon as the pair matches, a
# failure once the deadline passes (printing the expected pair and the last
# observed pair).
# Usage: wait_for_mouse_flags <session_name> <expected "B S"> <deadline_seconds> <description>
wait_for_mouse_flags() {
    local session_name="$1"
    local expected="$2"
    local deadline="$3"
    local description="$4"
    local reads=$((deadline * MOUSE_FLAGS_READS_PER_SECOND))
    local observed=""
    local i

    TESTS_RUN=$((TESTS_RUN + 1))

    for ((i = 0; i <= reads; i++)); do
        observed=$(read_mouse_flags "$session_name")
        if [ "$observed" = "$expected" ]; then
            echo -e "${GREEN}✓${NC} $description"
            TESTS_PASSED=$((TESTS_PASSED + 1))
            return 0
        fi
        if [ "$i" -lt "$reads" ]; then
            sleep "$MOUSE_FLAGS_READ_INTERVAL"
        fi
    done

    echo -e "${RED}✗${NC} $description"
    echo -e "  ${YELLOW}Expected mouse flags:${NC} $expected"
    echo -e "  ${YELLOW}Last observed mouse flags:${NC} $observed"
    TESTS_FAILED=$((TESTS_FAILED + 1))
    return 1
}

# Click the third entry row (cursor position 3, row 7 at scroll offset 0)
# and assert the cursor moved there. Callers use it while the cursor is on
# another entry.
# Usage: click_third_entry_and_assert_cursor <session_name> <description>
click_third_entry_and_assert_cursor() {
    local session_name="$1"
    local description="$2"
    local target_row=7

    send_mouse_sequences "$session_name" \
        "$(mouse_press_seq "$LEFT_PANE_COL" "$target_row")" \
        "$(mouse_release_seq "$LEFT_PANE_COL" "$target_row")"

    assert_cursor_position "$session_name" "3" "$description"
}

# ===========================================
# Test: Mouse click moves cursor (TS-20)
# ===========================================
test_mouse_click_moves_cursor() {
    start_duofm "$CURRENT_SESSION"

    # With scroll offset 0, the third entry (cursor position 3) is always
    # on row 7: row 1 title, rows 2-4 pane headers, entry index i on row
    # 5 + i, so index 2 (the third entry, position 3) is on row 5 + 2 = 7.
    local target_row=7

    send_mouse_sequences "$CURRENT_SESSION" \
        "$(mouse_press_seq "$LEFT_PANE_COL" "$target_row")" \
        "$(mouse_release_seq "$LEFT_PANE_COL" "$target_row")"

    assert_cursor_position "$CURRENT_SESSION" "3" \
        "Mouse click on the third entry row moves cursor to position 3"

    stop_duofm "$CURRENT_SESSION"
}

# ===========================================
# Test: Mouse drag marks a contiguous range (TS-21)
# ===========================================
test_mouse_drag_marks_range() {
    start_duofm "$CURRENT_SESSION"

    local screen
    screen=$(capture_screen "$CURRENT_SESSION")

    # Row A: the first real entry (index 1, right after "..") is always on
    # row 6 at scroll offset 0 (row 5 + 1), regardless of what it is.
    local row_a=6
    # Row B: dir2, located by reading the captured screen so the sort
    # order is never assumed.
    local row_b
    row_b=$(find_entry_row "$screen" "dir2")

    if [ -z "$row_b" ]; then
        echo -e "${RED}✗${NC} Could not locate dir2 on screen for drag test"
        TESTS_RUN=$((TESTS_RUN + 1))
        TESTS_FAILED=$((TESTS_FAILED + 1))
        stop_duofm "$CURRENT_SESSION"
        return
    fi

    # Entries between row A and row B inclusive, excluding "..": row A is
    # already the first non-".." row, so the count is the number of rows
    # spanned regardless of direction.
    local row_diff=$((row_b - row_a))
    if [ "$row_diff" -lt 0 ]; then
        row_diff=$((-row_diff))
    fi
    local expected_count=$((row_diff + 1))

    send_mouse_sequences "$CURRENT_SESSION" \
        "$(mouse_press_seq "$LEFT_PANE_COL" "$row_a")"
    send_mouse_sequences "$CURRENT_SESSION" \
        "$(mouse_motion_seq "$LEFT_PANE_COL" "$row_b")"
    send_mouse_sequences "$CURRENT_SESSION" \
        "$(mouse_release_seq "$LEFT_PANE_COL" "$row_b")"

    assert_contains "$CURRENT_SESSION" "Marked ${expected_count}/" \
        "Header shows Marked ${expected_count}/ after dragging from row ${row_a} to row ${row_b}"

    stop_duofm "$CURRENT_SESSION"
}

# ===========================================
# Test: Mouse double-click enters directory (TS-22)
# ===========================================
test_mouse_double_click_enters_directory() {
    start_duofm "$CURRENT_SESSION"

    local screen
    screen=$(capture_screen "$CURRENT_SESSION")

    local row_dir2
    row_dir2=$(find_entry_row "$screen" "dir2")

    if [ -z "$row_dir2" ]; then
        echo -e "${RED}✗${NC} Could not locate dir2 on screen for double-click test"
        TESTS_RUN=$((TESTS_RUN + 1))
        TESTS_FAILED=$((TESTS_FAILED + 1))
        stop_duofm "$CURRENT_SESSION"
        return
    fi

    # Two press/release pairs on the same row, sent in a single call so
    # they land well under the 500ms double-click window.
    send_mouse_sequences "$CURRENT_SESSION" \
        "$(mouse_press_seq "$LEFT_PANE_COL" "$row_dir2")" \
        "$(mouse_release_seq "$LEFT_PANE_COL" "$row_dir2")" \
        "$(mouse_press_seq "$LEFT_PANE_COL" "$row_dir2")" \
        "$(mouse_release_seq "$LEFT_PANE_COL" "$row_dir2")"

    assert_contains "$CURRENT_SESSION" "another.txt" \
        "Double-click on dir2 enters the directory"

    stop_duofm "$CURRENT_SESSION"
}

# ===========================================
# Test: Mouse mode is enabled again after the viewer exits (TS-5)
# ===========================================
test_mouse_restored_after_viewer() {
    start_duofm "$CURRENT_SESSION"

    if ! wait_for_mouse_flags "$CURRENT_SESSION" "1 1" "$MOUSE_FLAGS_DEADLINE" \
        "Mouse flags read 1 1 after startup"; then
        stop_duofm "$CURRENT_SESSION"
        return
    fi

    # Put the cursor on a regular file by clicking its row, found by
    # reading the captured screen so the sort order is never assumed. The
    # listing stays unfiltered.
    local screen
    screen=$(capture_screen "$CURRENT_SESSION")

    local row_file
    row_file=$(find_entry_row "$screen" "file2.txt")

    if [ -z "$row_file" ]; then
        echo -e "${RED}✗${NC} Could not locate file2.txt on screen for viewer test"
        TESTS_RUN=$((TESTS_RUN + 1))
        TESTS_FAILED=$((TESTS_FAILED + 1))
        stop_duofm "$CURRENT_SESSION"
        return
    fi

    send_mouse_sequences "$CURRENT_SESSION" \
        "$(mouse_press_seq "$LEFT_PANE_COL" "$row_file")" \
        "$(mouse_release_seq "$LEFT_PANE_COL" "$row_file")"

    # Open the file in the pager: the terminal is released to it.
    send_keys "$CURRENT_SESSION" "v"

    if ! wait_for_mouse_flags "$CURRENT_SESSION" "0 0" "$MOUSE_FLAGS_DEADLINE" \
        "Mouse flags read 0 0 while the pager runs"; then
        stop_duofm "$CURRENT_SESSION"
        return
    fi

    # Quit the pager: duofm gets the terminal back.
    send_keys "$CURRENT_SESSION" "q"

    if ! wait_for_mouse_flags "$CURRENT_SESSION" "1 1" "$MOUSE_FLAGS_DEADLINE" \
        "Mouse flags read 1 1 after the pager quits"; then
        stop_duofm "$CURRENT_SESSION"
        return
    fi

    click_third_entry_and_assert_cursor "$CURRENT_SESSION" \
        "Mouse click after the pager quits moves cursor to position 3"

    stop_duofm "$CURRENT_SESSION"
}

# ===========================================
# Test: Mouse mode is enabled again after a foreground shell command (TS-6)
# ===========================================
test_mouse_restored_after_shell_command() {
    start_duofm "$CURRENT_SESSION"

    if ! wait_for_mouse_flags "$CURRENT_SESSION" "1 1" "$MOUSE_FLAGS_DEADLINE" \
        "Mouse flags read 1 1 after startup"; then
        stop_duofm "$CURRENT_SESSION"
        return
    fi

    # Run a command that waits for input (typed without spaces, as the
    # other shell tests type commands): the terminal is released to it.
    send_keys "$CURRENT_SESSION" "!"
    send_keys "$CURRENT_SESSION" "c" "a" "t"
    send_keys "$CURRENT_SESSION" "Enter"

    if ! wait_for_mouse_flags "$CURRENT_SESSION" "0 0" "$MOUSE_FLAGS_DEADLINE" \
        "Mouse flags read 0 0 while the foreground shell command runs"; then
        stop_duofm "$CURRENT_SESSION"
        return
    fi

    # End the command by ending its input. duofm gets the terminal back
    # after the 2-second pause the foreground shell execution keeps.
    send_keys "$CURRENT_SESSION" "C-d"

    if ! wait_for_mouse_flags "$CURRENT_SESSION" "1 1" "$MOUSE_FLAGS_DEADLINE" \
        "Mouse flags read 1 1 after the foreground shell command ends"; then
        stop_duofm "$CURRENT_SESSION"
        return
    fi

    click_third_entry_and_assert_cursor "$CURRENT_SESSION" \
        "Mouse click after the shell command ends moves cursor to position 3"

    stop_duofm "$CURRENT_SESSION"
}

# Execute tests when run directly
if [ "${BASH_SOURCE[0]}" = "${0}" ]; then
    echo "========================================"
    echo "duofm E2E Tests - Mouse"
    echo "========================================"

    run_test test_mouse_click_moves_cursor
    run_test test_mouse_drag_marks_range
    run_test test_mouse_double_click_enters_directory
    run_test test_mouse_restored_after_viewer
    run_test test_mouse_restored_after_shell_command

    print_summary
    exit $?
fi
