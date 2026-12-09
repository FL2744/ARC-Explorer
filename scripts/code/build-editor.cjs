const esbuild=require('esbuild'),path=require('node:path'),fs=require('node:fs');
const root=path.resolve(__dirname,'../..'),out=path.join(root,'Resources/CodeRuntime/monaco');
fs.rmSync(out,{recursive:true,force:true});fs.mkdirSync(out,{recursive:true});
const base=path.join(__dirname,'node_modules/monaco-editor/esm');
(async()=>{
 await esbuild.build({stdin:{contents:`import * as monaco from '${base}/vs/editor/editor.api.js'; import '${base}/vs/languages/definitions/python/register.js'; import '${base}/vs/languages/definitions/shell/register.js'; window.monaco=monaco; window.MonacoEnvironment={getWorker:()=>new Worker('/monaco/editor.worker.js')}; window.dispatchEvent(new Event('monaco-ready'));`,resolveDir:__dirname},bundle:true,minify:true,format:'iife',outfile:path.join(out,'editor.js'),loader:{'.ttf':'file'},plugins:[{name:'patched-dompurify',setup(build){build.onResolve({filter:/dompurify\/dompurify\.js$/},()=>({path:path.join(__dirname,'node_modules/dompurify/dist/purify.es.mjs')}))}}]});
 await esbuild.build({entryPoints:[path.join(base,'vs/editor/editor.worker.js')],bundle:true,minify:true,format:'iife',outfile:path.join(out,'editor.worker.js')});
})();
