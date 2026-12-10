-- Guild Tool : correctifs de sécurité (rapport du 10/12/2026). À exécuter une fois dans Supabase > SQL Editor.
--
-- 1. Docs gérés par la fonction serveur (« api ») : plus jamais écrits directement par un officier via l'API REST.
--    settings (rôles Discord automatiques, salons, page Warcraft Logs…) passe par la route « gsettings », qui vérifie
--    chaque clé (admin / officier) ; les autres sont écrits par leurs routes (membres, présence, absences, events…).
create or replace function public.doc_writable (doc_id text) returns boolean
language sql immutable as $$
  select doc_id not in ('settings', 'discordmembers', 'wcllogs', 'hk_lock')
     and doc_id not like 'rhev\_%' and doc_id not like 'online\_%' and doc_id not like 'abs\_%'
     and doc_id not like 'ccomp\_%' and doc_id not like 'rc\_%' and doc_id not like 'note\_%';
$$;

drop policy if exists "docs: officers insert" on public.docs;
drop policy if exists "docs: officers update" on public.docs;
drop policy if exists "docs: officers delete" on public.docs;
create policy "docs: officers insert" on public.docs for insert
  with check (public.is_officer (guild_id) and public.doc_writable (id) and octet_length (data::text) <= 500000);
create policy "docs: officers update" on public.docs for update
  using (public.is_officer (guild_id) and public.doc_writable (id))
  with check (public.is_officer (guild_id) and public.doc_writable (id) and octet_length (data::text) <= 500000);
create policy "docs: officers delete" on public.docs for delete
  using (public.is_officer (guild_id) and public.doc_writable (id));

-- 2. Persos partagés : l'id Discord d'un perso est celui du compte qui l'envoie (enregistré par le serveur à « join »),
--    jamais choisi par le client (sinon un membre ferait changer les rôles Discord automatiques d'un autre) ;
--    modification réservée à un membre de la guilde ; taille des données limitée.
create or replace function public.my_discord_id (g text) returns text
language sql stable security definer set search_path = public as $$
  select discord_id from members where guild_id = g and user_id = auth.uid ();
$$;

drop policy if exists "chars: own insert" on public.chars;
drop policy if exists "chars: own update" on public.chars;
create policy "chars: own insert" on public.chars for insert
  with check (owner = auth.uid () and public.is_member (guild_id)
              and discord_id = public.my_discord_id (guild_id) and octet_length (data::text) <= 200000);
create policy "chars: own update" on public.chars for update
  using (owner = auth.uid () and public.is_member (guild_id))
  with check (owner = auth.uid () and public.is_member (guild_id)
              and discord_id = public.my_discord_id (guild_id) and octet_length (data::text) <= 200000);
-- persos déjà enregistrés avec un id Discord qui n'est pas celui de leur propriétaire : corrigés
update public.chars c set discord_id = m.discord_id
  from public.members m
  where m.guild_id = c.guild_id and m.user_id = c.owner and c.discord_id is distinct from m.discord_id;

-- 3. Fichiers : taille limitée (images de la guilde 8 Mo, données personnelles 20 Mo)
update storage.buckets set file_size_limit = 8388608 where id = 'guild';
update storage.buckets set file_size_limit = 20971520 where id = 'personal';
