
CREATE OR REPLACE FUNCTION public.site_purge_unit_person(
 target_link_id uuid,
 erase_reason text
)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
 rec record;
 remaining integer;
BEGIN
 SELECT id,site_id,unit_id,person_id,is_current
 INTO rec
 FROM public.site_unit_people
 WHERE id=target_link_id
 FOR UPDATE;

 IF NOT FOUND THEN
  RAISE EXCEPTION 'Kişi kaydı bulunamadı.';
 END IF;

 IF NOT EXISTS (
  SELECT 1 FROM public.site_staff_memberships
  WHERE site_id=rec.site_id
    AND user_id=auth.uid()
    AND role='manager'
 ) THEN
  RAISE EXCEPTION 'Kalıcı silme yalnızca yönetici tarafından yapılabilir.'
    USING ERRCODE='42501';
 END IF;

 -- This must be enforced in PostgreSQL, not just hidden in the UI.
 IF rec.is_current THEN
  RAISE EXCEPTION 'Aktif kişiler doğrudan silinemez. Önce kişiyi arşivleyin.'
    USING ERRCODE='23514';
 END IF;

 IF erase_reason NOT IN ('yanlis_kayit','kvkk_imha') THEN
  RAISE EXCEPTION 'Silme gerekçesi seçin.';
 END IF;

 -- Lock the person to serialize deletion against other changes.
 PERFORM 1 FROM public.site_people
 WHERE id=rec.person_id
 FOR UPDATE;

 -- Audit triggers record actor, time, target IDs, event and lawful reason,
 -- but not names, phone numbers, emails, or private notes.
 PERFORM set_config('app.ayapark_action_reason',erase_reason,true);

 DELETE FROM public.site_resident_units
 WHERE person_id=rec.person_id AND unit_id=rec.unit_id;

 DELETE FROM public.site_unit_people
 WHERE id=rec.id;

 SELECT count(*) INTO remaining
 FROM public.site_unit_people
 WHERE person_id=rec.person_id;

 IF remaining=0 THEN
  DELETE FROM public.site_resident_units WHERE person_id=rec.person_id;
  DELETE FROM public.site_people WHERE id=rec.person_id;
  RETURN 'person_erased';
 END IF;

 RETURN 'relation_erased';
END;
$function$;

REVOKE ALL ON FUNCTION public.site_purge_unit_person(uuid,text)
 FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.site_purge_unit_person(uuid,text)
 TO authenticated;

