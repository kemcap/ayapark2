import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {runInNewContext} from 'node:vm';
import {fullDemo} from '../ledger.mjs';
import {referenceLink,referenceRecord} from '../entity-reference.mjs';
import {unitDetailV3,unitMapV3,compactCharges,charges,chargeDetail} from '../v3-ui.mjs';
import {peoplePage} from '../people-ui.mjs';
import {setLanguage} from '../i18n.mjs';
const state=()=>({mode:'demo',page:'units',data:fullDemo(),filter:{q:'',block:'all',status:'all'},period:'2026-10'});
test('related names, apartment identifiers and actual charges link to their exact record IDs',()=>{
 const s=state(),c=s.data.charges.find(c=>c.id==='demo-own-charge');
 for(const lang of ['tr','de','en']){
  setLanguage(lang);
  const unit=unitDetailV3(s,'A-4');
  assert.match(unit,/data-ref-kind="person" data-id="demo-owner"/);
  assert.match(unit,/data-ref-kind="person" data-id="demo-tenant"/);
  for(const markup of [compactCharges(s,[c]),charges(s,[c]),chargeDetail(s,c.id)]){
   assert.match(markup,/data-ref-kind="person" data-id="demo-tenant"/);
   assert.match(markup,/data-ref-kind="unit" data-id="A-4"/);
  }
  assert.match(compactCharges(s,[c]),/data-ref-kind="charge" data-id="demo-own-charge"/);
  assert.match(unitMapV3(s,[s.data.units.find(u=>u.id==='A-4')]),/data-ref-kind="person" data-id="demo-owner"/);
  assert.match(peoplePage(s),/data-ref-kind="person" data-id="demo-owner"/);
 }
 setLanguage('tr');
});
test('unverified names are plain text, IDs are escaped, and residents cannot open private person or bank records',()=>{
 const s=state();
 assert.equal(referenceLink(s,'person','unknown','<source name>'),'&lt;source name&gt;');
 assert.equal(referenceLink(s,'person','demo-owner','<name>').includes('&lt;name&gt;'),true);
 assert.equal(referenceRecord(s,'nonsense','A-4'),null);
 s.data.role='resident';s.data.ownIds=['A-4'];s.data.ownPersonIds=['demo-tenant'];
 assert.equal(referenceRecord(s,'person','demo-owner'),null);
 assert.equal(referenceRecord(s,'unit','A-5'),null);
 assert(referenceRecord(s,'unit','A-4'));
 assert.equal(referenceRecord(s,'transaction',s.data.transactions[0]?.id),null);
 assert.equal(referenceLink(s,'person','demo-owner','Deniz Örnek'),'Deniz Örnek');
 const c=s.data.charges.find(c=>c.id==='demo-own-charge');c.debtor_redacted=true;
 assert(!charges(s,[c]).includes('data-ref-kind="person"'));
});
test('same-document history restores original person/apartment view and its selected tab after Back',()=>{
 const source=readFileSync(new URL('../app.mjs',import.meta.url),'utf8');
 const block=source.slice(source.indexOf('function managedDetailDepth(){'),source.indexOf('// Preserve the originating person card'));
 const listeners={},entries=[null];
 let position=0,tab='overview',financeTab='debts',scrollY=120,focusCount=0;
 const dialog={open:false,scrollTop:0,classList:{remove(){}},querySelector(s){if(s.includes('data-tab]'))return {dataset:{tab}};if(s.includes('data-unit-finance-view]'))return {dataset:{unitFinanceView:financeTab}};return null;},querySelectorAll(){return []},close(){this.open=false;}};
 const page={querySelectorAll(){return [trigger]}};
 const trigger={dataset:{action:'entity_reference',id:'A-4',refKind:'unit'},focus(){focusCount++}};
 const history={get state(){return entries[position]},replaceState(x){entries[position]=x},pushState(x){entries.splice(position+1);entries.push(x);position++},back(){if(position){position--;listeners.popstate();}},go(){},};
 const scope={history,location:{hash:'#units',href:'https://example.invalid/#units'},state:{page:'units',data:{}},detailTrail:null,detailTrailSerial:0,detailView:null,personUnitReturn:null,
  $:id=>id==='detailDialog'?dialog:id==='content'?page:{open:false},document:{activeElement:trigger},window:{get scrollY(){return scrollY},scrollTo({top}){scrollY=top},addEventListener(n,f){listeners[n]=f}},
  unitDetail:(_s,id)=>id,personManager:(_s,id)=>id,showDetail(){dialog.open=true;dialog.scrollTop=0;tab='overview';financeTab='debts';},selectUnitTab(v){tab=v},selectUnitFinanceView(v){financeTab=v},writeBusy:false};
 runInNewContext(block,scope);
 scope.openDetailNavigation('unit','A-4',trigger);assert.equal(position,1);assert.equal(scope.detailView.id,'A-4');
 tab='people';dialog.scrollTop=240;
 scope.openDetailNavigation('person_manage','demo-owner',trigger);assert.equal(position,2);assert.equal(scope.detailView.id,'demo-owner');
 history.back();assert.equal(scope.detailView.id,'A-4');assert.equal(tab,'people');assert.equal(dialog.scrollTop,240);
 assert(scope.backFromDetail());assert.equal(position,0);assert.equal(dialog.open,false);assert.equal(scrollY,120);assert(focusCount>0);
 assert.equal(scope.backFromDetail(),false);
});
