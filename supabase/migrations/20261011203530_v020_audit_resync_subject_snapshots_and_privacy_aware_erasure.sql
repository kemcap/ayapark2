
-- Aya Park 2 v0.2.0: user-visible log reset without destroying legally relevant historical evidence.
CREATE TABLE IF NOT EXISTS public.site_audit_view_settings (
 site_id uuid PRIMARY KEY REFERENCES public.site_sites(id) ON DELETE RESTRICT,
 hidden_through_id bigint NOT NULL DEFAULT 0,
 reset_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 reset_by uuid,
 reason text NOT NULL DEFAULT 'Yönetim talebiyle yeni dönem'
);
ALTER TABLE public.site_audit_view_settings ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.site_audit_view_settings FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.site_audit_view_settings TO authenticated;
DROP POLICY IF EXISTS site_audit_view_settings_staff_read ON public.site_audit_view_settings;
CREATE POLICY site_audit_view_settings_staff_read
 ON public.site_audit_view_settings FOR SELECT TO authenticated
 USING (public.site_is_staff(site_id));

-- Existing audit contains deletion/erasure records, so retain them for lawful retention.
-- Establish a fresh visible baseline at the last legacy event per site.
INSERT INTO public.site_audit_view_settings(site_id,hidden_through_id,reset_at,reason)
 SELECT site_id, MAX(id), clock_timestamp(), 'v0.2.0: eski test protokolü görünümü sıfırlandı'
 FROM public.site_audit_events
 GROUP BY site_id
ON CONFLICT (site_id) DO UPDATE SET
 hidden_through_id=GREATEST(public.site_audit_view_settings.hidden_through_id,EXCLUDED.hidden_through_id),
 reset_at=EXCLUDED.reset_at,
 reason=EXCLUDED.reason;

-- Populate human-readable name and apartment code for future events without copying
-- email, phone or management notes into the log. Sensitive-name retention can be
-- removed if an actual KVKK erasure is required.
CREATE OR REPLACE FUNCTION public.site_write_audit_event(
 _site uuid, _unit uuid, _person uuid, _event text, _fields text[], _details jsonb
) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $function$
DECLARE
 payload jsonb := coalesce(_details,'{}'::jsonb);
 person_name text;
 apartment_code text;
 lawful_purge boolean;
BEGIN
 IF _site IS NULL THEN RETURN; END IF;

 lawful_purge := coalesce(current_setting('app.ayapark_action_reason',true),'')='kvkk_imha';
 IF _person IS NOT NULL AND NOT lawful_purge THEN
  SELECT full_name INTO person_name FROM public.site_people
   WHERE id=_person AND site_id=_site;
  IF person_name IS NOT NULL THEN
   payload := payload || jsonb_build_object('subject_name',person_name);
  END IF;
 END IF;
 IF lawful_purge THEN
  payload := payload - 'subject_name';
 END IF;
 IF _unit IS NOT NULL THEN
  SELECT code INTO apartment_code
   FROM public.site_units WHERE id=_unit AND site_id=_site;
  IF apartment_code IS NOT NULL THEN
   payload:=payload || jsonb_build_object('unit_code',apartment_code);
  END IF;
 END IF;
 INSERT INTO public.site_audit_events
  (site_id,unit_id,person_id,actor_user_id,actor_email,event_type,changed_fields,details)
 VALUES
  (_site,_unit,_person,auth.uid(),
   nullif(coalesce(auth.jwt()->>'email',''),''),
   _event,coalesce(_fields,ARRAY[]::text[]),payload);
END
$function$;

CREATE OR REPLACE FUNCTION public.site_person_audit_trigger()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $function$
DECLARE
 changed text[];
 why text;
 payload jsonb;
