# Aarogya-Saathi — task backlog for Claude Code

Legend: `[x]` done · `[ ]` to do · **P0** must ship for the demo · **P1** if time · **P2** later.
Each task: one branch, one PR, checks green (see CLAUDE.md), then tick it here with a one-line note.

## 0. Unblock (humans, day 0)
- [x] H-1 Wispr Flow API is invite-only; no access before the deadline → Sarvam is the only speech provider (adapter kept behind `STT_PRIMARY=wispr`).
- [x] H-2 Supabase project (free) created. Enable Phone auth **without Twilio**: httpSMS app on the team phone sends OTPs via a Send-SMS hook; add test numbers + fixed OTPs valid until 15 Dec 2026. Secrets `HTTPSMS_API_KEY`, `HTTPSMS_FROM` in Edge Function secrets.
- [x] H-3 Sarvam and Gemini keys in `services/api/.env` (Gemini free tier: fictional data only).
- [ ] H-4 Live link on free hosting: static host for the web build + free container host for the API (check free-tier limits first).
- [x] H-5 (generated: docs/samples/rx_clear_fictional.jpg, rx_blurry_fictional.jpg) Collect ~10 **fictional** prescription images (2 deliberately blurry) into `docs/samples/` (never real patients).

## Done in boilerplate
- [x] B-0 FastAPI skeleton: settings, Supabase JWT verification (JWKS + legacy HS256), stable error shape, request IDs.
- [x] B-1 STT adapters + router. Sarvam Saaras v4 is primary (auto language detect, codemix/translit modes, `keyterms` from confirmed `voice_terms`, 30 s REST cap).
- [x] B-2 `GET /api/v1/voice/session`, `POST /api/v1/voice/transcribe`, `GET /api/v1/facilities` (distance-sorted).
- [x] B-3 Emergency phrase screen (en / Hinglish / hi / mr) + 112 messages.
- [x] D-0 Migration: all tables, RLS owner policies, private `prescription-images` bucket + storage policies, demo facility seed.
- [x] O-0 Root `docker-compose.yml`: `api` + `web` (Flutter web via nginx, proxies `/api`). Starts with no `.env` (demo mode, `key_not_set`).
- [x] M-0a Flutter skeleton: theme/tokens, shell with 4 tabs + centre mic, Today, Journey, Records, Find, Voice, Profile (demo data).

## Mobile (Flutter)
- [x] **T-M0 P0** Android + web platforms generated, versions pinned (Flutter 3.50.1), `material_ui` imports, analyze clean, tests green, web build compiles.
- [x] **T-M1 P0** (permissions, desugaring, minSdk 24, label done; APK built by `.github/workflows/android-apk.yml`; custom icon still to do) Android setup: minSdk per plugins, permissions (RECORD_AUDIO, CAMERA, POST_NOTIFICATIONS, SCHEDULE_EXACT_ALARM, ACCESS_FINE_LOCATION, INTERNET), app name "Aarogya-Saathi", adaptive icon (simple neel/haldi mark, no stock clip-art).
- [ ] **T-M2 P1** Bundle Mukta + Tiro Devanagari Hindi under `assets/fonts`, disable runtime font fetching.
- [ ] **T-M3 P1** Move `core/strings.dart` to `.arb` + gen-l10n (en, hi, mr; Hinglish as a custom table).
- [x] **T-M4 P0** (done: language → phone OTP via Send-SMS hook + httpSMS → profile with confirm sheet; real number and test number both sign in on device) Onboarding: language picker (big tiles in native script) → phone OTP (supabase_flutter) → name (voice or text). Router redirect when signed out. Accept: test number signs in on device.
- [x] **T-M5 P0** (camera/gallery/PDF → upload+read → review: ✓/edit/flag per field, unclear shows fixed message, bulk 'baaki sab sahi' via confirm sheet, explanation labelled + spoken) Prescription flow: camera/gallery → crop/preview → compress (~1600 px, <1 MB) → upload to `prescription-images/{uid}/{id}.jpg` → `POST /prescriptions/{id}/analyze` → review screen: image on top, fields below, each with status chip; confirm / edit / mark unclear. Accept: blurry sample shows "Unable to read".
- [x] **T-M6 P0** (Today: real next step + pending list + name; Safar: timeline with source; tap → done/postpone/not applicable via confirm sheet; refresh after voice/rx) Journey from confirmed items; `GET /journeys/next` powers the Today "next step" card; mark done with confirmation.
- [x] **T-M7 P0** (real places from OpenStreetMap/Nominatim near GPS or a typed area; map + cards with call/directions; DEMO curated rows kept) Find: geolocator (permission at point of use, manual area fallback), facility cards with type icon, approx. distance, services, last-verified date, DEMO badge, Call (`tel:`) + Directions (Google Maps URL).
- [x] **T-M8 P0** (step → date/time → confirm → POST /reminders → local notification; list on Safar with cancel; denied permission recorded honestly) Reminders: confirm sheet (title, date, time in 12h with "subah/dopahar/shaam" in Hindi) → `flutter_local_notifications` + `POST /reminders`. Handle denied permission without claiming success.
- [x] **T-M9 P1** (EmergencyBanner in voice replies; call 112 via tel:) Emergency banner component (sindoor), call-112 button, shown whenever the API flags emergency.
- [ ] **T-M10 P1** Accessibility pass: Semantics labels, 56 dp targets, text scale 1.4 layouts, TalkBack walkthrough.

