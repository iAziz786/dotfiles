# Level A local e2e: #7343 outcome dispatcher ($0, fake AWS on localhost)

S=/private/tmp/claude-501/-Users-aziz-Documents-github-com-selfhost-dev-selfhost/942dc7ef-d896-4f0b-bbcc-4aa56dbfc204/scratchpad/orch7343
Worktree: ~/Documents/github.com/selfhost-dev/selfhost-7343 (branch refactor/7343-resize-outcome-dispatcher, HEAD 1439ef882). Requirement: `gh issue view 7343 -R selfhost-dev/selfhost` (behaviour-preserving prefactor). Decisions: $S/WORK-BRIEF.md + $S/FIX-BRIEF.md (F6 amends decision 2). File map: $S/FILEMAP.md. Contract doc: docs/clickhouse-fe-integration.md.
Head start: the previous ticket's working harness is in $S/e2e/ref7337/ (fake_aws.ts bun server returning real EC2 XML incl. InsufficientInstanceCapacity/VcpuLimitExceeded, seed.rb, run_case.rb, api_request.rb with in-process Integration::Session + stubbed Firebase verify_token, cleanup.rb, scan.rb, env.sh). Copy into $S/e2e/ and adapt; do not re-discover. Known: API keys get 403 on instances controller; temp nodes need arm64 + DescribeInstanceTypes.

## Explicit permissions
- ALLOWED: fake AWS on localhost (bun, free port e.g. 31337) via AWS_ENDPOINT_URL / AWS_ENDPOINT_URL_* + dummy creds e2e7343, AWS_REGION=us-east-1. Every AWS call must hit the fake or fail — never real AWS. Log requests to $S/e2e/fake_aws.log.
- ALLOWED: worktree rails server (dev env) on a free port (try 3013) against dev DB selfhost_db_dev (queue DB selfhost_db_dev_queue). No migrations expected; if db/schema.rb changes, `git -C <wt> checkout -- db/schema.rb` (only git write allowed).
- ALLOWED: `bin/rails runner` (dev env) calling ResizeRunJob.perform_now(pid), ResizeRunSweepJob.perform_now, and the dispatcher directly (for the illegal-transition check only). Seed runs with earlier steps completed so the job reaches the step you need. Inspect enqueued jobs as rows in selfhost_db_dev_queue (solid_queue_jobs + scheduled_executions: class, args, scheduled_at) — never run a worker.
- ALLOWED: capture OpsAlertService calls inside the runner process (e.g. wrap/prepend the method to append kwargs to $S/e2e/ops_pages.log and return true) — no real Slack. Clock travel only by rewriting stored timestamps (touched_at, created_at, started_at) in runner.
- DENIED: any job worker (bin/jobs, bin/dev, SOLID_QUEUE_IN_PUMA), docker, selfhost CLI / QA token, qapi/api.selfhost.dev, $SQADB/$SPRODDB, test/QA/prod DBs, real AWS profiles, real Slack, editing/creating/deleting repo files (except the schema.rb restore), commits.

## Rules
rg not grep, fd not find, rip not rm. Scratch scripts only in $S/e2e/. Tag every row e2e7343 (name/pid/url). Never ctrl+c anything you did not start.

## Checks (evidence to $S/e2e/calls.log)
a. Launch refusal: RunInstances InsufficientInstanceCapacity in every usable AZ -> perform_now does not raise; run cancelling, cancel_trigger automatic, refusal_reason no_capacity; exactly one ResizeRunJob enqueued (cleanup). Then perform_now again (cleanup with no temp members / fake agent tasks) -> cancelled, ScalingEvent cancelled with unchanged detail keys, ScheduledNativeBackupsJob enqueued.
b. Customer cancel through the in-process API (POST cancel): running run -> 200/same body as docs, status cancelling, ZERO ResizeRunJob enqueued; second POST -> already_cancelling code; POST on a finished run -> same code/message as before (compare with docs + test/controllers/aws/v1/instances_controller_resize_run_test.rb).
c. Stuck cleanup retry: cancelling run whose cleanup fails (e.g. agent task never acks / heartbeat missing) -> perform_now does not raise; run still cancelling; cleanup attempts 1; one ResizeRunJob scheduled ~5 min ahead. Repeat -> delays follow 5/15/25/15m; after attempt 5 -> held (cleanup exhausted, stays cancelling, one cleanup_failed ops page, no more enqueue).
d. Cancel race (F6): request customer cancel, then the running step fails -> run stays cancelling, one cleanup enqueue, zero ops pages, no failed ScalingEvent.
e. Sweep: active run with touched_at 20 min ago and no live job -> sweep enqueues one ResizeRunJob and ONE ops "resumed" page; second sweep within 15 min -> no enqueue, no page; again after rewriting touched_at (>15m) -> enqueue but still no second resumed page (once per run). Run older than 1 day not cancelling -> give-up: failed, one temporary_ha_resize_refused page with codes [run_lost_sweep_give_up] (same kwargs as main); second sweep -> no second page.
f. Illegal transition: dispatcher apply fail to a completed run -> no column changes (compare updated_at/status), one transition_refused ops page. Retry to a failed run -> same.
g. Contract parity: GET resize_run status payload keys and cancel API bodies match docs (only additive vs main); step names in steps json unchanged.

## CLEANUP (mandatory)
Delete every e2e7343 row (runs, scaling events, instances + networks, user, org, credentials, ledger, etc.) and the solid_queue rows they enqueued (dev queue DB); stop fake AWS + server by recorded pid; ports closed; %e2e7343% scan = 0 rows; worktree git status clean.

## Output
$S/E2E-RESULT.md: table check | expected | actual | PASS/FAIL with evidence pointers, then `CLEANUP DONE: <what, counts, processes stopped>`, unverified items, confidence 0-100, last line `STATUS DONE <date -u +%FT%TZ>` (date in the same append). Append `STATUS <phase> <date -u +%FT%TZ> <line>` as you go. If anything needs a code change, real AWS or a non-dev DB: STOP with `STATUS BLOCKED <why>`; if you find a product bug record it with evidence and continue the other checks.
