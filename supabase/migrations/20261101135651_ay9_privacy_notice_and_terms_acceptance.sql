create table if not exists public.ay9_privacy_acceptances (
 id bigint generated always as identity primary key,
 user_id uuid not null references auth.users(id) on delete cascade,
 document_version text not null,
 notice_acknowledged boolean not null default true,
 terms_accepted boolean not null default true,
 language text not null check (language in ('tr','de','en')),
 accepted_at timestamptz not null default now(),
 constraint ay9_valid_version check (document_version='1.1'),
 constraint ay9_both_true check (notice_acknowledged and terms_accepted),
 unique(user_id,document_version)
);
alter table public.ay9_privacy_acceptances enable row level security;
revoke all on public.ay9_privacy_acceptances from anon;
grant select,insert on public.ay9_privacy_acceptances to authenticated;
grant usage,select on sequence public.ay9_privacy_acceptances_id_seq to authenticated;
create policy "ay9_users_read_own" on public.ay9_privacy_acceptances for select to authenticated using (user_id=(select auth.uid()));
create policy "ay9_users_accept_own" on public.ay9_privacy_acceptances for insert to authenticated with check (user_id=(select auth.uid()) and document_version='1.1' and notice_acknowledged and terms_accepted);

