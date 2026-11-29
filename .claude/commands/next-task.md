---
description: Pick and complete the next task from docs/TASKS.md
---
Read CLAUDE.md and docs/TASKS.md. Choose the first unchecked P0 task whose prerequisites are done (or $ARGUMENTS if given).

1. Restate the task and its acceptance criteria in 3–5 bullets, and list the files you expect to touch. Wait for my "go" if the task changes the database schema or deletes anything.
2. Check current docs for every library you use (Context7 / Dart / Supabase / Sarvam MCP).
3. Implement with tests. Use the `aarogya-ui` skill for UI and `medical-safety` skill for anything clinical.
4. Run the checks from CLAUDE.md (pytest + ruff for API, flutter analyze + test for app).
5. Tick the task in docs/TASKS.md with a one-line note, and give me a short summary plus anything I must do by hand.
