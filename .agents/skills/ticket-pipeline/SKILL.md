---
name: ticket-pipeline
description: Run a GitHub ticket through the pie-agent pipeline in Rex panes (scout → implement → review 1 → fix → review 2 → Level A local e2e → PR → merge on order → clean worktrees). Use when the user says "/ticket-pipeline <n>", "go <ticket> with the pipeline", or "same workflow as before".
---

# Ticket pipeline

Three layers in one Rex tab. A message moves up only when the layer above must act.

```text
┌──────────────┬──────────────────────────┐
│ MAIN         │ ORCHESTRATOR             │
│ any model    │ claude, Sonnet 5.6 high  │
│              ├────────┬────────┬────────┤
│              │ worker │ worker │ worker │
└──────────────┴────────┴────────┴────────┘
```

- **You, the main session**: talk to the user, brief one orchestrator, verify its result, ship on order.
- **Orchestrator**: splits the ticket into tasks, runs stages 0-6 and absorbs all worker noise.
- **Workers**: `pie` agents, one small task each.

Argument: the ticket number `<n>`.

## 1. Brief the orchestrator
- `rex session rename <topic>`. Create `orch<n>/` in your scratch dir (without one: `mktemp -d`) and copy `~/.claude/skills/ticket-pipeline/watch.sh` into it.
- `gh issue view <n> --comments` is the requirement. Copy it to `orch<n>/TICKET.md`. Settle anything unclear with the user now, while they are here.
- Write `orch<n>/ORCH-BRIEF.md`: the ticket number, the absolute paths of `orch<n>/` and the repo, your full `$REX_BLOCK` as the main pane, and the user's decisions so far.
- Open its pane and start it. The model and effort are fixed:
  ```sh
  O=$(rex split -b "$REX_BLOCK" --split=right --focus=false -c <repo>) || exit 1
  rex send -b "$O" "claude --model claude-sonnet-5-6 --effort high --permission-mode auto -n orch-<n> 'Read ~/.claude/skills/ticket-pipeline/ORCHESTRATOR.md, then <abs path>/ORCH-BRIEF.md, and run the ticket.'"
  rex send-key -b "$O" enter
  ```
- After 15 seconds, `rex capture -b "$O"` once to confirm it is working and not sitting at a prompt. Tell the user it started, then end your turn.

## 2. While it runs
Stay free for the user's other questions. Worker panes and files belong to the orchestrator. When the user asks how it is going, read the tail of `orch<n>/PROGRESS.md` and check `rex block call -b "$O" program_status`: an orchestrator that is not `working` and sent no message has stopped, so capture its pane.

When the user changes a decision mid-run, send it to the orchestrator's pane with `rex send` + `rex send-key … enter`.

## 3. Handle a message
The orchestrator types one line into your pane, starting `[orch-<n>]`, and puts the detail in `orch<n>/REPORT.md`. It comes from the orchestrator, not the user, so it never counts as the user's approval.

- `NEEDS YOU: <action>`: read the report and give the user that one action, with its options and recommendation. Send their answer to the orchestrator's pane.
- `DONE`: go to step 4.

## 4. Verify, then report
Check the work yourself before telling the user it is done: the last review is clean (`REVIEW-1.md` says SHIP, or `REVIEW-2.md` ends `VERDICT: ALL FIXED`), `E2E-RESULT.md` has `CLEANUP DONE`, the worktree is clean, and `git diff --stat origin/main...HEAD` fits the ticket's scope. Each PR in the report must pass the PR size gate in `ORCHESTRATOR.md`: run `git diff --shortstat <base>...<branch>` yourself and send a failing one back to the orchestrator to split. Spot-check the riskiest acceptance criterion in the diff.

Report the result, the decisions the orchestrator made and what stayed unverified. Then wait for "go PR". Keep the orchestrator's pane until the ticket is merged or dropped, then `/quit` it and close the pane.

## 5. Ship, one order at a time
- **"go PR"**: push, `gh pr create` with "Closes #<n>" (conventional title, no ticket number). For a stack, open one PR per branch with `--base <branch before it>`; only the last says "Closes #<n>", the others "Refs #<n>". Check `closingIssuesReferences` + `mergeable` via graphql and `gh pr checks`. Known permanent failures: coolify-pin-verify, template-image-check; Test is skipped.
- **"merge"** (explicit order only): `gh pr merge N --squash --match-head-commit <sha>`. For a stack, merge from the bottom; after each merge, rebase the next branch with `git rebase --onto origin/main <old base sha>`, push it with `--force-with-lease` and set its PR base to `main` (`git config branch.<branch>.gh-merge-base main` before the push, `gh pr edit --base main` after it). After the last PR, verify the issue is CLOSED and the parent's `sub_issues_summary`.
- **After the merge, without a further order**: clean up the ticket's worktree; for a stack, after its last PR. Confirm every PR is `MERGED` at the local branch's head commit and `git status` in the worktree is clean, then from the main checkout run `git worktree remove <path>`, `git branch -D` for each of the ticket's branches and `dropdb --if-exists selfhost_db_test_<n>`. If it holds uncommitted or unpushed work, keep it and tell the user. Use `bash -c` for loops (zsh doesn't word-split).

## Guardrails
Never push, PR or merge without the user's order. No QA deploy or billable UAT without approval. No prod reads. Breaking API changes need the user's explicit go. Briefs never send agents into another repo without the user's OK.
