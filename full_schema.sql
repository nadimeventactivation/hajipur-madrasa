-- =====================================================
-- হাজীপুর নূরে মদিনা মাদ্রাসা ও এতিমখানা
-- সম্পূর্ণ ডাটাবেস (সব মডিউলের টেবিল + নিরাপত্তা)
-- Supabase -> SQL Editor -> paste -> Run (একবারই)
-- নিয়ম: Admin = সব পারবে | Member = সব দেখবে, কিছু বদলাতে পারবে না |
--        সাধারণ আইডি = আর্থিক কিছু দেখবে না | আর্থিক রেকর্ড কেউ মুছতে পারবে না
-- =====================================================

create or replace function public.set_updated_at() returns trigger language plpgsql as $$
begin new.updated_at := now(); return new; end $$;

create or replace function public.is_active_user() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and status = 'active');
$$;
grant execute on function public.is_active_user() to authenticated;

-- ---------- আর্থিক ----------
create table if not exists public.opening_balances (
  fund text primary key check (fund in ('general','zakat')),
  amount numeric(14,2) not null default 0,
  as_of date not null default current_date,
  updated_at timestamptz not null default now(), updated_by uuid
);
insert into public.opening_balances (fund) values ('general'),('zakat') on conflict do nothing;

create table if not exists public.regular_members (
  id uuid primary key default gen_random_uuid(),
  serial_no bigint generated always as identity unique,
  full_name text not null,
  mobile text, address text, photo_url text,
  monthly_amount numeric(12,2) not null check (monthly_amount > 0),
  first_payment_date date not null,
  registered_on date not null default current_date,
  status text not null default 'active' check (status in ('active','inactive')),
  user_id uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), created_by uuid
);

create table if not exists public.contribution_payments (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.regular_members(id),
  amount numeric(12,2) not null check (amount > 0),
  paid_on date not null default current_date,
  period_start date not null,               -- কোন মাসিক সাইকেলের জমা
  method text not null default 'cash' check (method in ('cash','bank','mobile','other')),
  reference text, remarks text,
  status text not null default 'valid' check (status in ('valid','reversed')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), created_by uuid
);
create index if not exists cp_member_idx on public.contribution_payments (member_id, period_start);

create table if not exists public.extra_donations (
  id uuid primary key default gen_random_uuid(),
  donor_name text, is_anonymous boolean not null default false,
  show_donor_name boolean not null default false,   -- নাম প্রকাশের অনুমতি (Admin ঠিক করবেন)
  amount numeric(12,2) not null check (amount > 0),
  donated_on date not null default current_date,
  method text not null default 'cash' check (method in ('cash','bank','mobile','other')),
  purpose text, reference text, remarks text,
  status text not null default 'valid' check (status in ('valid','reversed')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), created_by uuid
);

-- যাকাত: সম্পূর্ণ আলাদা তহবিল
create table if not exists public.zakat_receipts (
  id uuid primary key default gen_random_uuid(),
  donor_name text, is_anonymous boolean not null default false,
  amount numeric(12,2) not null check (amount > 0),
  received_on date not null default current_date,
  method text not null default 'cash' check (method in ('cash','bank','mobile','other')),
  reference text, remarks text,
  status text not null default 'valid' check (status in ('valid','reversed')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), created_by uuid
);
create table if not exists public.zakat_expenses (
  id uuid primary key default gen_random_uuid(),
  amount numeric(12,2) not null check (amount > 0),
  spent_on date not null default current_date,
  beneficiary text, category text, purpose text, remarks text,
  status text not null default 'valid' check (status in ('valid','reversed')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), created_by uuid
);

create table if not exists public.expense_categories (
  id uuid primary key default gen_random_uuid(),
  name_bn text not null, name_en text,
  is_active boolean not null default true, created_at timestamptz not null default now()
);
insert into public.expense_categories (name_bn, name_en)
select * from (values
 ('মাদ্রাসা উন্নয়ন ও নির্মাণ','Development & Construction'),('শিক্ষক সম্মানী','Teacher Honorarium'),
 ('শিক্ষার্থী সহায়তা','Student Support'),('খাবার ও আপ্যায়ন','Food & Hospitality'),
 ('বিদ্যুৎ ও ইউটিলিটি','Electricity & Utilities'),('শিক্ষা উপকরণ','Educational Materials'),
 ('মেরামত ও রক্ষণাবেক্ষণ','Repair & Maintenance'),('পরিবহন','Transport'),
 ('চিকিৎসা ও জরুরি সহায়তা','Medical & Emergency'),('অন্যান্য','Other')) v(a,b)
