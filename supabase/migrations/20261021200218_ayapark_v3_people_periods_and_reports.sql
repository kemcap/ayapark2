-- V3 extends only the isolated ay2/ay3 workspace. Legacy live tables stay unchanged.
create table public.ay3_persons (
 id uuid primary key default gen_random_uuid(),site_id uuid not null references public.site_sites(id),
 full_name text not null check(length(btrim(full_name)) between 1 and 150),first_name text not null default '',last_name text not null default '',
 phone text not null default '' check(length(phone)<=60),email text not null default '' check(length(email)<=254),
 language text not null default 'tr' check(language in ('tr','de','en','fr','ru','other')),notes text not null default '' check(length(notes)<=5000),
 auth_user_id uuid references auth.users(id),created_at timestamptz not null default now(),unique(id,site_id),unique(site_id,auth_user_id)
);
create table public.ay3_links (
 id uuid primary key default gen_random_uuid(),site_id uuid not null references public.site_sites(id),unit_id uuid not null,person_id uuid not null,
 role text not null check(role in ('owner','tenant','representative')),starts_on date not null,ends_on date,
 responsibility text not null default '' check(length(responsibility)<=1000),primary_contact boolean not null default false,
 check(ends_on is null or ends_on>=starts_on),unique(id,site_id),
 foreign key(unit_id,site_id) references public.site_units(id,site_id),foreign key(person_id,site_id) references public.ay3_persons(id,site_id)
);
create index ay3_links_unit on public.ay3_links(site_id,unit_id,starts_on,ends_on);
create index ay3_links_person on public.ay3_links(person_id);
alter table public.ay2_charges add column person_id uuid,add column link_id uuid,add column period_from date,add column period_to date;
alter table public.ay2_charges add foreign key(person_id,site_id) references public.ay3_persons(id,site_id),add foreign key(link_id,site_id) references public.ay3_links(id,site_id),add check(period_to is null or period_from is null or period_to>=period_from);
create index ay3_charges_person on public.ay2_charges(person_id);
alter table public.ay2_entries add column sender_name text not null default '' check(length(sender_name)<=150),add column sender_iban text not null default '' check(length(sender_iban)<=40),add column unit_hint text not null default '' check(length(unit_hint)<=10);
create table public.ay3_credits (
 id uuid primary key default gen_random_uuid(),site_id uuid not null references public.site_sites(id),entry_id uuid not null,unit_id uuid not null,person_id uuid not null,
 cents bigint not null check(cents>0 and cents<=900000000000),request_id uuid not null,created_by uuid not null references auth.users(id),created_at timestamptz not null default now(),void_reason text,
 unique(site_id,request_id),foreign key(entry_id,site_id) references public.ay2_entries(id,site_id),foreign key(unit_id,site_id) references public.site_units(id,site_id),foreign key(person_id,site_id) references public.ay3_persons(id,site_id)
);
create table public.ay3_match_rules (
 id uuid primary key default gen_random_uuid(),site_id uuid not null references public.site_sites(id),unit_id uuid not null,person_id uuid not null,
 alias text not null default '' check(length(alias)<=150),iban text not null default '' check(length(iban)<=40),
 created_by uuid not null references auth.users(id),check(length(alias)>=4 or length(iban)>=15),
 foreign key(unit_id,site_id) references public.site_units(id,site_id),foreign key(person_id,site_id) references public.ay3_persons(id,site_id)
);
create table public.ay3_providers (
 id uuid primary key default gen_random_uuid(),site_id uuid not null references public.site_sites(id),name text not null check(length(name) between 1 and 150),
 category text not null check(length(category) between 1 and 80),contact text not null default '',phone text not null default '',email text not null default '',
 status text not null default 'preferred' check(status in ('preferred','backup','avoid')),created_by uuid not null references auth.users(id),unique(id,site_id)
);
create table public.ay3_provider_notes (
 id uuid primary key default gen_random_uuid(),site_id uuid not null references public.site_sites(id),provider_id uuid not null,
 body text not null check(length(body) between 1 and 5000),visit_on date,created_by uuid not null references auth.users(id),author_label text not null,created_at timestamptz not null default now(),
 foreign key(provider_id,site_id) references public.ay3_providers(id,site_id)
);
alter table public.ay2_announcements add column priority text not null default 'normal' check(priority in ('normal','important','urgent')),
 add column starts_at timestamptz,add column ends_at timestamptz,add column author_label text not null default 'Yönetim',
 add column updated_by uuid references auth.users(id),add column updated_at timestamptz,add column revision integer not null default 1,
 add check(ends_at is null or starts_at is null or ends_at>starts_at);
