import {referenceLink} from './entity-reference.mjs?v=20261221-references';
import {financeChargeLabel,financeTerm} from './finance-labels.mjs?v=20261201';
import {uiText} from './language-text.mjs?v=5.10.0';
import {devirArchive} from './devir-archive-ui.mjs?v=20261221-references';
import {t as tr,getLanguage} from './i18n.mjs?v=5.10.0';
import {escapeHtml as e,money} from './core.mjs?v=perf1';
import {remaining} from './ledger.mjs?v=20261221-tenant-period2';
import {scopedCharges} from './v3-domain.mjs?v=perf1';

const categories=['Su dijital kafa','Aidat','Asansör','Bina kapısı bakımı','Havuz','Demirbaş','Su arıtma bakımı','Diğer'];
function classify(c){
 const t=(c.category+' '+c.label).toLocaleLowerCase('tr-TR');
 if(/dijital kafa/.test(t))return 'Su dijital kafa';
 if(/asansör|muayene/.test(t))return 'Asansör';
 if(/havuz/.test(t))return 'Havuz';
 if(/kapı|kapisi|giriş kapısı|bina.*bakım/.test(t))return 'Bina kapısı bakımı';
 if(/su bakımı|su arıtma bakım/.test(t))return 'Su arıtma bakımı';
 if(/demirbaş/.test(t))return 'Demirbaş';
 if(/aidat/.test(t))return 'Aidat';
 return 'Diğer';
}
export function categoryBalanceSummary(s){
 const d=s.data,allowed=new Set((d.role==='resident'?d.units.filter(u=>(d.ownIds||[]).includes(u.id)):d.units).map(u=>u.id));
 const list=scopedCharges(d).filter(c=>allowed.has(c.unit_id)&&!c.void_reason&&remaining(d,c)>0);
 const groups=new Map();
 for(const c of list){
  const key=c.unit_id+'|'+(c.payer==='tenant'?'tenant':c.payer==='owner'?'owner':'other')+'|'+(c.person_id||'');
  if(!groups.has(key))groups.set(key,{unit_id:c.unit_id,person_id:c.person_id,payer:c.payer,values:Object.fromEntries(categories.map(k=>[k,0])),total:0});
  const group=groups.get(key),amount=remaining(d,c),cat=classify(c);group.values[cat]+=amount;group.total+=amount;
 }
 const rows=[...groups.values()].sort((a,b)=>{
  const au=d.units.find(u=>u.id===a.unit_id)?.code||'',bu=d.units.find(u=>u.id===b.unit_id)?.code||'';
  return au.localeCompare(bu,undefined,{numeric:true})||(a.payer==='owner'?-1:1)-(b.payer==='owner'?-1:1);
 });
 const total=rows.reduce((sum,r)=>sum+r.total,0);
 const locale=d.role==='resident'?'Kendi dairenize ait erişilebilir açık borçların kategori dağılımı.':'Tüm dairelerin açık borçları; PDF devir bakiyesi ile aynı kategori düzeni.';
 const head=['Daire','Sorumlu','Tür',...categories,'Toplam'];
 const headers=head.map(x=>'<th scope="col">'+e(categories.includes(x)?financeTerm(x):tr(x))+'</th>').join('');
 const bodies=rows.map(r=>{
  const unit=d.units.find(u=>u.id===r.unit_id)?.code||'—';
  const person=d.persons?.find(p=>p.id===r.person_id)?.full_name||'—';
  const type=r.payer==='owner'?'Ev sahibi':r.payer==='tenant'?'Kiracı':'Diğer';
  return '<tr><th scope="row">'+referenceLink(s,'unit',r.unit_id,unit)+'</th><td>'+referenceLink(s,'person',r.person_id,person)+'</td><td>'+e(tr(type))+'</td>'+categories.map(k=>'<td class="amount">'+(r.values[k]?money(r.values[k]):'—')+'</td>').join('')+'<td class="amount unit-debt-amount"><strong>'+money(r.total)+'</strong></td></tr>';
 }).join('');
 const mobile=rows.map(r=>{const unit=d.units.find(u=>u.id===r.unit_id)?.code||'—',person=d.persons?.find(p=>p.id===r.person_id)?.full_name||'—',type=r.payer==='owner'?'Ev sahibi':r.payer==='tenant'?'Kiracı':'Diğer';return '<details class="balance-mobile-item"><summary><span class="balance-mobile-unit">'+referenceLink(s,'unit',r.unit_id,unit)+'</span><span class="balance-mobile-person">'+referenceLink(s,'person',r.person_id,person)+'<small>'+e(tr(type))+'</small></span><strong class="unit-debt-amount">'+money(r.total)+'</strong></summary><dl>'+categories.filter(k=>r.values[k]>0).map(k=>'<div><dt>'+e(financeTerm(k))+'</dt><dd>'+money(r.values[k])+'</dd></div>').join('')+'</dl></details>';}).join('');
 const footer='<tr><th scope="row" colspan="3">'+e(tr('Toplam'))+'</th>'+categories.map(k=>'<td class="amount">'+money(rows.reduce((sum,r)=>sum+r.values[k],0))+'</td>').join('')+'<td class="amount"><strong>'+money(total)+'</strong></td></tr>';
 return '<details class="card category-balance-summary"><summary class="balance-toggle"><span><strong>'+e(tr('Kategori Detaylı Bakiye Listesi'))+'</strong><small>'+e(tr('Eski yönetimden devralınan borçlar ve bugüne kadarki güncel açık bakiyeler'))+'</small></span><span class="balance-toggle-action">'+'<span class="balance-total '+(d.role==='resident'?'':'site-receivables')+'">'+e((getLanguage()==='tr'?('Toplam açık bakiye'):(uiText("Offener Gesamtbetrag",getLanguage()))))+': <strong'+(d.role==='resident'&&total>0?' class="unit-debt-amount"':'')+'>'+money(total)+'</strong></span><span class="balance-cta"><span class="balance-label-open">'+e((getLanguage()==='tr'?('Listeyi aç'):(uiText("Liste öffnen",getLanguage()))))+'</span><span class="balance-label-close">'+e((getLanguage()==='tr'?('Listeyi kapat'):(uiText("Liste schließen",getLanguage()))))+'</span><span class="balance-toggle-chevron" aria-hidden="true">⌄</span></span>'+'</span></summary><div class="balance-expanded"><div class="balance-archive-toolbar">'+devirArchive(s)+'</div><p class="fine">'+e(tr('Eski yönetim devir bakiyeleri 09.10.2026 tarihli kaynak listeye dayanır. Gösterilen açık tutarlar bugüne kadar kaydedilen ödemeler düşülerek hesaplanır; yeni tahakkuklar da dahil olabilir. Kaynak PDF değişmez.'))+'</p><div class="table-wrap balance-desktop"><table class="balance-matrix"><thead><tr>'+headers+'</tr></thead><tbody>'+bodies+(rows.length?footer:'')+'</tbody></table></div><div class="balance-mobile"><p class="balance-mobile-total'+(d.role==='resident'?'':' site-receivables')+'">'+e(tr('Toplam açık bakiye'))+' <strong'+(d.role==='resident'&&total>0?' class="unit-debt-amount"':'')+'>'+money(total)+'</strong></p>'+mobile+'</div>'+(rows.length?'':'<p>'+e(tr('Açık borç bulunamadı.'))+'</p>')+'</div></details>';
}
