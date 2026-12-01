import {english} from './english.mjs?v=20261120-recovery';
// Exact lookup for developer-authored interface text only, never user or database content.
export const uiText=(german,language)=>language==='en'?(english[german]??german):german;
export const chooseText=(german,turkish,language)=>language==='tr'?turkish:uiText(german,language);
export {languageLocale} from './translation-catalog.mjs?v=20261201';
export const nextLanguage=language=>({tr:'de',de:'en',en:'tr'}[language]||'tr');