create table public.ay3_acknowledgements (
 site_id uuid not null references public.site_sites(id),announcement_id uuid not null references public.ay2_announcements(id),user_id uuid not null references auth.users(id),revision int not null,at timestamptz not null default now(),primary key(announcement_id,user_id,revision)
);
create function ay2_private.own_person(p uuid) returns boolean language sql stable security definer set search_path='' as $$
 select auth.uid() is not null and exists(select 1 from public.ay3_persons where id=p and auth_user_id=auth.uid());
$$;
revoke all on function ay2_private.own_person(uuid) from public,anon;grant execute on function ay2_private.own_person(uuid) to authenticated;
drop policy ay2_charges_read on public.ay2_charges;
create policy ay2_charges_read on public.ay2_charges for select to authenticated using(ay2_private.can(site_id,'finance') or ay2_private.own_person(person_id));
create or replace function ay2_private.view_charge(c uuid) returns boolean language sql stable security definer set search_path='' as $$
 select auth.uid() is not null and exists(select 1 from public.ay2_charges x where x.id=c and (ay2_private.can(x.site_id,'finance') or ay2_private.own_person(x.person_id)));
$$;
drop policy ay2_announcements_read on public.ay2_announcements;
create policy ay2_announcements_read on public.ay2_announcements for select to authenticated using(ay2_private.view_site(site_id) and (ay2_private.can(site_id,'announcements') or (published and (starts_at is null or starts_at<=now()) and (ends_at is null or ends_at>now()))));
DO $block$ declare t text;begin
 foreach t in array array['ay3_persons','ay3_links','ay3_credits','ay3_match_rules','ay3_providers','ay3_provider_notes','ay3_acknowledgements'] loop
 execute format('alter table public.%I enable row level security',t);execute format('revoke all on public.%I from public,anon,authenticated',t);execute format('grant select on public.%I to authenticated',t);
 end loop;end $block$;
create policy ay3_persons_read on public.ay3_persons for select to authenticated using(ay2_private.can(site_id,'people'));
create policy ay3_links_read on public.ay3_links for select to authenticated using(ay2_private.can(site_id,'people') or ay2_private.can(site_id,'finance') or ay2_private.own_person(person_id));
create policy ay3_credits_read on public.ay3_credits for select to authenticated using(ay2_private.can(site_id,'finance') or ay2_private.own_person(person_id));
create policy ay3_rules_read on public.ay3_match_rules for select to authenticated using(ay2_private.can(site_id,'finance'));
create policy ay3_providers_read on public.ay3_providers for select to authenticated using(ay2_private.can(site_id,'people'));
create policy ay3_provider_notes_read on public.ay3_provider_notes for select to authenticated using(ay2_private.can(site_id,'people'));
create policy ay3_ack_read on public.ay3_acknowledgements for select to authenticated using(user_id=(select auth.uid()) or ay2_private.can(site_id,'announcements'));

