# Scout brief: #7343 file map (READ ONLY)

Repo: ~/Documents/github.com/selfhost-dev/selfhost (origin/main = 928a3a1aa; if local main differs read via `git show origin/main:<path>`). READ ONLY.
- Never edit, create, delete or move any file in the repo. No git writes. `git show`/`git log` read-only OK.
- No network except `gh issue view`, no docker, no rails server, no tests, no db.
- Allowed: rg, fd, sed -n, head, wc, git show, gh issue view. rg not grep, fd not find. Never read a >100-line file in full; rg + sed -n ranges.
- The ONLY file you write: OUT below.

Task: issue #7343 (gh issue view 7343 -R selfhost-dev/selfhost; copy at $S/orch7343/TICKET.md) — the ONLY requirement. It is a behaviour-preserving prefactor of the temporary-HA resize flow (parent #6703, ADR-0043). Merged predecessors: #7334 (FailurePolicy, refusal handling, fab1089a4), #7337 (zone retry, RefusalNotice, 4e14c72f3). Next tickets #7335 (pause/wait_until, loss before switch) and #7336 build on this — the outcome shape must allow them.
Head starts (verify lines, do not trust): $S/orch7334/FILEMAP.md, $S/orch7337/FILEMAP.md
($S = /private/tmp/claude-501/-Users-aziz-Documents-github-com-selfhost-dev-selfhost/942dc7ef-d896-4f0b-bbcc-4aa56dbfc204/scratchpad)

Map precisely:
- EVERY writer of resize run status / cancel request / cancel_reason / refusal fields: rg for `update!(status`, `status:`, `request_cancel!`, `cancelling`, model transition methods in clickhouse_resize_run.rb; callers in resize_run_job.rb, resize_run_sweep_job.rb, the cancel API controller/service, RefusalNotice, any other. Table: path:line — writer — which status(es).
- EVERY enqueue of the resize job (perform_later/set(wait:)) and who does it.
- EVERY control-flow exception: RetryLater classes (definitions + raise sites + rescue sites) in resize_run_job, CopyBackup, CancelCleanup, Switch, KeeperMembershipChange, SafeStop, collaborators; any effect done inside a rescue (the #7334 RetryLater-in-rescue escape — find it and describe the exact path).
- FailurePolicy table: actions (:refuse/:fail/:cancel/:hold/:reschedule), how resize_run_job maps them (handle_failure!, apply_policy_action!, policy_failure!), existing exhaustiveness test.
- Sweep job: resume of stuck runs, give-up path, direct OpsAlertService calls, which ops alert helpers exist in temporary_ha_alerts.rb for "resumed"/"gave up".
- Run statuses enum + any existing transition guard/validation; which status×event pairs actually occur today (derive the real table from code).
- Step names of the continuable job (frozen — list them).
- Test files that pin current behaviour (resize_run_job*_test, sweep test, cancel API test, failure_policy_test, refusal tests) and the scenario-test seams (Switch clock:/sleep:, SafeStop now:, TaskRunner runner:, AWS stubs).
- Where a new Outcome value + Dispatcher + transition table should live (namespace app/services/clickhouse/temporary_ha_resize/), how a "guard test that fails if another path writes run status" could be built (e.g. rg-based source scan test like test/lib/*_guard_test.rb — cite prior art).
- Size guard: LOC of every file you'd change (resize_run_job.rb ~472 must not grow, sweep ~276, clickhouse_resize_run.rb 405, temporary_ha_alerts.rb 239, instance_alerts.rb 495 do not grow), baseline entries.

OUT: $S/orch7343/FILEMAP.md
Format, append as you go:
## <area>
- path:line[-line] — what it is — READ|CHANGE|NEW — 1 line why
End with:
## Proposed design sketch (Outcome kinds, Dispatcher API, transition table rows as a status×outcome list, migration order of call sites in small TDD steps)
## Plan per acceptance criterion (criterion -> files -> test file/name to write first)
## Size risk
## Breaking-change risk
## Open questions (only real design questions; else "none")
STATUS DONE <date -u +%FT%TZ>   (run date in the same append command)
Keep FILEMAP ≤200 lines.
