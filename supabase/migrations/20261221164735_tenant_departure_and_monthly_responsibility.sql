CREATE OR REPLACE FUNCTION ay2_private.manage_assignment(s uuid, act text, p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
 req uuid:=nullif(p->>'request_id','')::uuid;l public.ay3_links;old public.ay3_links;
 pid uuid;u uuid;ident uuid;existing uuid;r text;extra text;d1 date;d2 date;
 cached jsonb;result jsonb;before_person jsonb;role_changed boolean:=false;
BEGIN
 PERFORM ay2_private.require_task_action(s,act,p);
 IF auth.uid() IS NULL OR NOT ay2_private.can(s,'people') THEN RAISE EXCEPTION 'Bu işlem için yetkiniz yok.' USING errcode='42501';END IF;
 IF act NOT IN ('assignment_add','assignment_edit','assignment_remove','assignment_restore') OR act IS NULL THEN RAISE EXCEPTION 'Geçersiz kişi işlemi.';END IF;
 IF req IS NULL THEN RAISE EXCEPTION 'İstek kimliği gerekli.';END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(s::text,0));
 SELECT details INTO cached FROM public.ay2_audit WHERE site_id=s AND action=act AND details->>'request_id'=req::text LIMIT 1;
 IF FOUND THEN
  IF cached->'payload' IS DISTINCT FROM p THEN RAISE EXCEPTION 'Bu istek farklı değerlerle kaydedildi.';END IF;
  RETURN cached->'result'||jsonb_build_object('already_recorded',true);
 END IF;
 IF act<>'assignment_add' THEN
  SELECT * INTO l FROM public.ay3_links WHERE site_id=s AND id=nullif(p->>'id','')::uuid FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Kayıt bulunamadı.';END IF;old:=l;pid:=l.person_id;u:=l.unit_id;ident:=l.id;
  IF p ? 'revision' AND (p->>'revision')::bigint IS DISTINCT FROM l.revision THEN RAISE EXCEPTION 'Kayıt değişti. Görünümü yenileyip tekrar deneyin.';END IF;
 ELSE u:=nullif(p->>'unit_id','')::uuid;pid:=nullif(p->>'person_id','')::uuid;END IF;
 IF NOT EXISTS(SELECT 1 FROM public.site_units WHERE id=u AND site_id=s) THEN RAISE EXCEPTION 'Daire bulunamadı.';END IF;
 IF act='assignment_edit' AND NOT l.active THEN RAISE EXCEPTION 'Bu rol arşivde. Önce geri getirin.';END IF;
 IF act='assignment_remove' THEN
  IF coalesce(p->>'reason','') NOT IN ('mistake','ended','other') THEN RAISE EXCEPTION 'Kaldırma nedenini seçin.';END IF;
  IF length(coalesce(p->>'note',''))>500 THEN RAISE EXCEPTION 'Not en fazla 500 karakter olabilir.';END IF;
  d2:=l.ends_on;
  IF l.role='tenant' AND p->>'reason'<>'mistake' THEN
   d2:=nullif(p->>'ends_on','')::date;
   IF d2 IS NULL OR d2>(now() AT TIME ZONE 'Europe/Istanbul')::date OR (l.starts_on IS NOT NULL AND d2<l.starts_on) THEN
    RAISE EXCEPTION 'Geçerli çıkış tarihi gerekli. Çıkış tarihi başlangıçtan önce veya bugünden sonra olamaz.';
   END IF;
  END IF;
  UPDATE public.ay3_links SET active=false,ends_on=d2,archived_at=now(),archive_reason=p->>'reason',archive_note=coalesce(p->>'note',''),updated_at=now(),revision=revision+1 WHERE id=l.id AND site_id=s;
 ELSE
  IF act='assignment_restore' THEN
   IF l.role='tenant' AND l.ends_on IS NOT NULL AND l.archive_reason IS DISTINCT FROM 'mistake' THEN
    RAISE EXCEPTION 'Yeni kiracılık başlangıcıyla yeni kayıt ekleyin.';
   END IF;
   r:=l.role;d1:=l.starts_on;d2:=l.ends_on;
  ELSE
   r:=coalesce(nullif(p->>'role',''),l.role);d1:=CASE WHEN p ? 'starts_on' THEN nullif(p->>'starts_on','')::date ELSE l.starts_on END;d2:=CASE WHEN p ? 'ends_on' THEN nullif(p->>'ends_on','')::date ELSE l.ends_on END;
   IF d2<d1 THEN RAISE EXCEPTION 'Bitiş tarihi başlangıç tarihinden önce olamaz.';END IF;
   IF r IS NULL OR r NOT IN ('owner','tenant','representative') THEN RAISE EXCEPTION 'Geçerli bir rol seçin.';END IF;
   IF act='assignment_add' AND coalesce((p->>'new_person')::boolean,false) THEN
    IF length(btrim(coalesce(p->>'first_name','')))=0 OR length(btrim(coalesce(p->>'last_name','')))=0 THEN RAISE EXCEPTION 'Ad ve soyad gerekli.';END IF;
    IF length(p->>'first_name')>75 OR length(p->>'last_name')>75 OR length(coalesce(p->>'phone',''))>60 OR length(coalesce(p->>'email',''))>254 OR length(coalesce(p->>'notes',''))>5000 THEN RAISE EXCEPTION 'Kişi bilgileri çok uzun.';END IF;
    INSERT INTO public.ay3_persons(site_id,first_name,last_name,full_name,phone,email,notes,language)
    VALUES(s,btrim(p->>'first_name'),btrim(p->>'last_name'),btrim(p->>'first_name')||' '||btrim(p->>'last_name'),coalesce(p->>'phone',''),coalesce(p->>'email',''),coalesce(p->>'notes',''),'tr') RETURNING id INTO pid;
   END IF;
   SELECT to_jsonb(t) INTO before_person FROM public.ay3_persons t WHERE id=pid AND site_id=s FOR UPDATE;
   IF NOT FOUND THEN RAISE EXCEPTION 'Kişi seçin.';END IF;
   IF act='assignment_edit' AND (p ? 'first_name' OR p ? 'last_name' OR p ? 'phone' OR p ? 'email' OR p ? 'notes') THEN
    IF length(btrim(coalesce(p->>'first_name',before_person->>'first_name')))=0 OR length(btrim(coalesce(p->>'last_name',before_person->>'last_name')))=0 THEN RAISE EXCEPTION 'Ad ve soyad gerekli.';END IF;
    IF length(coalesce(p->>'first_name',''))>75 OR length(coalesce(p->>'last_name',''))>75 OR length(coalesce(p->>'phone',''))>60 OR length(coalesce(p->>'email',''))>254 OR length(coalesce(p->>'notes',''))>5000 THEN RAISE EXCEPTION 'Kişi bilgileri çok uzun.';END IF;
    UPDATE public.ay3_persons SET first_name=btrim(coalesce(p->>'first_name',first_name)),last_name=btrim(coalesce(p->>'last_name',last_name)),
     full_name=btrim(coalesce(p->>'first_name',first_name))||' '||btrim(coalesce(p->>'last_name',last_name)),
     phone=coalesce(p->>'phone',phone),email=coalesce(p->>'email',email),notes=coalesce(p->>'notes',notes) WHERE id=pid AND site_id=s;
   END IF;
  END IF;
  IF act='assignment_add' AND r='tenant' AND d2 IS NOT NULL THEN
   RAISE EXCEPTION 'Biten kiracılık için Eski Kiracı rolünü seçin.';
  END IF;
  IF act='assignment_edit' AND l.role=r THEN
   IF r='tenant' AND d2 IS NOT NULL THEN
    IF d2>(now() AT TIME ZONE 'Europe/Istanbul')::date THEN RAISE EXCEPTION 'Çıkış tarihi bugünden sonra olamaz.';END IF;
    UPDATE public.ay3_links SET starts_on=d1,ends_on=d2,active=false,archived_at=now(),archive_reason='ended',archive_note='',updated_at=now(),revision=revision+1 WHERE id=l.id AND site_id=s;
   ELSE
    UPDATE public.ay3_links SET starts_on=d1,ends_on=d2,updated_at=now(),revision=revision+1 WHERE id=l.id AND site_id=s;
   END IF;
  ELSE
   IF act='assignment_edit' THEN
    IF NOT l.active THEN RAISE EXCEPTION 'Bu rol arşivde. Önce geri getirin.';END IF;
    UPDATE public.ay3_links SET active=false,archived_at=now(),archive_reason='role_changed',updated_at=now(),revision=revision+1 WHERE id=l.id AND site_id=s;
   END IF;
   SELECT id INTO existing FROM public.ay3_links WHERE site_id=s AND unit_id=u AND person_id=pid AND role=r AND active ORDER BY id LIMIT 1;
   IF existing IS NOT NULL THEN ident:=existing;
   ELSE
    IF r='tenant' AND EXISTS(SELECT 1 FROM public.ay3_links h WHERE h.site_id=s AND h.unit_id=u AND h.person_id=pid AND h.role='tenant'
      AND (l.id IS NULL OR h.id<>l.id) AND coalesce(h.archive_reason,'') NOT IN ('mistake','duplicate_history','role_changed')
      AND (h.active OR h.ends_on IS NOT NULL) AND daterange(h.starts_on,h.ends_on,'[]') && daterange(d1,d2,'[]')) THEN
     RAISE EXCEPTION 'Bu kişinin çakışan kiracılık kaydı var. Tarihleri kontrol edin.';
    END IF;
    INSERT INTO public.ay3_links(site_id,unit_id,person_id,role,starts_on,ends_on,active,responsibility,primary_contact)
    VALUES(s,u,pid,r,d1,d2,true,coalesce(l.responsibility,''),coalesce(l.primary_contact,false)) RETURNING id INTO ident;
   END IF;
  END IF;
  extra:=nullif(p->>'additional_role','');
  IF extra IS NOT NULL THEN
   IF extra NOT IN ('owner','tenant','representative') THEN RAISE EXCEPTION 'Geçerli bir rol seçin.';END IF;
   IF NOT EXISTS(SELECT 1 FROM public.ay3_links WHERE site_id=s AND unit_id=u AND person_id=pid AND role=extra AND active) THEN
    INSERT INTO public.ay3_links(site_id,unit_id,person_id,role,starts_on,ends_on,active) VALUES(s,u,pid,extra,d1,d2,true);
   END IF;
  END IF;
 END IF;
 result:=jsonb_build_object('ok',true,'id',ident);
 INSERT INTO public.ay2_audit(site_id,actor,action,entity_id,details) VALUES(s,auth.uid(),act,ident,jsonb_build_object('request_id',req,'payload',p,'before',to_jsonb(old),'person_before',before_person,'result',result));
 RETURN result;
