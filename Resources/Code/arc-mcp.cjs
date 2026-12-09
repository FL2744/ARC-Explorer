// Small stdio MCP adapter: credentials remain in SSH, never in prompts.
const fs=require('node:fs'),{execFile}=require('node:child_process'),readline=require('node:readline');
const config=JSON.parse(fs.readFileSync(process.argv[2],'utf8'));
const quote=s=>"'"+s.replaceAll("'","'\"'\"'")+"'";
function validateScript(script,workdir,host){
 if(!script.trim())throw Error('A nonempty Slurm script is required');
 if(/\bmodule\s+purge\b/.test(script))throw Error('Use module reset, never module purge');
 if(!/^\/scratch\/[A-Za-z0-9_./-]+$/.test(workdir)||workdir.split('/').includes('..'))throw Error('Use an absolute /scratch staging directory. The script may use $TMPDIR after allocation.');
 if(/(?:\bcd\s+|--chdir(?:=|\s+)|#SBATCH\s+-D\s+)["']?\/projects(?:\/|\s|$)/m.test(script))throw Error('Do not run from /projects; stage in scratch and preserve results in projects.');
 if(/(?:--partition(?:=|\s+)|-p\s+)normal_q\b/.test(script)){
 const tc=/tinkercliffs/.test(host),owl=/owl/.test(host);
 if((tc&&/--mem(?:=|\s+)(?:2G(?:B)?|2048M(?:B)?)\b/i.test(script))||(owl&&/--mem(?:=|\s+)(?:8G(?:B)?|8192M(?:B)?)\b/i.test(script)))throw Error('Omit --mem to use the correct proportional memory on this normal_q partition.');
 }
 return script;
}
const definitions=[
 {name:'arc_status',description:'Read-only Slurm query on the active Connections profile. No workload runs on the login node.',inputSchema:{type:'object',properties:{query:{type:'string',enum:['queue','history','partitions','job']},job_id:{type:'string'}},required:['query'],additionalProperties:false}},
 {name:'arc_submit',description:'Submit a reviewed Slurm script. Requires an existing /scratch directory; commands run only in the allocated job. Preserve results explicitly in the script. Ask the user before calling.',inputSchema:{type:'object',properties:{script:{type:'string'},workdir:{type:'string'}},required:['script','workdir'],additionalProperties:false}},
 {name:'arc_cancel',description:'Cancel only an explicitly selected job, after user approval.',inputSchema:{type:'object',properties:{job_id:{type:'string'}},required:['job_id'],additionalProperties:false}}
];
function ssh(command,input){return new Promise((resolve,reject)=>{const args=['-p',String(config.port),'-o','BatchMode=yes','-o','ConnectTimeout=20','-o','StrictHostKeyChecking=yes'];if(config.socket)args.push('-S',config.socket);if(config.identity)args.push('-i',config.identity,'-o','IdentitiesOnly=yes');args.push(config.user+'@'+config.host,command);let p=execFile('/usr/bin/ssh',args,{timeout:60000,maxBuffer:1024*1024,env:{PATH:'/usr/bin:/bin',HOME:process.env.HOME}},(e,out,err)=>e?reject(Error(err||e.message)):resolve(out));p.stdin.end(input||'')})}
async function call(name,a){if(!/^[A-Za-z0-9_][A-Za-z0-9_.-]*$/.test(config.user)||!/^[A-Za-z0-9][A-Za-z0-9.-]*$/.test(config.host))throw Error('Invalid saved SSH connection');const job=()=>{if(!/^\d+(?:_\d+)?$/.test(a.job_id||''))throw Error('Use a numeric Slurm job ID');return a.job_id};
 if(name==='arc_status'){let cmd={queue:'squeue -u '+quote(config.user)+' -o '+quote('%.18i %.16j %.12P %.10T %.10M %.30R'),history:'sacct -X -u '+quote(config.user)+' -S now-1day --format=JobID,JobName,State,Elapsed,ExitCode',partitions:'sinfo -o '+quote('%P %a %l %D %t %G')};if(a.query==='job')return ssh('scontrol show job '+job());if(!cmd[a.query])throw Error('Unknown scheduler query');return ssh(cmd[a.query])}
 if(name==='arc_submit'){validateScript(a.script,a.workdir,config.host);return ssh('sbatch --parsable --chdir='+quote(a.workdir),a.script)}
 if(name==='arc_cancel')return ssh('scancel '+job());throw Error('Unknown tool')}
async function dispatch(m){if(m.method==='initialize')return{protocolVersion:m.params.protocolVersion,capabilities:{tools:{}},serverInfo:{name:'arc-explorer',version:'0.2.0'}};if(m.method==='ping')return{};if(m.method==='tools/list')return{tools:definitions};if(m.method==='tools/call'){try{return{content:[{type:'text',text:await call(m.params.name,m.params.arguments||{})}]}}catch(e){return{isError:true,content:[{type:'text',text:e.message}]}}}throw Error('Method not found')}
if(require.main===module){readline.createInterface({input:process.stdin}).on('line',async line=>{let m;try{m=JSON.parse(line);if(m.id===undefined)return;const result=await dispatch(m);process.stdout.write(JSON.stringify({jsonrpc:'2.0',id:m.id,result})+'\n')}catch(e){process.stdout.write(JSON.stringify({jsonrpc:'2.0',id:m?.id??null,error:{code:-32603,message:e.message}})+'\n')}})}
module.exports={validateScript};
