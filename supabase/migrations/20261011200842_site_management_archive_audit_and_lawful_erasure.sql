
-- Aya Park 2: archived relations + minimal, staff-only audit trail.
ALTER TABLE public.site_unit_people
 ADD COLUMN IF NOT EXISTS archived_at timestamptz,
 ADD COLUMN IF NOT EXISTS archived_by uuid,
 ADD COLUMN IF NOT EXISTS archive_reason text;

ALTER TABLE public.site_unit_people
 ADD CONSTRAINT site_archive_reason_length CHECK (archive_reason IS NULL OR char_length(archive_reason)<=500);

CREATE TABLE IF NOT EXISTS public.site_audit_events (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 site_id uuid NOT NULL REFERENCES public.site_sites(id) ON DELETE RESTRICT,
 unit_id uuid,
 person_id uuid,
 actor_user_id uuid,
 actor_email text,
 event_type text NOT NULL,
 changed_fields text[] NOT NULL DEFAULT '{}',
 details jsonb NOT NULL DEFAULT '{}'::jsonb,
 happened_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX IF NOT EXISTS site_audit_by_unit_time
  ON public.site_audit_events(site_id,unit_id,happened_at DESC);
CREATE INDEX IF NOT EXISTS site_audit_by_person_time
  ON public.site_audit_events(site_id,person_id,happened_at DESC);
ALTER TABLE public.site_audit_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.site_audit_events FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.site_audit_events TO authenticated;
DROP POLICY IF EXISTS site_audit_staff_read ON public.site_audit_events;
CREATE POLICY site_audit_staff_read ON public.site_audit_events FOR SELECT TO authenticated
 USING (public.site_is_staff(site_id));

-- The application roles cannot edit/delete audit events, even with REST calls.
CREATE OR REPLACE FUNCTION public.site_write_audit_event(
  _site uuid,_unit uuid,_person uuid,_event text,
  _fields text[],_details jsonb
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $body$
BEGIN
 IF _site IS NULL THEN RETURN; END IF;
 INSERT INTO public.site_audit_events(site_id,unit_id,person_id,actor_user_id,actor_email,event_type,changed_fields,details)
 VALUES(_site,_unit,_person,auth.uid(),
   nullif(coalesce(auth.jwt()->>'email',''),''),
   _event,coalesce(_fields,ARRAY[]::text[]),coalesce(_details,'{}'::jsonb));
END
$body$;
REVOKE ALL ON FUNCTION public.site_write_audit_event(uuid,uuid,uuid,text,text[],jsonb)
 FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.site_person_audit_trigger()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $body$
DECLARE changed text[];
BEGIN
 IF TG_OP='INSERT' THEN
  PERFORM public.site_write_audit_event(NEW.site_id,NULL,NEW.id,'person_created',
    ARRAY['full_name','phone','email','admin_note'],'{}'::jsonb);
  RETURN NEW;
 ELSIF TG_OP='UPDATE' THEN
  SELECT array_agg(k) INTO changed FROM (
    VALUES ('full_name',OLD.full_name IS DISTINCT FROM NEW.full_name),
           ('phone',OLD.phone IS DISTINCT FROM NEW.phone),
           ('email',OLD.email IS DISTINCT FROM NEW.email),
           ('admin_note',OLD.admin_note IS DISTINCT FROM NEW.admin_note)
  ) t(k,different) WHERE different;
  IF changed IS NOT NULL THEN
    PERFORM public.site_write_audit_event(NEW.site_id,NULL,NEW.id,'person_updated',changed,'{}'::jsonb);
  END IF;
  RETURN NEW;
 ELSE
  PERFORM public.site_write_audit_event(OLD.site_id,NULL,OLD.id,'person_erased',
    ARRAY[]::text[],jsonb_build_object('reason',coalesce(current_setting('app.ayapark_action_reason',true),'not_set')));
  RETURN OLD;
 END IF;
END
$body$;

CREATE OR REPLACE FUNCTION public.site_unit_person_audit_trigger()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $body$
DECLARE changed text[];
DECLARE event_name text;
DECLARE detail jsonb;
BEGIN
 IF TG_OP='INSERT' THEN
  PERFORM public.site_write_audit_event(NEW.site_id,NEW.unit_id,NEW.person_id,
   'relation_created',ARRAY['relation','is_current'],
   jsonb_build_object('relation',NEW.relation));
  RETURN NEW;
 ELSIF TG_OP='UPDATE' THEN
  IF OLD.is_current IS DISTINCT FROM NEW.is_current THEN
   IF coalesce(current_setting('app.ayapark_transition',true),'') NOT IN ('archive','restore') THEN
     RAISE EXCEPTION 'Arşiv işlemi için yönetim arşiv veya geri yükle butonunu kullanın.' USING ERRCODE='42501';
   END IF;
   event_name:=CASE WHEN NEW.is_current THEN 'relation_restored' ELSE 'relation_archived' END;
  ELSE
   event_name:='relation_updated';
  END IF;
  SELECT array_agg(k) INTO changed FROM (
   VALUES ('relation',OLD.relation IS DISTINCT FROM NEW.relation),
          ('is_current',OLD.is_current IS DISTINCT FROM NEW.is_current),
          ('started_on',OLD.started_on IS DISTINCT FROM NEW.started_on),
          ('ended_on',OLD.ended_on IS DISTINCT FROM NEW.ended_on),
          ('archived_at',OLD.archived_at IS DISTINCT FROM NEW.archived_at)
  ) t(k,different) WHERE different;
  IF changed IS NOT NULL THEN
   detail:=jsonb_build_object('old_relation',OLD.relation,'new_relation',NEW.relation);
   IF event_name='relation_archived' THEN
    detail:=detail||jsonb_build_object('reason',coalesce(NEW.archive_reason,''));
   END IF;
   PERFORM public.site_write_audit_event(NEW.site_id,NEW.unit_id,NEW.person_id,event_name,changed,detail);
  END IF;
  RETURN NEW;
 ELSE
  PERFORM public.site_write_audit_event(OLD.site_id,OLD.unit_id,OLD.person_id,
    'relation_erased',ARRAY[]::text[],
    jsonb_build_object('reason',coalesce(current_setting('app.ayapark_action_reason',true),'not_set')));
  RETURN OLD;
 END IF;
END
$body$;

CREATE OR REPLACE FUNCTION public.site_portal_audit_trigger()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $body$
DECLARE _site uuid;
DECLARE _unit uuid;
DECLARE _person uuid;
DECLARE _type text;
BEGIN
 _unit:=CASE WHEN TG_OP='DELETE' THEN OLD.unit_id ELSE NEW.unit_id END;
 _person:=CASE WHEN TG_OP='DELETE' THEN OLD.person_id ELSE NEW.person_id END;
 SELECT site_id INTO _site FROM public.site_units WHERE id=_unit;
 IF TG_OP='INSERT' THEN _type:='portal_access_granted';
 ELSIF TG_OP='DELETE' THEN _type:='portal_access_removed';
 ELSIF OLD.active IS DISTINCT FROM NEW.active THEN
   _type:=CASE WHEN NEW.active THEN 'portal_access_enabled' ELSE 'portal_access_disabled' END;
 ELSE RETURN NEW;
 END IF;
 PERFORM public.site_write_audit_event(_site,_unit,_person,_type,
    ARRAY['portal_access'], '{}'::jsonb);
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END
$body$;

CREATE OR REPLACE FUNCTION public.site_unit_status_audit_trigger()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $body$
BEGIN
 IF NEW.occupancy_status IS DISTINCT FROM OLD.occupancy_status THEN
  PERFORM public.site_write_audit_event(NEW.site_id,NEW.id,NULL,'unit_status_changed',
   ARRAY['occupancy_status'],
   jsonb_build_object('from',OLD.occupancy_status,'to',NEW.occupancy_status));
 END IF;
 RETURN NEW;
END
$body$;

DROP TRIGGER IF EXISTS site_people_history ON public.site_people;
CREATE TRIGGER site_people_history AFTER INSERT OR UPDATE OR DELETE ON public.site_people
 FOR EACH ROW EXECUTE FUNCTION public.site_person_audit_trigger();
DROP TRIGGER IF EXISTS site_unit_people_history ON public.site_unit_people;
CREATE TRIGGER site_unit_people_history AFTER INSERT OR UPDATE OR DELETE ON public.site_unit_people
 FOR EACH ROW EXECUTE FUNCTION public.site_unit_person_audit_trigger();
DROP TRIGGER IF EXISTS site_resident_units_history ON public.site_resident_units;
CREATE TRIGGER site_resident_units_history AFTER INSERT OR UPDATE OR DELETE ON public.site_resident_units
 FOR EACH ROW EXECUTE FUNCTION public.site_portal_audit_trigger();
DROP TRIGGER IF EXISTS site_units_history ON public.site_units;
CREATE TRIGGER site_units_history AFTER UPDATE ON public.site_units
 FOR EACH ROW EXECUTE FUNCTION public.site_unit_status_audit_trigger();

-- Archive: visible records retained; resident portal access blocked.
CREATE OR REPLACE FUNCTION public.site_archive_unit_person(
  target_link_id uuid, archive_note text DEFAULT '', departure_date date DEFAULT CURRENT_DATE
) RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $body$
DECLARE rec record;
BEGIN
 SELECT id,site_id,unit_id,person_id,is_current,started_on INTO rec
 FROM public.site_unit_people WHERE id=target_link_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Kayıt bulunamadı.'; END IF;
 IF NOT public.site_can_manage(rec.site_id) THEN
  RAISE EXCEPTION 'Yetkiniz bulunmuyor.' USING ERRCODE='42501';
 END IF;
 IF NOT rec.is_current THEN RAISE EXCEPTION 'Kayıt zaten arşivde.'; END IF;
 IF departure_date>current_date OR (rec.started_on IS NOT NULL AND departure_date<rec.started_on) THEN
  RAISE EXCEPTION 'Çıkış tarihi geçersiz.'; END IF;
 IF length(btrim(coalesce(archive_note,'')))>500 THEN RAISE EXCEPTION 'Arşiv açıklaması çok uzun.'; END IF;
 PERFORM set_config('app.ayapark_transition','archive',true);
 UPDATE public.site_unit_people SET is_current=false,ended_on=departure_date,
   archived_at=clock_timestamp(),archived_by=auth.uid(),
   archive_reason=nullif(btrim(coalesce(archive_note,'')),'')
   WHERE id=target_link_id;
 UPDATE public.site_resident_units SET active=false
   WHERE unit_id=rec.unit_id AND person_id=rec.person_id AND active;
 RETURN 'archived';
END
$body$;

CREATE OR REPLACE FUNCTION public.site_restore_unit_person(target_link_id uuid)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $body$
DECLARE rec record;
BEGIN
 SELECT id,site_id,unit_id,person_id,is_current INTO rec
 FROM public.site_unit_people WHERE id=target_link_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Kayıt bulunamadı.'; END IF;
 IF NOT public.site_can_manage(rec.site_id) THEN
  RAISE EXCEPTION 'Yetkiniz bulunmuyor.' USING ERRCODE='42501';
 END IF;
 IF rec.is_current THEN RAISE EXCEPTION 'Kayıt zaten aktif.'; END IF;
 PERFORM set_config('app.ayapark_transition','restore',true);
 UPDATE public.site_unit_people SET is_current=true,ended_on=NULL,
   archived_at=NULL,archived_by=NULL,archive_reason=NULL WHERE id=target_link_id;
 -- Portal credentials are not silently reactivated; manager sends access anew.
 RETURN 'restored';
END
$body$;

-- Permanent erasure remains possible for mistakes / lawful erasure.
-- No snapshot of erased person's private content is stored in the audit log.
CREATE OR REPLACE FUNCTION public.site_purge_unit_person(
 target_link_id uuid, erase_reason text
) RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $body$
DECLARE rec record;
DECLARE other_count integer;
BEGIN
 SELECT id,site_id,unit_id,person_id,is_current INTO rec
 FROM public.site_unit_people WHERE id=target_link_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Kayıt bulunamadı.'; END IF;
 IF NOT public.site_can_manage(rec.site_id) THEN
   RAISE EXCEPTION 'Yetkiniz bulunmuyor.' USING ERRCODE='42501';
 END IF;
 IF erase_reason NOT IN ('yanlis_kayit','kvkk_imha') THEN
   RAISE EXCEPTION 'Silme gerekçesi seçin.';
 END IF;
 IF erase_reason='yanlis_kayit' AND NOT rec.is_current THEN
   RAISE EXCEPTION 'Arşivlenmiş gerçek kaydı yanlış kayıt gerekçesiyle silemezsiniz.';
 END IF;
 PERFORM 1 FROM public.site_people WHERE id=rec.person_id FOR UPDATE;
 IF erase_reason='yanlis_kayit' AND EXISTS(
  SELECT 1 FROM public.site_resident_units WHERE person_id=rec.person_id AND unit_id=rec.unit_id
 ) THEN
   RAISE EXCEPTION 'Portal erişimi olan geçmiş bir kayıt için yanlış kayıt silmesi kullanılamaz; önce arşivleyin veya KVKK sürecini değerlendirin.';
 END IF;
 PERFORM set_config('app.ayapark_action_reason',erase_reason,true);
 DELETE FROM public.site_resident_units WHERE person_id=rec.person_id AND unit_id=rec.unit_id;
 DELETE FROM public.site_unit_people WHERE id=target_link_id;
 SELECT count(*) INTO other_count FROM public.site_unit_people WHERE person_id=rec.person_id;
 IF other_count=0 THEN
   DELETE FROM public.site_resident_units WHERE person_id=rec.person_id;
   DELETE FROM public.site_people WHERE id=rec.person_id;
   RETURN 'person_erased';
 END IF;
 RETURN 'relation_erased';
END
$body$;

-- Disable the old unaudited endpoint; older tabs cannot bypass archiving warnings.
CREATE OR REPLACE FUNCTION public.site_delete_unit_person(target_link_id uuid)
 RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
 AS $body$ BEGIN RAISE EXCEPTION 'Silme işlemi için güncel sayfayı yenileyin ve arşiv/silme protokolünü kullanın.'; END $body$;
REVOKE ALL ON FUNCTION public.site_delete_unit_person(uuid) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.site_archive_unit_person(uuid,text,date) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.site_restore_unit_person(uuid) FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.site_purge_unit_person(uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.site_archive_unit_person(uuid,text,date) TO authenticated;
GRANT EXECUTE ON FUNCTION public.site_restore_unit_person(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.site_purge_unit_person(uuid,text) TO authenticated;

-- Rerouting old direct reactivation through link-existing needs an authorized transition.
CREATE OR REPLACE FUNCTION public.site_link_existing_person(
 target_unit_id uuid,existing_person_id uuid,person_relation text
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $body$
DECLARE sid uuid; linked_id uuid;
BEGIN
 SELECT u.site_id INTO sid FROM public.site_units u WHERE u.id=target_unit_id;
 IF sid IS NULL OR NOT public.site_can_manage(sid) THEN
   RAISE EXCEPTION 'Permission denied' USING ERRCODE='42501'; END IF;
 IF person_relation IS NULL OR person_relation NOT IN ('owner','tenant') THEN
   RAISE EXCEPTION 'Invalid relation'; END IF;
 IF NOT EXISTS (SELECT 1 FROM public.site_people p WHERE p.id=existing_person_id AND p.site_id=sid) THEN
   RAISE EXCEPTION 'Person not found in this site'; END IF;
 -- The archive is a deliberate restore operation, including an audit event.
 PERFORM set_config('app.ayapark_transition','restore',true);
 INSERT INTO public.site_unit_people(site_id,unit_id,person_id,relation,is_current)
 VALUES(sid,target_unit_id,existing_person_id,person_relation,true)
 ON CONFLICT (unit_id,person_id) DO UPDATE SET
  relation=EXCLUDED.relation,is_current=true,ended_on=NULL,
  archived_at=NULL,archive_reason=NULL,archived_by=NULL,updated_at=now()
 RETURNING id INTO linked_id;
 RETURN linked_id;
END
$body$;

