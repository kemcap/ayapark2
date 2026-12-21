create or replace function public.ay12_admin_activity_feed(p_site uuid,p_limit int default 100)
returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
declare result jsonb;
begin
 if not ay2_private.can(p_site,'admin') then raise exception 'access_denied' using errcode='42501'; end if;
 select coalesce(jsonb_agg(to_jsonb(t) order by t.at desc,t.id desc),'[]'::jsonb) into result from (
 select x.id,x.at,x.user_id,coalesce((select p.full_name from public.ay3_persons p where p.site_id=p_site and p.auth_user_id=x.user_id order by p.id limit 1),'Kullanıcı') as actor_name,x.kind,x.action from (
 select a.id,a.at,a.actor as user_id,'audit'::text as kind,a.action from public.ay2_audit a where a.site_id=p_site
 union all
 select ev.id,ev.occurred_at,ev.actor_user_id,'event'::text,ev.event_type from public.ay8_user_events ev where ev.site_id=p_site
 ) x order by x.at desc,x.id desc limit least(greatest(p_limit,1),200)
 ) t;
 return result;
end $$;
revoke all on function public.ay12_admin_activity_feed(uuid,int) from public,anon;
grant execute on function public.ay12_admin_activity_feed(uuid,int) to authenticated;
