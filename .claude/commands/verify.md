---
description: Run every check and report what is red
---
Run, in order, and report pass/fail with the first error of each:
1. `cd services/api && python -m pytest -q && ruff check . && ruff format --check .`
2. `cd apps/mobile_flutter && flutter analyze && flutter test`
3. Supabase MCP: list tables and confirm RLS is enabled on every table in `public`; run the security advisor.
4. `git status` — flag any `.env`, keystore, or credential file that is not ignored.
Do not fix anything in this command; just report.
