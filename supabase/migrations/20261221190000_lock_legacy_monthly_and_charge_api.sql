-- Lock the legacy finance entry points 'monthly' and 'charge' on the public API.
--
-- Why (audit 2026-12-21, findings H2 and M1):
-- * 'monthly' creates dues for all units with its own debtor rules (links without
--   a start date are never bound). 'monthly_v5' replaces it and requires an
--   explicitly chosen debtor per unit.
-- * 'charge' inserts with the default debt_group 'legacy'. The resident view
--   (redacted_unit_finance) and automatic payment matching (ay5_payment_plan)
--   then treat such a charge as inherited debt (Devir), while the staff view
--   treats it as current. 'batch_charge' replaces it and sets the debt group.
--
-- Neither action has a button in the app any more. Internal callers
-- (monthly_v5, batch_charge, charge drafts) use ay2_private.command directly and
-- are not affected. Production check on 2026-12-21: no existing charge is
-- affected (0 charges with debt_group 'legacy' outside inherited references).
--
-- Rollback: supabase/rollback/20261221190000_lock_legacy_monthly_and_charge_api.sql

CREATE OR REPLACE FUNCTION public.ay2_command(p_site uuid, p_action text, p_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
BEGIN
 IF p_action IN ('monthly','charge') THEN
  RAISE EXCEPTION 'Bu eski işlem kapatıldı. Aidat oluştur / Borç ekle (V5) kullanın.' USING errcode='42501';
 END IF;
 IF p_action IN ('announcement','acknowledge','assignment_add','assignment_edit','assignment_restore') THEN
  RETURN ay2_private.ay5_command(p_site,p_action,p_payload);
 END IF;
 RETURN ay2_private.command(p_site,p_action,p_payload);
END;
$function$;
