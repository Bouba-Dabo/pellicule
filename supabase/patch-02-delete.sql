-- Correctif 2 : suppression des fichiers par l organisateur
create or replace function public.owns_event_folder(p_folder text)
returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from events e where e.id::text = p_folder and e.owner_id = auth.uid());
$$;
grant execute on function public.owns_event_folder(text) to authenticated;

drop policy if exists photos_owner_read on storage.objects;
create policy photos_owner_read on storage.objects
  for select to authenticated
  using (bucket_id = 'photos' and public.owns_event_folder((storage.foldername(name))[1]));

drop policy if exists photos_owner_delete on storage.objects;
create policy photos_owner_delete on storage.objects
  for delete to authenticated
  using (bucket_id = 'photos' and public.owns_event_folder((storage.foldername(name))[1]));
