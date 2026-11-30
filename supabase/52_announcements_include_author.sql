-- Announcement emails go to their author too. Run after 51_user_update_columns.sql.
--
-- 50_semesters.sql left the admin who posted an announcement out of its
-- email, so they never saw what students received. Now they get a copy like
-- everyone else. Who else gets one is unchanged: admins and faculty always,
-- students only in the announcement's semester (decision 9). Still ordered by
-- id, so each announcement-<id>-<batch> idempotency key covers the same
-- people if the webhook fires twice. Service role only: it hands out email
-- addresses.
create or replace function public.announcement_recipients(p_announcement_id uuid)
returns table (email text)
language sql
stable
security definer
set search_path = ''
as $$
  select u.email
    from public.announcements a
    join public.users u on true
   where a.id = p_announcement_id
     and u.email is not null
     and (
       u.is_admin
       or exists (select 1 from public.faculty_directory fd where fd.email = lower(u.email))
       or exists (select 1 from public.semester_enrollments e
                   where e.semester_id = a.semester_id and e.user_id = u.id)
     )
   order by u.id;
$$;

revoke all on function public.announcement_recipients(uuid) from public, anon, authenticated;
grant execute on function public.announcement_recipients(uuid) to service_role;
