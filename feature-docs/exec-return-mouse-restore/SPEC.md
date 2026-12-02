# Feature: exec-return-mouse-restore

## Overview

外部コマンド（Edit・ページャ・シェル実行・カスタム前面起動・MIME 設定の前面起動）から duofm に戻った後も、マウス操作が効く状態を保つ。`execFinishedMsg` と `shellCommandFinishedMsg` を受けたとき、Update が `tea.EnableMouseCellMotion` を返す。要件は `feature-docs/exec-return-mouse-restore/REQUIREMENTS.md` を参照。

## Objectives

- 外部コマンドから duofm に戻った後も、マウス操作が効く状態を保つ。
- 完了時の既存処理は変えない。
- bubbletea のバージョンは変えず、新しい依存も追加しない。

## User Stories

### US1: ビューアから戻ってマウスで操作する
duofm の利用者として、ビューアから duofm に戻った後もマウスで操作したい。外部コマンドから戻った後も、起動直後と同じようにクリック・ドラッグ・ダブルクリック・ホイールが使えるようにするため。

**Acceptance Criteria:**
- [ ] AC1: ファイルをビューア（`v`、less）で開いて終了し duofm に戻った後、マウスクリックでカーソルが移動する。
- [ ] AC3: 外部コマンドが失敗（0 以外で終了）した場合も、エラーメッセージが表示され、マウスが有効な状態に戻る。

### US2: 前面シェルから戻ってマウスで操作する
duofm の利用者として、前面シェルから duofm に戻った後もマウスで操作したい。外部コマンドから戻った後も、起動直後と同じようにクリック・ドラッグ・ダブルクリック・ホイールが使えるようにするため。

**Acceptance Criteria:**
- [ ] AC2: 前面シェル（`!`）でコマンドを実行して duofm に戻った後、マウスクリックでカーソルが移動する。
- [ ] AC3: 外部コマンドが失敗（0 以外で終了）した場合も、エラーメッセージが表示され、マウスが有効な状態に戻る。

## Technical Requirements

### Functional Requirements
- **FR1:** exec 完了時のマウス再有効化 — `execFinishedMsg` を受けたとき、起動時と同じマウスモード（セルモーション + SGR）を有効にするコマンド `tea.EnableMouseCellMotion` を返す。エラーの有無に関係なく返し、エラー時は既存のステータスクリアのコマンドと一緒に返す。
- **FR2:** シェルコマンド完了時のマウス再有効化 — `shellCommandFinishedMsg` を受けたとき、FR1 と同じマウス有効化コマンドを返す。エラーの有無に関係なく返し、エラー時は既存のステータスクリアのコマンドと一緒に返す。
- **FR3:** 既存の完了処理の維持 — 完了時の既存処理は変えない: 両ペインの再読み込み（カーソル維持）、エラーメッセージの表示と 5 秒後のクリア、シェルログへのフッタ追記、ドラッグ状態の取り消し。

### Non-Functional Requirements
- **NFR1 - 依存の維持:** bubbletea のバージョンは変えず、新しい依存も追加しない。

## Implementation Approach

### Architecture

変更するのは、Update で `execFinishedMsg` と `shellCommandFinishedMsg` を処理する handler が返す cmd だけ。画面の見た目や配置は変わらない。

### Data Flow

```
外部コマンド終了
  → execFinishedMsg / shellCommandFinishedMsg
  → Update（既存の完了処理: 再読み込み・エラー表示・シェルログ・ドラッグ取り消し）
  → 返す cmd:
       err == nil : tea.EnableMouseCellMotion
       err != nil : tea.Batch(tea.EnableMouseCellMotion, ステータスクリアの tea.Tick)
```

### Dependencies

**Internal Dependencies:**
- 既存のステータスクリアのコマンド（`tea.Tick`、5 秒後にエラーメッセージをクリア）: エラー時に `tea.EnableMouseCellMotion` と一緒に返す。

**External Dependencies:**
- bubbletea: バージョンは変えない（現行 v1.3.10）。`tea.EnableMouseCellMotion` を使う。
- tmux: E2E テストで `display-message` の `#{mouse_button_flag} #{mouse_sgr_flag}` を読む。

## Declared Change Set

This section states the create-plan derivation instead of a hand-authored
list: the feature-specific paths above are derived at create-plan from
every task's `files` entries in `workflow.yaml`
(`references/phases/create-plan-phase.md`).

Every SPEC declares, by default, the following two workflow-generated
entries in addition to the feature-specific paths above:

- `feature-docs/exec-return-mouse-restore/**`
- `test-docs/exec-return-mouse-restore/**`

`feature-docs/exec-return-mouse-restore/**` covers `REQUIREMENTS.md`, `SPEC.md`,
`IMPLEMENTATION.md`, `workflow.yaml`, `phase-state/`, `tasks/`,
`reviews/roundN.yaml`, `VERIFICATION.md`, `retrospect.yaml`, and the design
artifacts the design step produces. These are generated and owned by the
phase documents and by `references/phase-state.md`; this section cites them
and restates none of their rules.

`test-docs/exec-return-mouse-restore/**` covers
`test-docs/exec-return-mouse-restore/{T}.tests.yaml`, the per-task test record.
It is generated and owned by `implement-phase.md`; this section cites it and
restates none of its rules.

These two default entries are part of the declaration unless the SPEC
author explicitly removes them; their absence is never assumed by
silence — removal is a deliberate, explicit narrowing.

