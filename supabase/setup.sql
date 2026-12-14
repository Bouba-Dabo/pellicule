-- Pellicule : schéma Supabase
-- À coller dans Supabase > SQL Editor > New query > Run. Rejouable sans casse.

create extension if not exists pgcrypto;

-- 1. La liste : soirées et photos ------------------------------------------

create table if not exists public.events (
  id          uuid primary key default gen_random_uuid(),
  slug        text not null unique default encode(gen_random_bytes(6), 'hex'),
  name        text not null check (char_length(name) between 1 and 80),
  event_date  date,
  owner_id    uuid not null default auth.uid() references auth.users on delete cascade,
  created_at  timestamptz not null default now()
);

create table if not exists public.photos (
  id          uuid primary key default gen_random_uuid(),
  event_id    uuid not null references public.events on delete cascade,
  path        text not null unique,          -- chemin du fichier dans le bucket "photos"
  author      text check (char_length(author) <= 40),
  created_at  timestamptz not null default now()
);
create index if not exists photos_event_created on public.photos (event_id, created_at desc);

alter table public.events enable row level security;
alter table public.photos enable row level security;

-- Droits de base : seuls les comptes connectés (organisateurs) touchent les tables,
-- et les règles ci-dessous filtrent ligne par ligne. Les invités (anon) n'ont rien.
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on public.events to authenticated;
grant select, delete on public.photos to authenticated;
revoke all on public.events, public.photos from anon;

-- 2. Règles d'accès : l'organisateur -------------------------------------
-- Il ne voit, crée, modifie et supprime que SES soirées et leurs photos.

drop policy if exists events_owner on public.events;
create policy events_owner on public.events
  for all to authenticated
  using (owner_id = auth.uid())
  with check (owner_id = auth.uid());

drop policy if exists photos_owner_select on public.photos;
create policy photos_owner_select on public.photos
  for select to authenticated
  using (exists (select 1 from public.events e where e.id = event_id and e.owner_id = auth.uid()));

drop policy if exists photos_owner_delete on public.photos;
create policy photos_owner_delete on public.photos
  for delete to authenticated
  using (exists (select 1 from public.events e where e.id = event_id and e.owner_id = auth.uid()));

-- 3. Les invités : aucun compte, aucun accès direct aux tables ------------
-- Ils passent par 3 fonctions qui exigent le code de la soirée (slug).
-- Sans le code, impossible de lister les soirées ni leurs photos.

create or replace function public.get_event(p_slug text)
returns table (id uuid, name text, event_date date)
language sql stable security definer set search_path = public as $$
  select e.id, e.name, e.event_date from events e where e.slug = p_slug;
$$;

create or replace function public.list_photos(p_slug text)
returns table (id uuid, path text, author text, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  select p.id, p.path, p.author, p.created_at
  from photos p join events e on e.id = p.event_id
  where e.slug = p_slug
  order by p.created_at desc
  limit 500;
$$;

create or replace function public.add_photo(p_slug text, p_path text, p_author text)
returns uuid
language plpgsql security definer set search_path = public as $$
declare v_event uuid; v_id uuid;
begin
  select id into v_event from events where slug = p_slug;
  if v_event is null then raise exception 'Soirée introuvable'; end if;
  -- le fichier doit être rangé dans le dossier de cette soirée
  if split_part(p_path, '/', 1) <> v_event::text then raise exception 'Chemin invalide'; end if;
  -- et il doit vraiment exister dans le bucket
  if not exists (select 1 from storage.objects o where o.bucket_id = 'photos' and o.name = p_path) then
    raise exception 'Fichier absent';
  end if;
  insert into photos (event_id, path, author)
  values (v_event, p_path, nullif(left(trim(coalesce(p_author, '')), 40), ''))
  returning id into v_id;
  return v_id;
end;
$$;

revoke all on function public.get_event(text), public.list_photos(text), public.add_photo(text, text, text) from public;
grant execute on function public.get_event(text), public.list_photos(text), public.add_photo(text, text, text) to anon, authenticated;

-- 4. Les fichiers : bucket "photos" --------------------------------------
-- Images seulement, 5 Mo max. Lecture par URL (chemins imprévisibles),
-- mais pas de listing : aucune règle SELECT pour les invités.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('photos', 'photos', true, 5242880,
        array['image/jpeg','image/png','image/webp','image/gif','image/heic','image/heif'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- Envoi : seulement dans le dossier d'une soirée qui existe.
-- (fonction security definer : l'invité ne peut pas lire la table events lui-même)
create or replace function public.event_folder_exists(p_folder text)
returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from events e where e.id::text = p_folder);
$$;
grant execute on function public.event_folder_exists(text) to anon, authenticated;

drop policy if exists photos_upload on storage.objects;
create policy photos_upload on storage.objects
  for insert to anon, authenticated
  with check (
    bucket_id = 'photos'
    and public.event_folder_exists((storage.foldername(name))[1])
  );

-- Lecture et suppression des fichiers : seulement l'organisateur de la soirée.
-- (fonction helper : évite la confusion entre events.name et storage.objects.name)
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
-- Correctif 3 : l'organisateur ouvre / ferme sa soiree
-- uploads_open   : les invites peuvent envoyer des photos
-- gallery_public : les invites (et le mur) voient la galerie

alter table public.events add column if not exists uploads_open   boolean not null default true;
alter table public.events add column if not exists gallery_public boolean not null default true;

drop function if exists public.get_event(text);
create function public.get_event(p_slug text)
returns table (id uuid, name text, event_date date, uploads_open boolean, gallery_public boolean)
language sql stable security definer set search_path = public as $$
  select e.id, e.name, e.event_date, e.uploads_open, e.gallery_public from events e where e.slug = p_slug;
$$;

create or replace function public.list_photos(p_slug text)
returns table (id uuid, path text, author text, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  select p.id, p.path, p.author, p.created_at
  from photos p join events e on e.id = p.event_id
  where e.slug = p_slug and e.gallery_public
  order by p.created_at desc
  limit 500;
$$;

create or replace function public.add_photo(p_slug text, p_path text, p_author text)
returns uuid
language plpgsql security definer set search_path = public as $$
declare v_event uuid; v_open boolean; v_id uuid;
begin
  select id, uploads_open into v_event, v_open from events where slug = p_slug;
  if v_event is null then raise exception 'Soirée introuvable'; end if;
  if not v_open then raise exception 'Soirée fermée'; end if;
  if split_part(p_path, '/', 1) <> v_event::text then raise exception 'Chemin invalide'; end if;
  if not exists (select 1 from storage.objects o where o.bucket_id = 'photos' and o.name = p_path) then
    raise exception 'Fichier absent';
  end if;
  insert into photos (event_id, path, author)
  values (v_event, p_path, nullif(left(trim(coalesce(p_author, '')), 40), ''))
  returning id into v_id;
  return v_id;
end;
$$;

-- le bucket refuse aussi les fichiers quand la soiree est fermee
create or replace function public.event_folder_exists(p_folder text)
returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from events e where e.id::text = p_folder and e.uploads_open);
$$;

revoke all on function public.get_event(text), public.list_photos(text), public.add_photo(text, text, text) from public;
grant execute on function public.get_event(text), public.list_photos(text), public.add_photo(text, text, text) to anon, authenticated;
grant execute on function public.event_folder_exists(text) to anon, authenticated;