where not exists (select 1 from public.expense_categories);

create table if not exists public.expenses (
  id uuid primary key default gen_random_uuid(),
  expense_date date not null default current_date,
  title text not null,
  category_id uuid references public.expense_categories(id),
  amount numeric(12,2) not null check (amount > 0),
  description text, memo_number text,
  method text not null default 'cash' check (method in ('cash','bank','mobile','other')),
  remarks text,
  status text not null default 'valid' check (status in ('valid','reversed')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), created_by uuid
);

create table if not exists public.documents (          -- মেমো/বিলের তথ্য (ফাইল থাকে private bucket-এ)
  id uuid primary key default gen_random_uuid(),
  related_table text, related_id uuid,
  storage_path text not null, file_name text, mime_type text,
  category text, doc_year int, doc_month int, remarks text,
  created_at timestamptz not null default now(), created_by uuid
);

create table if not exists public.monthly_closings (
  id uuid primary key default gen_random_uuid(),
  month_start date not null unique,
  opening_general numeric(14,2), closing_general numeric(14,2),
  opening_zakat numeric(14,2), closing_zakat numeric(14,2),
  note text, closed_at timestamptz not null default now(), closed_by uuid
);

create table if not exists public.transaction_corrections (
  id uuid primary key default gen_random_uuid(),
  table_name text not null, record_id uuid not null,
  action text not null check (action in ('correction','reversal')),
  old_data jsonb, new_data jsonb,
  reason text not null check (length(trim(reason)) > 0),
  created_at timestamptz not null default now(), created_by uuid
);

-- ---------- মাদ্রাসার তথ্য ----------
create table if not exists public.teacher_profiles (
  id uuid primary key default gen_random_uuid(),
  full_name text not null, photo_url text, designation text,
  qualification text, experience text, bio text, joined_on date,
  sort_order int not null default 0, is_active boolean not null default true,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), created_by uuid
);
create table if not exists public.student_profiles (
  id uuid primary key default gen_random_uuid(),
  full_name text not null, photo_url text, father_name text,
  class_name text, age int, admitted_on date, bio text, other_info text,
  is_orphan boolean not null default false,
  show_photo boolean not null default false,          -- ছবি প্রকাশের অনুমতি
  is_active boolean not null default true,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), created_by uuid
);
create table if not exists public.notices (
  id uuid primary key default gen_random_uuid(),
  title text not null, body text, published_on date not null default current_date,
  attachment_path text, is_active boolean not null default true,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), created_by uuid
);
create table if not exists public.gallery_items (
  id uuid primary key default gen_random_uuid(),
  kind text not null default 'photo' check (kind in ('photo','video')),
  url text not null, title text, activity text, caption text, item_year int,
  is_slide boolean not null default false, is_featured boolean not null default false,
  sort_order int not null default 0, is_active boolean not null default true,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), created_by uuid
);

