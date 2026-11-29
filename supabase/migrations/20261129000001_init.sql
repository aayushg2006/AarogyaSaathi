-- Aarogya-Saathi initial schema. Apply with `supabase db push` or the Supabase MCP.
-- Every user-owned table has RLS ON with owner-only policies (deny by default).

create extension if not exists pgcrypto;

-- ---------- helpers ----------
create or replace function public.set_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

-- ---------- profiles ----------
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text,
  phone text,
  preferred_language text not null default 'hi'
    check (preferred_language in ('hi', 'hi-Latn', 'en', 'mr')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger profiles_updated before update on public.profiles
  for each row execute function public.set_updated_at();

-- create a profile row automatically on sign-up
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, phone) values (new.id, new.phone)
  on conflict (id) do nothing;
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- prescriptions ----------
create table public.prescriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  image_path text not null,
  original_filename text,
  status text not null default 'uploaded' check (status in (
    'uploaded', 'analyzing', 'needs_review', 'partially_confirmed',
    'confirmed', 'needs_clinician_review', 'failed')),
  extracted_json jsonb,
  model_name text,
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);
create index on public.prescriptions (user_id, created_at desc);

create table public.prescription_items (
  id uuid primary key default gen_random_uuid(),
  prescription_id uuid not null references public.prescriptions (id) on delete cascade,
  field_key text not null,           -- medicine_name, strength, dosage, frequency, duration, test, follow_up, note
  extracted_text text,
  normalized_text text,
  confidence real check (confidence between 0 and 1),
  field_status text not null default 'needs_confirmation' check (field_status in (
    'readable', 'needs_confirmation', 'unclear', 'not_present', 'user_edited')),
  user_confirmed_text text,
  created_at timestamptz not null default now()
);
create index on public.prescription_items (prescription_id);

-- ---------- vocabulary sent to Wispr Flow as dictionary_context ----------
create table public.voice_terms (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  term text not null check (char_length(term) between 2 and 60),
  term_type text not null check (term_type in ('medicine', 'test', 'doctor', 'facility', 'other')),
  source_type text not null check (source_type in ('prescription_review', 'manual', 'facility')),
  source_id uuid,
  created_at timestamptz not null default now(),
  unique (user_id, term)
);

-- ---------- facilities (shared, curated) ----------
create table public.facilities (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  facility_type text not null check (facility_type in ('hospital', 'clinic', 'diagnostic_lab', 'pharmacy')),
  address text not null,
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  phone text,
  services text[] not null default '{}',   -- uppercase codes, e.g. {CBC,THYROID_PROFILE,ULTRASOUND}
  opening_hours text,
  last_verified_at date,
  source_note text,
  is_demo boolean not null default true,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
create index on public.facilities (facility_type) where is_active;
create index on public.facilities using gin (services);

-- ---------- care journeys ----------
create table public.care_journeys (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  title text not null,
  status text not null default 'active' check (status in ('active', 'completed', 'archived')),
  source_prescription_id uuid references public.prescriptions (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger care_journeys_updated before update on public.care_journeys
  for each row execute function public.set_updated_at();

create table public.journey_steps (
  id uuid primary key default gen_random_uuid(),
  journey_id uuid not null references public.care_journeys (id) on delete cascade,
  title text not null,
  description text,
  step_type text not null default 'other' check (step_type in ('test', 'follow_up', 'referral', 'other')),
  due_at timestamptz,
  status text not null default 'planned' check (status in (
    'planned', 'upcoming', 'completed', 'cancelled', 'needs_confirmation')),
  source_type text not null check (source_type in ('manual', 'prescription_review', 'referral', 'voice')),
  source_id uuid,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index on public.journey_steps (journey_id, due_at);
create trigger journey_steps_updated before update on public.journey_steps
  for each row execute function public.set_updated_at();

-- ---------- reminders ----------
create table public.reminders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  journey_step_id uuid references public.journey_steps (id) on delete set null,
  title text not null,
  scheduled_at timestamptz not null,
  timezone text not null default 'Asia/Kolkata',
  status text not null default 'scheduled' check (status in (
    'scheduled', 'completed', 'cancelled', 'permission_unavailable', 'failed')),
  created_at timestamptz not null default now()
);
create index on public.reminders (user_id, scheduled_at);

-- ---------- LLM-proposed writes awaiting user confirmation ----------
create table public.pending_actions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  action_type text not null check (action_type in ('create_journey_step', 'create_reminder', 'update_step_status')),
  payload_json jsonb not null,
  status text not null default 'proposed' check (status in ('proposed', 'confirmed', 'rejected', 'expired')),
  expires_at timestamptz not null default now() + interval '15 minutes',
  created_at timestamptz not null default now()
);

-- ---------- chat ----------
create table public.chat_messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  conversation_id text not null,
  role text not null check (role in ('user', 'assistant')),
  content text not null,
  language text,
  stt_provider text,
  created_at timestamptz not null default now()
);
create index on public.chat_messages (user_id, conversation_id, created_at desc);

-- ================= ROW LEVEL SECURITY =================
alter table public.profiles enable row level security;
alter table public.prescriptions enable row level security;
alter table public.prescription_items enable row level security;
alter table public.voice_terms enable row level security;
alter table public.facilities enable row level security;
alter table public.care_journeys enable row level security;
alter table public.journey_steps enable row level security;
alter table public.reminders enable row level security;
alter table public.pending_actions enable row level security;
alter table public.chat_messages enable row level security;

create policy "own profile" on public.profiles
  for all to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));

create policy "own prescriptions" on public.prescriptions
  for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create policy "own prescription items" on public.prescription_items
  for all to authenticated
  using (exists (select 1 from public.prescriptions p where p.id = prescription_id and p.user_id = (select auth.uid())))
  with check (exists (select 1 from public.prescriptions p where p.id = prescription_id and p.user_id = (select auth.uid())));

create policy "own voice terms" on public.voice_terms
  for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create policy "signed-in users read active facilities" on public.facilities
  for select to authenticated using (is_active);
-- no insert/update/delete policy: facilities are seeded with the secret key only

create policy "own journeys" on public.care_journeys
  for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create policy "own journey steps" on public.journey_steps
  for all to authenticated
  using (exists (select 1 from public.care_journeys j where j.id = journey_id and j.user_id = (select auth.uid())))
  with check (exists (select 1 from public.care_journeys j where j.id = journey_id and j.user_id = (select auth.uid())));

create policy "own reminders" on public.reminders
  for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create policy "own pending actions" on public.pending_actions
  for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create policy "own chat" on public.chat_messages
  for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- ================= STORAGE =================
-- Private bucket; object path must start with the owner's user id: {user_id}/{prescription_id}.jpg
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('prescription-images', 'prescription-images', false, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

create policy "owners read own prescription images" on storage.objects
  for select to authenticated
  using (bucket_id = 'prescription-images' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "owners upload own prescription images" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'prescription-images' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "owners delete own prescription images" on storage.objects
  for delete to authenticated
  using (bucket_id = 'prescription-images' and (storage.foldername(name))[1] = (select auth.uid())::text);
