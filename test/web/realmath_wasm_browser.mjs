// Run on the actual shipped OCR model, with the official WASM-only runtime.
import {createServer} from 'node:http';
import {readFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
import assert from 'node:assert/strict';
const {chromium}=createRequire(import.meta.url)(process.env.PLAYWRIGHT_MODULE||'playwright');
const vendor=new URL('../../web/vendor/onnxruntime-web/',import.meta.url);
const model=new URL('../../assets/models/realmath-hmer-stage198-onnx/',import.meta.url);
const paths=new Map();
for(const file of ['ort.wasm.min.js','ort-wasm-simd-threaded.mjs','ort-wasm-simd-threaded.wasm'])paths.set('/'+file,new URL(file,vendor));
for(const file of ['encoder.onnx','decoder.onnx','vocabulary.json'])paths.set('/'+file,new URL(file,model));
const requests=[];
const server=createServer(async(req,res)=>{
  const p=new URL(req.url,'http://localhost').pathname;requests.push(p);
  if(p==='/'){res.setHeader('Content-Type','text/html');return res.end('<!doctype html><title>OCR fixture</title>')}
  if(!paths.has(p)){res.statusCode=404;return res.end()}
  res.setHeader('Content-Type',p.endsWith('.wasm')?'application/wasm':p.endsWith('.js')||p.endsWith('.mjs')?'application/javascript':p.endsWith('.json')?'application/json':'application/octet-stream');
  res.end(await readFile(paths.get(p)));
});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
let browser;
try{
  browser=await chromium.launch({executablePath:process.env.CHROMIUM||undefined,args:['--no-sandbox','--disable-gpu']});
  const url='http://127.0.0.1:'+server.address().port;
  const page=await browser.newPage();await page.goto(url);await page.addScriptTag({url:url+'/ort.wasm.min.js'});
  const result=await page.evaluate(async()=>{
    ort.env.wasm.wasmPaths=location.origin+'/';ort.env.wasm.numThreads=1;
    const m=await (await fetch('/vocabulary.json')).json();
    const h=m.input_height||64,w=m.input_width||512;
    const data=new Float32Array(h*w);
    for(let y=12;y<48;y++)for(let x=17;x<80;x++)if(x===22||Math.abs(y-x%50)<2)data[y*w+x]=1;
    const enc=await ort.InferenceSession.create('/encoder.onnx',{executionProviders:['wasm']});
    const dec=await ort.InferenceSession.create('/decoder.onnx',{executionProviders:['wasm']});
    const {memory}=await enc.run({image:new ort.Tensor('float32',data,[1,1,h,w])});
    const tokens=new ort.Tensor('int32',Int32Array.of(m.tokens.indexOf('<bos>')),[1,1]);
    const {logits}=await dec.run({memory,tokens});
    const result={memoryDims:memory.dims,logitsDims:logits.dims,vocab:m.tokens.length,finite:Array.from(logits.data).every(Number.isFinite)};
    await enc.release();await dec.release();return result;
  });
  assert.deepEqual(result.logitsDims,[1,1,result.vocab]);assert(result.finite);
  assert(requests.includes('/ort-wasm-simd-threaded.wasm'));assert(!requests.some(p=>p.includes('.jsep')));
  console.log('RealMath encoder and decoder executed in Chromium CPU-only WASM:',result);
}finally{await browser?.close();await new Promise(r=>server.close(r));}
