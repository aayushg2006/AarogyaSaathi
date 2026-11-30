# Aarogya-Saathi

Voice-first health journey companion for Indian patients — speak in Hindi, Hinglish, Marathi or English to understand a prescription, follow the doctor's plan, find labs nearby, get reminders and let family help. It organises care; it never diagnoses.

## Download the Android app

**[⬇ Download Aarogya-Saathi (APK)](https://github.com/aayushg2006/AarogyaSaathi/releases/latest/download/aarogya-saathi-v1.0.0.apk)**

Open the link on an Android phone, then install the file (allow "install unknown apps" if asked).
Sign in with test number `9000000001` or `9000000002` and code `123456` (fictional demo data).
The app talks to the hosted API at https://aarogya-saathi-api.onrender.com — the first request after a quiet period can take about a minute.

## Run it with Docker (no keys needed)

```bash
docker compose up --build
```

Open http://localhost:8080 (port busy? `WEB_PORT=8090 docker compose up --build`).
Without `.env` files the app starts in demo mode with sample data and a "keys not set" banner.

### Real mode

1. `cp services/api/.env.example services/api/.env` and fill in `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `SARVAM_API_KEY`, `GEMINI_API_KEY`.
2. `cp .env.example .env` and fill in the public `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`.
3. Apply `supabase/migrations/*.sql` in order (and `supabase/seed/*.sql`) to your Supabase project.
4. `docker compose up --build`

## Run without Docker

```bash
# API (Python 3.13)
cd services/api
python -m venv .venv && .venv/Scripts/pip install -r requirements.txt   # macOS/Linux: .venv/bin/pip
.venv/Scripts/uvicorn app.main:app --reload
.venv/Scripts/python -m pytest -q

# App (Flutter 3.50)
cd apps/mobile_flutter
flutter pub get
flutter run --dart-define=API_BASE_URL=http://<your-ip>:8000 --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...
```

## Stack

Flutter · FastAPI · Supabase (Postgres with row-level security, phone OTP, storage) · Sarvam AI (speech) · Gemini (document reading) · OpenStreetMap (© OpenStreetMap contributors).
