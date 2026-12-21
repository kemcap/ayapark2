-- Preserve charge periods without requiring an assigned person.
-- Guard against silently patching an unexpected version of the command.
DO $patch$
DECLARE
 definition text := pg_get_functiondef('ay2_private.command(uuid,text,jsonb)'::regprocedure);
 old_fragment text := $old$if found then update public.ay2_charges set person_id=l.person_id,link_id=l.id,period_from=nullif(p->>'period_from','')::date,period_to=nullif(p->>'period_to','')::date where id=ident;end if;$old$;
 new_fragment text := $new$start_date:=nullif(p->>'period_from','')::date;
   end_date:=nullif(p->>'period_to','')::date;
   if (start_date is null) <> (end_date is null) or end_date<start_date then
    raise exception 'Borç döneminin başlangıç ve bitiş tarihlerini kontrol edin.';
   end if;
   update public.ay2_charges set period_from=start_date,period_to=end_date where id=ident and site_id=s;
   if l.id is not null then update public.ay2_charges set person_id=l.person_id,link_id=l.id where id=ident and site_id=s;end if;$new$;
BEGIN
 if strpos(definition,old_fragment)=0 then raise exception 'Unexpected command version; inspect before applying charge-period fix.';end if;
 execute replace(definition,old_fragment,new_fragment);
END
$patch$;

