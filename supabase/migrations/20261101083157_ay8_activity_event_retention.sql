create table if not exists public.ay8_user_events(
 id bigint generated always as identity primary key,
 site_id uuid not null references public.site_sites(id),
 actor_user_id uuid not null,
 event_type text not null check (event_type in ('app_open','page_view','app_logout')),
 page text,
 occurred_at timestamptz not null default now()
);
create index if not exists ay8_user_events_actor_at_idx on public.ay8_user_events(actor_user_id,occurred_at desc);
alter table public.ay8_user_events enable row level security;
revoke all on public.ay8_user_events from public,anon,authenticated;
create or replace function public.ay8_record_app_event(p_site uuid,p_event text,p_page text default null)
returns void language plpgsql security definer set search_path=''
as $fn$
begin
 if auth.uid() is null or p_event not in ('app_open','page_view','app_logout') then
  raise exception 'Ungültiges Ereignis' using errcode='42501';
 end if;
 if not exists(select 1 from public.site_staff_memberships where site_id=p_site and user_id=auth.uid())
 and not exists(select 1 from public.site_resident_units where user_id=auth.uid() and active=true and unit_id in (select id from public.site_units where site_id=p_site))
 then raise exception 'Keine Berechtigung' using errcode='42501'; end if;
 if p_page is not null and (length(p_page)>60 or p_page !~ '^[a-z0-9_-]+$') then
  raise exception 'Ungültiger Bereich';
 end if;
 insert into public.ay8_user_events(site_id,actor_user_id,event_type,page)
 values (p_site,auth.uid(),p_event,case when p_event='page_view' then p_page else null end);
 delete from public.ay8_user_events where occurred_at<now()-interval '365 days';
end $fn$;
revoke all on function public.ay8_record_app_event(uuid,text,text) from public,anon;
grant execute on function public.ay8_record_app_event(uuid,text,text) to authenticated;
