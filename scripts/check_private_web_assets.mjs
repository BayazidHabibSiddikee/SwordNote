// Inventory a completed Flutter web build without uploading or deploying it.
// Only paths under /app/note/ are eligible for a later private route manifest.
import {createHash} from 'node:crypto';
import {createReadStream} from 'node:fs';
import {readdir,lstat,readFile,mkdir,copyFile} from 'node:fs/promises';
import path from 'node:path';
const root=path.resolve(process.argv[2]||'build/web');
const limit=25*1024*1024;
const maxFiles=20000;
const entries=[];
const excluded=[];
const problems=[];
async function walk(dir) {
  for(const name of await readdir(dir)){
    const file=path.join(dir,name), info=await lstat(file);
    const rel=path.relative(root,file).split(path.sep).join('/');
    if(info.isSymbolicLink()){problems.push('symlink: '+rel);continue}
    if(info.isDirectory()){await walk(file);continue}
    if(!info.isFile()){problems.push('not a regular file: '+rel);continue}
    // Build IDs, placeholders, and generated source maps are never served.
    if(name==='.last_build_id'||name==='.gitkeep'||/\.map$/i.test(name)){excluded.push(rel);continue}
    if(!/^[A-Za-z0-9_./@+-]+$/.test(rel)||rel.split('/').some(x=>x==='.'||x==='..'||x.startsWith('.'))){problems.push('unsafe asset path: '+rel);continue}
    if(info.size>limit)problems.push('asset exceeds 25 MiB: '+rel+' ('+info.size+' bytes)');
    if(/\.pem$|\.env(?:\.|$)/i.test(rel))problems.push('debug/secret candidate: '+rel);
    const h=createHash('sha256');for await(const chunk of createReadStream(file))h.update(chunk);
    entries.push({path:'/app/note/'+rel,size:info.size,sha256:h.digest('hex')});
  }
}
await walk(root);
const names=new Set(entries.map(e=>e.path));
for(const name of ['index.html','main.dart.js','flutter_bootstrap.js','vendor/onnxruntime-web/ort.wasm.min.js','vendor/onnxruntime-web/ort-wasm-simd-threaded.wasm','assets/assets/models/realmath-hmer-stage198-onnx/encoder.onnx','assets/assets/models/realmath-hmer-stage198-onnx/decoder.onnx'])if(!names.has('/app/note/'+name))problems.push('missing required artifact: '+name);
const html=await readFile(path.join(root,'index.html'),'utf8');
if(!html.includes('<base href="/app/note/">'))problems.push('incorrect private app base href');
if(entries.length>maxFiles)problems.push('too many static assets');
if(entries.some(e=>e.path.includes('.jsep')))problems.push('unexpected JSEP runtime in CPU-only build');
entries.sort((a,b)=>a.path.localeCompare(b.path));
const output=process.argv[3]&&path.resolve(process.argv[3]);
if(output&&!problems.length){
  if(output===root||output.startsWith(root+path.sep))throw Error('pack directory must be outside source');
  await mkdir(output,{recursive:false});
  for(const entry of entries){
    const relative=entry.path.slice('/app/note/'.length);
    const target=path.join(output,relative);
    await mkdir(path.dirname(target),{recursive:true});
    await copyFile(path.join(root,relative),target);
  }
}
console.log(JSON.stringify({excluded,files:entries.length,bytes:entries.reduce((s,e)=>s+e.size,0),largest:[...entries].sort((a,b)=>b.size-a.size).slice(0,5),problems,entries},null,2));
if(problems.length)process.exitCode=1;
