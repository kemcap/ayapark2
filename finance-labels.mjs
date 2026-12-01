import {getLanguage} from './i18n.mjs?v=5.10.0';

// Display-only localization of known accounting labels. Never rewrite source records,
// personal names, payment references or arbitrary user-authored descriptions.
const terms=[
 ['Aidat','Hausgeld','Maintenance fee',['aidatı','aidat genel','monthly dues','maintenance fees']],
 ['Havuz','Pool','Pool',['havuz aidat']],
 ['Asansör','Aufzug','Elevator',[]],
 ['Demirbaş','Gemeinschaftliches Inventar','Common property assets',[]],
 ['Devir','Übernahme','Opening balance',[]],
 ['İcra','Vollstreckung','Enforcement',[]],
 ['Bakım','Wartung','Maintenance',[]],
 ['Asansör muayenesi','Aufzugsprüfung','Elevator inspection',[]],
 ['Bina kapısı bakımı','Wartung des Gebäudetors','Building gate maintenance',[]],
 ['Bina ve araç giriş kapısı bakımı','Wartung von Gebäude- und Fahrzeugtor','Building and vehicle gate maintenance',[]],
 ['Su dijital kafa','Digitaler Steuerkopf der Wasseraufbereitung','Digital water treatment control head',[]],
 ['Su bakımı','Wartung der Wasseranlage','Water system maintenance',[]],
 ['Su arıtma bakımı','Wartung der Wasseraufbereitung','Water treatment maintenance',[]],
 ['Su arıtma bakım onarım','Wartung und Reparatur der Wasseraufbereitung','Water treatment maintenance and repair',[]],
 ['Eski yönetimden devralınan bakiye','Übernommener Saldo der früheren Verwaltung','Balance carried over from former management',[]],
 ['kaynak icra bakiyesi','Vollstreckungssaldo laut Quelle','Enforcement balance per source',[]],
 ['Eski kiracı (blok yönetim teyidi)','Ehemaliger Mieter (Bestätigung der Blockverwaltung)','Former tenant (confirmed by block management)',[]],
 ['ödendi','bezahlt','paid',[]],
 ['Ay bazında belgesi olmayan açık bakiye','offener Rest ohne Monatsnachweis','Outstanding balance without monthly documentation',[]],
 ['Genel Gider / İşletme','Allgemeine Betriebs- und Verwaltungskosten','General operating expenses',[]],
 ['Bakım ve Onarım','Wartung und Reparatur','Maintenance and repair',[]],
 ['Diğer','Sonstiges','Other',[]],
 ['Temizlik','Reinigung','Cleaning',[]],
 ['Peyzaj','Gartenpflege','Landscaping',[]],
 ['Elektrik','Strom','Electricity',[]],
 ['Banka masrafı','Bankgebühren','Bank fees',[]],
 ['Transfer','Überweisung','Transfer',[]],
 ['İade','Erstattung','Refund',[]],
 ['Tahakkuk taslakları','Forderungsentwürfe','Charge drafts',[]]
];
const normalize=s=>String(s).normalize('NFC').toLowerCase().replace(/i\u0307/g,'i');
const termMap=new Map();
for(const [tr,de,en,aliases] of terms){const translations={tr,de,en};for(const value of [tr,de,en,...aliases])termMap.set(normalize(value),translations);}
const languages=['tr','de','en'];
const months=[
 ['Ocak','Januar','January'],['Şubat','Februar','February'],['Mart','März','March'],['Nisan','April','April'],
 ['Mayıs','Mai','May'],['Haziran','Juni','June'],['Temmuz','Juli','July'],['Ağustos','August','August'],
 ['Eylül','September','September'],['Ekim','Oktober','October'],['Kasım','November','November'],['Aralık','Dezember','December']
];
const lookup=(value,lang)=>termMap.get(normalize(value))?.[lang];
export function financeTerm(value,language=getLanguage()){
 const raw=String(value??'');return lookup(raw,language)||raw;
}
function segment(value,lang){
 const exact=lookup(value,lang);if(exact)return exact;
 let m=value.match(/^(\d{4}-\d{2})(?:\s+(.+))?$/);
 if(m&&(!m[2]||lookup(m[2],lang)))return m[1]+' · '+financeTerm(m[2]||'Aidat',lang);
 m=value.match(/^(\S+)\s+(\d{4})\s+(.+)$/);
 if(m){const month=months.find(row=>row.some(x=>normalize(x)===normalize(m[1])));const label=lookup(m[3],lang);if(month&&label)return month[languages.indexOf(lang)]+' '+m[2]+' '+label;}
 m=value.match(/^(\S+)\s+(.+)$/);
 if(m){const month=months.find(row=>row.some(x=>normalize(x)===normalize(m[1])));const label=lookup(m[2],lang);if(month&&label)return month[languages.indexOf(lang)]+' '+label;}
 m=value.match(/^(.+)\s+(\d{4})$/);if(m&&lookup(m[1],lang))return financeTerm(m[1],lang)+' '+m[2];
 m=value.match(/^(\d{2}\.\d{2}\.\d{4})\s+(Apsiyon\s+)?(.+)$/);if(m&&lookup(m[3],lang))return m[1]+' '+(m[2]||'')+financeTerm(m[3],lang);
 if(/^(?:Aidat|Hausgeld) [\d.,]+ \+ (?:Asansör|Aufzug) [\d.,]+ \+ (?:Havuz|Pool) [\d.,]+ TL$/u.test(value))return value.replace(/^(Aidat|Hausgeld)|(?<= \+ )(Asansör|Aufzug|Havuz|Pool)/gu,x=>financeTerm(x,lang));
 return value;
}
export function financeChargeLabel(charge,language=getLanguage()){
 const lang=languages.includes(language)?language:'tr';
 const raw=String(charge?.label||charge?.category||'—');
 if(/^\d{4}-\d{2}$/.test(raw))return charge?.category==='Aidat'?financeTerm('Aidat',lang)+' · '+raw:raw;
 return raw.split(' · ').map(part=>/^\d{4}-\d{2}$/.test(part)?part:segment(part,lang)).join(' · ');
}