BEGIN
 IF TG_OP='INSERT' THEN
  PERFORM public.site_write_audit_event(
   NEW.site_id,NULL,NEW.id,'person_created',
   ARRAY['full_name','phone','email','admin_note'],'{}'::jsonb);
  RETURN NEW;
 ELSIF TG_OP='UPDATE' THEN
  SELECT array_agg(k) INTO changed
  FROM (VALUES
    ('full_name',OLD.full_name IS DISTINCT FROM NEW.full_name),
    ('phone',OLD.phone IS DISTINCT FROM NEW.phone),
    ('email',OLD.email IS DISTINCT FROM NEW.email),
    ('admin_note',OLD.admin_note IS DISTINCT FROM NEW.admin_note)
  ) t(k,different)
  WHERE different;
  IF changed IS NOT NULL THEN
   PERFORM public.site_write_audit_event(
    NEW.site_id,NULL,NEW.id,'person_updated',
    changed,'{}'::jsonb);
  END IF;
  RETURN NEW;
 ELSE
  why:=coalesce(nullif(current_setting('app.ayapark_action_reason',true),''),'not_set');
  payload:=jsonb_build_object('reason',why);
  IF why<>'kvkk_imha' THEN
   payload:=payload||jsonb_build_object('subject_name',OLD.full_name);
  END IF;
  PERFORM public.site_write_audit_event(
   OLD.site_id,NULL,OLD.id,'person_erased',ARRAY[]::text[],payload);
  RETURN OLD;
 END IF;
END
$function$;

-- Every legal erasure must redact previously stored names/reasons for this person.
-- Keep event type, timestamp, apartment code, actor, and neutral reason.
CREATE OR REPLACE FUNCTION public.site_purge_unit_person(
 target_link_id uuid, erase_reason text
) RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $function$
DECLARE rec record; remaining integer;
BEGIN
 SELECT id,site_id,unit_id,person_id,is_current
 INTO rec
 FROM public.site_unit_people WHERE id=target_link_id FOR UPDATE;
 IF NOT FOUND THEN
  RAISE EXCEPTION 'Kişi kaydı bulunamadı.';
 END IF;
 IF NOT EXISTS (
  SELECT 1 FROM public.site_staff_memberships
   WHERE site_id=rec.site_id AND user_id=auth.uid() AND role='manager'
 ) THEN
  RAISE EXCEPTION 'Kalıcı silme yalnızca yönetici tarafından yapılabilir.' USING ERRCODE='42501';
 END IF;
 IF rec.is_current THEN
  RAISE EXCEPTION 'Aktif kişiler doğrudan silinemez. Önce kişiyi arşivleyin.' USING ERRCODE='23514';
 END IF;
 IF erase_reason NOT IN ('yanlis_kayit','kvkk_imha') THEN
  RAISE EXCEPTION 'Silme gerekçesi seçin.';
 END IF;
 PERFORM 1 FROM public.site_people WHERE id=rec.person_id FOR UPDATE;
 PERFORM set_config('app.ayapark_action_reason',erase_reason,true);

 IF erase_reason='kvkk_imha' THEN
  UPDATE public.site_audit_events
    SET details=(details-'subject_name'-'reason') || jsonb_build_object('privacy_erased',true)
    WHERE site_id=rec.site_id AND person_id=rec.person_id;
 END IF;

 DELETE FROM public.site_resident_units
 WHERE person_id=rec.person_id AND unit_id=rec.unit_id;
 DELETE FROM public.site_unit_people WHERE id=rec.id;
 SELECT COUNT(*) INTO remaining
  FROM public.site_unit_people WHERE person_id=rec.person_id;
 IF remaining=0 THEN
  DELETE FROM public.site_resident_units WHERE person_id=rec.person_id;
  DELETE FROM public.site_people WHERE id=rec.person_id;
  RETURN 'person_erased';
 END IF;
 RETURN 'relation_erased';
END
$function$;

REVOKE ALL ON FUNCTION public.site_write_audit_event(uuid,uuid,uuid,text,text[],jsonb) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.site_purge_unit_person(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.site_purge_unit_person(uuid,text) TO authenticated;

-- Keep an audit record that the visible history was reset (but only hidden once).
INSERT INTO public.site_audit_events(site_id,event_type,changed_fields,details)
 SELECT site_id,'audit_view_reset',ARRAY[]::text[],
 jsonb_build_object('reason','Yeni v0.2.0 protokol başlangıcı','last_hidden_event',hidden_through_id)
 FROM public.site_audit_view_settings;

