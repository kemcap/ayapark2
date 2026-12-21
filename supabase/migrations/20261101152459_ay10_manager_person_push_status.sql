create or replace function public.ay10_person_push_status(p_site uuid)
returns table(person_id uuid, active_devices bigint, last_enabled_at timestamptz)
language sql security definer set search_path = public, pg_temp
as $$
 select p.id,count(s.id)::bigint,max(s.updated_at)
 from public.ay3_persons p
 left join public.ay10_push_subscriptions s on s.user_id=p.auth_user_id and s.site_id=p_site and s.enabled=true
 where p.site_id=p_site
 and exists(select 1 from public.site_staff_memberships m where m.site_id=p_site and m.user_id=auth.uid() and m.role='manager')
 group by p.id
$$;
revoke all on function public.ay10_person_push_status(uuid) from public,anon;
grant execute on function public.ay10_person_push_status(uuid) to authenticated;
