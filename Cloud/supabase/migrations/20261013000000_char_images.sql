-- Images de fond des persos (détail de Members) : chaque membre de la guilde peut envoyer / remplacer / retirer les
-- siennes dans « <serveur>/chars/ », fichiers nommés « <son identifiant sans tirets>_<nom du perso en hexa>.jpg ».
-- Lecture : déjà permise à tous les membres (policy « guild files: members read »).
create policy "guild files: members insert own char images" on storage.objects for insert
  with check (bucket_id = 'guild' and (storage.foldername (name))[2] = 'chars'
              and public.is_member ((storage.foldername (name))[1])
              and split_part (storage.filename (name), '_', 1) = replace (auth.uid ()::text, '-', ''));
create policy "guild files: members update own char images" on storage.objects for update
  using (bucket_id = 'guild' and (storage.foldername (name))[2] = 'chars'
         and public.is_member ((storage.foldername (name))[1])
         and split_part (storage.filename (name), '_', 1) = replace (auth.uid ()::text, '-', ''));
create policy "guild files: members delete own char images" on storage.objects for delete
  using (bucket_id = 'guild' and (storage.foldername (name))[2] = 'chars'
         and public.is_member ((storage.foldername (name))[1])
         and split_part (storage.filename (name), '_', 1) = replace (auth.uid ()::text, '-', ''));