## Voice (Sarvam)
- [x] **T-V0 P0** Sarvam STT/TTS request shapes verified against docs.sarvam.ai; `sarvam.py` + tests updated.
- [x] **T-V1 P0** (record WAV on Android + web → /voice/transcribe → editable transcript; spoken 'haan' auto-sends) Flutter Mode A: `record` to 16 kHz mono WAV (≤30 s, silence trim) → `POST /voice/transcribe` → editable transcript. Works on Android and web.
- [x] **T-V2 P0** (confirmed medicine/test names upserted to voice_terms on finalize → Sarvam keyterms) `voice_terms` writer: on prescription review confirm, upsert confirmed medicine/test names; on facility selection, add facility name.
- [ ] **T-V3 P2** Live partial text via Sarvam realtime WebSocket (only if time).
- [ ] **T-V4 P1** Demo proof: same utterance with and without `keyterms`; save both transcripts in `docs/demo/`.
- [x] **T-V5 P1** (/voice/speak Sarvam Bulbul v3 → just_audio via data: URI; flutter_tts fallback) `POST /voice/speak`: Sarvam Bulbul v3 in hi/mr/en; app plays with `just_audio`; fallback `flutter_tts`.

## Backend
- [x] **T-B1 P0** (magic-byte check, ≤5 MB, storage with user JWT, Gemini 3.5 flash-lite vision + hydrogen fallback, lean JSON schema, server-decided statuses, review/finalize → voice_terms + journey proposals) Prescriptions: `POST /prescriptions` (multipart, magic-byte check, ≤5 MB), `POST /{id}/analyze` (Gemini vision, strict JSON schema, Pydantic validation, bounded retry, never infer missing values), `GET` list/detail, `PATCH /{id}/review`.
- [x] **T-B2 P0** (GET /journeys/current, /journeys/next, PATCH /journeys/steps/{id}; duplicate steps are not proposed again) Journeys: create from confirmed review, steps CRUD (allowed fields only), `GET /journeys/next`.
- [x] **T-B3 P0** (GET/POST/PATCH /api/v1/reminders) Reminders CRUD.
- [x] **T-B4 P0** (/chat: emergency → bare haan/nahi → dose-question guard → Gemini 3.5 flash-lite tools; proposals in pending_actions, confirmed by tap or 'haan'; /actions/{id}/confirm|reject) Chat: `POST /chat` → emergency screen → Gemini tool calling with allow-listed tools (`search_facilities`, `get_journey`, `get_next_steps`, `get_prescription_items`, `propose_journey_step`, `propose_reminder`) → answer + proposed actions. `POST /actions/{id}/confirm` executes.
- [ ] **T-B5 P1** Rate limiting per user (simple in-memory token bucket) on voice/chat/analyze.
- [x] **T-B6 P0** (live check with two test numbers: caregiver sees only shared parts, own data unaffected, revoke cuts access) Cross-user RLS test with two test accounts (script in `services/api/tests/integration/`, skipped without env).

## Database
- [x] **T-D1 P0** (3 migrations + demo seed applied; security advisor clean) Apply migration to the dev project via Supabase MCP; run security advisor; fix findings.
- [ ] **T-D2 P0** Replace DEMO facilities with ~30 team-verified Mumbai facilities (`is_demo=false`, `last_verified_at`).

## Ops & demo
- [ ] **T-O1 P1** Deploy web + API to free hosting; `curl https://<api-host>/health` shows `supabase: ok`.
- [ ] **T-O2 P0** Release APK (`flutter build apk --release --dart-define=...`), install on 2 phones.
- [ ] **T-O3 P0** Run PRD §18 minimum pre-demo test set; record a fallback video; rehearse the 4:30 script.

## Phases 5–8 (complete-app branch)
- [x] P5 Real nearby places (OpenStreetMap), welcome screen, settings
- [x] P6 Reminders with local notifications
- [x] P7 Lab reports + document memory (organised, never interpreted)
- [x] P8 Caregiver mode (invite code, per-permission read-only RLS, revoke)
