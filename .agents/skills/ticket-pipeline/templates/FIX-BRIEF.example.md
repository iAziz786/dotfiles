# Fix brief: #7343 review-1 findings (tests only, $0)

Folder: /private/tmp/claude-501/-Users-aziz-Documents-github-com-selfhost-dev-selfhost/942dc7ef-d896-4f0b-bbcc-4aa56dbfc204/scratchpad/orch7343
Worktree (exists, do NOT recreate): ~/Documents/github.com/selfhost-dev/selfhost-7343, branch refactor/7343-resize-outcome-dispatcher. `bundle install` already done; test DB selfhost_db_test_7343 exists.
Read: TICKET.md, WORK-BRIEF.md (decisions + hard rules still apply, decision 2 amended by F6 below), REVIEW-1.md (findings F1-F5). Fix ALL of F1-F6. TDD: a failing test first for each.

## Fixes (decided)
F1 Apply-phase escape. Restore old order: touch_shield! before enqueue in retry_after (and any other outcome that did touch-then-enqueue before). AND an exception raised while the dispatcher applies an outcome must never escape perform: catch it at the job boundary, report it (Rails.error.report / existing logging pattern), do not re-raise, apply no further effect; the sweep resumes the run. Test: enqueue raising during retry_after apply → perform does not raise, shield touched, error reported.
F2 Guard hardening. Guard scans app/**/*.rb (not only resize globs) for resize-run status writes with ANY receiver: `update!/update/update_columns/update_column/update_all` with `status:` in files that reference ClickhouseResizeRun or the resize namespace, plus the existing method patterns. Refactor the scanner to take a list of paths, and add an end-to-end self-test that writes a violating fixture file in Dir.mktmpdir and asserts the scan reports it. Keep allowlist minimal.
F3 Dead policy rows. Retries no longer consult FailurePolicy, so delete the copy_retry / cleanup_retry events and the :reschedule action from failure_policy.rb, and update failure_policy_test accordingly (removing dead config, not weakening: every remaining STEPS×EVENTS pair stays pinned, undefined still raises). Any remaining policy action the boundary cannot map must fail fast to the dispatcher's illegal path (refuse + page), pinned by a test.
F4 Table truth for done. Make the transition table the literal source: key cancelling+done by step — e.g. table value for cancelling/done is a frozen map {cancel_cleanup completed → cancelled, any other step → noop} OR split into explicit outcome kinds; no step condition hidden in dispatcher code. transition_table_test pins both rows; dispatcher_test pins: done(cancel_cleanup) while cancelling → cancelled + ScalingEvent + backups job; done(copy) while cancelling → no status change, no page.
F5 Atomic start. start_step! status write and step bookkeeping happen in ONE lock/transaction (as before). Test: if the bookkeeping write raises, status is not left running (rolled back).
F6 (amends decision 2) cancelling + fail and cancelling + refuse are NOT impossible: old fail_run! handled the race (cancel requested, then the step fails) via cancel_flow_for_race! → stays cancelling + enqueue cancel cleanup, silent. Restore exactly that: table rows cancelling/fail and cancelling/refuse → cancelling, effect = enqueue cancel cleanup (touch_shield! first), no page, no status write, no failed event. Test through the real job: request cancel mid-step, step then fails → run stays cancelling, one cleanup job enqueued, zero ops pages; then cleanup completes → cancelled.

## Rules
Same hard rules as WORK-BRIEF (zero comments, ≤500 LOC, resize_run_job.rb ≤ its current 405 +10 max, no contract change, PARALLEL_WORKERS=1 DB_NAME_TEST=selfhost_db_test_7343, only affected tests, rubocop, layer + size guards — size guard red only on pre-existing update_action.rb/provision_read_replica_job.rb is expected). New commits only (no amend), Conventional Commits, "Refs #7343" in body. Do NOT push/PR/merge.

## Status
Append to RESULT.md: `echo "STATUS fix-F<n> $(date -u +%FT%TZ) <one line>" >> RESULT.md` per finding. End with:
FIX DONE: 7343 — commit sha(s), per-finding test names, test commands + counts, confidence 0-100.
