-- Restores public.ay2_command exactly as it was in production before
-- 20261221190000_lock_legacy_monthly_and_charge_api.sql.
CREATE OR REPLACE FUNCTION public.ay2_command(p_site uuid, p_action text, p_payload jsonb)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$
 SELECT CASE WHEN p_action IN ('announcement','acknowledge','assignment_add','assignment_edit','assignment_restore') THEN ay2_private.ay5_command(p_site,p_action,p_payload) ELSE ay2_private.command(p_site,p_action,p_payload) END; $function$;
