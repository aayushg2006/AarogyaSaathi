# Setting up Claude Code for Aarogya-Saathi

Do this once per laptop. Takes about 30–40 minutes. Commands marked **terminal** run in your normal shell; commands marked **inside Claude** run at the `claude` prompt.

## Step 0 — Prerequisites
| Tool | Why | Check |
|---|---|---|
| Git + a GitHub repo for this code | version control, PRs | `git --version` |
| Flutter (stable, Dart ≥ 3.9) | app + Dart MCP server | `flutter --version`, `dart --version` |
| Android Studio + one emulator (or a phone with USB debugging) | run app, mobile MCP | `adb devices` |
| Node.js 18+ | `npx`-based MCPs and skills | `node -v` |
| Python 3.12 | backend | `python3 --version` |
| Claude Code | the agent | see below |

Install Claude Code (**terminal**):
```bash
# macOS / Linux / WSL
curl -fsSL https://claude.ai/install.sh | bash
# Windows PowerShell
irm https://claude.ai/install.ps1 | iex
```
Then `cd aarogya-saathi && claude` and sign in.

## Step 1 — Project MCP servers (already configured)
The repo ships `.mcp.json` with four servers. Claude Code asks you to approve them the first time you start `claude` in this folder — approve all four.

| Server | What it gives Claude | One-time action |
|---|---|---|
| **supabase** (remote, official) | create/inspect tables, apply migrations, run SQL, security advisor, storage, logs | Edit `.mcp.json`: replace `YOUR_DEV_PROJECT_REF` with your project ref (Supabase dashboard URL). Then **inside Claude** run `/mcp` → supabase → Authenticate and log in. |
| **dart** (official Dart & Flutter MCP) | analyzer errors, fixes, `dart format`, tests, pub.dev search, widget-tree/runtime errors of a running app | Needs Dart ≥ 3.9 on your PATH. Nothing else. |
| **mobile** (mobile-next) | screenshots, taps, typing on the Android emulator/phone — used by `/ui-review` | Start an emulator (or plug in a phone) before asking Claude to use it. |
| **sarvam-docs** | Sarvam API docs (STT/TTS request shapes) | none |

Safety: point Supabase MCP only at the **dev** project. Keep `project_ref` scoping. Never connect it to a project with real patient data.

## Step 2 — Personal (user-scope) MCP servers
These need your own keys, so they are not in the repo. Run in **terminal**:

**Context7** — up-to-date docs for Flutter packages, FastAPI, Riverpod, go_router, etc.
```bash
npx ctx7 setup --claude
# or manually (get a free key at context7.com):
claude mcp add --scope user --transport http context7 https://mcp.context7.com/mcp --header "CONTEXT7_API_KEY: YOUR_KEY"
```

**GitHub** — issues, PRs, reviews from inside Claude. Create a fine-grained PAT scoped to this repo, then:
```bash
claude mcp add-json github '{"type":"http","url":"https://api.githubcopilot.com/mcp","headers":{"Authorization":"Bearer YOUR_GITHUB_PAT"}}' --scope user
```

Verify everything (**terminal**): `claude mcp list` → all servers show **Connected**. Inside Claude, `/mcp` shows the same.

## Step 3 — Skills and plugins
**Already in the repo** (load automatically):
- `.claude/skills/aarogya-ui` — our design system rules for every UI change.
- `.claude/skills/medical-safety` — clinical guardrails for prompts, extraction, chat, reminders.
- Slash commands: `/next-task`, `/verify`, `/ui-review`.

**Install these** (**inside Claude** unless marked terminal):
| Skill / plugin | Why | Command |
|---|---|---|
| Flutter & Dart official plugin | official Flutter/Dart skills + MCP config | `/plugin marketplace add flutter/agent-plugins` then `/plugin install dart-flutter@dart-flutter` |
| frontend-design (Anthropic) | design process that avoids templated "AI-looking" UI; our `aarogya-ui` rules still win on palette/type | `/plugin marketplace add anthropics/claude-plugins-official` then `/plugin install frontend-design@claude-plugins-official` |
| Supabase agent skills | correct Supabase usage, RLS and Postgres best practices | `/plugin marketplace add supabase/agent-skills` then `/plugin install supabase@supabase-agent-skills` (or **terminal**: `npx skills add supabase/agent-skills`) |
| Sarvam speech-to-text skill | exact Saaras request code for the speech adapter | **terminal**: `npx skills add sarvamai/skills --skill speech-to-text` |
| Context7 plugin (alternative to Step 2) | same docs, installed as a plugin | `/plugin install context7@claude-plugins-official` |

Check with `/plugin` (installed and enabled) and ask Claude "which skills do you have?".

Optional, only if you use them: Figma MCP (if you design screens in Figma), Playwright MCP (only for web pages; not needed for Flutter).

## Step 4 — Hand the work over
Start Claude in the repo root and paste:

> Read CLAUDE.md, docs/TASKS.md and docs/DESIGN_SYSTEM.md. Then run /verify and tell me what is red. After that, start /next-task with T-M0.

Then keep going one task at a time:
- `/next-task` — picks the next P0 task, implements, tests, ticks it.
- `/verify` — runs every check.
- `/ui-review today screen` — screenshots the emulator and critiques against the design system.

Good habits:
- Use **plan mode** (Shift+Tab) for big tasks (T-M5 prescriptions, T-B4 chat) and approve the plan before code.
- One task per branch; review the diff before merging.
- Tell Claude to use Context7/Dart MCP when a package API errors instead of guessing.
- Dictate long prompts with your Wispr Flow Pro subscription, and mention this in the hackathon submission.

## Step 5 — Secrets you fill in by hand (never paste into chat)
- `services/api/.env` from `.env.example` (Supabase keys, Sarvam, Gemini). Claude is blocked from reading `.env` by `.claude/settings.json`.
- App public config via `--dart-define` (API URL, Supabase URL, publishable key).
