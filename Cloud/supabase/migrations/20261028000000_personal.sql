-- Stockage personnel (privé) : « personal/<id Supabase du joueur>/... », lu et écrit par ce joueur seulement.
-- GuildTool Sync y envoie les données du jeu (SavedVariables, dossiers des persos) ; la version web les relit à la place
-- d'un dossier du jeu. Personne d'autre (officiers compris) n'y a accès.
insert into storage.buckets (id, name, public) values ('personal', 'personal', false)
on conflict (id) do nothing;

create policy "personal files: owner read" on storage.objects for select
  using (bucket_id = 'personal' and (storage.foldername (name))[1] = auth.uid ()::text);
create policy "personal files: owner insert" on storage.objects for insert
  with check (bucket_id = 'personal' and (storage.foldername (name))[1] = auth.uid ()::text);
create policy "personal files: owner update" on storage.objects for update
  using (bucket_id = 'personal' and (storage.foldername (name))[1] = auth.uid ()::text);
create policy "personal files: owner delete" on storage.objects for delete
  using (bucket_id = 'personal' and (storage.foldername (name))[1] = auth.uid ()::text);
