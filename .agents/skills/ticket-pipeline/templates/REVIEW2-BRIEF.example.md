# Review 2: verify #7343 fixes (READ ONLY)

No prior context. Worktree ~/Documents/github.com/selfhost-dev/selfhost-7343, branch refactor/7343-resize-outcome-dispatcher.
Findings to verify: $S/orch7343/REVIEW-1.md (F1-F5) + F6 in $S/orch7343/FIX-BRIEF.md (FIX-BRIEF states the decided fix for each; it is the requirement). Fix commits: `git -C <worktree> log --oneline b3b46ca86..HEAD` (6 commits); diff `git -C <worktree> diff b3b46ca86..HEAD`.
($S = /private/tmp/claude-501/-Users-aziz-Documents-github-com-selfhost-dev-selfhost/942dc7ef-d896-4f0b-bbcc-4aa56dbfc204/scratchpad)

READ ONLY: no repo writes, no git writes, no network except gh read, no docker. You MAY run:
`cd <worktree> && DB_NAME_TEST=selfhost_db_test_7343 PARALLEL_WORKERS=1 bin/rails test <files>` and `bin/rubocop <files>`.
rg not grep, fd not find; never read a >100-line file in full. ONLY file you write: OUT.

For each F1..F6: fixed / partial / not fixed, file:line evidence, the test that fails if the fix is reverted (reason it through or check it). Also check the fixes did not: weaken existing assertions, change contracts (statuses, step names, payloads, API codes, alert kwargs), add code comments, push resize_run_job.rb above 415 LOC or any source file above 500. Note: F3 deliberately deletes dead FailurePolicy rows (copy_retry, cleanup_retry, :reschedule) — confirm nothing in app/ still references them. F6: confirm the race path matches old fail_run!→cancel_flow_for_race! behaviour (stays cancelling, touch_shield!, one cleanup enqueue, no page, no failed event). Run the affected tests, report counts. Size guard red only on update_action.rb/provision_read_replica_job.rb is pre-existing.

OUT: $S/orch7343/REVIEW-2.md — per-finding table, any NEW issue as N<n> [blocker|major|minor], test counts.
Last lines: `VERDICT: ALL FIXED` or `VERDICT: OPEN <ids>`, then `STATUS DONE <date -u +%FT%TZ>` (date in the same append command). ≤80 lines.
