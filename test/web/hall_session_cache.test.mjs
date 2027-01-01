import { test } from 'node:test';
import assert from 'node:assert/strict';
import vm from 'node:vm';
import { readFileSync } from 'node:fs';

const source = readFileSync(new URL('../../web/swordnote_service_worker.js', import.meta.url), 'utf8');
const publicOrigin = 'https://note.swordhall.tech';
const privateOrigin = 'https://hall-note-staging.swordhall.tech';
function harness(origin) {
  const handlers = {};
  const entries = new Map();
  const deleted = [];
  let offline = false;
  let headers = {'Content-Type': 'application/javascript'};
  let redirected = false;
  const key = req => typeof req === 'string' ? req : req.url ?? req.href;
  const cache = {
    put: async (req,res) => { entries.set(key(req),res); },
    match: async req => entries.get(key(req)),
  };
  const ctx = {
    URL, Request, Response, Headers,
    self: { location: {origin}, registration: {scope: origin+'/'},
      addEventListener: (event, fn) => { handlers[event] = fn; },
      skipWaiting: async()=>{}, clients:{claim: async()=>{} } },
    caches: {open:async()=>cache,keys:async()=>['swordnote-static-v11','other-app','swordnote-static-v12'],delete:async name=>deleted.push(name)},
    fetch: async req => {
      if (offline) throw Error('offline');
      const r = new Response('asset', {headers});
      Object.defineProperties(r,{url:{value:req.url},redirected:{value:redirected}});
      return r;
    },
  };
  vm.runInNewContext(source,ctx);
  const request = (path, options) => {
    let result;
    handlers.fetch({request:new Request(new URL(path,origin),options), respondWith:p=>{result=p;}});
    return result;
  };
  const activate = () => new Promise(resolve=>handlers.activate({waitUntil:p=>resolve(p)}));
  return {request,activate,entries,deleted,offline:()=>{offline=true},setHeaders:h=>headers=h,redirect:()=>{redirected=true}};
}
test('private staging bypasses every GET, including static assets, and purges legacy caches', async()=>{
  const h=harness(privateOrigin);
  for(const path of ['/', '/main.dart.js','/api/hall-session/status','/client/note/callback','/auth/sign-in','/private/notebook']) assert.equal(h.request(path),undefined);
  await h.activate();
  assert.deepEqual(h.deleted,['swordnote-static-v11','swordnote-static-v12']);
});
test('public worker never intercepts arbitrary account, API, file, query, range or authorized requests',()=>{
  const h=harness(publicOrigin);
  for(const path of ['/api/hall-session/status','/client/note/callback','/auth/sign-in','/private/notebook','/assets/user.json','/main.dart.js?code=secret','https://example.com/main.dart.js']) assert.equal(h.request(path),undefined);
  assert.equal(h.request('/main.dart.js',{headers:{Authorization:'Bearer test'}}),undefined);
  assert.equal(h.request('/main.dart.js',{headers:{Range:'bytes=0-10'}}),undefined);
  assert.equal(h.request('/main.dart.js',{cache:'no-store'}),undefined);
  assert.equal(h.request('/api/hall-session/status',{method:'POST',body:'{}'}),undefined);
});
test('public allowlisted asset caches and works offline; old cache removed', async()=>{
  const h=harness(publicOrigin);
  assert.equal(await (await h.request('/main.dart.js')).text(),'asset');
  assert.equal(h.entries.size,1);
  h.offline();
  assert.equal(await (await h.request('/main.dart.js')).text(),'asset');
  await h.activate();
  assert.deepEqual(h.deleted,['swordnote-static-v11']);
});
test('private, no-store, cookie-vary, redirects and HTML cannot populate public asset cache', async()=>{
  for(const headers of [
    {'Cache-Control':'private'}, {'Cache-Control':'no-store'}, {Vary:'Accept-Encoding, Cookie'},
    {Vary:'Authorization'}, {Vary:'*'}, {'Content-Type':'text/html'},
  ]){
    const h=harness(publicOrigin);
    h.setHeaders(headers);
    await h.request('/main.dart.js');
    assert.equal(h.entries.size,0,JSON.stringify(headers));
  }
  const h=harness(publicOrigin);h.redirect();await h.request('/main.dart.js');
  assert.equal(h.entries.size,0);
});
