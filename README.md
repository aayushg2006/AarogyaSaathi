# आरोग्य साथी · Aarogya-Saathi

Voice-first healthcare journey companion for Indian patients: understand your prescription, find where to get tests done, and always know what to do next — by speaking Hindi, Hinglish, Marathi or English.

Built for the Wispr Flow "Build for Bharat" hackathon (with Scaler School), theme **Healthcare access**.

## Run it (no keys needed)
```bash
docker compose up --build
```
Open **http://localhost:8080**. With no `.env` files the app starts in **demo mode**: the main screens show fictional sample data and a "Demo mode — keys not set" banner. Features that need a key report `key_not_set` instead of failing.

API health: `http://localhost:8080/health` lists which integrations are configured (`set` / `not_set`, never the values).

## Real mode
1. `cp services/api/.env.example services/api/.env` and fill in the backend keys (table below).
2. `cp .env.example .env` and fill in the public Supabase URL + publishable key for the web build.
3. Apply `supabase/migrations/*.sql` and `supabase/seed/*.sql` to your Supabase project.
4. `docker compose up --build`.

| Variable | Where | Needed for |
|---|---|---|
| `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` | both `.env` files | sign-in, all saved data |
| `SUPABASE_SECRET_KEY` | `services/api/.env` | seeding/admin only |
| `SARVAM_API_KEY` | `services/api/.env` | speech-to-text (Saaras) and spoken replies (Bulbul) |
| `GEMINI_API_KEY`, `LLM_MODEL`, `VISION_MODEL` | `services/api/.env` | prescription reading, conversation |
| `STT_PRIMARY`, `STT_FALLBACK` | `services/api/.env` | speech provider choice (default `sarvam` / `none`) |
| `WISPR_FLOW_*` | `services/api/.env` | optional; Wispr Flow API is invite-only |

## Stack
| | |
|---|---|
| App | Flutter — Android APK and web from one codebase (`apps/mobile_flutter`) |
| API | FastAPI (`services/api`) |
| Data | Supabase (Postgres + RLS on every table, phone OTP, private storage) — `supabase/` |
| Voice | Sarvam Saaras v4 speech-to-text (auto language detection, code-mixed speech, patient-specific key terms) and Sarvam Bulbul text-to-speech |
| AI | Gemini (prescription vision + tool-calling conversation) |

**Why not the Wispr Flow API?** Its API needs organisation approval, which we could not get before the deadline. The speech layer is provider-agnostic (`services/api/app/adapters/stt/`), so Wispr Flow can be switched on with `STT_PRIMARY=wispr` once a key exists.

## Development
```bash
# Backend
cd services/api
python -m venv .venv && .venv/Scripts/pip install -r requirements.txt   # Windows path; use .venv/bin on macOS/Linux
.venv/Scripts/python -m pytest -q && .venv/Scripts/ruff check .
.venv/Scripts/uvicorn app.main:app --reload            # http://localhost:8000/health

# App
cd apps/mobile_flutter
flutter pub get && flutter analyze && flutter test
flutter run --dart-define=SUPABASE_URL=https://YOUR.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```
See `docs/CLAUDE_CODE_SETUP.md`, `CLAUDE.md`, `docs/TASKS.md` and `docs/DESIGN_SYSTEM.md`.

## Safety boundary
Aarogya-Saathi organises and explains documented instructions. It does not diagnose, prescribe or change doses, and it is not an emergency service. Unclear prescription details are flagged, never guessed. Every change the assistant proposes is saved only after the patient confirms. All demo data is fictional.
