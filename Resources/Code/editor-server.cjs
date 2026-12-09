// Bundled loopback-only Monaco + Pyright bridge. No API keys enter this process.
const http=require('node:http'),fs=require('node:fs'),path=require('node:path');
const {spawn}=require('node:child_process'),{pathToFileURL}=require('node:url');
const crypto=require('node:crypto');
const runtime=path.resolve(__dirname,'../CodeRuntime'),root=process.argv[2],parent=Number(process.argv[3]);
const token=crypto.randomBytes(32).toString('hex');
const lsp=spawn(process.execPath,[path.join(runtime,'pyright/dist/pyright-langserver.js'),'--stdio'],{cwd:root,stdio:['pipe','pipe','ignore'],env:{PATH:process.env.PATH,HOME:process.env.HOME}});
let buffer=Buffer.alloc(0),sequence=0,uri='',version=0,clients=new Set(),pending=new Map();
function send(method,params,id){let b=Buffer.from(JSON.stringify({jsonrpc:'2.0',method,params,...(id===undefined?{}:{id})}));lsp.stdin.write(`Content-Length: ${b.length}\r\n\r\n`);lsp.stdin.write(b)}
function request(method,params){return new Promise((resolve,reject)=>{const id=++sequence;const timer=setTimeout(()=>{pending.delete(id);reject(Error('Python language service timed out'))},15000);pending.set(id,{resolve,reject,timer});send(method,params,id)})}
function message(m){if(m.id!==undefined&&m.method){let result=m.method==='workspace/configuration'?(m.params.items||[]).map(()=>({analysis:{typeCheckingMode:'basic',autoSearchPaths:true,useLibraryCodeForTypes:true,diagnosticMode:'openFilesOnly'}})):null;let b=Buffer.from(JSON.stringify({jsonrpc:'2.0',id:m.id,result}));lsp.stdin.write(`Content-Length: ${b.length}\r\n\r\n`);lsp.stdin.write(b);return}
 if(pending.has(m.id)){let p=pending.get(m.id);clearTimeout(p.timer);pending.delete(m.id);m.error?p.reject(Error(m.error.message)):p.resolve(m.result)}
 if(m.method==='textDocument/publishDiagnostics'){for(const c of clients)c.write(`data: ${JSON.stringify(m.params)}\n\n`)}}
lsp.stdout.on('data',chunk=>{buffer=Buffer.concat([buffer,chunk]);while(true){let i=buffer.indexOf('\r\n\r\n');if(i<0)return;let n=Number(/Content-Length: (\d+)/i.exec(buffer.subarray(0,i).toString())?.[1]);if(!n||buffer.length<i+4+n)return;let b=buffer.subarray(i+4,i+4+n);buffer=buffer.subarray(i+4+n);try{message(JSON.parse(b))}catch{}}});
const ready=request('initialize', {
 processId:process.pid, rootUri:pathToFileURL(root).href,
 capabilities:{workspace:{configuration:true},textDocument:{publishDiagnostics:{},completion:{completionItem:{snippetSupport:false}},hover:{contentFormat:['plaintext']}}}
}).then(()=>{send('initialized',{});send('workspace/didChangeConfiguration',{settings:{python:{analysis:{typeCheckingMode:'basic'}}}})});

ready.catch(()=>{});
function authorized(req){return (req.headers.cookie||'').split(';').some(v=>v.trim()===`arc_editor=${token}`)}
const server=http.createServer(async(req,res)=>{try{const u=new URL(req.url,'http://localhost');
 if(u.pathname==='/'&&u.searchParams.get('token')===token){res.writeHead(303,{'Set-Cookie':`arc_editor=${token}; HttpOnly; SameSite=Strict; Path=/`,'Location':'/editor.html'});return res.end()}
 if(!authorized(req)){res.writeHead(401);return res.end('Unauthorized')}
 if(req.headers.origin&&req.headers.origin!==`http://127.0.0.1:${server.address().port}`){res.writeHead(403);return res.end()}
 if(u.pathname==='/events'){res.writeHead(200,{'Content-Type':'text/event-stream','Cache-Control':'no-store'});res.write(': ready\n\n');clients.add(res);req.on('close',()=>clients.delete(res));return}
 if(u.pathname==='/lsp'&&req.method==='POST'){let chunks=[],size=0;for await(const b of req){size+=b.length;if(size>2*1024*1024){res.writeHead(413);return res.end()}chunks.push(b)}const data=JSON.parse(Buffer.concat(chunks));await ready;let result=null;
 if(data.kind==='open'){if(uri)send('textDocument/didClose',{textDocument:{uri}});uri=pathToFileURL(data.path||path.join(root,'untitled.py')).href;version=1;send('textDocument/didOpen',{textDocument:{uri,languageId:'python',version,text:data.text}});result={uri}}
 else if(data.kind==='change'){if(uri)send('textDocument/didChange',{textDocument:{uri,version:++version},contentChanges:[{text:data.text}]})}
 else if(['completion','hover'].includes(data.kind)&&uri)result=await request(`textDocument/${data.kind}`,{textDocument:{uri},position:data.position});
 else if(data.kind!=='change')throw Error('Unsupported language request');
 res.writeHead(200,{'Content-Type':'application/json','Cache-Control':'no-store'});return res.end(JSON.stringify(result))}
 let base=u.pathname.startsWith('/monaco/')?path.join(runtime,'monaco'):__dirname;
 let rel=u.pathname.startsWith('/monaco/')?u.pathname.slice(8):u.pathname.slice(1);const file=path.resolve(base,decodeURIComponent(rel));if(!file.startsWith(base+path.sep)){res.writeHead(403);return res.end()}
 const types={'.html':'text/html','.js':'text/javascript','.css':'text/css','.ttf':'font/ttf','.json':'application/json'};
 res.writeHead(200,{'Content-Type':types[path.extname(file)]||'application/octet-stream','Cache-Control':'no-store','X-Content-Type-Options':'nosniff'});fs.createReadStream(file).on('error',()=>res.destroy()).pipe(res);
 }catch(e){res.writeHead(500,{'Content-Type':'application/json'});res.end(JSON.stringify({error:String(e.message)}))}});
server.listen(0,'127.0.0.1',()=>console.log(JSON.stringify({url:`http://127.0.0.1:${server.address().port}/?token=${token}`})));
function stop(){lsp.kill();server.close();process.exit()}
process.on('SIGTERM',stop);process.on('SIGINT',stop);lsp.on('error',stop);lsp.on('exit',()=>{if(!server.listening)return;stop()});
setInterval(()=>{try{process.kill(parent,0)}catch{stop()}},2000).unref();
