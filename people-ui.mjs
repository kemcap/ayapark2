import {referenceLink} from './entity-reference.mjs?v=20261221-references';
import {uiText} from './language-text.mjs?v=5.10.0';
import {registrationStatus} from './person-status.mjs?v=5.10.0';
import {apartmentAmounts} from './seven-ux.mjs?v=20261221-tenant-period2';
import {t as tr} from './i18n.mjs?v=5.10.0';
import {escapeHtml as e,money} from './core.mjs?v=perf1';
import {activeAt,personName} from './v3-domain.mjs?v=perf1';
import {displayedOwnerEnd,ownerHistoryIssues} from './owner-history.mjs?v=20261104';
import {renderHistoryPreview,newestHistoryFirst} from './history-preview.mjs?v=20261104';
import {can,heading,card,button,badge,date} from './ui.mjs?v=20261221-references';
import {remaining} from './ledger.mjs?v=20261221-tenant-period2';
import {roleLabel} from './v3-ui.mjs?v=20261221-references';
import {removalReasons} from './assignments.mjs?v=20261221-tenant-period2';
import {recoveryEligible} from './admin-recovery-ui.mjs?v=5.10.0';
import {inviteEligible} from './invite-ui.mjs?v=perf1';
import {getLanguage,msg,locale} from './i18n.mjs?v=5.10.0';
const loc=(de,trText)=>(getLanguage()==='tr'?(trText):(uiText(de,getLanguage())));
const accountHelp=(s,p)=>{
 if(s.data.role!=='super')return '';
 const lang=getLanguage();
 const copy=!p.auth_user_id?{
  tr:'Bu kişiye bağlı giriş hesabı bulunamadı. Kişi bilgilerine e-posta eklemek tek başına giriş hesabı oluşturmaz. Mevcut hesap bağlantısını kontrol et.',
  de:'Für diese Person ist kein Anmeldekonto verknüpft. Das Hinterlegen einer E-Mail bei den Kontaktdaten erstellt kein Anmeldekonto. Prüfe zuerst die vorhandene Kontoverknüpfung.',
  en:'No sign-in account is linked to this person. Adding an email to contact details does not create a sign-in account. Check for an existing account link first.'
 }:{
  tr:'Giriş hesabı bağlı. Şifre yenileme, giriş hesabındaki e-posta adresine gönderilir; kişi bilgilerindeki adres farklı olabilir.',
  de:'Ein Anmeldekonto ist verknüpft. Passwort-Links gehen an die E-Mail-Adresse des Anmeldekontos; sie kann von der Kontaktadresse abweichen.',
  en:'A sign-in account is linked. Password reset links go to that account’s email, which may differ from the contact email.'
 };
 return '<p class="fine">'+e(copy[lang]||copy.tr)+'</p>';
};
const recoveryButton=(s,p,compact=false)=>!p.provisional&&recoveryEligible(s,p)?button(compact?loc('Erneuern','Yenile'):loc('Zugang wiederherstellen','Erişimi yenile'),'recover_person',`data-id="${e(p.id)}" aria-label="${e(loc('Zugang wiederherstellen: ','Erişimi yenile: ')+p.full_name)}"`):'';
const managementRoleButton=(s,p)=>can(s,'admin')&&!p.archived_at&&!(s.data.staff||[]).some(m=>m.user_id===p.auth_user_id)?button(loc('Zur Verwaltung hinzufügen','Yönetime ekle'),'user_access',`data-person="${e(p.id)}"`):'';
const personDeleteButton=(s,p)=>can(s,'admin')?button(loc('Person löschen','Kişiyi sil'),'person_lifecycle',`data-id="${e(p.id)}" data-destructive="true" title="${loc('Person löschen oder archivieren','Kişiyi sil veya arşivle')}"`):'';
export const invitationButton=(s,p,{compact=false}={})=>recoveryButton(s,p,compact)+(inviteEligible(s,p)?button(compact?loc('Einladen','Davet et'):loc('Zur App einladen','Uygulamaya davet et'),'invite_person',`data-id="${e(p.id)}" aria-label="${e(loc('Zur App einladen: ','Uygulamaya davet et: ')+p.full_name)}"`):'');
const pushStatus=(s,p)=>{if(!can(s,'admin')||!p.auth_user_id)return '';const x=s.pushStatus?.[p.id];const language=getLanguage();const text=x?.active_devices>0?(language==='de'?'Push aktiviert':language==='en'?'Push enabled':'Push açık')+' · '+x.active_devices+' '+(language==='de'?'Gerät(e)':language==='en'?'device(s)':'cihaz'):(language==='de'?'Push nicht aktiviert':language==='en'?'Push not activated':'Push kapalı');return '<span class="ay-person-push '+(x?.active_devices>0?'is-enabled':'is-off')+'">'+(x?.active_devices>0?'● ':'○ ')+e(text)+'</span>';};
const loginLink=(s,p)=>{if(!can(s,'admin')||!p?.auth_user_id)return '';const stamp=s.personLogins?.[p.id],fmt=stamp?new Intl.DateTimeFormat(locale(),{timeZone:'Europe/Istanbul',day:'2-digit',month:'2-digit',year:'2-digit',hour:'2-digit',minute:'2-digit'}).format(new Date(stamp)):msg('log.never');return `<button type="button" class="person-login-link" data-action="person_login_logs" data-id="${e(p.id)}" title="${e(msg('log.open'))}">◷ ${e(msg('log.last')+fmt)}</button>`;};
export const historicalRoleLabel=r=>tr({owner:'Eski ev sahibi',tenant:'Eski kiracı',representative:'Eski yetkili kişi'}[r]||'Eski kişi');
const role=l=>badge(activeAt(l)?roleLabel(l.role):historicalRoleLabel(l.role),'role-badge role-'+l.role);
// A person's associated apartment can be opened directly, including from archived relationships.
export const linkedUnitButton=(s,l)=>{
 const unit=s.data.units.find(u=>u.id===l.unit_id);
 if(!unit)return '<span>—</span>';
 const label=loc('Wohnung '+unit.code+' öffnen und bearbeiten','Daire '+unit.code+' bilgilerini aç ve düzenle');
 return button(unit.code,'person_unit',`data-id="${e(unit.id)}" data-person="${e(l.person_id)}" aria-label="${e(label)}"`);
};
export function assignmentCard(s,l,showUnit=false,{showAmount=true}={}){
 const d=s.data,period=displayedOwnerEnd(d.links,l),p=d.persons.find(p=>p.id===l.person_id),current=activeAt(l),oldDebt=!activeAt(l)&&can(s,'finance')?(d.charges||[]).filter(c=>c.link_id===l.id&&!c.void_reason).reduce((sum,c)=>sum+remaining(d,c),0):0,reason=removalReasons(l.role).find(([v])=>v===l.archive_reason)?.[1]||(l.archive_reason==='role_changed'?'Rol değiştirildi':l.archive_reason==='ownership_transfer'?(getLanguage()==='tr'?'Mülkiyet devredildi':getLanguage()==='en'?'Ownership transferred':'Eigentum übertragen'):'Önceki kayıt');
 const ownerEndConflict=!current&&l.role==='owner'&&ownerHistoryIssues(d.links,l.unit_id).overlaps.includes(l.id);
 return `<article class="person-card assignment-card"><div class="row">${role(l)}<strong>${showUnit?e(p?.full_name||personName(d,l.person_id)):referenceLink(s,'person',l.person_id,p?.full_name||personName(d,l.person_id))}</strong>${p?registrationStatus(p)+loginLink(s,p):''}${showAmount&&(apartmentAmounts(d,l.unit_id).persons.get(l.person_id)||0)>0?`<small class="person-open-amount">${money(apartmentAmounts(d,l.unit_id).persons.get(l.person_id))} ${tr('açık')}</small>`:''}${showUnit?`<span class="person-unit-reference">${linkedUnitButton(s,l)}</span>`:''}${!current?badge(tr('Arşiv'),'neutral'):''}</div>${p?.phone||p?.email?`<p>${e(p.phone||'')} ${e(p.email||'')}</p>`:''}${p?.notes?`<p class="pre-wrap">${e(p.notes)}</p>`:''}${l.responsibility?`<p>${e(l.responsibility)}</p>`:''}${l.primary_contact?badge(tr('İlk aranacak kişi')):''}${l.starts_on||period.date?`<p class="fine">${tr('Bilgi tarihleri')}: ${l.starts_on?date(l.starts_on):'—'} – ${period.date?date(period.date):'—'}${period.automatic?' · '+msg('owner.autoCalculated'):''}</p>`:''}${!current?`<p class="fine">${e(tr(reason))}${l.archived_at?' · '+date(l.archived_at):''}${l.archive_note?' · '+e(l.archive_note):''}</p>`:''}${oldDebt>0?`<p class="former-person-debt"><strong>${tr('Eski kişiye ait açık borç')}:</strong> ${money(oldDebt)}</p>`:''}${can(s,'people')?`<div class="row-actions">${current?button(tr('Düzenle'),'assignment_edit',`data-id="${e(l.id)}"`)+button(tr('Kaldır'),'assignment_remove',`data-id="${e(l.id)}"`):p?.archived_at||l.role==='tenant'&&l.ends_on&&l.archive_reason!=='mistake'?'':button(tr('Geri getir'),'assignment_restore',`data-id="${e(l.id)}"`)}${ownerEndConflict?button(msg('owner.correctPeriod'),'owner_history_period_edit',`data-id="${e(l.id)}" data-unit="${e(l.unit_id)}"`):''}${p?personDeleteButton(s,p):''}${p?invitationButton(s,p):''}</div>`:''}</article>`;
}
export function peoplePage(s){
 if(!can(s,'people'))return '';
 const d=s.data,q=String(s.peopleQuery||'').toLocaleLowerCase(),filter=s.peopleFilter||'all';
 const people=d.persons.filter(p=>{
  const ls=d.links.filter(l=>l.person_id===p.id);
  if(filter==='archived'?!p.archived_at:!!p.archived_at)return false;
  if(filter==='unassigned'&&ls.some(l=>activeAt(l)))return false;
  return [p.full_name,p.email,p.phone,...ls.map(l=>d.units.find(u=>u.id===l.unit_id)?.code)]
   .join(' ').toLocaleLowerCase().includes(q);
 });
 return heading(s,tr('Kişiler'),tr('Kişiyi bir kez kaydedin, ilgili dairelere bağlayın.'),button(tr('Yeni kişi'),'person','',true))
  +`<div class="toolbar"><input type="search" id="peopleSearch" aria-label="${tr('Kişi ara')}" placeholder="${tr('Ad, telefon, e-posta veya daire ara')}" value="${e(s.peopleQuery||'')}"><select id="peopleFilter" aria-label="${tr('Kişi filtresi')}"><option value="all" ${filter==='all'?'selected':''}>${tr('Tüm kişiler')}</option><option value="unassigned" ${filter==='unassigned'?'selected':''}>${tr('Güncel dairesi olmayanlar')}</option><option value="archived" ${filter==='archived'?'selected':''}>${loc('Archiv','Arşiv')}</option></select></div><div class="provider-grid">${people.map(p=>`<article class="card person-record"><div class="card-head"><div><h2>${referenceLink(s,'person',p.id,p.full_name)}</h2>${registrationStatus(p)}${loginLink(s,p)}${pushStatus(s,p)}</div><div class="person-record-invite">${invitationButton(s,p)}</div></div><p>${e(p.phone||'—')}</p><p>${e(p.email||'—')}</p>${p.archived_at?`<div class="info-strip">${loc('Archiviert','Arşivlendi')}: ${e(p.archive_note||'—')}</div>`:''}<div class="row-actions">${d.links.filter(l=>l.person_id===p.id&&activeAt(l)).map(l=>`<span class="person-unit-reference">${linkedUnitButton(s,l)} ${role(l)}</span>`).join('')||`<span class="muted">${tr('Güncel daire bağlantısı yok.')}</span>`}${renderHistoryPreview(newestHistoryFirst(d.links.filter(l=>l.person_id===p.id&&!activeAt(l)&&l.archive_reason!=='duplicate_history')),l=>`<span class="person-unit-reference former-unit-reference">${linkedUnitButton(s,l)} ${role(l)}</span>`,{inline:true})}</div><div class="person-record-footer">${button(loc('Details','Detay'),'person_manage',`data-id="${e(p.id)}"`)}${managementRoleButton(s,p)}${personDeleteButton(s,p)}<button type="button" class="button person-record-edit" data-action="${p.archived_at?'person_manage':'person'}" data-id="${e(p.id)}" aria-label="${e(p.full_name+' · '+tr('Düzenle'))}">${tr('Düzenle')}</button></div></article>`).join('')||`<p>${tr('Kişi bulunamadı.')}</p>`}</div>`;
}
export function personManager(s,id){
 if(!can(s,'people'))return null;
 const p=s.data.persons.find(p=>p.id===id);if(!p)return null;
 const ls=s.data.links.filter(l=>l.person_id===id&&l.archive_reason!=='duplicate_history'),current=ls.filter(l=>activeAt(l)),history=newestHistoryFirst(ls.filter(l=>!activeAt(l)));
 const archived=!!p.archived_at;
 const lifecycle=can(s,'admin')
  ? (archived?button(loc('Wiederherstellen','Arşivden çıkar'),'person_restore',`data-id="${e(id)}"`):'')
    +personDeleteButton(s,p)
  :'';
 return `<h2 id="detailTitle">${e(p.full_name)}</h2>${archived?`<div class="info-strip"><strong>${loc('Archivierte Person','Arşivlenen kişi')}</strong><p>${e(p.archive_note||'—')}</p></div>`:''}<section class="person-card"><h3>${tr('Kişi bilgileri')}</h3><div class="person-login-inline">${registrationStatus(p)}${loginLink(s,p)}${pushStatus(s,p)}</div>${accountHelp(s,p)}<p>${e(p.phone||'—')} · ${e(p.email||'—')}</p>${p.notes?`<p class="pre-wrap">${e(p.notes)}</p>`:''}${archived?'':button(tr('Kişi bilgilerini düzenle'),'person',`data-id="${e(id)}"`)} ${invitationButton(s,p)} ${managementRoleButton(s,p)} ${lifecycle}</section><section><div class="row"><h3>${tr('Güncel roller')}</h3>${archived?'':button(tr('Kişi ekle'),'assignment_add',`data-person="${e(id)}"`)}</div>${current.map(l=>assignmentCard(s,l,true)).join('')||`<p>${tr('Güncel daire bağlantısı yok.')}</p>`}</section>${history.length?`<details class="assignment-history"><summary>${tr('Önceki roller')} (${history.length})</summary>${renderHistoryPreview(history,l=>assignmentCard(s,l,true))}</details>`:''}`;
}
