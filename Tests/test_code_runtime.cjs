const assert=require('node:assert/strict'),{spawn}=require('node:child_process'),path=require('node:path'),fs=require('node:fs');
const root=path.resolve(__dirname,'..'),fixture=path.join(root,'.build/code-test');fs.mkdirSync(fixture,{recursive:true});fs.writeFileSync(path.join(fixture,'connection.json'),'{}');process.argv[2]=path.join(fixture,'connection.json');const{validateScript}=require('../Resources/Code/arc-mcp.cjs');
let checks=0;function check(fn){fn();checks++}
check(()=>assert.throws(()=>validateScript('module purge','/scratch/test','tinkercliffs1')));
check(()=>assert.throws(()=>validateScript('echo ok','/projects/test','tinkercliffs1')));
check(()=>assert.throws(()=>validateScript('cd /projects/test','/scratch/test','tinkercliffs1')));
check(()=>assert.throws(()=>validateScript('#SBATCH -p normal_q\n#SBATCH --mem=2GB','/scratch/test','tinkercliffs1')));
check(()=>assert.throws(()=>validateScript('#SBATCH -p normal_q\n#SBATCH --mem=8G','/scratch/test','owl1')));
check(()=>assert.equal(validateScript('module reset\necho ok','/scratch/test','tinkercliffs1'),'module reset\necho ok'));
const child=spawn(path.join(root,'Resources/CodeRuntime/node'),[path.join(root,'Resources/Code/editor-server.cjs'),fixture,String(process.pid)],{stdio:['ignore','pipe','pipe']});
let stderr='';child.stderr.on('data',d=>stderr+=d);const timeout=setTimeout(()=>{child.kill();console.error('Runtime timed out',stderr);process.exit(1)},30000);
(async()=>{try{
 const url=await new Promise((resolve,reject)=>{child.stdout.once('data',b=>resolve(JSON.parse(b).url));child.on('error',reject);child.on('exit',()=>reject(Error(stderr)))});
 const base=new URL(url).origin;let r=await fetch(base+'/editor.html');check(()=>assert.equal(r.status,401));
 r=await fetch(url,{redirect:'manual'});const cookie=r.headers.get('set-cookie').split(';')[0];check(()=>assert.equal(r.status,303));
 const headers={Cookie:cookie,'Content-Type':'application/json'};
 r=await fetch(base+'/monaco/editor.js',{headers});check(()=>assert.equal(r.status,200));const js=await r.text();check(()=>assert(js.includes('3.5.1')));
 const rpc=async body=>{let r=await fetch(base+'/lsp',{method:'POST',headers,body:JSON.stringify(body)});assert.equal(r.status,200);return r.json()};
 r=await fetch(base+'/lsp',{method:'POST',headers:{...headers,Origin:'https://example.com'},body:'{}'});check(()=>assert.equal(r.status,403));
 const opened=await rpc({kind:'open',path:path.join(fixture,'main.py'),text:'name: str = "hello"\nname.\n'});check(()=>assert(opened.uri.endsWith('main.py')));
 let completions=await rpc({kind:'completion',position:{line:1,character:5}});check(()=>assert((completions.items||completions).some(x=>x.label==='upper')));
 await rpc({kind:'change',text:'name: str = "hello"\nprint(name)\n'});let hover=await rpc({kind:'hover',position:{line:0,character:2}});check(()=>assert(hover.contents));
 const stream=await fetch(base+'/events',{headers});const reader=stream.body.getReader();await rpc({kind:'change',text:'value: int = "wrong"\n'});let received='';while(!received.includes('not assignable')){let {value,done}=await reader.read();if(done)throw Error('No diagnostics received');received+=new TextDecoder().decode(value)}check(()=>assert(received.includes('publishDiagnostics')||received.includes('diagnostics')));await reader.cancel();
 console.log(`PASS ${checks} ARC policy, authentication, Monaco bundle, and real Pyright completion/hover checks`);
 }finally{clearTimeout(timeout);child.kill()}})().catch(e=>{console.error(e);process.exitCode=1});
