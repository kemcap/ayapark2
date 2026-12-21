
DO $$
BEGIN
 IF EXISTS (SELECT 1 FROM public.site_unit_people WHERE relation NOT IN ('owner','tenant')) THEN
  RAISE EXCEPTION 'Existing non-owner/tenant relations require manual review before simplifying';
 END IF;
END $$;

ALTER TABLE public.site_unit_people DROP CONSTRAINT site_unit_people_relation_check;
ALTER TABLE public.site_unit_people ADD CONSTRAINT site_unit_people_relation_check
 CHECK (relation IN ('owner','tenant'));

CREATE UNIQUE INDEX IF NOT EXISTS site_unit_people_one_person_per_unit
 ON public.site_unit_people(unit_id, person_id);

CREATE OR REPLACE FUNCTION public.site_register_unit_person(
  target_unit_id uuid,
  person_full_name text,
  person_relation text,
  person_phone text DEFAULT '',
  person_email text DEFAULT '',
  person_note text DEFAULT ''
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $fn$
DECLARE sid uuid; new_person_id uuid;
BEGIN
 SELECT u.site_id INTO sid FROM public.site_units u WHERE u.id=target_unit_id;
 IF sid IS NULL OR NOT public.site_can_manage(sid) THEN
  RAISE EXCEPTION 'Permission denied' USING ERRCODE='42501';
 END IF;
 IF person_relation IS NULL OR person_relation NOT IN ('owner','tenant') THEN
  RAISE EXCEPTION 'Invalid relation';
 END IF;
 INSERT INTO public.site_people(site_id,full_name,phone,email,admin_note)
 VALUES(sid,btrim(person_full_name),btrim(coalesce(person_phone,'')),
   btrim(coalesce(person_email,'')),btrim(coalesce(person_note,'')))
 RETURNING id INTO new_person_id;
 INSERT INTO public.site_unit_people(site_id,unit_id,person_id,relation)
 VALUES(sid,target_unit_id,new_person_id,person_relation);
 RETURN new_person_id;
END;
$fn$;

CREATE OR REPLACE FUNCTION public.site_link_existing_person(
 target_unit_id uuid,
 existing_person_id uuid,
 person_relation text
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $fn$
DECLARE sid uuid; linked_id uuid;
BEGIN
 SELECT u.site_id INTO sid FROM public.site_units u WHERE u.id=target_unit_id;
 IF sid IS NULL OR NOT public.site_can_manage(sid) THEN
  RAISE EXCEPTION 'Permission denied' USING ERRCODE='42501';
 END IF;
 IF person_relation IS NULL OR person_relation NOT IN ('owner','tenant') THEN
  RAISE EXCEPTION 'Invalid relation';
 END IF;
 IF NOT EXISTS (SELECT 1 FROM public.site_people p
                WHERE p.id=existing_person_id AND p.site_id=sid) THEN
  RAISE EXCEPTION 'Person not found in this site' USING ERRCODE='23503';
 END IF;
 INSERT INTO public.site_unit_people(site_id,unit_id,person_id,relation,is_current)
 VALUES(sid,target_unit_id,existing_person_id,person_relation,true)
 ON CONFLICT (unit_id,person_id) DO UPDATE SET
  relation=EXCLUDED.relation, is_current=true,
  ended_on=NULL, updated_at=now()
 RETURNING id INTO linked_id;
 RETURN linked_id;
END;
$fn$;

REVOKE ALL ON FUNCTION public.site_link_existing_person(uuid,uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.site_link_existing_person(uuid,uuid,text) TO authenticated;

