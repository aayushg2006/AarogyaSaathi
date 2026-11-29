# Aarogya-Saathi — instructions for Claude Code

Voice-first healthcare journey companion for Indian patients (Wispr Flow "Build for Bharat" hackathon).
Product spec: `docs/PRD_v1.1.pdf` (written under the working name "HealthBridge" — same product).
Work queue: `docs/TASKS.md`. UI rules: `docs/DESIGN_SYSTEM.md` (also loaded as the `aarogya-ui` skill).

## Repo map
- `apps/mobile_flutter/` — Flutter app (Riverpod, go_router, supabase_flutter, dio). Android is the demo target.
- `services/api/` — FastAPI. STT adapters (Sarvam Saaras is the only live provider; Wispr Flow adapter is kept behind `STT_PRIMARY=wispr` because its API is invite-only), auth, routes.
- `supabase/` — SQL migrations (RLS on every user table) and demo seed data.
- `docker-compose.yml` (repo root) — `api` + `web` (Flutter web build behind nginx, proxies `/api`). Must start with no `.env` and show the main screen (hackathon rule). `deploy/` is the old VPS setup, unused.

## How to work
1. Pick the first unchecked task in `docs/TASKS.md` whose dependencies are done. Do one task per branch/PR.
2. Before writing code against a library, check current docs (Context7 MCP, Dart MCP, Supabase MCP, Sarvam docs MCP). Do not rely on memory for package APIs, Sarvam or Gemini request shapes.
3. Finish every task with the checks below, then tick it in `docs/TASKS.md` with a one-line note.

## Commands
- Backend: `cd services/api && .venv/Scripts/python -m pytest -q && .venv/Scripts/ruff check . && .venv/Scripts/ruff format --check .` (venv at `services/api/.venv`, Python 3.13; the bare `python` on PATH is MSYS2 without packages)
- Run API: `cd services/api && .venv/Scripts/uvicorn app.main:app --reload`
- Whole stack, keyless: `docker compose up --build` → http://localhost:8080
- Flutter SDK: `E:/dev/flutter/bin` (3.50.1). Imports use `package:material_ui/material_ui.dart` (Flutter 3.50 deprecates `flutter/material.dart`).
- Flutter: `cd apps/mobile_flutter && flutter pub get && flutter analyze && flutter test`
- Run app: `flutter run --dart-define=API_BASE_URL=... --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...`
- DB: apply `supabase/migrations/*` via Supabase MCP `apply_migration` (dev project only) or `supabase db push`.

## Non-negotiable rules
- **Medical safety** (see `medical-safety` skill): never diagnose, prescribe, change or infer doses/schedules. Unclear prescription fields are flagged "Unable to read — confirm with your pharmacist/doctor", never guessed. Emergency phrases short-circuit to 112 guidance.
- **Confirm before write**: anything the LLM proposes (journey step, reminder, status change) goes to `pending_actions` and needs an explicit user tap/voice "haan" before it is saved.
- **Secrets**: only public values in the app (`--dart-define`). Supabase secret key, Gemini and Sarvam keys live only in `services/api/.env` (or the host's secret settings). Never commit `.env`. Never read or print `.env` contents.
- **RLS**: user-scoped DB calls forward the user's JWT (`SupabaseREST`) so RLS applies. The Supabase secret key is for seeding/admin only. Every new table gets RLS + owner policies in the same migration.
- **Speech context**: only user-confirmed terms go into `voice_terms` (sent to Sarvam as `keyterms`). No doses, diagnoses or images are ever sent to the speech provider.
- **Keyless start**: missing keys must never crash anything; return `key_not_set` and show demo mode.
- **Demo integrity**: sample data carries `is_demo` and a visible DEMO badge. Never claim a facility is open or has slots.
- **Logs**: no transcripts, prescription contents, tokens or phone numbers in logs.
- **UI**: follow `docs/DESIGN_SYSTEM.md`. No gradients, purple, glassmorphism, sparkle/robot "AI" icons, or chat-bubble-only home screens.

## Known unknowns (verify, then delete the TODO)
- Wispr Flow production base URL, REST transcribe path and response field → `services/api/app/adapters/stt/wispr.py` (only if API access is ever granted).
- Gemini model ids for `LLM_MODEL` / `VISION_MODEL`: check current docs before T-B1/T-B4.
