-- Creates the `sample-photos` Storage bucket and owner-scoped RLS policies
-- so sample garment images upload and display across both Web and Flutter apps.
-- Run this once in Supabase Dashboard -> SQL Editor.

insert into storage.buckets (id, name, public)
values ('sample-photos', 'sample-photos', true)
on conflict (id) do nothing;

-- Authenticated users can upload photos only under their own `{auth.uid()}/...` folder.
drop policy if exists "Owners upload sample photos" on storage.objects;
create policy "Owners upload sample photos"
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'sample-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

-- Authenticated users can view their own uploaded photos (required for upsert too).
drop policy if exists "Owners read sample photos" on storage.objects;
create policy "Owners read sample photos"
  on storage.objects
  for select
  to authenticated
  using (
    bucket_id = 'sample-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

-- Authenticated users can overwrite (upsert) their own photos.
drop policy if exists "Owners update sample photos" on storage.objects;
create policy "Owners update sample photos"
  on storage.objects
  for update
  to authenticated
  using (
    bucket_id = 'sample-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  )
  with check (
    bucket_id = 'sample-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

-- Authenticated users can delete their own photos.
drop policy if exists "Owners delete sample photos" on storage.objects;
create policy "Owners delete sample photos"
  on storage.objects
  for delete
  to authenticated
  using (
    bucket_id = 'sample-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
