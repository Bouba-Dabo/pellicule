-- Correctif 1 : droits des organisateurs connectes sur les tables
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on public.events to authenticated;
grant select, delete on public.photos to authenticated;
revoke all on public.events, public.photos from anon;
select id, public, file_size_limit from storage.buckets where id = 'photos';
