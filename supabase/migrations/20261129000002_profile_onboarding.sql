-- Voice onboarding (PRD Module 1): age, general location, optional emergency contact.
-- RLS is unchanged: profiles already has the "own profile" policy (id = auth.uid()).

alter table public.profiles
  add column age smallint check (age between 1 and 120),
  add column city text check (char_length(city) <= 80),
  add column emergency_contact_name text check (char_length(emergency_contact_name) <= 80),
  add column emergency_contact_phone text check (emergency_contact_phone ~ '^\+?[0-9]{10,15}$'),
  add column onboarded_at timestamptz;
