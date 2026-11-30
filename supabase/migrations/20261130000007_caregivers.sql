-- Phase 8: consent-based caregiver access (read-only, per permission, revocable).

create table public.caregiver_links (
  id uuid primary key default gen_random_uuid(),
  patient_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  caregiver_id uuid references public.profiles (id) on delete cascade,
  invite_code text not null unique check (invite_code ~ '^[0-9]{6}$'),
  permissions jsonb not null default '{"journey": true, "reminders": true, "documents": false}',
  status text not null default 'pending' check (status in ('pending', 'active', 'revoked')),
  code_expires_at timestamptz not null default now() + interval '24 hours',
  patient_name text check (char_length(patient_name) <= 80),
  caregiver_name text check (char_length(caregiver_name) <= 80),
  created_at timestamptz not null default now(),
  accepted_at timestamptz,
  check (caregiver_id is null or caregiver_id <> patient_id)
);
create index on public.caregiver_links (caregiver_id) where status = 'active';
alter table public.caregiver_links enable row level security;

-- The patient manages their own links; a caregiver sees links where they are the caregiver.
create policy "patient manages own caregiver links" on public.caregiver_links
  for all to authenticated
  using (patient_id = (select auth.uid())) with check (patient_id = (select auth.uid()));
create policy "caregiver reads own links" on public.caregiver_links
  for select to authenticated using (caregiver_id = (select auth.uid()));

-- Accepting a code: the caregiver cannot see a pending row, so a narrow definer function
-- checks the code and binds the caller. Not callable by anon.
create or replace function public.accept_caregiver_invite(code text)
returns public.caregiver_links
language plpgsql security definer set search_path = '' as $$
declare
  link public.caregiver_links;
  me uuid := auth.uid();
begin
  if me is null then raise exception 'not signed in'; end if;
  select * into link from public.caregiver_links
   where invite_code = code and status = 'pending' and code_expires_at > now()
   for update;
  if not found then raise exception 'invalid or expired code'; end if;
  if link.patient_id = me then raise exception 'cannot accept your own code'; end if;
  update public.caregiver_links
     set caregiver_id = me,
         status = 'active',
         accepted_at = now(),
         caregiver_name = (select display_name from public.profiles where id = me)
   where id = link.id
  returning * into link;
  return link;
end $$;
revoke execute on function public.accept_caregiver_invite(text) from public, anon;
grant execute on function public.accept_caregiver_invite(text) to authenticated;

-- Read-only access for active caregivers, per permission.
create policy "caregiver reads patient journeys" on public.care_journeys
  for select to authenticated
  using (exists (select 1 from public.caregiver_links l
                 where l.patient_id = care_journeys.user_id and l.caregiver_id = (select auth.uid())
                   and l.status = 'active' and (l.permissions ->> 'journey')::boolean));

create policy "caregiver reads patient journey steps" on public.journey_steps
  for select to authenticated
  using (exists (select 1 from public.care_journeys j
                 join public.caregiver_links l on l.patient_id = j.user_id
                 where j.id = journey_steps.journey_id and l.caregiver_id = (select auth.uid())
                   and l.status = 'active' and (l.permissions ->> 'journey')::boolean));

create policy "caregiver reads patient reminders" on public.reminders
  for select to authenticated
  using (exists (select 1 from public.caregiver_links l
                 where l.patient_id = reminders.user_id and l.caregiver_id = (select auth.uid())
                   and l.status = 'active' and (l.permissions ->> 'reminders')::boolean));

create policy "caregiver reads patient documents" on public.prescriptions
  for select to authenticated
  using (exists (select 1 from public.caregiver_links l
                 where l.patient_id = prescriptions.user_id and l.caregiver_id = (select auth.uid())
                   and l.status = 'active' and (l.permissions ->> 'documents')::boolean));

create policy "caregiver reads patient document items" on public.prescription_items
  for select to authenticated
  using (exists (select 1 from public.prescriptions p
                 join public.caregiver_links l on l.patient_id = p.user_id
                 where p.id = prescription_items.prescription_id and l.caregiver_id = (select auth.uid())
                   and l.status = 'active' and (l.permissions ->> 'documents')::boolean));
