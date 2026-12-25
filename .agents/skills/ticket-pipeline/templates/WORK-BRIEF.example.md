# Work brief: implement #7343 (tests only, $0)

Folder: /private/tmp/claude-501/-Users-aziz-Documents-github-com-selfhost-dev-selfhost/942dc7ef-d896-4f0b-bbcc-4aa56dbfc204/scratchpad/orch7343
Ticket: `gh issue view 7343 -R selfhost-dev/selfhost` (copy: TICKET.md here) — the requirement. BEHAVIOUR-PRESERVING prefactor. Do NOT implement #7335/#7336 (no pause, no wait_until, no node/agent loss).
File map (start here, do not re-research): FILEMAP.md in this folder. Follow its design sketch, migration order, "Plan per acceptance criterion", "Size risk", "Breaking-change risk".

## Decisions on the scout's open questions (final)
1. Customer cancel API keeps NOT enqueuing. It calls the dispatcher with a cancel outcome (trigger: customer); the table row decides effects; customer cancel = status write only, no enqueue (today's behaviour). Automatic cancel keeps its enqueue. Same API symbols/HTTP codes/payloads.
2. Expected no-ops are legal table rows, silent: terminal + any → noop (API gets false/no active run); cancelling + cancel → :already_cancelling; running+switch_started + cancel → :switch_in_progress (keep today's touch_shield!). ONLY pairs that are impossible today page ops (one OpsAlertService page via a new helper in ops_alert_service/temporary_ha_alerts.rb) and write nothing. Examples of illegal: cancelling+fail, cancelling+refuse, terminal+retry_after, terminal+fail.
3. Add an explicit sixth kind `hold(reason)` (switch_halted, post_switch_verify_failed, cleanup_exhausted) instead of folding into done. Status unchanged, same step bookkeeping as today. Outcome shape must make adding `pause`/`wait_until` a new kind + new table rows only.
4. Sole-writer scope = run `status`, cancel request fields (cancel_reason/cancel_trigger/cancelled_by via request_cancel!), terminal transitions (complete!/fail!/cancel!/cancel_with_event!), and every ResizeRunJob enqueue (perform_later / set(wait:)). Step-json bookkeeping (start/finish/fail_step!), refusal stamps, and collaborator data writes (node pids, copy_*, baselines, eligibility, planned_restart, switch_probe_totals) stay where they are and are NOT in the guard. Exception: start_step! writes status→running — route the status part through the dispatcher (done/start) or make start_step! not write status and have the dispatcher do it; pick the smaller diff, guard must cover it.
5. Run creation (autoscaling temporary_ha_resize.rb create!(status: pending) + first perform_later): allowlisted in the guard as the single creation path (create is not a transition). Guard allowlist = [dispatcher.rb, model file defining the methods, that creation file]; guard has a self-test that it detects a violation (prior art test/lib/ec2_launch_path_guard_test.rb).
6. Keep Switch::Finish order exactly: complete! before finish_step!(switch). No reorder.
7. Sweep pages: new helpers in temporary_ha_alerts.rb, one page per run per kind (resumed / gave_up), dedup with a claim like claim_copy_alert/release_copy_alert (30d cache key per run pid; release on failed post). The existing give-up temporary_ha_resize_refused(run, reason:, codes:) call stays with identical kwargs; if give-up already pages through it, do NOT add a second give-up page — just make it once per run. Page failure never blocks terminalize (existing sweep test :383). Keep the sweep's 15-minute re-enqueue cache dedup, moved behind the dispatcher, not doubled.
8. Unknown outcome kind → dispatcher refuses + pages (same illegal path). Unexpected exception anywhere in perform → ONE boundary builds the outcome (via FailurePolicy + LaunchRefusal exactly as handle_failure!/policy_failure! do today, step-aware: type_not_offered refuses only at check). No effect runs inside any rescue; boundary returns an Outcome, dispatcher applies after.

## Tests (write failing first, behaviour not internals)
- transition_table_test: every STATUSES × kind pair is defined (iterate constants, no default); illegal pair → no write + one ops page.
- dispatcher_test: one test per kind asserting status + enqueue/side effect; each fails if its handler is deleted.
- Guard test test/lib/resize_run_status_writer_guard_test.rb with violation self-test.
- #7334 regression: real CancelCleanup, exception during cleanup AND during applying a retry cannot escape perform; run ends re-enqueued, not stuck (extend resize_run_refusal_test.rb pattern :111).
- Sweep: resume pages once per run (second sweep, no second page); give-up pages once.
- Scenario test through the real job + real sweep, fakes only at edges (AWS stub_responses, clock:/sleep:/now:/runner: seams, real heartbeats): stuck cleanup retries then cancels; launch refusal → cancelling → cancelled.
- ALL existing tests listed in FILEMAP "Tests pinning behaviour" stay green WITHOUT weakening assertions. Unit tests that expected RetryLater raises may change shape to expect retry_after outcomes (same delays/attempt counts). Note every test you edit in RESULT.md with why.

## Work in small commits (migration order from FILEMAP): 1 Outcome+table, 2 retry_after (delete both RetryLater classes + rescues), 3 boundary + fail/refuse, 4 cancel (automatic + API), 5 done/complete/hold, 6 sweep, 7 guard + delete old writers + shrink job. Each commit green on affected tests.

## Hard rules
- Worktree FIRST: `git -C ~/Documents/github.com/selfhost-dev/selfhost fetch origin && git -C ~/Documents/github.com/selfhost-dev/selfhost worktree add -b refactor/7343-resize-outcome-dispatcher ~/Documents/github.com/selfhost-dev/selfhost-7343 origin/main`. Then `bundle install` in the worktree. Work ONLY there; never edit the main checkout. `pwd && git branch` before edits; absolute worktree paths for file tools.
- Test DB: `DB_NAME_TEST=selfhost_db_test_7343 bin/rails db:test:prepare` once, then prefix every `bin/rails test` with the same var and PARALLEL_WORKERS=1. Only affected tests, never the full suite.
- TDD: failing test first, then minimal code.
- NO contract change: statuses, step names/order, Continuable config, refusal codes, ScalingEvent details, webhook payload, cancel API codes/messages, existing OpsAlertService kwargs, enqueue counts asserted by tests. If something seems to need one: STOP and write `STATUS BLOCKED breaking: <why>`.
- Size: resize_run_job.rb 472 must END ≤472 (net shrink expected). instance_alerts.rb 495, keeper_membership_change.rb 459, switch.rb 422: do not grow (map Keeper Refused / Switch HALT at the boundary/caller). New files ≤500. test/lib/source_file_size_guard_test.rb green; baseline may only shrink. Pre-existing offenders update_action.rb 502, provision_read_replica_job.rb 537 — not yours.
- Zero comments in code; delete existing comments in any file you touch (keep magic comments / rubocop directives).
- No migrations expected. If one seems needed, STOP and write STATUS BLOCKED.
- Tools: rg not grep, fd not find, rip not rm. No docker, no network except git fetch / gh read, no AWS, no QA, no deploy. Never kill processes you did not start.
- Before each commit: `bin/rubocop <changed files>`, affected tests, source_file_size_guard_test, layer_dependency_guard_test. Pre-commit hook must pass (no --no-verify).
- Conventional Commits, no ticket number in title ("Refs #7343" in body). New commits only, no amend. Do NOT push, PR or merge.

## Status
Append to RESULT.md in the folder above, real time in the same command:
`echo "STATUS <phase> $(date -u +%FT%TZ) <one line>" >> RESULT.md`
Phases: worktree, step1..step7, lint. End with:
RESULT DONE: 7343 — commit shas, files changed, LOC before/after of resize_run_job.rb + sweep, test commands + counts, edited existing tests + why, what stayed unverified, confidence 0-100.
