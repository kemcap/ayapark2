import test from 'node:test';
import assert from 'node:assert/strict';
import {readFile,readdir} from 'node:fs/promises';
// The page CSP is style-src 'self': inline <style> blocks and style="" attributes are
// silently dropped in production. UI/UX audit 2026-12-21 found both (chart legend
// colours, five style blocks in index.html). Keep them out.
const root=new URL('../',import.meta.url);
test('index.html keeps its strict style CSP and has no inline <style> block',async()=>{
 const html=await readFile(new URL('index.html',root),'utf8');
 assert.match(html,/style-src 'self'/);
 assert.doesNotMatch(html,/<style[\s>]/i);
 assert.match(html,/inline-rules\.css\?v=/);
 assert.match(html,/mobile-overview\.css\?v=/);
});
test('app modules do not render style="" attributes into HTML',async()=>{
 const files=(await readdir(root)).filter(f=>f.endsWith('.mjs'));
 const offenders=[];
 for(const f of files){const src=await readFile(new URL(f,root),'utf8');if(/\sstyle=["'\\]/.test(src))offenders.push(f);}
 assert.deepEqual(offenders,[]);
});
test('compact income/expense chart fits a phone without horizontal scrolling',async()=>{
 const {cartesianViz}=await import('../finance-charts.mjs?v=ux1');
 const one=cartesianViz([{period:'2026',income:100,expense:50}],{type:'bar'});
 assert.match(one,/class="fch-plot fch-plot-compact"/);
 const many=cartesianViz(Array.from({length:12},(_,i)=>({period:'2026-'+String(i+1).padStart(2,'0'),income:100,expense:50})),{type:'bar'});
 assert.doesNotMatch(many,/fch-plot-compact/);
 const css=await readFile(new URL('finance-charts.css',root),'utf8');
 assert.match(css,/\.fch-plot\.fch-plot-compact\{min-width:0\}/);
 for(let i=0;i<10;i++)assert.match(css,new RegExp('\\.fch-legend-dot\\.fch-c'+i+'\\{background:var\\(--fch-color-'+i+'\\)\\}'));
});
test('export buttons and secondary filters are grouped on every render (U7)',async()=>{
 const app=await readFile(new URL('app.mjs',root),'utf8');
 assert.match(app,/addExportControls\(\);compactControls\(\$\('content'\),\{page:state\.page,language:getLanguage\(\)\}\)/);
 const mod=await readFile(new URL('compact-controls.mjs',root),'utf8');
 for(const page of ['units','transactions','reports'])assert.match(mod,new RegExp("page==='"+page+"'"));
 const css=await readFile(new URL('mobile-overview.css',root),'utf8');
 assert.match(css,/#content:not\(\[data-filters-open\]\) \.ay-foldable\{display:none\}/);
 assert.match(css,/@media \(min-width:701px\)\{\.ay-filter-toggle\{display:none\}/);
});
