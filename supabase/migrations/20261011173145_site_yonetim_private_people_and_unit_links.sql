
CREATE TABLE IF NOT EXISTS public.site_people (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 site_id uuid NOT NULL REFERENCES public.site_sites(id) ON DELETE RESTRICT,
 full_name text NOT NULL CHECK (char_length(btrim(full_name)) BETWEEN 2 AND 180),
 phone text NOT NULL DEFAULT '' CHECK (char_length(phone) <= 48),
 email text NOT NULL DEFAULT '' CHECK (char_length(email) <= 254),
 admin_note text NOT NULL DEFAULT '' CHECK (char_length(admin_note) <= 4000),
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(id,site_id)
);

CREATE TABLE IF NOT EXISTS public.site_unit_people (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 site_id uuid NOT NULL REFERENCES public.site_sites(id) ON DELETE RESTRICT,
 unit_id uuid NOT NULL,
 person_id uuid NOT NULL,
 relation text NOT NULL CHECK (relation IN ('owner','tenant','occupant','representative')),
 is_current boolean NOT NULL DEFAULT true,
 started_on date,
 ended_on date,
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now(),
 FOREIGN KEY (unit_id,site_id) REFERENCES public.site_units(id,site_id) ON DELETE RESTRICT,
 FOREIGN KEY (person_id,site_id) REFERENCES public.site_people(id,site_id) ON DELETE RESTRICT,
 CONSTRAINT site_unit_people_dates_check CHECK (started_on IS NULL OR ended_on IS NULL OR started_on <= ended_on),
 UNIQUE(unit_id, person_id,relation)
);

CREATE INDEX IF NOT EXISTS idx_site_people_site ON public.site_people(site_id);
CREATE INDEX IF NOT EXISTS idx_site_unit_people_unit ON public.site_unit_people(unit_id);
CREATE INDEX IF NOT EXISTS idx_site_unit_people_site ON public.site_unit_people(site_id);

ALTER TABLE public.site_people ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.site_unit_people ENABLE ROW LEVEL SECURITY;

CREATE POLICY site_people_staff_select ON public.site_people FOR SELECT TO authenticated
USING (public.site_is_staff(site_id));
CREATE POLICY site_people_managers_insert ON public.site_people FOR INSERT TO authenticated
WITH CHECK (public.site_can_manage(site_id));
CREATE POLICY site_people_managers_update ON public.site_people FOR UPDATE TO authenticated
USING (public.site_can_manage(site_id)) WITH CHECK (public.site_can_manage(site_id));
CREATE POLICY site_unit_people_staff_select ON public.site_unit_people FOR SELECT TO authenticated
USING (public.site_is_staff(site_id));
CREATE POLICY site_unit_people_managers_insert ON public.site_unit_people FOR INSERT TO authenticated
WITH CHECK (public.site_can_manage(site_id));
CREATE POLICY site_unit_people_managers_update ON public.site_unit_people FOR UPDATE TO authenticated
USING (public.site_can_manage(site_id)) WITH CHECK (public.site_can_manage(site_id));

REVOKE ALL ON public.site_people,public.site_unit_people FROM anon;
GRANT SELECT,INSERT,UPDATE ON public.site_people,public.site_unit_people TO authenticated;

CREATE OR REPLACE FUNCTION public.site_register_unit_person(
  target_unit_id uuid,
  person_full_name text,
  person_relation text,
  person_phone text DEFAULT '',
  person_email text DEFAULT '',
  person_note text DEFAULT ''
) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $fn$
DECLARE
 sid uuid;
 new_person_id uuid;
BEGIN
 SELECT u.site_id INTO sid FROM public.site_units u WHERE u.id = target_unit_id;
 IF sid IS NULL OR NOT public.site_can_manage(sid) THEN
   RAISE EXCEPTION 'Permission denied' USING ERRCODE='42501';
 END IF;
 IF person_relation IS NULL OR person_relation NOT IN ('owner','tenant','occupant','representative') THEN
   RAISE EXCEPTION 'Invalid relation';
 END IF;
 INSERT INTO public.site_people(site_id,full_name,phone,email,admin_note)
 VALUES(sid, btrim(person_full_name), btrim(coalesce(person_phone,'')),
  btrim(coalesce(person_email,'')), btrim(coalesce(person_note,'')))
 RETURNING id INTO new_person_id;
 INSERT INTO public.site_unit_people(site_id,unit_id,person_id,relation)
 VALUES(sid,target_unit_id,new_person_id,person_relation);
 RETURN new_person_id;
END;
$fn$;
REVOKE ALL ON FUNCTION public.site_register_unit_person(uuid,text,text,text,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.site_register_unit_person(uuid,text,text,text,text,text) TO authenticated;

