import {createClient} from "npm:@supabase/supabase-js@2";
import webpush from "npm:web-push@3.6.7";
const url=Deno.env.get("SUPABASE_URL")!;
const service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const publicKey="BNYDTV5UHR9HE47JNoX3h0R6PHiCCdOUIp5Zp6-C2BXA7_B5_NcNvIbc8VzM9we8YlSLQlYnRUjuTrgiJA2qx6Q";
// The VAPID private key is a secret and must not live in this public repository.
// Set it once with: supabase secrets set AY_VAPID_PRIVATE_KEY=...
const privateKey=Deno.env.get("AY_VAPID_PRIVATE_KEY")!;
webpush.setVapidDetails("https://kemcap.github.io/ayapark2/",publicKey,privateKey);
const admin=createClient(url,service,{auth:{persistSession:false}});
const respond=(data:unknown,status=200)=>new Response(JSON.stringify(data),{status,headers:{"Content-Type":"application/json","Access-Control-Allow-Origin":"https://kemcap.github.io","Access-Control-Allow-Headers":"authorization,apikey,content-type","Vary":"Origin"}});
Deno.serve(async req=>{
 if(req.method==="OPTIONS")return new Response(null,{headers:{"Access-Control-Allow-Origin":"https://kemcap.github.io","Access-Control-Allow-Headers":"authorization,apikey,content-type","Access-Control-Allow-Methods":"POST"}});
 if(req.method!=="POST")return respond({error:"method"},405);
 try{
  const auth=req.headers.get("Authorization")||"";
  const jwt=auth.startsWith("Bearer ")?auth.slice(7):"";
  const request=await req.json();
  if(request?.kind==="phone_recovery"){
   // Internal signed call only, not invocable by a public browser or user JWT.
   if(jwt!==service)return respond({error:"forbidden"},403);
   const id=request.request_id,stamp=request.ts,sig=request.signature;
   if(typeof id!=="string"||!/^[-a-f0-9]{36}$/i.test(id)||
       !Number.isSafeInteger(stamp)||Math.abs(Date.now()-stamp)>300000||
       typeof sig!=="string"||!/^[a-f0-9]{64}$/.test(sig))return respond({error:"invalid_request"},400);
   const secret=Deno.env.get("AY_AUTH_RATE_SECRET")||"";
   if(secret.length<32)return respond({error:"not_enabled"},503);
   const key=await crypto.subtle.importKey("raw",new TextEncoder().encode(secret),
    {name:"HMAC",hash:"SHA-256"},false,["sign"]);
   const signed=await crypto.subtle.sign("HMAC",key,new TextEncoder().encode(id+":"+stamp));
   const expected=Array.from(new Uint8Array(signed)).map(x=>x.toString(16).padStart(2,"0")).join("");
   let delta=0;for(let i=0;i<64;i++)delta|=sig.charCodeAt(i)^expected.charCodeAt(i);
   if(delta!==0)return respond({error:"forbidden"},403);
   const {data:siteId,error:claimError}=await admin.rpc("ay_recovery_request_claim_push",{p_id:id});
   if(claimError||!siteId)return respond({ok:true,sent:0,skipped:true});
   const {data:managers,error:staffError}=await admin.from("site_staff_memberships")
    .select("user_id").eq("site_id",siteId).eq("role","manager");
   if(staffError)return respond({error:"staff_error"},500);
   const managerIds=(managers||[]).map(m=>m.user_id);
   if(!managerIds.length)return respond({ok:true,sent:0});
   const {data:subscriptions,error:subError}=await admin.from("ay10_push_subscriptions")
    .select("id,user_id,endpoint,p256dh,auth_key").eq("site_id",siteId).eq("enabled",true)
    .in("user_id",managerIds).limit(100);
   if(subError)return respond({error:"subscriptions_error"},500);
   const payload=JSON.stringify({title:"AYA PARK 2",body:"Yeni bir şifre yenileme talebi var. Yönetim panelinden inceleyin.",
    url:"https://kemcap.github.io/ayapark2/#overview",tag:"ayapark-recovery-"+id});
   let sent=0,failed=0;
   for(const sub of subscriptions||[]){
    try{
     await webpush.sendNotification({endpoint:sub.endpoint,keys:{p256dh:sub.p256dh,auth:sub.auth_key}},payload,
      {TTL:86400,urgency:"normal"});
     sent++;
    }catch(err){
     failed++;
     const status=Number((err as any)?.statusCode||0);
     if(status===404||status===410)await admin.from("ay10_push_subscriptions").update({enabled:false}).eq("id",sub.id);
    }
   }
   return respond({ok:true,sent,failed});
  }
  if(!jwt)return respond({error:"unauthorized"},401);
  const {data:{user},error:userError}=await admin.auth.getUser(jwt);
  if(userError||!user)return respond({error:"unauthorized"},401);
  const siteId=request?.site_id,announcementId=request?.announcement_id;
  if(typeof siteId!=="string"||typeof announcementId!=="string")return respond({error:"invalid_request"},400);
  const {data:staff,error:staffErr}=await admin.from("site_staff_memberships").select("role").eq("site_id",siteId).eq("user_id",user.id).limit(1);
  if(staffErr||!staff?.some(s=>["manager","super","admin"].includes(s.role)))return respond({error:"forbidden"},403);
  const {data:a,error:annErr}=await admin.from("ay2_announcements").select("id,site_id,revision,published,priority,target_kind,starts_at,ends_at").eq("id",announcementId).eq("site_id",siteId).single();
  if(annErr||!a||!a.published||!["important","urgent"].includes(a.priority)||a.target_kind!=="all")return respond({error:"not_eligible"},422);
  const now=new Date().toISOString();
  if(a.starts_at&&a.starts_at>now||a.ends_at&&a.ends_at<now)return respond({error:"outside_window"},422);
  const {data:subs,error:subsError}=await admin.from("ay10_push_subscriptions").select("id,endpoint,p256dh,auth_key").eq("site_id",siteId).eq("enabled",true).limit(500);
  if(subsError)return respond({error:"subscriptions_error"},500);
  let sent=0,failed=0,skipped=0;
  const payload=JSON.stringify({title:"AYA PARK 2",body:"Yeni önemli site duyurusu var. Görmek için uygulamayı açın.",url:"https://kemcap.github.io/ayapark2/#announcements",tag:"ayapark-"+a.id+"-"+a.revision});
  for(const sub of subs||[]){
   const {data:prior}=await admin.from("ay10_push_deliveries").select("delivered_at").eq("subscription_id",sub.id).eq("announcement_id",a.id).eq("revision",a.revision).maybeSingle();
   if(prior?.delivered_at){skipped++;continue}
   try{
    await webpush.sendNotification({endpoint:sub.endpoint,keys:{p256dh:sub.p256dh,auth:sub.auth_key}},payload,{TTL:86400,urgency:"normal"});
    await admin.from("ay10_push_deliveries").upsert({subscription_id:sub.id,announcement_id:a.id,revision:a.revision,delivered_at:new Date().toISOString(),last_error:null,attempted_at:new Date().toISOString()});
    sent++;
   }catch(err){
    failed++;
    const status=Number((err as any)?.statusCode||0);
    if(status===404||status===410)await admin.from("ay10_push_subscriptions").update({enabled:false}).eq("id",sub.id);
    await admin.from("ay10_push_deliveries").upsert({subscription_id:sub.id,announcement_id:a.id,revision:a.revision,delivered_at:null,last_error:"push_http_"+status,attempted_at:new Date().toISOString()});
   }
  }
  return respond({ok:true,sent,failed,skipped});
 }catch(err){console.error("push_dispatch_error",String(err).slice(0,200));return respond({error:"server_error"},500)}
});

