import {PGlite} from '@electric-sql/pglite';
import {readFile} from 'node:fs/promises';
import assert from 'node:assert/strict';
import {loadCurrentSchema} from './current-schema.mjs';
// Audit 2026-12-21 (H2/M1): legacy 'monthly' and 'charge' are closed on the public API,
// every other action still routes exactly as before, internal V5 callers keep working.
const db=new PGlite(),s='20000000-0000-0000-0000-000000000001',u=n=>'10000000-0000-0000-0000-'+String(n).padStart(12,'0');let passed=0;
const q=async(sql,args=[])=>Object.values((await db.query(sql,args)).rows[0])[0];
const as=async n=>{await db.exec('reset role;set role authenticated');await q("select set_config('request.jwt.claims',$1,false)",[JSON.stringify({sub:u(n),role:'authenticated'})]);};
const check=(name,value)=>{assert(value,name);passed++;};
try{
 await loadCurrentSchema(db);
 await db.exec(await readFile(new URL('../../supabase/migrations/20261221190000_lock_legacy_monthly_and_charge_api.sql',import.meta.url),'utf8'));
 const unit='30000000-0000-0000-0000-000000000002';
 await db.exec(`insert into public.site_blocks(id,site_id,code) values('30000000-0000-0000-0000-000000000001','${s}','A') on conflict do nothing;
  insert into public.site_units(id,site_id,block_id,number,code) values('${unit}','${s}','30000000-0000-0000-0000-000000000001',1,'A-1')`);
 await as(1);
 check('superadmin keeps admin capability',await q("select ay2_private.can($1,'admin')",[s]));
 for(const action of ['monthly','charge']){
  await assert.rejects(q('select public.ay2_command($1,$2,$3)',[s,action,{unit_id:unit,category:'Aidat',label:'x',due_on:'2026-12-01',cents:100,payer:'owner',reference:'lock-test-'+action}]),
   e=>e.code==='42501'&&/eski işlem kapatıldı/.test(e.message));passed++;
 }
 await db.exec('reset role');
 check('no charge was written by the locked actions',await q("select count(*)::int from public.ay2_charges where reference like 'lock-test-%' or reference like 'monthly:%'")===0);
 // Other actions are routed unchanged: opening settings go through ay2_private.command.
 await as(1);
 const opened=await q('select public.ay2_command($1,$2,$3)',[s,'settings',{opening_cents:1000,opening_date:'2026-01-01'}]);
 check('settings still routed to ay2_private.command',opened?.ok===true);
 await db.exec('reset role');
 check('opening stored',await q('select opening_cents::int from public.ay2_settings where site_id=$1',[s])===1000);
 // Internal callers bypass the public lock (used by batch_charge, monthly_v5 and drafts).
 await as(1);
 const internal=await q('select ay2_private.command($1,$2,$3)',[s,'charge',{unit_id:unit,category:'Aidat',label:'internal',due_on:'2026-12-01',cents:100,payer:'owner',reference:'internal-lock-test'}]);
 check('internal charge path still works',!!internal?.id);
 // Rollback restores the previous routing.
 await db.exec('reset role');
 await db.exec(await readFile(new URL('../../supabase/rollback/20261221190000_lock_legacy_monthly_and_charge_api.sql',import.meta.url),'utf8'));
 await as(1);
 const restored=await q('select public.ay2_command($1,$2,$3)',[s,'charge',{unit_id:unit,category:'Aidat',label:'after rollback',due_on:'2026-12-01',cents:100,payer:'owner',reference:'rollback-lock-test'}]);
 check('rollback reopens the legacy charge action',!!restored?.id);
 console.log(JSON.stringify({passed,failed:0,scope:'legacy monthly/charge lock on public.ay2_command, unchanged routing, internal V5 path and rollback'}));
}finally{await db.close();}
