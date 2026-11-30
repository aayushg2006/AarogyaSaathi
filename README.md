# आरोग्य साथी · Aarogya-Saathi

Voice-first healthcare journey companion for Indian patients. Speak in **Hindi, Hinglish, Marathi or English** to understand your prescription, turn the doctor's instructions into a journey you can follow, find real labs near you, get reminders, keep your reports in one place, and let a family member help — with every change confirmed by you.

Built for the Wispr Flow "Build for Bharat" hackathon (with Scaler School), theme **Healthcare access**.

**Download the Android app:** [latest release](https://github.com/aayushg2006/AarogyaSaathi/releases/latest) · demo test numbers `9000000001` / `9000000002`, code `123456` (fictional data only).

## What it does
| | |
|---|---|
| **Voice first** | Mic opens hands-free, sends after a pause, replies aloud in the language you spoke (Sarvam Saaras v4 + Bulbul v3). Typing works too. |
| **Prescription understanding** | Photo / gallery / PDF → every field read with a status. Unclear values say *"Unable to read — please confirm with your pharmacist/doctor"* and are never guessed. Medicine names, strengths, frequencies and tests need your ✓. |
| **Journey + "Ab mujhe kya karna hai?"** | Confirmed tests and follow-ups become steps with their source. Mark done / postpone / not applicable by tap or voice. |
| **Find labs near me** | Real labs, hospitals, clinics, pharmacies from OpenStreetMap near your GPS or a typed area, on a map with Call and Directions. Nothing is claimed about tests, timings or slots. |
| **Reminders** | Set by tap or voice ("haan, kal subah"), delivered as phone notifications. |
| **Reports + document memory** | Upload a lab report: it is organised (type, date, tests), **never interpreted**, and can complete the matching step after you confirm. Ask "pichhle mahine wala thyroid report". |
| **Family help** | Invite a family member with a 6-digit code, choose what they may see (journey / reminders / documents), revoke any time. Read-only, enforced by database row-level security. |
| **Safety** | Emergency phrases → 112 guidance before anything else; dose/medicine-change questions get a fixed "ask your doctor/pharmacist" reply; anything the assistant proposes is saved only after "haan" or a tap. |

## Run it (no keys needed)
```bash
docker compose up --build
```
Open **http://localhost:8080** (port busy? `WEB_PORT=8090 docker compose up`). Without `.env` files the app starts in **demo mode**: sample data with a DEMO badge and a "keys not set" banner. `/health` lists each integration as `set` / `not_set`.

## Real mode
1. `cp services/api/.env.example services/api/.env` and fill in the keys below.
2. `cp .env.example .env` and fill in the public Supabase URL + publishable key for the web build.
3. Apply `supabase/migrations/*.sql` (in order) and `supabase/seed/*.sql` to your Supabase project; deploy `supabase/functions/send-sms` and enable it as the Auth "Send SMS" hook (or use Supabase test phone numbers).
4. `docker compose up --build`.

| Variable | Where | Used for |
|---|---|---|
| `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` | both `.env` files | sign-in, all saved data |
| `SARVAM_API_KEY` | `services/api/.env` | speech-to-text and spoken replies |
| `GEMINI_API_KEY` | `services/api/.env` | prescription/report reading, conversation (defaults: `gemini-3.5-flash-lite`, fallback `gemini-4-hydrogen`) |
| `STT_PRIMARY`, `STT_FALLBACK` | `services/api/.env` | `sarvam` / `none` (Wispr Flow adapter kept behind `STT_PRIMARY=wispr`) |
| `HTTPSMS_API_KEY`, `HTTPSMS_FROM`, `SEND_SMS_HOOK_SECRET` | Supabase Edge Function secrets | demo OTP SMS via an Android SMS gateway |

**Hosted API:** `render.yaml` deploys the backend to Render's free tier (Docker, health check `/health`); secrets are entered in the Render dashboard.

## Stack
Flutter (Android + web) · FastAPI · Supabase (Postgres + RLS on every table, phone OTP, private storage, Edge Function) · Sarvam AI · Gemini · OpenStreetMap (Nominatim + tiles, © OpenStreetMap contributors).

## Third-party dependencies and risks
- **Wispr Flow API** is invite-only; we could not get access before the deadline, so Sarvam is the live speech provider behind a provider-agnostic adapter.
- **OTP SMS** in the demo goes through an SMS-gateway app on a team phone (httpSMS). Production needs a DLT-registered Indian SMS provider.
- **Gemini free tier** may use inputs for training — all demo data is fictional (`docs/samples/`).
- **OpenStreetMap** coverage of small Indian labs is incomplete; listings are not verified.

## Development
```bash
cd services/api && python -m venv .venv && .venv/Scripts/pip install -r requirements.txt
.venv/Scripts/python -m pytest -q && .venv/Scripts/ruff check .
cd apps/mobile_flutter && flutter pub get && flutter analyze && flutter test
```
See `CLAUDE.md`, `docs/TASKS.md`, `docs/DESIGN_SYSTEM.md`.

## Safety boundary
Aarogya-Saathi organises and explains documented instructions. It does not diagnose, prescribe, change doses or interpret test results, and it is not an emergency service. All demo data is fictional.
