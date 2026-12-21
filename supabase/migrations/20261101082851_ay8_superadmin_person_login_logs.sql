create or replace function public.ay8_person_login_logs(p_person uuid, p_limit integer default 100)
returns jsonb language plpgsql stable security definer set search_path = ''
as $fn$
declare v_user uuid; v_site uuid; v_last timestamptz; v_rows jsonb;
begin
 if auth.uid() is null or not public.ayapark_is_admin() then
   raise exception 'Nicht berechtigt' using errcode='42501';
 end if;
 select auth_user_id,site_id into v_user,v_site from public.ay3_persons where id=p_person;
 if not found then raise exception 'Person nicht gefunden'; end if;
 if v_user is null then return jsonb_build_object('last_login',null,'events','[]'::jsonb);end if;
 select last_sign_in_at into v_last from auth.users where id=v_user;
 select coalesce(jsonb_agg(to_jsonb(events) order by occurred_at desc),'[]'::jsonb)
 into v_rows
 from (
  select 'Anmeldung'::text as kind,s.created_at as occurred_at,'Sitzung begonnen'::text as details
  from auth.sessions s where s.user_id=v_user
  union all
  select 'Auth'::text,a.created_at,coalesce(a.payload->>'action',a.payload->>'type','Authentifizierung')::text
  from auth.audit_log_entries a where (a.payload->>'actor_id')=v_user::text
  union all
  select 'Aktion'::text,x.at,x.action::text
  from public.ay2_audit x where x.actor=v_user and x.site_id=v_site
  union all
  select 'Änderung'::text,y.happened_at,y.event_type::text
  from public.site_audit_events y where y.actor_user_id=v_user and y.site_id=v_site
 ) events
 where occurred_at is not null
 order by occurred_at desc
 limit least(greatest(coalesce(p_limit,100),1),500);
 return jsonb_build_object('last_login',v_last,'events',v_rows);
end
$fn$;
revoke all on function public.ay8_person_login_logs(uuid,integer) from public,anon;
grant execute on function public.ay8_person_login_logs(uuid,integer) to authenticated;
create or replace function public.ay8_person_last_logins()
returns jsonb language sql stable security definer set search_path = ''
as $fn$
 select case when (select auth.uid()) is not null and public.ayapark_is_admin()
 then coalesce((select jsonb_object_agg(p.id::text,u.last_sign_in_at)
  from public.ay3_persons p join auth.users u on u.id=p.auth_user_id
  where u.last_sign_in_at is not null),'{}'::jsonb)
 else '{}'::jsonb end
$fn$;
revoke all on function public.ay8_person_last_logins() from public,anon;
grant execute on function public.ay8_person_last_logins() to authenticated;
