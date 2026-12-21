CREATE TABLE public.ay2_devir_snapshot (
  site_id uuid NOT NULL REFERENCES public.site_sites(id),
  unit_id uuid NOT NULL REFERENCES public.site_units(id),
  source_row smallint NOT NULL,
  source_name text NOT NULL,
  source_role text NOT NULL CHECK (source_role IN ('owner','tenant')),
  source_date date NOT NULL DEFAULT DATE '2026-10-09',
  source_period text NOT NULL DEFAULT '01.01.2020–30.10.2026',
  categories jsonb NOT NULL,
  total_cents bigint NOT NULL CHECK (total_cents >= 0),
  source_document text NOT NULL DEFAULT '20_01-26_11 detayli bakiye listesi.pdf',
  PRIMARY KEY(site_id,source_row)
);
ALTER TABLE public.ay2_devir_snapshot ENABLE ROW LEVEL SECURITY;
CREATE POLICY ay2_devir_snapshot_read ON public.ay2_devir_snapshot FOR SELECT TO authenticated USING (
  ay2_private.can(site_id,'finance')
  OR EXISTS (
    SELECT 1 FROM public.site_resident_units ru
    WHERE ru.unit_id=ay2_devir_snapshot.unit_id
      AND ru.user_id=(SELECT auth.uid())
      AND ru.active
  )
);
REVOKE ALL ON public.ay2_devir_snapshot FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.ay2_devir_snapshot TO authenticated;
COMMENT ON TABLE public.ay2_devir_snapshot IS 'Immutable source transcription of old management 09.10.2026 categorized balance list. No frontend modification rights. This is separate from current receivables.';
