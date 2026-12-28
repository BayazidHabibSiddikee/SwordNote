const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.resolve(__dirname, '../..');
const worker = fs.readFileSync(path.join(root, 'web/swordnote_service_worker.js'), 'utf8');
const bootstrap = fs.readFileSync(path.join(root, 'web/flutter_bootstrap.js'), 'utf8');
const scope = 'https://example.test/study/';

function harness({ missing, offline = false } = {}) {
  const listeners = new Map();
  const stores = new Map([['swordnote-static-v4', new Map()], ['swordnote-static-v5', new Map()], ['other-app', new Map()]]);
  let skipped = false;
  let claimed = false;
  let failure = false;
  const key = input => new URL(typeof input === 'string' ? input : input.url, scope).href;
  const caches = {
    async open(name) {
      if (!stores.has(name)) stores.set(name, new Map());
      const entries = stores.get(name);
      return {
        async put(input, response) {
          if (failure) throw Error('storage quota');
          entries.set(key(input), response);
        },
        async match(input) { return entries.get(key(input)); },
      };
    },
    async keys() { return [...stores.keys()]; },
    async delete(name) { return stores.delete(name); },
  };
  const context = {
    URL, Response, Promise, caches,
    fetch: async input => {
      if (offline) throw Error('offline');
      const url = key(input);
      return new Response(url, { status: url.endsWith(missing ?? '/never-match') ? 404 : 200 });
    },
    self: {
      registration: { scope },
      location: new URL(scope),
      addEventListener: (name, cb) => listeners.set(name, cb),
      skipWaiting: async () => { skipped = true; },
      clients: { claim: async () => { claimed = true; } },
    },
  };
  vm.runInNewContext(worker, context);
  function event(name) {
    let result;
    listeners.get(name)({ waitUntil: p => { result = p; } });
    return result;
  }
  function request(url, { method = 'GET', mode = 'cors' } = {}) {
    let result;
    listeners.get('fetch')({
      request: { url: new URL(url, scope).href, method, mode },
      respondWith: p => { result = p; },
    });
    return result;
  }
  return { event, request, stores, get skipped() { return skipped; },
    get claimed() { return claimed; }, setOffline() { offline = true; },
    failWrites() { failure = true; } };
}

test('renderer base uses local app subpath instead of a CDN', () => {
  let config;
  vm.runInNewContext(bootstrap.replace(/{{flutter_js}}|{{flutter_build_config}}/g, ''), {
    URL, document: { baseURI: scope },
    _flutter: { loader: { load: options => { config = options.config; } } },
  });
  assert.equal(config.canvasKitBaseUrl, scope + 'canvaskit/');
});

test('all three bundled renderer variants, DB, PDF and shell are precached and usable offline', async () => {
  const h = harness();
  await h.event('install');
  assert.ok(h.skipped);
  await h.event('activate');
  assert.ok(h.claimed);
  assert.ok(!h.stores.has('swordnote-static-v4'));
  assert.ok(!h.stores.has('swordnote-static-v5'));
  assert.ok(h.stores.has('other-app'));
  h.setOffline();
  for (const asset of ['main.dart.js', 'sqlite3.wasm', 'sqflite_sw.js',
    'canvaskit/canvaskit.js', 'canvaskit/canvaskit.wasm',
    'canvaskit/chromium/canvaskit.js', 'canvaskit/chromium/canvaskit.wasm',
    'canvaskit/webparagraph/canvaskit.js', 'canvaskit/webparagraph/canvaskit.wasm',
    'assets/packages/pdfrx/assets/pdfium.wasm']) {
    const response = await h.request(asset);
    assert.equal(response.status, 200, asset);
    assert.equal(await response.text(), scope + asset);
  }
  const navigation = await h.request('./?launch=offline', { mode: 'navigate' });
  assert.equal(await navigation.text(), scope + 'index.html');
});

test('failed asset fetch leaves old cache alone and refuses activation', async () => {
  const h = harness({ missing: '/canvaskit/canvaskit.wasm' });
  await assert.rejects(h.event('install'), /offline shell is incomplete/);
  assert.equal(h.skipped, false);
  assert.ok(h.stores.has('swordnote-static-v4'));
  assert.ok(h.stores.has('swordnote-static-v5'));
  assert.ok(!h.stores.has('swordnote-static-v6'));
});

test('same-origin API, arbitrary URLs, cross-origin and writes bypass static cache', async () => {
  const h = harness();
  await h.event('install');
  const count = h.stores.get('swordnote-static-v6').size;
  for (const url of ['api/private-notes', 'unknown.json', 'assets/private.json',
    'https://elsewhere.test/notes', 'main.dart.js?secret=example']) {
    assert.equal(h.request(url), undefined, url);
  }
  assert.equal(h.request('api/private-notes', { mode: 'navigate' }), undefined);
  assert.equal(h.request('main.dart.js', { method: 'POST' }), undefined);
  assert.equal(h.stores.get('swordnote-static-v6').size, count);
});

test('storage pressure does not block valid online static response', async () => {
  const h = harness();
  await h.event('install');
  h.failWrites();
  const response = await h.request('main.dart.js');
  assert.equal(response.status, 200);
  assert.equal(await response.text(), scope + 'main.dart.js');
});
