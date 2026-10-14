-- Droits d'officier temporaires : un retrait garde la ligne (revoked = true) avec la date de la demande (t, ms).
-- Le serveur ignore toute demande plus ancienne que la ligne : une demande en retard (faite en jeu, envoyée par
-- l'exe au /reload suivant) ne peut plus annuler un changement plus récent fait ailleurs.
alter table public.grants add column if not exists revoked boolean not null default false;