END;$function$;

CREATE OR REPLACE FUNCTION public.ay3_add_historical_assignment(p_site uuid, p_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
 v_person uuid;v_unit uuid;v_role text;v_id uuid;v_first text;v_last text;
 v_start date;v_end date;v_successor date;v_updated integer:=0;v_end_auto boolean:=false;
BEGIN
 IF NOT ay2_private.can(p_site,'people') THEN RAISE EXCEPTION 'Bu işlem için yetkiniz yok.' USING errcode='42501';END IF;
 v_unit:=nullif(p_payload->>'unit_id','')::uuid;v_role:=p_payload->>'role';
 IF v_role NOT IN('owner','tenant','representative') OR v_role IS NULL THEN RAISE EXCEPTION 'Geçerli geçmiş rolü seçin.';END IF;
 IF NOT EXISTS(SELECT 1 FROM public.site_units WHERE id=v_unit AND site_id=p_site) THEN RAISE EXCEPTION 'Daire bulunamadı.';END IF;
 v_start:=nullif(p_payload->>'starts_on','')::date;v_end:=nullif(p_payload->>'ends_on','')::date;
 IF v_start IS NOT NULL AND v_end IS NOT NULL AND v_end<v_start THEN RAISE EXCEPTION 'Tarihleri kontrol edin.';END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(p_site::text,0));
 IF coalesce((p_payload->>'new_person')::boolean,false) THEN
  v_first:=btrim(coalesce(p_payload->>'first_name',''));v_last:=btrim(coalesce(p_payload->>'last_name',''));
  IF v_first='' OR v_last='' OR length(v_first)>75 OR length(v_last)>75 THEN RAISE EXCEPTION 'Ad ve soyadı kontrol edin.';END IF;
  INSERT INTO public.ay3_persons(site_id,full_name,first_name,last_name,phone,email,notes)
  VALUES(p_site,v_first||' '||v_last,v_first,v_last,left(coalesce(p_payload->>'phone',''),60),left(coalesce(p_payload->>'email',''),254),left(coalesce(p_payload->>'notes',''),5000)) RETURNING id INTO v_person;
 ELSE
  v_person:=nullif(p_payload->>'person_id','')::uuid;
  IF NOT EXISTS(SELECT 1 FROM public.ay3_persons WHERE id=v_person AND site_id=p_site AND archived_at IS NULL) THEN RAISE EXCEPTION 'Kişi bulunamadı.';END IF;
 END IF;
 IF EXISTS(SELECT 1 FROM public.ay3_links WHERE site_id=p_site AND unit_id=v_unit AND person_id=v_person AND role=v_role AND active=true) THEN
  RAISE EXCEPTION 'Bu kişinin aynı dairede güncel rolü var.';
 END IF;
 -- Never create the same historical relationship twice, regardless of the previous end-date value.
 IF EXISTS(SELECT 1 FROM public.ay3_links WHERE site_id=p_site AND unit_id=v_unit AND person_id=v_person AND role=v_role
  AND starts_on IS NOT DISTINCT FROM v_start AND archive_reason IN('historical_import','duplicate_history')) THEN
  RAISE EXCEPTION 'Dieser historische Eintrag existiert bereits. Bitte den Eigentümerverlauf prüfen und korrigieren.' USING errcode='P0001';
 END IF;
 IF v_role='tenant' AND EXISTS(SELECT 1 FROM public.ay3_links t WHERE t.site_id=p_site AND t.unit_id=v_unit AND t.person_id=v_person AND t.role='tenant'
  AND coalesce(t.archive_reason,'') NOT IN ('mistake','duplicate_history','role_changed')
  AND (t.active OR t.ends_on IS NOT NULL) AND daterange(t.starts_on,t.ends_on,'[]') && daterange(v_start,v_end,'[]')) THEN
  RAISE EXCEPTION 'Bu kişinin çakışan kiracılık kaydı var. Tarihleri kontrol edin.';
 END IF;
 IF v_role='owner' AND v_start IS NOT NULL THEN
  SELECT min(n.starts_on) INTO v_successor FROM public.ay3_links n
  WHERE n.site_id=p_site AND n.unit_id=v_unit AND n.role='owner' AND n.person_id<>v_person
    AND n.starts_on>v_start AND n.archive_reason IS DISTINCT FROM 'duplicate_history';
  IF v_successor IS NOT NULL THEN
   IF v_end IS NOT NULL AND v_end>=v_successor THEN
    RAISE EXCEPTION 'Eigentumszeitraum überlappt den folgenden Eigentümer. Bitte Zeitraum korrigieren.' USING errcode='P0001';
   END IF;
   IF v_end IS NULL THEN v_end:=v_successor-1;v_end_auto:=true;END IF;
  END IF;
 END IF;
 INSERT INTO public.ay3_links(site_id,unit_id,person_id,role,active,archived_at,archive_reason,archive_note,starts_on,ends_on,ends_on_auto,primary_contact,mandates)
 VALUES(p_site,v_unit,v_person,v_role,false,now(),'historical_import',left(coalesce(p_payload->>'archive_note',''),500),v_start,v_end,v_end_auto,false,'{}')
 RETURNING id INTO v_id;
 -- Only unset ends on imported, archived owner rows are filled. Never alter a manually supplied end.
 IF v_role='owner' AND v_start IS NOT NULL THEN
  WITH following AS (
   SELECT h.id,min(n.starts_on)-1 AS inferred_end
   FROM public.ay3_links h JOIN public.ay3_links n ON n.site_id=h.site_id AND n.unit_id=h.unit_id
     AND n.role='owner' AND n.person_id<>h.person_id AND n.starts_on>h.starts_on
     AND n.archive_reason IS DISTINCT FROM 'duplicate_history'
   WHERE h.site_id=p_site AND h.unit_id=v_unit AND h.role='owner' AND h.archive_reason='historical_import'
     AND h.active=false AND h.starts_on IS NOT NULL AND h.ends_on IS NULL
   GROUP BY h.id
  )
  UPDATE public.ay3_links h SET ends_on=f.inferred_end,ends_on_auto=true,updated_at=now(),revision=h.revision+1
  FROM following f WHERE h.id=f.id AND f.inferred_end IS NOT NULL;
  GET DIAGNOSTICS v_updated=ROW_COUNT;
 END IF;
 INSERT INTO public.ay2_audit(site_id,actor,action,entity_id,details) VALUES
 (p_site,auth.uid(),'historical_assignment_add',v_id,jsonb_build_object('unit_id',v_unit,'person_id',v_person,'role',v_role,'starts_on',v_start,'ends_on',v_end,'auto_end_updates',v_updated));
 RETURN jsonb_build_object('ok',true,'id',v_id,'person_id',v_person,'ends_on',v_end,'auto_end_updates',v_updated);
