// UI/UX audit 2026-12-21 (U7): export buttons and secondary filters used to fill the
// first phone screen. After each page render this groups them without changing any
// control: buttons keep their data-action, inputs keep their ids, and all events stay
// on the existing document-level listeners.
const labels={
 export:{tr:'Dışa aktar',de:'Exportieren',en:'Export'},
 filters:{tr:'Filtreler',de:'Filter',en:'Filters'},
 period:{tr:'Dönem ve görünüm',de:'Zeitraum und Ansicht',en:'Period and view'}
};
const openOnPhone=new Set();
const wide=()=>globalThis.matchMedia?.('(min-width:701px)').matches??true;
const text=(key,lang)=>labels[key][lang]||labels[key].de;

function makeDetails(doc,key,labelKey,cls,lang,summaryClass=''){
 const details=doc.createElement('details');
 details.className=cls;details.dataset.compactKey=key;
 const summary=doc.createElement('summary');
 if(summaryClass)summary.className=summaryClass;
 summary.textContent=text(labelKey,lang);
 details.append(summary);
 return details;
}
function keepState(details,key,alwaysOpenWide){
 if((alwaysOpenWide&&wide())||openOnPhone.has(key))details.open=true;
 details.addEventListener('toggle',()=>{if(wide()&&alwaysOpenWide)return;details.open?openOnPhone.add(key):openOnPhone.delete(key);});
}

// Two or more export buttons in one container become one "Export" menu.
function groupExports(root,lang){
 const buttons=[...root.querySelectorAll('[data-action^="export_"],[data-action="export_report"],[data-action="export_bank"]')].filter(b=>!b.closest('.ay-export-menu'));
 const byParent=new Map();
 for(const b of buttons){const list=byParent.get(b.parentElement)||[];list.push(b);byParent.set(b.parentElement,list);}
 let n=0;
 for(const [parent,list] of byParent){
  if(list.length<2)continue;
  const key='export:'+(n++)+':'+(parent.className||'');
  const details=makeDetails(root.ownerDocument,key,'export','ay-export-menu',lang,'button');
  const menu=root.ownerDocument.createElement('div');menu.className='ay-export-menu-list';
  parent.insertBefore(details,list[0]);
  for(const b of list)menu.append(b);
  details.append(menu);
  details.addEventListener('click',event=>{if(event.target.closest('.ay-export-menu-list button'))details.open=false;});
  keepState(details,key,false);
 }
}

// Secondary filters stay exactly where they are. On phones they are hidden behind one
// toggle button (CSS: mobile-overview.css), so the wide-screen layout does not change.
function foldFilters(root,lang,page){
 const doc=root.ownerDocument;
 const setup=(anchor,nodes,labelKey)=>{
  nodes=nodes.filter(Boolean);
  if(!anchor||!nodes.length||root.querySelector('.ay-filter-toggle'))return;
  for(const node of nodes)node.classList.add('ay-foldable');
  const button=doc.createElement('button');
  button.type='button';button.className='button ay-filter-toggle';
  const sync=()=>{const open=openOnPhone.has(page);button.setAttribute('aria-expanded',String(open));root.toggleAttribute('data-filters-open',open);};
  button.textContent=text(labelKey,lang);
  button.addEventListener('click',()=>{openOnPhone.has(page)?openOnPhone.delete(page):openOnPhone.add(page);sync();});
  anchor.after(button);sync();
 };
 if(page==='units'){
  const bar=root.querySelector('.unit-toolbar');
  setup(bar?.querySelector(':scope > .unit-search'),[bar?.querySelector(':scope > .block-filter'),bar?.querySelector(':scope > .status-control')],'filters');
 }
 if(page==='transactions'){
  const search=root.querySelector('#txnSearch');
  const dates=search?.closest('.toolbar')?.parentElement?.querySelector(':scope > .date-toolbar');
  setup(search,[root.querySelector('#txnFilter'),dates],'filters');
 }
 if(page==='reports'){
  const surface=root.querySelector('.report-filter-surface');
  const bar=surface?.querySelector(':scope > .toolbar');
  if(bar){setup(bar,[bar],'period');const toggle=root.querySelector('.ay-filter-toggle');if(toggle)bar.before(toggle);}
 }
}

export function compactControls(root,{page,language='tr'}={}){
 if(!root)return;
 groupExports(root,language);
 foldFilters(root,language,page);
}
