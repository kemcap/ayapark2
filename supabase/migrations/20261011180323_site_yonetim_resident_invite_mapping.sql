
ALTER TABLE public.site_resident_units
 ADD COLUMN IF NOT EXISTS person_id uuid REFERENCES public.site_people(id) ON DELETE RESTRICT;

DO $$
BEGIN
 IF EXISTS(SELECT 1 FROM public.site_resident_units WHERE role NOT IN ('owner','tenant')) THEN
  RAISE EXCEPTION 'Unexpected legacy resident roles; review before migration';
 END IF;
END $$;

ALTER TABLE public.site_resident_units DROP CONSTRAINT IF EXISTS site_resident_units_role_check;
ALTER TABLE public.site_resident_units ADD CONSTRAINT site_resident_units_role_check
 CHECK(role IN ('owner','tenant'));

CREATE UNIQUE INDEX IF NOT EXISTS idx_site_resident_units_unit_person
 ON public.site_resident_units(unit_id,person_id) WHERE person_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_site_resident_units_user_active
 ON public.site_resident_units(user_id) WHERE active=true;

-- Ensure no authenticated user can create their own resident links via direct API.
REVOKE INSERT,UPDATE,DELETE ON public.site_resident_units FROM anon, authenticated;
GRANT SELECT ON public.site_resident_units TO authenticated;

