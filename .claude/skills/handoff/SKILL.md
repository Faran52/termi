---
name: handoff
description: Use in termi before /clear, a compaction or a task switch, or when the user closes the chat, so the next session resumes without anything being retold.
---

1. Gather the facts: `git status -sb`, `git log --oneline -10`, `git worktree list`, the CI runs, and live agents
   (ListAgents).
2. Edit `.termi/LEDGER.md`: move finished rows to the Done table, rewrite the state and notes of the rest, and bring
   the Now section up to date. How-tos go in `.termi/STATUS.md`.
3. Check that every running agent and pending question has a row.
4. Agents still running report only to this session, so suggest a compaction, never /clear. With none running, suggest
   /clear, then `/pickup`.
5. Tell the user in one line that it is saved and which of the two fits.