This declaration is a SUPERSET assertion: the actual change set observed
at verification time must be CONTAINED IN the declared set, not equal to
it. A feature that produces no implement tasks generates no
`test-docs/exec-return-mouse-restore/` directory at all; the declared
`test-docs/exec-return-mouse-restore/**` entry is still correct in that case — a declared
path that never materializes is not a violation.

## Test Scenarios

### Unit Tests
- [ ] TS-1: err が nil の `execFinishedMsg` を Update に渡し、返る cmd を実行した結果に `tea.EnableMouseCellMotion` のメッセージが入っている。（FR1）
- [ ] TS-2: err ありの `execFinishedMsg` を Update に渡し、返る cmd が `tea.BatchMsg` で、その中に `tea.EnableMouseCellMotion` のメッセージが入っている。ステータスクリアの `tea.Tick` は実行しない。エラーメッセージが `statusMessage` に入っている。（FR1）
- [ ] TS-3: err が nil の `shellCommandFinishedMsg` について TS-1 と同じことを確かめる。（FR2）
- [ ] TS-4: err ありの `shellCommandFinishedMsg` について TS-2 と同じことを確かめる。（FR2）

### E2E Tests
**Existing E2E tests**: `run_all_tests.sh`（`FULL_RUN_LIST`）
**Run command**: `run_all_tests.sh`（`--check-list` を含む）
- [ ] Existing E2E tests pass without regression
- [ ] TS-5: duofm を起動し、マウスフラグが `1 1` になるのを期限付きで待つ。ファイルで `v` を押して less を開き、フラグが `0 0` になるのを待つ。`q` で less を終了し、フラグが `1 1` に戻るのを待つ。その後マウスクリックでカーソルが移動する。（FR1）
- [ ] TS-6: duofm を起動し、マウスフラグが `1 1` になるのを待つ。`!` で前面シェルから入力待ちのコマンドを実行し、フラグが `0 0` になるのを待つ。コマンドを終了させ、duofm に戻ってフラグが `1 1` に戻るのを待つ。その後マウスクリックでカーソルが移動する。（FR2）
- [ ] TS-7: `run_all_tests.sh --check-list` が成功し、既存の全テストが通る。（FR1、FR2、FR3、NFR1）

マウスフラグは tmux `display-message` の `#{mouse_button_flag} #{mouse_sgr_flag}` を指す。TS-5 と TS-6 の E2E テストは `run_all_tests.sh` の `FULL_RUN_LIST` に登録する。

## Edge Cases

- 外部コマンドが 0 以外で終了した場合、または起動に失敗した場合: マウスを再有効化し、ステータスクリアのコマンドと一緒に返す。
- `openWithCustomForeground` で実行ファイルが見つからない場合と `tryCommandsBackground` の場合: 端末を手放していないまま `execFinishedMsg` が届く。再有効化してもマウスは有効なまま変わらない。
- 外部コマンドを繰り返し実行する場合: 戻るたびに再有効化される。
- ユニットテストでは、Batch で返る cmd に `tea.Tick`（ステータスクリア）が含まれる。テストはこの Tick を実行せず、`BatchMsg` の中身だけを見る。

## Security Considerations

該当なし

## Error Handling

外部コマンドまたはシェルコマンドがエラーで完了した場合、既存どおりエラーメッセージを表示して 5 秒後にクリアする。返す cmd は `tea.EnableMouseCellMotion` とステータスクリアのコマンドをまとめたものにする。

## Assumptions

- A1: bubbletea v1.3.10 の `tea.ExecProcess` は端末を手放すときにマウスモードを無効にし、復帰時には再有効化しない。これが不具合の原因である。
- A2: `tea.EnableMouseCellMotion` は、起動時の `tea.WithMouseCellMotion` と同じマウスモード（セルモーション + SGR）を有効にする。
- A3: コンテナの tmux（Debian bookworm の tmux 3.3a）で、`#{mouse_button_flag}` と `#{mouse_sgr_flag}` はペイン内アプリが設定したマウスモード（ボタンイベント追跡と SGR）を反映する。ソースから確認したもので、コンテナ内では実行して確かめていない。

## Success Criteria

- [ ] AC1: ファイルをビューア（`v`、less）で開いて終了し duofm に戻った後、マウスクリックでカーソルが移動する。
- [ ] AC2: 前面シェル（`!`）でコマンドを実行して duofm に戻った後、マウスクリックでカーソルが移動する。
- [ ] AC3: 外部コマンドが失敗（0 以外で終了）した場合も、エラーメッセージが表示され、マウスが有効な状態に戻る。
- [ ] AC4: `execFinishedMsg` と `shellCommandFinishedMsg` を Update に渡したとき（成功時とエラー時）、返る cmd（`tea.BatchMsg` の中を含む）に `tea.EnableMouseCellMotion` のメッセージが入っていることを確かめるユニットテストがある。
- [ ] AC5: tmux `display-message` の `#{mouse_button_flag} #{mouse_sgr_flag}` が、起動後 `1 1`、外部コマンド実行中 `0 0`、復帰後 `1 1` になることを期限付きで待って確かめる E2E テストが、ビューア `v` と前面シェル `!` の 2 経路にあり、`run_all_tests.sh` の `FULL_RUN_LIST` に登録されている。
- [ ] AC6: 既存のユニットテストと E2E テスト（`run_all_tests.sh --check-list` を含む）が通る。

## Open Questions

> **Note**: 未解決の要件は workflow.yaml で `status: tbd` として管理されています。
> plan フェーズの実行前に解決してください。

なし

## References

- 要件定義書: `feature-docs/exec-return-mouse-restore/REQUIREMENTS.md`
