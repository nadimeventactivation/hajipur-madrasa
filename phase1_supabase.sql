-- =====================================================
-- হাজীপুর নূরে মদিনা মাদ্রাসা ও এতিমখানা
-- Phase 1: Foundation (profiles, roles, settings, notifications, logs, RLS)
-- Supabase -> SQL Editor -> New query -> paste -> Run
-- =====================================================

-- 1) PROFILES (every login user: admin / member / public)
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  full_name text,
  mobile text,
  photo_url text,
  role text not null default 'public' check (role in ('admin','member','public')),
  status text not null default 'active' check (status in ('active','inactive')),
  language text not null default 'bn' check (language in ('bn','en')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  created_by uuid
);

-- 2) Helper: is current user an active admin?
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin' and status = 'active'
  );
$$;

create or replace function public.is_member_or_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role in ('admin','member') and status = 'active'
  );
$$;

-- 3) Auto-create profile on signup.
--    The 2 admin emails become admin. Everyone else who signs up = public.
--    (Members are created by admin later, in Phase 2.)
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  assigned_role text := 'public';
begin
  if lower(new.email) in (
    'nadimeventactivation@gmail.com',
    'hazipur.n.m.m.a2021@gmail.com'
  ) then
    assigned_role := 'admin';
  end if;

  insert into public.profiles (id, email, full_name, mobile, role)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'full_name', ''),
    coalesce(new.raw_user_meta_data->>'mobile', ''),
    assigned_role
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- 4) Guard: normal users can NEVER change their own role/status/email
create or replace function public.guard_profile_update()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  new.updated_at := now();
  if not public.is_admin() then
    new.role := old.role;
    new.status := old.status;
    new.email := old.email;
  end if;
  return new;
end;
$$;

drop trigger if exists guard_profile_update on public.profiles;
create trigger guard_profile_update
  before update on public.profiles
  for each row execute function public.guard_profile_update();

-- 5) APP SETTINGS (madrasa info, contact, etc.)
create table if not exists public.app_settings (
  key text primary key,
  value jsonb not null default '{}'::jsonb,
  is_public boolean not null default false,
  updated_at timestamptz not null default now(),
  updated_by uuid
);

insert into public.app_settings (key, value, is_public) values
('madrasa', jsonb_build_object(
  'name_bn', 'হাজীপুর নূরে মদিনা মাদ্রাসা ও এতিমখানা',
  'name_en', 'Hajipur Nure Madina Madrasa & Orphanage',
  'address_bn', 'হাজীপুর, নবীনগর, ব্রাহ্মণবাড়িয়া',
  'address_en', 'Hajipur, Nabinagar, Brahmanbaria',
  'established', '2021-03-01',
  'email', 'hazipur.n.m.m.a2021@gmail.com',
  'phone', '',
  'intro_bn', '',
  'intro_en', ''
), true)
on conflict (key) do nothing;

-- 6) NOTIFICATIONS (admin + member only)
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title_bn text,
  title_en text,
  body_bn text,
  body_en text,
  type text default 'general',
  related_table text,
  related_id uuid,
  is_read boolean not null default false,
  created_at timestamptz not null default now(),
  created_by uuid
);
create index if not exists notifications_user_idx
  on public.notifications (user_id, is_read, created_at desc);

-- 7) ACTIVITY LOGS (append-only, never editable/deletable)
create table if not exists public.activity_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id),
  action text not null,
  related_table text,
  related_id uuid,
  description text,
  created_at timestamptz not null default now()
);
create index if not exists activity_logs_created_idx
  on public.activity_logs (created_at desc);

-- 8) ROW LEVEL SECURITY
alter table public.profiles enable row level security;
alter table public.app_settings enable row level security;
alter table public.notifications enable row level security;
alter table public.activity_logs enable row level security;

-- profiles
drop policy if exists "profiles_select_own_or_admin" on public.profiles;
create policy "profiles_select_own_or_admin" on public.profiles
  for select to authenticated
  using (id = auth.uid() or public.is_admin());

drop policy if exists "profiles_update_own_or_admin" on public.profiles;
create policy "profiles_update_own_or_admin" on public.profiles
  for update to authenticated
  using (id = auth.uid() or public.is_admin())
  with check (id = auth.uid() or public.is_admin());

drop policy if exists "profiles_delete_admin" on public.profiles;
create policy "profiles_delete_admin" on public.profiles
  for delete to authenticated
  using (public.is_admin());
-- (no insert policy: profiles are created only by the signup trigger)

-- app_settings
drop policy if exists "settings_read_public" on public.app_settings;
create policy "settings_read_public" on public.app_settings
  for select to anon, authenticated
  using (is_public = true or public.is_admin());

drop policy if exists "settings_admin_write" on public.app_settings;
create policy "settings_admin_write" on public.app_settings
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- notifications
drop policy if exists "notif_select_own_or_admin" on public.notifications;
create policy "notif_select_own_or_admin" on public.notifications
  for select to authenticated
  using (
    (user_id = auth.uid() and public.is_member_or_admin())
    or public.is_admin()
  );

drop policy if exists "notif_mark_read_own" on public.notifications;
create policy "notif_mark_read_own" on public.notifications
  for update to authenticated
  using (user_id = auth.uid() and public.is_member_or_admin())
  with check (user_id = auth.uid());

drop policy if exists "notif_admin_insert" on public.notifications;
create policy "notif_admin_insert" on public.notifications
  for insert to authenticated
  with check (public.is_admin());

-- activity_logs: admin can read + add, nobody can edit/delete
drop policy if exists "logs_admin_select" on public.activity_logs;
create policy "logs_admin_select" on public.activity_logs
  for select to authenticated
  using (public.is_admin());

drop policy if exists "logs_admin_insert" on public.activity_logs;
create policy "logs_admin_insert" on public.activity_logs
  for insert to authenticated
  with check (public.is_admin());

revoke update, delete on public.activity_logs from anon, authenticated;

-- 9) Storage bucket for profile photos & public images (public read)
insert into storage.buckets (id, name, public)
values ('public-media', 'public-media', true)
on conflict (id) do nothing;

drop policy if exists "public_media_read" on storage.objects;
create policy "public_media_read" on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'public-media');

drop policy if exists "public_media_admin_write" on storage.objects;
create policy "public_media_admin_write" on storage.objects
  for all to authenticated
  using (bucket_id = 'public-media' and public.is_admin())
  with check (bucket_id = 'public-media' and public.is_admin());

-- Private bucket for memos/bills (admin only) - used in Phase 2
insert into storage.buckets (id, name, public)
values ('private-docs', 'private-docs', false)
on conflict (id) do nothing;

drop policy if exists "private_docs_admin_all" on storage.objects;
create policy "private_docs_admin_all" on storage.objects
  for all to authenticated
  using (bucket_id = 'private-docs' and public.is_admin())
  with check (bucket_id = 'private-docs' and public.is_admin());

-- DONE
