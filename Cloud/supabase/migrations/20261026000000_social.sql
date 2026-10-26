-- Preference Score (Settings > Social) : note de 1 à 5 que chaque joueur donne aux autres joueurs du Discord.
-- Personnelle et cachée de tous (officiers compris) : aucune règle d'accès, seule la fonction serveur « api » (clé
-- service) lit et écrit cette table. L'appli ne reçoit que ses propres notes, et les officiers des sommes par paire
-- (autofill des compos, score social de chaque compo), jamais la note d'un joueur.
create table if not exists public.social (
  guild_id text references public.guilds (id) on delete cascade,
  user_id uuid references auth.users (id) on delete cascade,
  discord_id text not null,            -- id Discord de celui qui note
  data jsonb default '{}'::jsonb,      -- {id Discord noté: 1..5} ; pas de note = 3 (neutre)
  t bigint default 0,
  primary key (guild_id, user_id)
);
alter table public.social enable row level security;
