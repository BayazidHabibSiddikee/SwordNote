import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createServer} from 'node:http';
import {createRequire} from 'node:module';
const require = createRequire(import.meta.url);
const {chromium} = require(process.env.PLAYWRIGHT_MODULE || 'playwright');
const source=readFileSync(new URL('../../web/swordnote_service_worker.js',import.meta.url));
const requests=[];
const server=createServer((req,res)=>{
  requests.push({path:req.url,cookie:req.headers.cookie});
  if(req.url==='/swordnote_service_worker.js'){
    res.setHeader('Content-Type','application/javascript');return res.end(source);
  }
  if(req.url==='/api/hall-session/status'){
    res.setHeader('Content-Type','application/json');res.setHeader('Cache-Control','no-store');
    return res.end(JSON.stringify({status:'connected',productId:'swordnote',plan:'free'}));
  }
  if(req.url==='/client/note/callback'){
    res.setHeader('Content-Type','text/html');return res.end('<h1>private callback</h1>');
  }
  if(req.url==='/'||req.url==='/index.html'){
    res.setHeader('Content-Type','text/html');return res.end('<!doctype html><title>Study</title>');
  }
  res.setHeader('Content-Type', 'application/javascript');res.end('/* fixture */');
});
await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
const origin='http://127.0.0.1:'+server.address().port;
let browser;
try {
  browser=await chromium.launch({executablePath:process.env.CHROMIUM || undefined,args:['--no-sandbox']});
  const ctx=await browser.newContext();
  const page=await ctx.newPage();
  await page.goto(origin);
  await ctx.addCookies([{name:'fixture_session',value:'not-a-real-secret',url:origin}]);
  await page.evaluate(async()=>{
    await navigator.serviceWorker.register('/swordnote_service_worker.js');
    await navigator.serviceWorker.ready;
    if(!navigator.serviceWorker.controller) await new Promise(resolve=>navigator.serviceWorker.addEventListener('controllerchange',resolve,{once:true}));
  });
  await page.reload();
  assert.equal(await page.evaluate(async()=>await (await fetch('/main.dart.js')).text()),'/* fixture */');
  assert.equal(await page.evaluate(async()=> (await (await fetch('/api/hall-session/status')).json()).status),'connected');
  const keys=await page.evaluate(async()=> (await (await caches.open('swordnote-static-v12')).keys()).map(r=>new URL(r.url).pathname));
  assert(keys.includes('/main.dart.js'));
  assert(!keys.includes('/api/hall-session/status'));
  assert(requests.some(r=>r.path==='/api/hall-session/status'&&r.cookie?.includes('fixture_session')));
  assert(requests.filter(r=>r.path==='/main.dart.js').every(r=>r.cookie===undefined));
  await ctx.setOffline(true);
  assert.equal(await page.evaluate(async()=>await (await fetch('/main.dart.js')).text()),'/* fixture */');
  assert.equal(await page.evaluate(async()=>{try{await fetch('/api/hall-session/status');return false}catch{return true}}),true);
  assert.equal(await page.evaluate(async()=>{try{await fetch('/client/note/callback');return false}catch{return true}}),true);
  console.log('Chromium: static offline cache works; account API and callback never replayed; static downloads omit cookies.');
} finally {
  await browser?.close();
  await new Promise(resolve=>server.close(resolve));
}
