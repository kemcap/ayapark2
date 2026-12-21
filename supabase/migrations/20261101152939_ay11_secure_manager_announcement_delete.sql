create or replace function public.ay11_delete_announcement(p_site uuid,p_announcement uuid)
returns boolean language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if auth.uid() is null or not exists(select 1 from public.site_staff_memberships where site_id=p_site and user_id=auth.uid() and role='manager') then raise exception 'access_denied'; end if;
 if not exists(select 1 from public.ay2_announcements where id=p_announcement and site_id=p_site) then raise exception 'announcement_not_found'; end if;
 delete from public.ay3_acknowledgements where announcement_id=p_announcement;
 delete from public.ay2_announcements where id=p_announcement and site_id=p_site;
 return true;
end $$;
revoke all on function public.ay11_delete_announcement(uuid,uuid) from public,anon;
grant execute on function public.ay11_delete_announcement(uuid,uuid) to authenticated;
