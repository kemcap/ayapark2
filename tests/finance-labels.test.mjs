import test from 'node:test';
import assert from 'node:assert/strict';
import {financeChargeLabel,financeTerm} from '../finance-labels.mjs';
import {setLanguage} from '../i18n.mjs?v=5.10.0';
test('monthly charges follow all three languages without changing the source',()=>{
 const c=Object.freeze({category:'Aidat',label:'2026-11 Hausgeld',cents:360000});
 for(const [lang,label] of [['tr','2026-11 · Aidat'],['de','2026-11 · Hausgeld'],['en','2026-11 · Maintenance fee']]){
  setLanguage(lang);assert.equal(financeChargeLabel(c),label);
  assert.equal(financeChargeLabel({...c,label:'2026-11'}),financeTerm('Aidat',lang)+' · 2026-11');
  assert.equal(financeChargeLabel({...c,label:'2026-11 · Aidat'}),label);
 }
 assert.equal(c.label,'2026-11 Hausgeld');assert.equal(c.cents,360000);
});
test('known mixed-language opening balances, status and months localize while preserving names',()=>{
 const c={category:'Aidat',label:'Oktober 2026 Aidat · Example Person · bezahlt'};
 assert.equal(financeChargeLabel(c,'tr'),'Ekim 2026 Aidat · Example Person · ödendi');
 assert.equal(financeChargeLabel(c,'en'),'October 2026 Maintenance fee · Example Person · paid');
 assert.equal(financeChargeLabel({category:'Asansör',label:'09.10.2026 · Eski yönetimden devralınan bakiye · Asansör muayenesi'},'de'),'09.10.2026 · Übernommener Saldo der früheren Verwaltung · Aufzugsprüfung');
 assert.equal(financeChargeLabel({category:'Havuz',label:'09.10.2026 Apsiyon Havuz · offener Rest ohne Monatsnachweis'},'tr'),'09.10.2026 Apsiyon Havuz · Ay bazında belgesi olmayan açık bakiye');
 assert.equal(financeChargeLabel({category:'Devir',label:'09.10.2026 · Eski yönetimden devralınan bakiye · Aidat 3.600 + Asansör 380 + Havuz 3.800 TL'},'en'),'09.10.2026 · Balance carried over from former management · Maintenance fee 3.600 + Elevator 380 + Pool 3.800 TL');
 assert.equal(financeTerm('Bakım','en'),'Maintenance');
 assert.equal(financeChargeLabel({category:'Aidat',label:'Kasım aidatı'},'de'),'November Hausgeld');
 assert.equal(financeTerm('Temizlik','en'),'Cleaning');
 assert.equal(financeChargeLabel({label:'A custom description: Hausgeld'},'tr'),'A custom description: Hausgeld');
});
