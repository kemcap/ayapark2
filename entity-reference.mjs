import {escapeHtml as e} from './core.mjs?v=perf1';
import {can,visible} from './ui.mjs?v=20261221-references';
import {scopedCharges} from './v3-domain.mjs?v=perf1';
import {financeChargeLabel} from './finance-labels.mjs?v=20261201';
import {getLanguage} from './i18n.mjs?v=5.10.0';

// Link only established data relationships and reuse the current role's detail permissions.
export function referenceRecord(s,kind,id){
 if(!id||s.mode==='signedout')return null;
 const d=s.data;
 switch(kind){
  case 'person':return can(s,'people')?(d.persons||[]).find(p=>p.id===id)||null:null;
  case 'unit':return visible(s).find(u=>u.id===id)||null;
  case 'charge':return scopedCharges(d).find(c=>c.id===id)||null;
  case 'transaction':return can(s,'finance')?(d.transactions||[]).find(t=>t.id===id)||null:null;
  case 'provider':return can(s,'people')?(d.providers||[]).find(p=>p.id===id)||null:null;
  default:return null;
 }
}
export const referenceActions={person:'person_manage',unit:'unit',charge:'charge_detail',transaction:'transaction',provider:'provider_detail'};
export function referenceLink(s,kind,id,label){
 const record=referenceRecord(s,kind,id),text=String(label??(kind==='person'?record?.full_name:kind==='unit'?record?.code:kind==='charge'&&record?financeChargeLabel(record):kind==='transaction'?record?.desc:record?.name)??'—');
 if(!record||!text.trim()||text==='—')return e(text);
 const lang=getLanguage(),prefix=({tr:'Aç: ',de:'Öffnen: ',en:'Open: '})[lang]||'Aç: ';
 return `<button type="button" class="entity-reference" data-action="entity_reference" data-ref-kind="${e(kind)}" data-id="${e(id)}" aria-label="${e(prefix+text)}">${e(text)}</button>`;
}