END
$function$;

CREATE OR REPLACE FUNCTION ay2_private.ay5_command_review_core(s uuid, act text, p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE op public.ay5_operations; oid uuid; ident uuid; res jsonb; plan jsonb; row record; item jsonb; ids uuid[]; weights bigint[]; amounts bigint[]; denom numeric; total bigint; leftovers bigint; idx int; n int; cat text; ref text; l public.ay3_links; ex public.ay5_monthly_exceptions; old public.ay2_announcements; targets uuid[]; blocks text[]; start_on date; levy public.ay3_levy_reviews;
BEGIN
 PERFORM ay2_private.require_task_action(s,act,p);
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Giriş gerekli.' USING errcode='42501';END IF;
 IF act IN ('batch_charge','monthly_v5') AND NOT ay2_private.can(s,'admin') THEN RAISE EXCEPTION 'Superadmin approval required' USING errcode='42501';END IF;
 IF act='acknowledge' THEN
  SELECT * INTO old FROM public.ay2_announcements WHERE site_id=s AND id=(p->>'id')::uuid FOR SHARE;
  IF NOT FOUND OR NOT ay2_private.ay5_receives(old.id) OR NOT old.published OR old.revision IS DISTINCT FROM (p->>'revision')::int OR old.starts_at>now() OR old.ends_at<=now() THEN RAISE EXCEPTION 'Duyuru sürümü değişti. Yeniden açın.' USING errcode='42501';END IF;
  INSERT INTO public.ay3_acknowledgements VALUES(s,old.id,auth.uid(),old.revision,now()) ON CONFLICT DO NOTHING;RETURN jsonb_build_object('ok',true);
 END IF;
 IF act='announcement' THEN
  IF NOT ay2_private.can(s,'announcements') THEN RAISE EXCEPTION 'Yetkiniz yok.' USING errcode='42501';END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(s::text,0));
  SELECT coalesce(array_agg(x::uuid),'{}') INTO targets FROM jsonb_array_elements_text(coalesce(p->'target_units','[]')) x;
  SELECT coalesce(array_agg(x),'{}') INTO blocks FROM jsonb_array_elements_text(coalesce(p->'target_blocks','[]')) x;
  IF EXISTS(SELECT 1 FROM unnest(targets) u WHERE NOT EXISTS(SELECT 1 FROM public.site_units WHERE id=u AND site_id=s)) OR EXISTS(SELECT 1 FROM unnest(blocks) b WHERE NOT EXISTS(SELECT 1 FROM public.site_blocks WHERE code=b AND site_id=s)) THEN RAISE EXCEPTION 'Hedef daire veya blok geçersiz.';END IF;
  IF p->>'target_kind'='units' AND cardinality(targets)=0 OR p->>'target_kind'='blocks' AND cardinality(blocks)=0 THEN RAISE EXCEPTION 'Hedef seçin.';END IF;
  res:=ay2_private.command(s,act,p);ident:=(res->>'id')::uuid;
  UPDATE public.ay2_announcements SET popup_on_login=coalesce((p->>'popup_on_login')::boolean,false),target_kind=coalesce(p->>'target_kind','all'),target_units=targets,target_blocks=blocks,title_de=coalesce(p->>'title_de',''),body_de=coalesce(p->>'body_de','') WHERE id=ident AND site_id=s;
  RETURN res;
 END IF;
 IF act IN ('assignment_add','assignment_edit','assignment_restore') THEN
  SELECT * INTO l FROM public.ay3_links WHERE site_id=s AND id=nullif(p->>'id','')::uuid;
  res:=ay2_private.command(s,act,p);
  IF p ? 'mandates' THEN
   UPDATE public.ay3_links SET mandates=CASE WHEN role='representative' THEN ARRAY(SELECT DISTINCT jsonb_array_elements_text(p->'mandates')) ELSE '{}' END WHERE id=(res->>'id')::uuid AND site_id=s;
   INSERT INTO public.ay2_audit(site_id,actor,action,entity_id,details) SELECT s,auth.uid(),'notification_mandates',id,jsonb_build_object('before',coalesce(to_jsonb(l.mandates),'[]'::jsonb),'after',to_jsonb(mandates),'request_id',p->>'request_id') FROM public.ay3_links WHERE site_id=s AND id=(res->>'id')::uuid AND coalesce(l.mandates,'{}') IS DISTINCT FROM mandates;
  END IF;
  RETURN res;
 END IF;
 IF NOT ay2_private.can(s,'finance') THEN RAISE EXCEPTION 'Bu işlem için yetkiniz yok.' USING errcode='42501'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(s::text,0));
 SELECT * INTO op FROM public.ay5_operations WHERE site_id=s AND request_id=(p->>'request_id')::uuid;
 IF FOUND THEN IF op.payload IS DISTINCT FROM (p||jsonb_build_object('_action',act)) THEN RAISE EXCEPTION 'Bu istek farklı değerlerle kaydedildi.';END IF;RETURN op.result||'{"already_recorded":true}'::jsonb;END IF;
 IF act='batch_charge' AND p->>'debt_group'='capital' THEN
  SELECT r.* INTO levy FROM public.ay3_levy_reviews r JOIN public.ay3_charge_drafts d ON d.id=r.draft_id AND d.site_id=r.site_id
  WHERE r.site_id=s AND d.id=(p->>'request_id')::uuid AND d.status='pending' AND d.action=act
   AND r.status='documented' AND d.payload=r.draft_snapshot
   AND p=(d.payload||jsonb_build_object('request_id',d.id,'confirmed',true));
  IF NOT FOUND THEN RAISE EXCEPTION 'Levy review documented approval required';END IF;
 END IF;
 INSERT INTO public.ay5_operations(site_id,request_id,payload,created_by) VALUES(s,(p->>'request_id')::uuid,p||jsonb_build_object('_action',act),auth.uid()) RETURNING id INTO oid;
 IF act='monthly_exception' THEN
  IF NOT EXISTS(SELECT 1 FROM public.site_units WHERE id=(p->>'unit_id')::uuid AND site_id=s) OR (nullif(p->>'person_id','') IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.ay3_links WHERE site_id=s AND unit_id=(p->>'unit_id')::uuid AND person_id=(p->>'person_id')::uuid)) THEN RAISE EXCEPTION 'Daire ve kişiyi kontrol edin.';END IF;
  IF EXISTS(SELECT 1 FROM public.ay5_monthly_exceptions WHERE site_id=s AND unit_id=(p->>'unit_id')::uuid AND kind=p->>'kind' AND disabled_at IS NULL AND daterange(valid_from,valid_to,'[]') && daterange((p->>'valid_from')::date,nullif(p->>'valid_to','')::date,'[]')) THEN RAISE EXCEPTION 'Bu dönem için istisna zaten var.';END IF;
  INSERT INTO public.ay5_monthly_exceptions(site_id,unit_id,person_id,kind,reference_cents,valid_from,valid_to,reason,decision_ref,created_by) VALUES(s,(p->>'unit_id')::uuid,nullif(p->>'person_id','')::uuid,p->>'kind',(p->>'reference_cents')::bigint,(p->>'valid_from')::date,nullif(p->>'valid_to','')::date,p->>'reason',p->>'decision_ref',auth.uid()) RETURNING id INTO ident;
 ELSIF act='disable_exception' THEN
  IF length(btrim(coalesce(p->>'reason','')))<3 THEN RAISE EXCEPTION 'Gerekçe gerekli.';END IF;
  UPDATE public.ay5_monthly_exceptions SET disabled_at=now() WHERE site_id=s AND id=(p->>'id')::uuid AND disabled_at IS NULL RETURNING id INTO ident;IF ident IS NULL THEN RAISE EXCEPTION 'Aktif istisna bulunamadı.';END IF;
 ELSIF act='budget' THEN
  INSERT INTO public.ay5_budget VALUES(s,(p->>'restricted_cents')::bigint,(p->>'planned_cents')::bigint,p->>'reason',auth.uid(),now()) ON CONFLICT(site_id) DO UPDATE SET restricted_cents=excluded.restricted_cents,planned_cents=excluded.planned_cents,reason=excluded.reason,updated_by=excluded.updated_by,updated_at=excluded.updated_at;
 ELSIF act IN ('batch_charge','monthly_v5') THEN
  IF coalesce((p->>'confirmed')::boolean,false) IS NOT TRUE THEN RAISE EXCEPTION 'Önizlemeyi onaylayın.';END IF;
  IF length(btrim(coalesce(p->>'basis_ref','')))<3 THEN RAISE EXCEPTION 'Karar / dayanak referansı gerekli.';END IF;
  SELECT array_agg(u.id ORDER BY u.id) INTO ids FROM public.site_units u JOIN public.site_blocks b ON b.id=u.block_id WHERE u.site_id=s AND (p->>'scope'='all' OR b.code=p->>'scope' OR p->>'scope'='selected' AND u.id::text IN (SELECT jsonb_array_elements_text(coalesce(p->'unit_ids','[]'))));
  FOR item IN SELECT value FROM jsonb_array_elements(coalesce(p->'exclusions','[]')) LOOP
   IF NOT ((item->>'unit_id')::uuid=ANY(ids)) OR length(btrim(coalesce(item->>'reason','')))<3 THEN RAISE EXCEPTION 'Hariç tutma gerekçesi gerekli.';END IF;
   ids:=array_remove(ids,(item->>'unit_id')::uuid);
  END LOOP;
  IF coalesce(cardinality(ids),0) NOT BETWEEN 1 AND 20 THEN RAISE EXCEPTION '1–20 daire seçin.';END IF;
  total:=(p->>'cents')::bigint;IF total IS NULL OR total NOT BETWEEN 1 AND 900000000000 THEN RAISE EXCEPTION 'Tutar geçersiz.';END IF;
  IF coalesce(p->>'distribution','') NOT IN ('total','per_unit','shares') THEN RAISE EXCEPTION 'Dağıtım türünü seçin.';END IF;
  weights:='{}';amounts:='{}';denom:=0;
  FOREACH ident IN ARRAY ids LOOP n:=CASE WHEN p->>'distribution'='shares' THEN (p->'weights'->>ident::text)::int ELSE 1 END;IF n IS NULL OR n<=0 OR n>1000000000 THEN RAISE EXCEPTION 'Arsa paylarını kontrol edin.';END IF;weights:=array_append(weights,n);denom:=denom+n;END LOOP;
  FOR idx IN 1..cardinality(ids) LOOP amounts:=array_append(amounts,CASE WHEN p->>'distribution'='per_unit' THEN total ELSE floor(total::numeric*weights[idx]/denom)::bigint END);END LOOP;
  IF p->>'distribution'<>'per_unit' THEN
   SELECT total-sum(x) INTO leftovers FROM unnest(amounts) x;
   FOR row IN SELECT i FROM generate_subscripts(weights,1) i ORDER BY mod(total::numeric*weights[i],denom) DESC,i LIMIT leftovers LOOP amounts[row.i]:=amounts[row.i]+1;END LOOP;
  END IF;
  IF (SELECT sum(x) FROM unnest(amounts) x)>900000000000 OR 0=ANY(amounts) THEN RAISE EXCEPTION 'Dağıtım tutarını kontrol edin.';END IF;
  cat:=CASE WHEN act='monthly_v5' THEN 'Aidat' ELSE p->>'category' END;
  IF act='batch_charge' AND cat NOT IN ('Genel Gider / İşletme','Bakım ve Onarım','Demirbaş') THEN RAISE EXCEPTION 'Kategori seçin.';END IF;
  IF p->>'debt_group' NOT IN ('general','capital','legal') THEN RAISE EXCEPTION 'Borç grubunu seçin.';END IF;
  start_on:=(p->>'due_on')::date;res:=jsonb_build_object('charges','[]'::jsonb,'excluded','[]'::jsonb,'operation_id',oid);
  FOR idx IN 1..cardinality(ids) LOOP
   SELECT * INTO l FROM public.ay3_links WHERE site_id=s AND id=(p->'debtors'->>ids[idx]::text)::uuid AND unit_id=ids[idx] AND role IN ('owner','tenant')
  AND (
   (levy.id IS NOT NULL AND role='owner' AND ((active AND archived_at IS NULL) OR (starts_on IS NOT NULL AND ends_on IS NOT NULL AND coalesce(archive_reason,'') NOT IN ('mistake','duplicate_history','person_archived','role_changed'))))
   OR (levy.id IS NULL AND ((active AND archived_at IS NULL) OR (act='monthly_v5' AND (
      (starts_on IS NOT NULL AND ends_on IS NOT NULL AND coalesce(archive_reason,'') NOT IN ('mistake','duplicate_history','person_archived','role_changed'))
      OR (role='tenant' AND ends_on IS NOT NULL AND archive_reason IN ('ended','other'))
   ))))
  )
 AND (starts_on IS NULL OR starts_on<=coalesce(levy.liability_on,start_on)) AND (ends_on IS NULL OR ends_on>=coalesce(levy.liability_on,start_on));
   IF NOT FOUND THEN RAISE EXCEPTION 'Her daire için sorumlu kişiyi seçin.';END IF;
   IF act='monthly_v5' THEN
    SELECT * INTO ex FROM public.ay5_monthly_exceptions WHERE site_id=s AND unit_id=ids[idx] AND (person_id IS NULL OR person_id=l.person_id) AND kind='exemption' AND disabled_at IS NULL AND valid_from<=start_on AND (valid_to IS NULL OR valid_to>=start_on) ORDER BY created_at LIMIT 1;
    IF FOUND THEN IF ex.reference_cents IS DISTINCT FROM amounts[idx] THEN RAISE EXCEPTION 'İstisna tutarı değişti. Kararı yeniden kontrol edin.';END IF;res:=jsonb_set(res,'{excluded}',res->'excluded'||jsonb_build_array(to_jsonb(ex)));CONTINUE;END IF;
   END IF;
   IF (p->'expected'->>ids[idx]::text)::bigint IS DISTINCT FROM amounts[idx] THEN RAISE EXCEPTION 'Önizleme değişti. Yeniden kontrol edin.';END IF;
   ref:=CASE WHEN act='monthly_v5' THEN 'monthly:'||date_trunc('month',start_on)::date ELSE 'batch:'||oid END;
   IF EXISTS(SELECT 1 FROM public.ay2_charges WHERE site_id=s AND unit_id=ids[idx] AND reference=ref) THEN RAISE EXCEPTION 'Bu dönem için aidat zaten oluşturuldu.';END IF;
   item:=ay2_private.command(s,'charge',jsonb_build_object('unit_id',ids[idx],'link_id',l.id,'category',cat,'label',p->>'label','due_on',start_on,'cents',amounts[idx],'payer',l.role,'reference',ref,'period_from',p->>'period_from','period_to',p->>'period_to'));
   ident:=(item->>'id')::uuid;
   UPDATE public.ay2_charges SET operation_id=oid,debt_group=p->>'debt_group',distribution_basis=jsonb_build_object('distribution',p->>'distribution','weight',weights[idx],'basis_ref',p->>'basis_ref') || CASE WHEN levy.id IS NOT NULL THEN jsonb_build_object('levy_review_id',levy.id,'liability_on',levy.liability_on,'decision_date',levy.decision_date,'review_fingerprint',levy.draft_fingerprint) ELSE '{}'::jsonb END WHERE id=ident;
   res:=jsonb_set(res,'{charges}',res->'charges'||jsonb_build_array(jsonb_build_object('id',ident,'unit_id',ids[idx],'cents',amounts[idx])));
  END LOOP;
 ELSIF act='auto_allocate' THEN
  IF coalesce((p->>'confirmed')::boolean,false) IS NOT TRUE THEN RAISE EXCEPTION 'Önizlemeyi onaylayın.';END IF;
  plan:=ay2_private.ay5_payment_plan(s,p);IF plan IS DISTINCT FROM p->'expected_plan' THEN RAISE EXCEPTION 'Ödeme bakiyesi değişti. Yeniden kontrol edin.';END IF;
  FOR item IN SELECT value FROM jsonb_array_elements(plan->'allocations') LOOP PERFORM ay2_private.command(s,'allocate',jsonb_build_object('request_id',gen_random_uuid(),'entry_id',p->>'entry_id','charge_id',item->>'charge_id','cents',item->>'cents'));END LOOP;
  IF (plan->>'credit_cents')::bigint>0 THEN
   item:=ay2_private.command(s,'credit',jsonb_build_object('request_id',gen_random_uuid(),'entry_id',p->>'entry_id','unit_id',p->>'unit_id','person_id',p->>'person_id','cents',plan->>'credit_cents'));
   UPDATE public.ay3_credits SET debt_group=p->>'group' WHERE id=(item->>'id')::uuid;
  END IF;res:=plan;
 ELSE RAISE EXCEPTION 'Bilinmeyen işlem.';
 END IF;
 res:=coalesce(res,jsonb_build_object('ok',true,'id',ident));UPDATE public.ay5_operations SET result=res WHERE id=oid;
 INSERT INTO public.ay2_audit(site_id,actor,action,entity_id,details) VALUES(s,auth.uid(),act,oid,jsonb_build_object('request_id',p->>'request_id','payload',p,'result',res));
 RETURN res;
END; $function$;
