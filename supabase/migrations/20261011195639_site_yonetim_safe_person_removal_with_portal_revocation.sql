
CREATE OR REPLACE FUNCTION public.site_delete_unit_person(target_link_id uuid)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE
    record_link record;
    has_other_links boolean;
BEGIN
    IF (SELECT auth.uid()) IS NULL THEN
       RAISE EXCEPTION 'Oturum açmanız gerekiyor.' USING ERRCODE='42501';
    END IF;

    SELECT id, site_id, unit_id, person_id
      INTO record_link
      FROM public.site_unit_people
     WHERE id=target_link_id
       FOR UPDATE;

    IF NOT FOUND THEN
       RAISE EXCEPTION 'Silinecek kişi kaydı bulunamadı.' USING ERRCODE='P0002';
    END IF;

    IF NOT public.site_can_manage(record_link.site_id) THEN
       RAISE EXCEPTION 'Silme yetkiniz yok.' USING ERRCODE='42501';
    END IF;

    -- Serialize concurrent assignments and deletions for this person.
    PERFORM 1 FROM public.site_people
     WHERE id=record_link.person_id AND site_id=record_link.site_id
     FOR UPDATE;

    -- Withdraw this person's portal access to this particular apartment.
    -- Keep their authentication account and any access to other apartments.
    DELETE FROM public.site_resident_units
     WHERE unit_id=record_link.unit_id AND person_id=record_link.person_id;

    DELETE FROM public.site_unit_people WHERE id=target_link_id;

    SELECT EXISTS (
      SELECT 1 FROM public.site_unit_people
       WHERE person_id=record_link.person_id
    ) INTO has_other_links;

    IF has_other_links THEN
      RETURN 'unit_unlinked';
    END IF;

    -- No unit relations remain: remove the otherwise orphaned private contact.
    -- Any unrelated FK association will prevent an unsafe delete.
    DELETE FROM public.site_people
     WHERE id=record_link.person_id AND site_id=record_link.site_id;
    RETURN 'person_deleted';
END;
$fn$;

REVOKE ALL ON FUNCTION public.site_delete_unit_person(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.site_delete_unit_person(uuid) TO authenticated;

