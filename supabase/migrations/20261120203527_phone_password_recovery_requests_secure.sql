
-- Phone-only password recovery requests. No auth credentials are stored.
-- Private schema is not exposed through Supabase Data API.
create table if not exists ay_auth_private.recovery_requests (
 id uuid primary key default gen_random_uuid(),
 site_id uuid not null references public.site_sites(id),
 person_id uuid not null references public.ay3_persons(id),
 phone text not null check (phone ~ '^\+[1-9][0-9]{9,14}$'),
 status text not null default 'pending' check (status in ('pending','completed','rejected')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 push_claimed_at timestamptz,
 closed_at timestamptz,
 closed_by uuid references auth.users(id)
);
create unique index if not exists ay_recovery_one_pending_per_person
on ay_auth_private.recovery_requests(site_id,person_id) where status='pending';
create index if not exists ay_recovery_site_pending_recent
on ay_auth_private.recovery_requests(site_id,created_at desc) where status='pending';
alter table ay_auth_private.recovery_requests enable row level security;
revoke all on ay_auth_private.recovery_requests from public, anon, authenticated;

create or replace function public.ay_recovery_request_submit(p_site uuid,p_phone text)
returns uuid language plpgsql security definer set search_path='' as $fn$
declare v_person uuid;v_new uuid;
begin
 if p_phone is null or p_phone !~ '^\+[1-9][0-9]{9,14}$' then return null; end if;
 select c.person_id into v_person
 from ay_auth_private.phone_contacts c
 join public.ay3_persons p on p.id=c.person_id and p.site_id=c.site_id
 where c.site_id=p_site and c.phone=p_phone and c.active=true
   and c.verified_at is not null and p.archived_at is null and p.auth_user_id=c.user_id
 limit 1;
 if v_person is null then return null;end if;
 insert into ay_auth_private.recovery_requests(site_id,person_id,phone)
 values(p_site,v_person,p_phone)
 on conflict(site_id,person_id) where status='pending' do nothing
 returning id into v_new;
 return v_new;
end;$fn$;

create or replace function public.ay_recovery_request_list(p_site uuid,p_actor uuid)
returns jsonb language plpgsql security definer set search_path='' as $fn$
begin
 if not exists(select 1 from public.site_staff_memberships
   where site_id=p_site and user_id=p_actor and role='manager')
 then raise exception 'Access denied' using errcode='42501';end if;
 return jsonb_build_object(
   'open',(select count(*) from ay_auth_private.recovery_requests where site_id=p_site and status='pending'),
   'requests',coalesce((select jsonb_agg(to_jsonb(r) order by r.created_at desc)
     from (select q.id,q.person_id,q.phone,p.full_name,q.created_at,q.status
      from ay_auth_private.recovery_requests q
      join public.ay3_persons p on p.id=q.person_id and p.site_id=q.site_id
      where q.site_id=p_site and q.status='pending'
      order by q.created_at desc limit 50) r),'[]'::jsonb));
end;$fn$;

create or replace function public.ay_recovery_request_update(p_site uuid,p_actor uuid,p_id uuid,p_action text)
returns boolean language plpgsql security definer set search_path='' as $fn$
declare v_updated uuid;
begin
 if not exists(select 1 from public.site_staff_memberships
   where site_id=p_site and user_id=p_actor and role='manager')
 then raise exception 'Access denied' using errcode='42501';end if;
 if p_action not in ('completed','rejected') then raise exception 'Invalid action';end if;
 update ay_auth_private.recovery_requests
 set status=p_action,closed_at=now(),closed_by=p_actor,updated_at=now()
 where id=p_id and site_id=p_site and status='pending' returning id into v_updated;
 return v_updated is not null;
end;$fn$;

-- Claimed only by the internal, signed push sender, never by a normal client.
create or replace function public.ay_recovery_request_claim_push(p_id uuid)
returns uuid language plpgsql security definer set search_path='' as $fn$
declare v_site uuid;
begin
 update ay_auth_private.recovery_requests
 set push_claimed_at=now(),updated_at=now()
 where id=p_id and status='pending' and push_claimed_at is null
 and created_at>=now()-interval '5 minutes'
 returning site_id into v_site;
 return v_site;
end;$fn$;

revoke all on function public.ay_recovery_request_submit(uuid,text) from public,anon,authenticated;
revoke all on function public.ay_recovery_request_list(uuid,uuid) from public,anon,authenticated;
revoke all on function public.ay_recovery_request_update(uuid,uuid,uuid,text) from public,anon,authenticated;
revoke all on function public.ay_recovery_request_claim_push(uuid) from public,anon,authenticated;
grant execute on function public.ay_recovery_request_submit(uuid,text) to service_role;
grant execute on function public.ay_recovery_request_list(uuid,uuid) to service_role;
grant execute on function public.ay_recovery_request_update(uuid,uuid,uuid,text) to service_role;
grant execute on function public.ay_recovery_request_claim_push(uuid) to service_role;

