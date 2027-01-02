---
name: pickup
description: Use at the start of a new termi session or after /clear, to resume the work from the ledger without the user retelling anything.
---

## State, loaded when this skill runs

!`sed -n '/^## Now/,/^## Done/p' .termi/LEDGER.md 2>/dev/null || true`

!`git status -sb | head -5; git log --oneline -6; git worktree list`

!`gh run list --limit 6 2>/dev/null || true`

## Steps

1. Compare the commits, the CI runs and any live agents (ListAgents) with the state above. Where they disagree, the
   commits win: correct the row in `.termi/LEDGER.md`.
2. Start the top open row that is not on hold and does not wait on the user. If every row is, say so and start nothing.
3. Reply in two lines: what runs now, and what comes next or waits on the user.
