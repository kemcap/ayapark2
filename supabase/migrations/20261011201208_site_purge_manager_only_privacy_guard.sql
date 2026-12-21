CREATE OR REPLACE FUNCTION public.site_purge_unit_person(target_link_id uuid, erase_reason text)
RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $body$
DECLARE rec record; remaining integer;
BEGIN
 SELECT id,site_id,unit_id,person_id,is_current INTO rec
 FROM public.site_unit_people WHERE id=target_link_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Kayıt bulunamadı.'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.site_staff_memberships
               WHERE site_id=rec.site_id AND user_id=auth.uid() AND role='manager') THEN
  RAISE EXCEPTION 'Kalıcı silme yalnızca yönetici tarafından yapılabilir.' USING ERRCODE='42501';
 END IF;
 IF erase_reason NOT IN ('yanlis_kayit','kvkk_imha') THEN RAISE EXCEPTION 'Gerekçe seçin.'; END IF;
 IF erase_reason='yanlis_kayit' AND NOT rec.is_current THEN
  RAISE EXCEPTION 'Arşiv kaydı yanlış veri gerekçesiyle silinemez.'; END IF;
 PERFORM 1 FROM public.site_people WHERE id=rec.person_id FOR UPDATE;
 IF erase_reason='yanlis_kayit' AND EXISTS(
  SELECT 1 FROM public.site_resident_units
  WHERE unit_id=rec.unit_id AND person_id=rec.person_id) THEN
  RAISE EXCEPTION 'Portal erişimi tanımlanan kayıt yanlışlıkla girilmiş veri gibi silinemez. Arşiv veya KVKK değerlendirmesini kullanın.';
 END IF;
 PERFORM set_config('app.ayapark_action_reason',erase_reason,true);
 DELETE FROM public.site_resident_units WHERE person_id=rec.person_id AND unit_id=rec.unit_id;
 DELETE FROM public.site_unit_people WHERE id=rec.id;
 SELECT count(*) INTO remaining FROM public.site_unit_people WHERE person_id=rec.person_id;
 IF remaining=0 THEN
  DELETE FROM public.site_resident_units WHERE person_id=rec.person_id;
  DELETE FROM public.site_people WHERE id=rec.person_id;
  RETURN 'person_erased';
 END IF;
 RETURN 'relation_erased';
END $body$;

