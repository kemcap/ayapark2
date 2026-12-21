import test from 'node:test';
import assert from 'node:assert/strict';
import {financeLinkAt,batchPreview} from '../finance-v5.mjs';
const tenant={id:'tenant',unit_id:'u',person_id:'tenant-person',role:'tenant',active:false,archived_at:'2026-12-21T00:00:00Z',archive_reason:'ended',starts_on:'2026-01-27',ends_on:'2026-09-09'};
const owner={id:'owner',unit_id:'u',person_id:'owner-person',role:'owner',active:true,starts_on:'2026-01-01'};
test('monthly fee responsibility observes last day inclusive and ignores current archive status',()=>{
 assert.equal(financeLinkAt(tenant,'2026-09-08',{monthly:true}),true);
 assert.equal(financeLinkAt(tenant,'2026-09-09',{monthly:true}),true);
 assert.equal(financeLinkAt(tenant,'2026-09-10',{monthly:true}),false);
 assert.equal(financeLinkAt(tenant,'2026-01-26',{monthly:true}),false);
 assert.equal(financeLinkAt({...tenant,archive_reason:'mistake'},'2026-09-08',{monthly:true}),false);
});
test('monthly fee remains whole; next due date cannot be charged to former tenant',()=>{
 const d={units:[{id:'u',block:'A'}],links:[tenant,owner]};
 const p={scope:'all',cents:360000,distribution:'per_unit',debtor_rule:'occupant',debt_group:'general',debtors:{u:'tenant'},due_on:'2026-09-09'};
 assert.deepEqual(batchPreview(d,p),[{unit_id:'u',cents:360000,link_id:'tenant',person_id:'tenant-person'}]);
 assert.throws(()=>batchPreview(d,{...p,due_on:'2026-09-10'}));
 assert.deepEqual(batchPreview(d,{...p,due_on:'2026-09-10',debtors:{u:'owner'}}),[{unit_id:'u',cents:360000,link_id:'owner',person_id:'owner-person'}]);
});