-- ---------- ব্যাকআপ / সিঙ্ক ----------
create table if not exists public.sync_queue (
  id uuid primary key default gen_random_uuid(),
  table_name text not null, record_id uuid, op text not null,
  status text not null default 'pending' check (status in ('pending','done','failed')),
  attempts int not null default 0, last_error text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.google_sync_logs (
  id uuid primary key default gen_random_uuid(),
  table_name text, status text, message text, created_at timestamptz not null default now()
);

-- ---------- updated_at ----------
do $$ declare t text; begin
  foreach t in array array['regular_members','contribution_payments','extra_donations','zakat_receipts','zakat_expenses',
    'expenses','teacher_profiles','student_profiles','notices','gallery_items','sync_queue','opening_balances'] loop
    execute format('drop trigger if exists %I on public.%I', t||'_upd', t);
    execute format('create trigger %I before update on public.%I for each row execute function public.set_updated_at()', t||'_upd', t);
  end loop;
end $$;

-- ---------- নিরাপত্তা (RLS) ----------
-- আর্থিক টেবিল: Admin + Member দেখবে; শুধু Admin লিখবে; মোছা নিষিদ্ধ
do $$ declare t text; begin
  foreach t in array array['opening_balances','regular_members','contribution_payments','extra_donations','zakat_receipts',
    'zakat_expenses','expense_categories','expenses','documents','monthly_closings','transaction_corrections'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists %I on public.%I', t||'_read', t);
    execute format('drop policy if exists %I on public.%I', t||'_write', t);
    execute format('drop policy if exists %I on public.%I', t||'_upd', t);
    execute format('create policy %I on public.%I for select to authenticated using (public.is_member_or_admin())', t||'_read', t);
    execute format('create policy %I on public.%I for insert to authenticated with check (public.is_admin())', t||'_write', t);
    execute format('create policy %I on public.%I for update to authenticated using (public.is_admin()) with check (public.is_admin())', t||'_upd', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('grant select, insert, update on public.%I to authenticated', t);
    execute format('revoke delete on public.%I from authenticated', t);
  end loop;
end $$;
-- সংশোধনের ইতিহাস বদলানো যাবে না
revoke update on public.transaction_corrections from authenticated;
revoke update on public.monthly_closings from authenticated;

-- তথ্য টেবিল: লগইন করা সবাই দেখবে (সক্রিয় সারি), শুধু Admin লিখবে/মুছবে
do $$ declare t text; begin
  foreach t in array array['teacher_profiles','student_profiles','notices','gallery_items'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists %I on public.%I', t||'_read', t);
    execute format('drop policy if exists %I on public.%I', t||'_admin', t);
    execute format('create policy %I on public.%I for select to authenticated using (public.is_admin() or (is_active and public.is_active_user()))', t||'_read', t);
    execute format('create policy %I on public.%I for all to authenticated using (public.is_admin()) with check (public.is_admin())', t||'_admin', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
  end loop;
end $$;

-- সিঙ্ক টেবিল: শুধু Admin
do $$ declare t text; begin
  foreach t in array array['sync_queue','google_sync_logs'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists %I on public.%I', t||'_admin', t);
    execute format('create policy %I on public.%I for all to authenticated using (public.is_admin()) with check (public.is_admin())', t||'_admin', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('grant select, insert, update on public.%I to authenticated', t);
  end loop;
end $$;

-- ---------- তহবিলের সারাংশ (সাধারণ আইডি দেখলে সব শূন্য আসবে) ----------
create or replace view public.fund_summary with (security_invoker = true) as
select
  (select coalesce(amount,0) from public.opening_balances where fund='general') as opening_general,
  (select coalesce(sum(amount),0) from public.contribution_payments where status='valid') as regular_collection,
  (select coalesce(sum(amount),0) from public.extra_donations where status='valid') as extra_donation,
  (select coalesce(sum(amount),0) from public.expenses where status='valid') as total_expense,
  (select coalesce(amount,0) from public.opening_balances where fund='general')
   + (select coalesce(sum(amount),0) from public.contribution_payments where status='valid')
   + (select coalesce(sum(amount),0) from public.extra_donations where status='valid')
   - (select coalesce(sum(amount),0) from public.expenses where status='valid') as balance_general,
  (select coalesce(amount,0) from public.opening_balances where fund='zakat') as opening_zakat,
  (select coalesce(sum(amount),0) from public.zakat_receipts where status='valid') as zakat_received,
  (select coalesce(sum(amount),0) from public.zakat_expenses where status='valid') as zakat_spent,
  (select coalesce(amount,0) from public.opening_balances where fund='zakat')
   + (select coalesce(sum(amount),0) from public.zakat_receipts where status='valid')
   - (select coalesce(sum(amount),0) from public.zakat_expenses where status='valid') as balance_zakat;
grant select on public.fund_summary to authenticated;

-- ---------- মেমো/বিলের প্রাইভেট স্টোরেজ (শুধু Admin) ----------
insert into storage.buckets (id, name, public) values ('expense-documents','expense-documents',false) on conflict (id) do nothing;
drop policy if exists "expense_docs_admin" on storage.objects;
create policy "expense_docs_admin" on storage.objects for all to authenticated
  using (bucket_id = 'expense-documents' and public.is_admin())
  with check (bucket_id = 'expense-documents' and public.is_admin());

select 'OK' as result;
