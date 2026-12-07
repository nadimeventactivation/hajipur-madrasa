-- প্রত্যেক লগইন ব্যবহারকারী শুধু নিজের প্রোফাইল ছবি আপলোড/বদলাতে পারবে
-- (ফাইলের নাম: avatars/<নিজের user id>-...)

drop policy if exists "avatar_own_insert" on storage.objects;
create policy "avatar_own_insert" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'public-media'
    and name like 'avatars/' || auth.uid()::text || '-%'
  );

drop policy if exists "avatar_own_update" on storage.objects;
create policy "avatar_own_update" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'public-media'
    and name like 'avatars/' || auth.uid()::text || '-%'
  );
