-- লগইন ছাড়া সবাই সাধারণ তথ্য দেখতে পারবে; আর্থিক তথ্য আগের মতোই বন্ধ
grant usage on schema public to anon;
grant select on public.teacher_profiles, public.notices, public.gallery_items to anon;

drop policy if exists teacher_anon on public.teacher_profiles;
create policy teacher_anon on public.teacher_profiles for select to anon using (is_active);
drop policy if exists notices_anon on public.notices;
create policy notices_anon on public.notices for select to anon using (is_active);
drop policy if exists gallery_anon on public.gallery_items;
create policy gallery_anon on public.gallery_items for select to anon using (is_active);

-- শিক্ষার্থী: ছবি শুধু অনুমতি থাকলে দেখা যাবে। মূল টেবিল শুধু Admin পড়বে।
drop policy if exists student_profiles_read on public.student_profiles;
create policy student_profiles_read on public.student_profiles for select to authenticated using (public.is_admin());
revoke all on public.student_profiles from anon;

create or replace view public.students_public with (security_invoker = false) as
select id, full_name,
       case when show_photo then photo_url end as photo_url,
       father_name, class_name, age, admitted_on, bio, other_info, is_orphan
from public.student_profiles where is_active;
grant select on public.students_public to anon, authenticated;

select 'OK' as result;
