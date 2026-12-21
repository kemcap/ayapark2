create table if not exists public.ay10_push_deliveries (
 subscription_id uuid not null references public.ay10_push_subscriptions(id) on delete cascade,
 announcement_id uuid not null references public.ay2_announcements(id) on delete cascade,
 revision integer not null,
 delivered_at timestamptz,
 last_error text,
 attempted_at timestamptz not null default now(),
 primary key(subscription_id,announcement_id,revision)
);
alter table public.ay10_push_deliveries enable row level security;
revoke all on public.ay10_push_deliveries from anon,authenticated;
create index if not exists ay10_push_delivery_announcement on public.ay10_push_deliveries(announcement_id,revision);

