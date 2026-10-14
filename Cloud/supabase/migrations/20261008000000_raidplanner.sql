-- Guild Tool : données partagées par guilde (un serveur Discord = une guilde).
-- Lecture : membres de la guilde connectés via Discord. Écriture des données de guilde : officiers seulement
-- (admins du serveur Discord, rôle « officier » choisi par un admin, ou droits donnés par un officier).
-- Les membres, les droits et la clé Raid-Helper ne sont écrits que par la fonction serveur « api » (clé service).

create table public.guilds (
  id text primary key,                 -- id du serveur Discord
  name text,
  icon text,
  title text,                          -- nom affiché dans l'appli (renommable par un officier)
  officer_role text,                   -- id du rôle Discord qui donne les droits d'officier (choisi par un admin)
  updated_at timestamptz default now()
);

create table public.members (
  guild_id text references public.guilds (id) on delete cascade,
  user_id uuid references auth.users (id) on delete cascade,
  discord_id text not null,
  username text,                       -- pseudo Discord unique
  name text,                           -- nom affiché
  nick text,                           -- surnom sur le serveur
  roles jsonb default '[]'::jsonb,
  admin boolean default false,         -- propriétaire / Administrateur / Gérer le serveur
  officer boolean default false,       -- calculé par la fonction serveur
  t bigint default 0,
  primary key (guild_id, user_id)
);
create index members_discord on public.members (guild_id, discord_id);

-- droits d'officier donnés à la main par un officier
create table public.grants (
  guild_id text references public.guilds (id) on delete cascade,
  discord_id text,
  granted_by text,
  t bigint,
  primary key (guild_id, discord_id)
);

-- clé Raid-Helper de la guilde : jamais lisible par l'appli (aucune règle d'accès)
create table public.guild_secrets (
  guild_id text primary key references public.guilds (id) on delete cascade,
  raid_helper_key text
);

-- données partagées : week_<semaine>, assign_<compo>, preset_<raid>, phases, appearance ; le « t » le plus récent gagne
create table public.docs (
  guild_id text references public.guilds (id) on delete cascade,
  id text,
  t bigint not null,
  data jsonb,
  by uuid default auth.uid(),
  primary key (guild_id, id)
);
create index docs_since on public.docs (guild_id, t);

-- persos que chaque joueur partage (jamais ceux qu'il a cachés) : liaison automatique perso -> joueur Discord,
-- équipement, sets, talents, métiers
create table public.chars (
  guild_id text references public.guilds (id) on delete cascade,
  name text,
  owner uuid default auth.uid() references auth.users (id) on delete cascade,
  discord_id text,
  data jsonb,
  t bigint not null,
  primary key (guild_id, name)
);
create index chars_since on public.chars (guild_id, t);

create function public.is_member (g text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from members where guild_id = g and user_id = auth.uid());
$$;

create function public.is_officer (g text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from members where guild_id = g and user_id = auth.uid() and officer);
$$;

alter table public.guilds enable row level security;
alter table public.members enable row level security;
alter table public.grants enable row level security;
alter table public.guild_secrets enable row level security;
alter table public.docs enable row level security;
alter table public.chars enable row level security;

create policy "guilds: members read" on public.guilds for select using (public.is_member (id));
create policy "members: members read" on public.members for select using (public.is_member (guild_id));
create policy "grants: members read" on public.grants for select using (public.is_member (guild_id));

create policy "docs: members read" on public.docs for select using (public.is_member (guild_id));
create policy "docs: officers insert" on public.docs for insert with check (public.is_officer (guild_id));
create policy "docs: officers update" on public.docs for update using (public.is_officer (guild_id)) with check (public.is_officer (guild_id));
create policy "docs: officers delete" on public.docs for delete using (public.is_officer (guild_id));

create policy "chars: members read" on public.chars for select using (public.is_member (guild_id));
create policy "chars: own insert" on public.chars for insert with check (owner = auth.uid () and public.is_member (guild_id));
create policy "chars: own update" on public.chars for update using (owner = auth.uid ()) with check (owner = auth.uid ());
create policy "chars: own delete" on public.chars for delete using (owner = auth.uid ());

-- fichiers : « guild » (privé) = images de la guilde rangées sous <id du serveur>/... ;
-- « releases » (public) = exe et version.json pour les mises à jour
insert into storage.buckets (id, name, public) values ('guild', 'guild', false), ('releases', 'releases', true)
on conflict (id) do nothing;

create policy "guild files: members read" on storage.objects for select
  using (bucket_id = 'guild' and public.is_member ((storage.foldername (name))[1]));
create policy "guild files: officers insert" on storage.objects for insert
  with check (bucket_id = 'guild' and public.is_officer ((storage.foldername (name))[1]));
create policy "guild files: officers update" on storage.objects for update
  using (bucket_id = 'guild' and public.is_officer ((storage.foldername (name))[1]));
create policy "guild files: officers delete" on storage.objects for delete
  using (bucket_id = 'guild' and public.is_officer ((storage.foldername (name))[1]));
