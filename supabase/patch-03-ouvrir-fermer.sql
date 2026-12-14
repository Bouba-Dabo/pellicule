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

select 'ok' as correctif_3;
