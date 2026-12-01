import {getLanguage} from './i18n.mjs?v=5.10.0';

// Display-only localization of known accounting labels. Never rewrite source records,
// personal names, payment references or arbitrary user-authored descriptions.
import {financeTerms as terms,languages} from './translation-catalog.mjs?v=20261201';
const normalize=s=>String(s).normalize('NFC').toLowerCase().replace(/i\u0307/g,'i');
const termMap=new Map();
for(const [tr,de,en,aliases] of terms){const translations={tr,de,en};for(const value of [tr,de,en,...aliases])termMap.set(normalize(value),translations);}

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
