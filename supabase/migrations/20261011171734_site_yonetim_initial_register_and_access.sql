
CREATE TABLE IF NOT EXISTS public.site_sites (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 slug text NOT NULL UNIQUE,
 name text NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 CONSTRAINT site_sites_slug_check CHECK (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$')
);

CREATE TABLE IF NOT EXISTS public.site_blocks (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 site_id uuid NOT NULL REFERENCES public.site_sites(id) ON DELETE RESTRICT,
 code text NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(site_id, code),
 UNIQUE(id, site_id),
 CONSTRAINT site_blocks_code_check CHECK(code ~ '^[A-Z0-9]{1,10}$')
);

CREATE TABLE IF NOT EXISTS public.site_units (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 site_id uuid NOT NULL,
 block_id uuid NOT NULL,
 number integer NOT NULL CHECK(number BETWEEN 1 AND 999),
 code text NOT NULL,
 occupancy_status text NOT NULL DEFAULT 'unknown'
   CHECK(occupancy_status IN ('unknown','occupied','vacant')),
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now(),
 FOREIGN KEY(block_id, site_id) REFERENCES public.site_blocks(id, site_id) ON DELETE RESTRICT,
 UNIQUE(block_id,number),
 UNIQUE(site_id,code),
 UNIQUE(id,site_id)
);

CREATE TABLE IF NOT EXISTS public.site_staff_memberships (
 site_id uuid NOT NULL REFERENCES public.site_sites(id) ON DELETE CASCADE,
 user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
 role text NOT NULL CHECK(role IN ('manager','deputy','auditor')),
 created_at timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY(site_id,user_id)
);

CREATE TABLE IF NOT EXISTS public.site_resident_units (
 unit_id uuid NOT NULL REFERENCES public.site_units(id) ON DELETE CASCADE,
 user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
 role text NOT NULL CHECK(role IN ('owner','tenant','occupant')),
 active boolean NOT NULL DEFAULT true,
 created_at timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY(unit_id,user_id,role)
);

ALTER TABLE public.site_sites ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.site_blocks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.site_units ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.site_staff_memberships ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.site_resident_units ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.site_is_staff(target_site_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $fn$
 SELECT EXISTS(
  SELECT 1 FROM public.site_staff_memberships sm
  WHERE sm.site_id=target_site_id AND sm.user_id=(SELECT auth.uid())
 );
$fn$;

CREATE OR REPLACE FUNCTION public.site_can_manage(target_site_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $fn$
 SELECT EXISTS(
  SELECT 1 FROM public.site_staff_memberships sm
  WHERE sm.site_id=target_site_id AND sm.user_id=(SELECT auth.uid())
    AND sm.role IN ('manager','deputy')
 );
$fn$;

CREATE OR REPLACE FUNCTION public.site_can_view_unit(target_unit_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $fn$
 SELECT EXISTS(
  SELECT 1 FROM public.site_units su JOIN public.site_staff_memberships sm
   ON sm.site_id=su.site_id AND sm.user_id=(SELECT auth.uid())
  WHERE su.id=target_unit_id
 ) OR EXISTS(
  SELECT 1 FROM public.site_resident_units ru
  WHERE ru.unit_id=target_unit_id AND ru.user_id=(SELECT auth.uid()) AND ru.active=true
 );
$fn$;

CREATE OR REPLACE FUNCTION public.site_can_view_site(target_site_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $fn$
 SELECT EXISTS(
  SELECT 1 FROM public.site_staff_memberships sm
  WHERE sm.site_id=target_site_id AND sm.user_id=(SELECT auth.uid())
 ) OR EXISTS(
  SELECT 1 FROM public.site_resident_units ru
  JOIN public.site_units su ON su.id=ru.unit_id
  WHERE su.site_id=target_site_id AND ru.user_id=(SELECT auth.uid()) AND ru.active=true
 );
$fn$;

REVOKE ALL ON FUNCTION public.site_is_staff(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.site_can_manage(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.site_can_view_unit(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.site_can_view_site(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.site_is_staff(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.site_can_manage(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.site_can_view_unit(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.site_can_view_site(uuid) TO authenticated;

CREATE POLICY site_sites_select ON public.site_sites FOR SELECT TO authenticated
 USING(public.site_can_view_site(id));
CREATE POLICY site_blocks_select ON public.site_blocks FOR SELECT TO authenticated
 USING(public.site_can_view_site(site_id));
CREATE POLICY site_units_select ON public.site_units FOR SELECT TO authenticated
 USING(public.site_can_view_unit(id));
CREATE POLICY site_units_update ON public.site_units FOR UPDATE TO authenticated
 USING(public.site_can_manage(site_id)) WITH CHECK(public.site_can_manage(site_id));
CREATE POLICY site_staff_select ON public.site_staff_memberships FOR SELECT TO authenticated
 USING(user_id=(SELECT auth.uid()) OR public.site_can_manage(site_id));
CREATE POLICY site_resident_select ON public.site_resident_units FOR SELECT TO authenticated
 USING(user_id=(SELECT auth.uid()) OR EXISTS(
   SELECT 1 FROM public.site_units su WHERE su.id=unit_id AND public.site_can_manage(su.site_id)
 ));

REVOKE ALL ON public.site_sites,public.site_blocks,public.site_units,public.site_staff_memberships,public.site_resident_units FROM anon;
GRANT SELECT ON public.site_sites,public.site_blocks,public.site_units,public.site_staff_memberships,public.site_resident_units TO authenticated;
GRANT UPDATE(occupancy_status) ON public.site_units TO authenticated;

INSERT INTO public.site_sites(slug,name)
VALUES('aya-park-2','Aya Park 2')
ON CONFLICT(slug) DO NOTHING;

INSERT INTO public.site_blocks(site_id,code)
SELECT s.id,c.code FROM public.site_sites s CROSS JOIN (VALUES('A'),('B')) AS c(code)
WHERE s.slug='aya-park-2'
ON CONFLICT(site_id,code) DO NOTHING;

INSERT INTO public.site_units(site_id,block_id,number,code)
SELECT b.site_id,b.id,n.n,b.code || '-' || n.n::text
FROM public.site_blocks b JOIN public.site_sites s ON s.id=b.site_id
CROSS JOIN generate_series(1,10) AS n(n)
WHERE s.slug='aya-park-2' AND b.code IN ('A','B')
ON CONFLICT(site_id,code) DO NOTHING;

INSERT INTO public.site_staff_memberships(site_id,user_id,role)
SELECT s.id,admin.user_id,'manager'
FROM public.site_sites s CROSS JOIN public.ayapark_admins admin
WHERE s.slug='aya-park-2'
ON CONFLICT(site_id,user_id) DO NOTHING;

