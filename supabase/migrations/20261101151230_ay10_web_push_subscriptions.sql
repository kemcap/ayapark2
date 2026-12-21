create table if not exists public.ay10_push_subscriptions (
 id uuid primary key default gen_random_uuid(), site_id uuid not null references public.site_sites(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade, endpoint text not null unique,
 p256dh text not null, auth_key text not null, enabled boolean not null default true,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 constraint ay10_endpoint_https check (left(endpoint,8)='https://'),
 constraint ay10_p256dh_len check(length(p256dh) between 30 and 256),
 constraint ay10_auth_len check(length(auth_key) between 10 and 256));
create index if not exists ay10_push_site_idx on public.ay10_push_subscriptions(site_id,enabled);
alter table public.ay10_push_subscriptions enable row level security;
revoke all on public.ay10_push_subscriptions from anon;
grant select,insert,update,delete on public.ay10_push_subscriptions to authenticated;
create policy ay10_select_own on public.ay10_push_subscriptions for select to authenticated using (user_id=(select auth.uid()));
create policy ay10_insert_own on public.ay10_push_subscriptions for insert to authenticated with check (user_id=(select auth.uid()) and (exists(select 1 from public.site_resident_units ru join public.site_units su on su.id=ru.unit_id where su.site_id=ay10_push_subscriptions.site_id and ru.user_id=(select auth.uid()) and ru.active=true) or exists(select 1 from public.site_staff_memberships sm where sm.site_id=ay10_push_subscriptions.site_id and sm.user_id=(select auth.uid()))));
create policy ay10_update_own on public.ay10_push_subscriptions for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));
create policy ay10_delete_own on public.ay10_push_subscriptions for delete to authenticated using(user_id=(select auth.uid()));
