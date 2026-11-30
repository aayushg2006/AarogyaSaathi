-- Phase 7: lab reports and document memory share the prescriptions table/bucket.
alter table public.prescriptions
  add column doc_type text not null default 'prescription'
    check (doc_type in ('prescription', 'report', 'other')),
  add column doc_date date,
  add column journey_step_id uuid references public.journey_steps (id) on delete set null;

create index on public.prescriptions (user_id, doc_type, created_at desc);
