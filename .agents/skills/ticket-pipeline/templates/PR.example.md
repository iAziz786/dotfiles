## Summary

Behaviour-preserving prefactor of the temporary-HA resize flow: one outcome dispatcher is now the only writer of resize-run status, cancel requests, terminal transitions and `ResizeRunJob` enqueues. It prepares #7335 / #7336, which add new outcome kinds and table rows only.

```
job step ─┐
sweep ────┼─▶ Outcome ─▶ Dispatcher (sole writer) ─▶ TransitionTable ─▶ state change + effects
cancel API┘                    │                      (illegal → no write + ops page)
              unexpected exception ─▶ outcome at ONE job boundary (no effect inside a rescue)
```

- **Outcome values** (`Clickhouse::TemporaryHaResize::Outcome`): `done`, `retry_after`, `fail`, `refuse`, `cancel`, `hold`. `CopyBackup` / `CancelCleanup` return `retry_after` instead of raising; both `RetryLater` classes and the job's rescue ladder are gone.
- **TransitionTable**: explicit status × kind map, no default; `done` resolves by step (`cancel_cleanup` completed → cancelled, `switch` completed → completed). Routine no-ops (finished run, second cancel, post-switch cancel) are silent rows; impossible pairs write nothing and page ops (`temporary_ha_resize_transition_refused`).
- **Single exception boundary** in the job: FailurePolicy + LaunchRefusal mapping unchanged (step-aware); an exception while applying an outcome is reported, never escapes `perform`, and the sweep recovers the run (#7334 class of bug).
- **Cancel race kept**: a step failing after a cancel was requested keeps the run `cancelling` and enqueues cleanup silently (old `cancel_flow_for_race!`).
- **Sweep** decides, dispatcher applies. New once-per-run ops page when the sweep resumes a run; give-up still pages through `temporary_ha_resize_refused` with identical kwargs, now once per run. 15-minute re-enqueue dedup kept.
- **Guard test** `test/lib/resize_run_status_writer_guard_test.rb`: scans `app/**` for resize-run status / cancel / terminal / enqueue writes outside the dispatcher (run creation allowlisted), with an end-to-end violating-fixture self-test.
- FailurePolicy: dead `copy_retry` / `cleanup_retry` rows and `:reschedule` action removed (retries no longer consult it).
- Customer cancel API still does not enqueue; same codes, messages and payloads.
- Sizes: `resize_run_job.rb` 472 → 412, `resize_run_sweep_job.rb` 276 → 170; new `dispatcher.rb` 262, `outcome.rb` 120, `transition_table.rb` 56.

## Breaking changes
None. Statuses, step names/order, Continuable config, refusal codes, ScalingEvent details, webhook payload, cancel API codes/messages/payloads and existing OpsAlertService kwargs unchanged. New internal ops pages only (sweep resumed, illegal transition).

## Verification
- TDD; 440 runs, 2498 assertions, 0 failures on the 27 affected files (`PARALLEL_WORKERS=1`). Existing tests unweakened; only `RetryLater` raise expectations became `retry_after` outcome expectations with the same delays/attempts.
- Two independent reviews: Review 1 SHIP with 5 minors, all fixed plus one race regression (F6) found in review → Review 2 ALL FIXED.
- Level A local e2e (real job + sweep + dispatcher, dev DB, fake EC2 over `AWS_ENDPOINT_URL*`, inline `perform_now`): 7/7 PASS — launch refusal → cancelling → cancelled; customer cancel 200 with zero enqueue, `already_cancelling` / `no_active_temporary_ha_resize_run` unchanged; cleanup retries 5/15/25/15 m then hold with one page; cancel race stays cancelling, zero pages; sweep resume pages once per run, give-up once with main's kwargs; illegal transitions write nothing and page; payload 28 keys and step names identical to main. Confidence 90. Cleanup verified.
- Not verified: real worker execution of queued jobs, real HTTP/auth path, shared cache across processes (dev uses memory store), real AWS/Slack.
- Size guard: only the pre-existing offenders on main (`update_action.rb` 502, `provision_read_replica_job.rb` 537).

Closes #7343
