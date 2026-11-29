-- Phase 3: prescription understanding with a confidence/verification layer.

-- Photos and PDFs, up to 5 MB.
update storage.buckets
set allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp', 'application/pdf'],
    file_size_limit = 5242880
where id = 'prescription-images';

-- Items are grouped for the review screen: medicine #0 has name/strength/dosage/... rows.
alter table public.prescription_items
  add column item_group text not null default 'note'
    check (item_group in ('doctor', 'medicine', 'test', 'follow_up', 'note')),
  add column item_index smallint not null default 0,
  add column reviewed_at timestamptz;

-- Plain-language explanation, kept separate from the raw extracted text (medical-safety rule).
alter table public.prescriptions
  add column mime_type text,
  add column explanation text,
  add column explanation_language text;

create index on public.prescription_items (prescription_id, item_group, item_index);

-- Owners may update storage objects they own (re-uploads); read/insert/delete policies exist already.
create policy "owners update own prescription images" on storage.objects
  for update to authenticated
  using (bucket_id = 'prescription-images' and (storage.foldername(name))[1] = (select auth.uid())::text);
