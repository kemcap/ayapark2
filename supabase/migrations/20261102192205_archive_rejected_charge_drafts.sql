CREATE OR REPLACE FUNCTION public.ay3_archive_charge_draft(p_site uuid,p_id uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v public.ay3_charge_drafts;
BEGIN
 IF auth.uid() IS NULL OR NOT ay2_private.can(p_site,'admin') THEN RAISE EXCEPTION 'Access denied' USING ERRCODE='42501'; END IF;
 SELECT * INTO v FROM public.ay3_charge_drafts WHERE id=p_id AND site_id=p_site FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Draft not found'; END IF;
 IF v.status='archived' THEN RETURN jsonb_build_object('archived',true); END IF;
 IF v.status<>'rejected' THEN RAISE EXCEPTION 'Only rejected drafts can be archived'; END IF;
 UPDATE public.ay3_charge_drafts SET status='archived' WHERE id=p_id AND site_id=p_site;
 INSERT INTO public.ay2_audit(site_id,actor,action,entity_id,details) VALUES(p_site,auth.uid(),'charge_draft_archived',p_id,jsonb_build_object('previous_status','rejected'));
 RETURN jsonb_build_object('archived',true);
END $$;
REVOKE ALL ON FUNCTION public.ay3_archive_charge_draft(uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.ay3_archive_charge_draft(uuid,uuid) TO authenticated;