-- Aggregate-only reader: no names, references, IBANs or raw descriptions returned.
create function ay2_private.financial_summary(s uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
 begin
 if auth.uid() is null or not ay2_private.view_site(s) then raise exception 'Giriş gerekli.' using errcode='42501';end if;
 return jsonb_build_object('source_last_date',(select max(booked_on) from public.ay2_entries where site_id=s),
 'opening_cents',(select opening_cents from public.ay2_settings where site_id=s and initialized),
 'balance_cents',(select opening_cents+coalesce((select sum(cents) from public.ay2_entries where site_id=s),0) from public.ay2_settings where site_id=s and initialized),
 'days',coalesce((select jsonb_agg(jsonb_build_object('date',d.booked_on,'income_cents',d.inc,'expense_cents',d.exp,'categories',d.cats) order by d.booked_on) from (
 select booked_on,sum(inc) inc,sum(exp) exp,jsonb_object_agg(category,exp) cats from (
 select e.booked_on,e.category,coalesce(sum(e.cents) filter(where e.cents>0),0) inc,coalesce(-sum(e.cents) filter(where e.cents<0),0) exp
 from public.ay2_entries e where e.site_id=s and e.reversal_of is null and e.category<>'Transfer' and not exists(select 1 from public.ay2_entries r where r.reversal_of=e.id)
 group by e.booked_on,e.category) bycat group by booked_on) d),'[]'::jsonb));end;
$$;
revoke all on function ay2_private.financial_summary(uuid) from public,anon;grant execute on function ay2_private.financial_summary(uuid) to authenticated;
create function public.ay3_financial_summary(p_site uuid) returns jsonb language sql stable security invoker set search_path='' as $$select ay2_private.financial_summary(p_site);$$;
revoke all on function public.ay3_financial_summary(uuid) from public,anon;grant execute on function public.ay3_financial_summary(uuid) to authenticated;

alter function ay2_private.command(uuid,text,jsonb) rename to command_v2;
-- The legacy implementation is no longer directly callable by clients.
revoke all on function ay2_private.command_v2(uuid,text,jsonb) from public,anon,authenticated;
create function ay2_private.command(s uuid,act text,p jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare ident uuid;pid uuid;uid uuid;l public.ay3_links;c public.ay2_charges;e public.ay2_entries;cr public.ay3_credits;
 need text;res jsonb;label text;amount bigint;available bigint;used bigint;previous uuid;item jsonb;filtered jsonb:='[]'::jsonb;duplicates int:=0;start_date date;end_date date;created timestamptz:=now();
begin
 if auth.uid() is null then raise exception 'Giriş gerekli.' using errcode='42501';end if;
 if act='acknowledge' then
  if not ay2_private.view_site(s) then raise exception 'Yetkiniz yok.' using errcode='42501';end if;
  insert into public.ay3_acknowledgements(site_id,announcement_id,user_id,revision)
  select s,id,auth.uid(),revision from public.ay2_announcements where site_id=s and id=(p->>'id')::uuid and published and (starts_at is null or starts_at<=now()) and (ends_at is null or ends_at>now()) on conflict do nothing;
  return jsonb_build_object('ok',true);
 end if;
 need:=case when act in ('person','link','end_link','switch_tenant','provider','provider_note') then 'people' when act='announcement' then 'announcements' when act='match_rule' then 'finance' else null end;
 if need is not null and not ay2_private.can(s,need) then raise exception 'Bu işlem için yetkiniz yok.' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(s::text,0));
 if act='person' then
  if length(btrim(coalesce(p->>'first_name','')))=0 or length(btrim(coalesce(p->>'last_name','')))=0 then raise exception 'Ad ve soyad gerekli.';end if;
  ident:=nullif(p->>'person_id','')::uuid;
  if nullif(p->>'auth_user_id','') is not null and not ay2_private.can(s,'admin') then raise exception 'Hesap bağlantısını yalnızca Süper Admin yapabilir.';end if;
  uid:=nullif(p->>'auth_user_id','')::uuid;
  if uid is not null and not exists(select 1 from public.site_resident_units r join public.site_units u on u.id=r.unit_id where u.site_id=s and r.user_id=uid and r.active) then raise exception 'Bu siteye kayıtlı bir kullanıcı seçin.';end if;
  if ident is null then
   insert into public.ay3_persons(site_id,full_name,first_name,last_name,phone,email,language,notes,auth_user_id) values(s,btrim((p->>'first_name')||' '||(p->>'last_name')),p->>'first_name',p->>'last_name',coalesce(p->>'phone',''),coalesce(p->>'email',''),coalesce(p->>'language','tr'),coalesce(p->>'notes',''),uid) returning id into ident;
  else
   update public.ay3_persons set full_name=btrim((p->>'first_name')||' '||(p->>'last_name')),first_name=p->>'first_name',last_name=p->>'last_name',phone=coalesce(p->>'phone',''),email=coalesce(p->>'email',''),language=coalesce(p->>'language','tr'),notes=coalesce(p->>'notes',''),auth_user_id=case when ay2_private.can(s,'admin') then uid else auth_user_id end where site_id=s and id=ident;
   if not found then raise exception 'Kişi bulunamadı.';end if;
  end if;
  if nullif(p->>'unit_id','') is not null then perform ay2_private.command(s,'link',p||jsonb_build_object('person_id',ident));end if;
 elsif act='link' then
  pid:=(p->>'person_id')::uuid;uid:=(p->>'unit_id')::uuid;start_date:=(p->>'starts_on')::date;end_date:=nullif(p->>'ends_on','')::date;
  if end_date is not null and end_date<start_date then raise exception 'Tarih aralığını kontrol edin.';end if;
  if start_date is null then raise exception 'Başlangıç tarihi gerekli.';end if;
  if p->>'role' in ('tenant','representative') and not exists(select 1 from public.ay3_links where site_id=s and unit_id=uid and role='owner' and starts_on<=start_date and (ends_on is null or ends_on>=coalesce(end_date,start_date))) then raise exception 'Önce ev sahibini ekleyin.';end if;
  if exists(select 1 from public.ay3_links where site_id=s and unit_id=uid and person_id=pid and role=p->>'role' and daterange(starts_on,ends_on,'[]')&&daterange(start_date,end_date,'[]')) then raise exception 'Bu kişi zaten bu dönem için bağlı.';end if;
  if p->>'role'='tenant' and exists(select 1 from public.ay3_links where site_id=s and unit_id=uid and role='tenant' and daterange(starts_on,ends_on,'[]')&&daterange(start_date,end_date,'[]')) then raise exception 'Bu tarihlerde başka bir kiracı var. Sakin değiştir seçeneğini kullanın.';end if;
  insert into public.ay3_links(site_id,person_id,unit_id,role,starts_on,ends_on,responsibility,primary_contact) values(s,pid,uid,p->>'role',start_date,end_date,coalesce(p->>'responsibility',''),coalesce((p->>'primary_contact')::boolean,false)) returning id into ident;
 elsif act='end_link' then
  select * into l from public.ay3_links where site_id=s and id=(p->>'id')::uuid;
  if l.role='owner' and exists(select 1 from public.ay3_links t where t.site_id=s and t.unit_id=l.unit_id and t.role in ('tenant','representative') and (t.ends_on is null or t.ends_on>(p->>'ends_on')::date)) and not exists(select 1 from public.ay3_links o where o.site_id=s and o.unit_id=l.unit_id and o.role='owner' and o.id<>l.id and o.starts_on<=(p->>'ends_on')::date+1 and o.ends_on is null) then raise exception 'Önce yeni ev sahibini ekleyin veya diğer bağlantıları bitirin.';end if;
  update public.ay3_links set ends_on=(p->>'ends_on')::date where site_id=s and id=(p->>'id')::uuid returning id into ident;
  if not found then raise exception 'Bağlantı bulunamadı.';end if;
 elsif act='switch_tenant' then
  if not coalesce((p->>'confirmation')::boolean,false) then raise exception 'Onay gerekli.';end if;
  select * into l from public.ay3_links where site_id=s and id=(p->>'id')::uuid and role='tenant' for update;
  if not found or l.ends_on is not null then raise exception 'Aktif kiracı bulunamadı.';end if;
  end_date:=(p->>'ends_on')::date;start_date:=(p->>'starts_on')::date;
  if end_date is null or start_date is null or start_date<=end_date then raise exception 'Yeni başlangıç çıkış tarihinden sonra olmalı.';end if;
  update public.ay3_links set ends_on=end_date where id=l.id;
  if nullif(p->>'person_id','') is null then res:=ay2_private.command(s,'person',(p-'unit_id'-'person_id'-'id')||jsonb_build_object('language','tr'));p:=p||jsonb_build_object('person_id',res->>'id');end if;
  res:=ay2_private.command(s,'link',p||jsonb_build_object('role','tenant','unit_id',l.unit_id,'ends_on',null));ident:=(res->>'id')::uuid;
 elsif act='announcement' then
  select coalesce(nullif(raw_user_meta_data->>'full_name',''),nullif(raw_user_meta_data->>'name',''),'Yönetim') into label from auth.users where id=auth.uid();
  ident:=nullif(p->>'id','')::uuid;
  if ident is null then
   insert into public.ay2_announcements(site_id,title,body,published,priority,starts_at,ends_at,author_label,created_by) values(s,p->>'title',p->>'body',coalesce((p->>'published')::boolean,false),coalesce(p->>'priority','normal'),nullif(p->>'starts_at','')::timestamptz,nullif(p->>'ends_at','')::timestamptz,coalesce(label,'Yönetim'),auth.uid()) returning id into ident;
  else
   update public.ay2_announcements set title=p->>'title',body=p->>'body',published=coalesce((p->>'published')::boolean,false),priority=coalesce(p->>'priority','normal'),starts_at=nullif(p->>'starts_at','')::timestamptz,ends_at=nullif(p->>'ends_at','')::timestamptz,updated_by=auth.uid(),updated_at=now(),revision=revision+1 where site_id=s and id=ident;
   if not found then raise exception 'Duyuru bulunamadı.';end if;
  end if;
 elsif act='provider' then
  ident:=nullif(p->>'id','')::uuid;
  if ident is null then insert into public.ay3_providers(site_id,name,category,contact,phone,email,status,created_by) values(s,p->>'name',p->>'category',coalesce(p->>'contact',''),coalesce(p->>'phone',''),coalesce(p->>'email',''),coalesce(p->>'status','preferred'),auth.uid()) returning id into ident;
  else update public.ay3_providers set name=p->>'name',category=p->>'category',contact=coalesce(p->>'contact',''),phone=coalesce(p->>'phone',''),email=coalesce(p->>'email',''),status=p->>'status' where site_id=s and id=ident;if not found then raise exception 'Kayıt bulunamadı.';end if;end if;
 elsif act='provider_note' then
  select coalesce(nullif(raw_user_meta_data->>'full_name',''),'Yönetim') into label from auth.users where id=auth.uid();
  insert into public.ay3_provider_notes(site_id,provider_id,body,visit_on,created_by,author_label) values(s,(p->>'provider_id')::uuid,p->>'body',nullif(p->>'visit_on','')::date,auth.uid(),coalesce(label,'Yönetim')) returning id into ident;
 elsif act='match_rule' then
  if not exists(select 1 from public.ay3_links where site_id=s and unit_id=(p->>'unit_id')::uuid and person_id=(p->>'person_id')::uuid) then raise exception 'Kişi bu daireye bağlı değil.';end if;
  insert into public.ay3_match_rules(site_id,unit_id,person_id,alias,iban,created_by) values(s,(p->>'unit_id')::uuid,(p->>'person_id')::uuid,btrim(coalesce(p->>'alias','')),upper(replace(coalesce(p->>'iban',''),' ','')),auth.uid()) returning id into ident;
 elsif act in ('credit','void_credit','bind_charge','classify_entry') then
  if not ay2_private.can(s,'finance') then raise exception 'Bu işlem için yetkiniz yok.' using errcode='42501';end if;
  if act='classify_entry' then
   if p->>'category' is null or length(p->>'category') not between 1 and 80 then raise exception 'Kategori seçin.';end if;
   update public.ay2_entries set category=p->>'category' where site_id=s and id=(p->>'id')::uuid returning id into ident;
   if not found then raise exception 'Kayıt bulunamadı.';end if;
  elsif act='credit' then
   select * into cr from public.ay3_credits where site_id=s and request_id=(p->>'request_id')::uuid;
   if found then
    if cr.entry_id is distinct from (p->>'entry_id')::uuid or cr.person_id is distinct from (p->>'person_id')::uuid or cr.unit_id is distinct from (p->>'unit_id')::uuid or cr.cents is distinct from (p->>'cents')::bigint then raise exception 'Bu istek farklı değerlerle kaydedildi.';end if;
    return jsonb_build_object('id',cr.id,'already_recorded',true);
   end if;
   select * into e from public.ay2_entries where site_id=s and id=(p->>'entry_id')::uuid;
   if not found or e.cents<0 or e.reversal_of is not null or exists(select 1 from public.ay2_entries where reversal_of=e.id) then raise exception 'Geçerli tahsilat bulunamadı.';end if;
   if not exists(select 1 from public.ay3_links where site_id=s and unit_id=(p->>'unit_id')::uuid and person_id=(p->>'person_id')::uuid) then raise exception 'Kişi bu daireye bağlı değil.';end if;
   select e.cents-coalesce((select sum(cents) from public.ay2_allocations where entry_id=e.id and void_reason is null),0)-coalesce((select sum(cents) from public.ay3_credits where entry_id=e.id and void_reason is null),0) into available;
   amount:=(p->>'cents')::bigint;if amount is null or amount<=0 or amount>available then raise exception 'Tutar ödeme bakiyesini aşıyor.';end if;
   insert into public.ay3_credits(site_id,entry_id,unit_id,person_id,cents,request_id,created_by) values(s,e.id,(p->>'unit_id')::uuid,(p->>'person_id')::uuid,amount,(p->>'request_id')::uuid,auth.uid()) returning id into ident;
  elsif act='void_credit' then
   if length(btrim(coalesce(p->>'reason','')))<3 then raise exception 'Gerekçe gerekli.';end if;
   update public.ay3_credits set void_reason=p->>'reason' where site_id=s and id=(p->>'id')::uuid and void_reason is null returning id into ident;
   if not found then raise exception 'Guthaben bulunamadı.';end if;
  else
   select * into c from public.ay2_charges where site_id=s and id=(p->>'id')::uuid;
   if not found or c.person_id is not null then raise exception 'Sorumlu kişi zaten belirlenmiş.';end if;
   select * into l from public.ay3_links where site_id=s and id=(p->>'link_id')::uuid and unit_id=c.unit_id;
   if not found then raise exception 'Daireye bağlı kişi seçin.';end if;
   update public.ay2_charges set person_id=l.person_id,link_id=l.id where id=c.id;ident:=c.id;
  end if;
 else
  if act='import' then
   if not ay2_private.can(s,'import') then raise exception 'Bu işlem için yetkiniz yok.' using errcode='42501';end if;
   if jsonb_typeof(p->'entries') is distinct from 'array' or jsonb_array_length(p->'entries') not between 1 and 2000 then raise exception '1–2000 hareket gerekli.';end if;
   for item in select value from jsonb_array_elements(p->'entries') loop
    if exists(select 1 from public.ay2_entries where site_id=s and booked_on=(item->>'date')::date and cents=(item->>'cents')::bigint and bank_reference=coalesce(item->>'reference','') and (description=btrim(item->>'desc') or coalesce(item->>'reference','')<>'')) then duplicates:=duplicates+1;
    else filtered:=filtered||jsonb_build_array(item);end if;
   end loop;
   if jsonb_array_length(filtered)=0 then return jsonb_build_object('inserted',0,'duplicates',duplicates);end if;
   res:=ay2_private.command_v2(s,act,p||jsonb_build_object('entries',filtered));
   for item in select value from jsonb_array_elements(filtered) loop
    update public.ay2_entries set sender_name=coalesce(item->>'counterparty',''),sender_iban=coalesce(item->>'iban',''),unit_hint=coalesce(item->>'unit_hint','') where site_id=s and booked_on=(item->>'date')::date and cents=(item->>'cents')::bigint and bank_reference=coalesce(item->>'reference','') and description=btrim(item->>'desc') and batch_id in (select id from public.ay2_batches where site_id=s and digest=p->>'digest');
   end loop;
   return res||jsonb_build_object('duplicates',coalesce((res->>'duplicates')::int,0)+duplicates);
  end if;
  if act='allocate' then
   select * into e from public.ay2_entries where site_id=s and id=(p->>'entry_id')::uuid;
   select coalesce(sum(cents),0) into used from public.ay3_credits where entry_id=e.id and void_reason is null;
   if used>0 and (p->>'cents')::bigint>e.cents-used-coalesce((select sum(cents) from public.ay2_allocations where entry_id=e.id and void_reason is null),0) then raise exception 'Önce ayrılmış fazla ödemeyi kaldırın.';end if;
  elsif act='reverse' and exists(select 1 from public.ay3_credits where site_id=s and entry_id=(p->>'id')::uuid and void_reason is null) then raise exception 'Önce fazla ödeme kaydını kaldırın.';
  end if;
  if act in ('charge','confirm_staged') and nullif(p->>'link_id','') is not null and not exists(select 1 from public.ay3_links where id=(p->>'link_id')::uuid and site_id=s and unit_id=(p->>'unit_id')::uuid) then raise exception 'Daireye bağlı kişi seçin.';end if;
  res:=ay2_private.command_v2(s,act,p);
  if act in ('charge','confirm_staged') and nullif(res->>'id','') is not null then
   ident:=(res->>'id')::uuid;
   select * into c from public.ay2_charges where id=ident;
   select * into l from public.ay3_links where site_id=s and unit_id=c.unit_id and id=nullif(p->>'link_id','')::uuid;
   if found then update public.ay2_charges set person_id=l.person_id,link_id=l.id,period_from=nullif(p->>'period_from','')::date,period_to=nullif(p->>'period_to','')::date where id=ident;end if;
  elsif act='monthly' then
   for c in select * from public.ay2_charges where site_id=s and reference='monthly:'||date_trunc('month',(p->>'due_on')::date)::date and person_id is null loop
    select * into l from public.ay3_links where site_id=s and unit_id=c.unit_id and role=case c.payer when 'owner' then 'owner' when 'tenant' then 'tenant' else '' end and starts_on<=c.due_on and (ends_on is null or ends_on>=c.due_on);
    if found and (select count(*) from public.ay3_links where site_id=s and unit_id=c.unit_id and role=l.role and starts_on<=c.due_on and (ends_on is null or ends_on>=c.due_on))=1 then update public.ay2_charges set person_id=l.person_id,link_id=l.id,period_from=date_trunc('month',c.due_on)::date,period_to=(date_trunc('month',c.due_on)+interval '1 month - 1 day')::date where id=c.id;end if;
   end loop;
  end if;
  return res;
 end if;
 insert into public.ay2_audit(site_id,actor,action,entity_id,details) values(s,auth.uid(),act,ident,jsonb_build_object('reason',p->>'reason'));
 return jsonb_build_object('id',ident,'ok',true);
end;
$$;
revoke all on function ay2_private.command(uuid,text,jsonb) from public,anon;grant execute on function ay2_private.command(uuid,text,jsonb) to authenticated;
-- Rebind the SQL wrapper after renaming, avoiding dependency on the legacy function.
create or replace function public.ay2_command(p_site uuid,p_action text,p_payload jsonb) returns jsonb language sql security invoker set search_path='' as $$select ay2_private.command(p_site,p_action,p_payload);$$;

create function ay2_private.finance_people(s uuid) returns jsonb language sql stable security definer set search_path='' as $$
 select case when auth.uid() is not null and ay2_private.can(s,'finance') then coalesce((select jsonb_agg(jsonb_build_object('id',id,'full_name',full_name)) from public.ay3_persons where site_id=s),'[]'::jsonb) else '[]'::jsonb end;
$$;
revoke all on function ay2_private.finance_people(uuid) from public,anon;grant execute on function ay2_private.finance_people(uuid) to authenticated;
-- Return V3 fields using caller RLS; private notes never reach resident clients.
create or replace function public.ay2_workspace(p_site uuid) returns jsonb language sql stable security invoker set search_path='' as $$
 select jsonb_build_object(
 'capabilities',ay2_private.capabilities(p_site),
 'settings',coalesce((select jsonb_agg(t) from public.ay2_settings t where site_id=p_site),'[]'::jsonb),
 'permissions',coalesce((select jsonb_agg(t) from public.ay2_permissions t where site_id=p_site),'[]'::jsonb),
 'entries',coalesce((select jsonb_agg(t order by booked_on desc,created_at desc,id) from public.ay2_entries t where site_id=p_site),'[]'::jsonb),
 'charges',coalesce((select jsonb_agg(t order by due_on,id) from public.ay2_charges t where site_id=p_site),'[]'::jsonb),
 'allocations',coalesce((select jsonb_agg(t) from public.ay2_allocations t where site_id=p_site),'[]'::jsonb),
 'people','[]'::jsonb,
 'persons',case when ay2_private.can(p_site,'people') then coalesce((select jsonb_agg(t order by full_name) from public.ay3_persons t where site_id=p_site),'[]'::jsonb) else ay2_private.finance_people(p_site) end,
 'links',coalesce((select jsonb_agg(t) from public.ay3_links t where site_id=p_site),'[]'::jsonb),
 'credits',coalesce((select jsonb_agg(t) from public.ay3_credits t where site_id=p_site),'[]'::jsonb),
 'match_rules',coalesce((select jsonb_agg(t) from public.ay3_match_rules t where site_id=p_site),'[]'::jsonb),
 'providers',coalesce((select jsonb_agg(t order by name) from public.ay3_providers t where site_id=p_site),'[]'::jsonb),
 'provider_notes',coalesce((select jsonb_agg(t order by created_at desc) from public.ay3_provider_notes t where site_id=p_site),'[]'::jsonb),
 'acknowledgements',coalesce((select jsonb_agg(t) from public.ay3_acknowledgements t where site_id=p_site),'[]'::jsonb),
 'announcements',coalesce((select jsonb_agg(t order by created_at desc,id) from public.ay2_announcements t where site_id=p_site),'[]'::jsonb),
 'reports',coalesce((select jsonb_agg(t order by period desc) from public.ay2_reports t where site_id=p_site),'[]'::jsonb),
 'audit',coalesce((select jsonb_agg(t order by id desc) from (select * from public.ay2_audit where site_id=p_site order by id desc limit 100) t),'[]'::jsonb),
 'staged_charges',coalesce((select jsonb_agg(t) from public.ay2_staged_charges t where site_id=p_site),'[]'::jsonb)
 ) where ay2_private.view_site(p_site);
$$;

-- Indexes supporting RLS ownership and payment lookups.
create index ay3_persons_auth on public.ay3_persons(auth_user_id) where auth_user_id is not null;
create index ay3_links_person_site on public.ay3_links(person_id,site_id);
create index ay3_credits_entry on public.ay3_credits(entry_id) where void_reason is null;
create index ay3_credits_person on public.ay3_credits(person_id,site_id);
create index ay3_rules_site on public.ay3_match_rules(site_id);
create index ay3_providers_site on public.ay3_providers(site_id);
create index ay3_notes_provider on public.ay3_provider_notes(provider_id,created_at desc);
create index ay3_ack_user on public.ay3_acknowledgements(user_id,site_id);

