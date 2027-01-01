import {createRequire} from 'node:module';
import {stat,readFile} from 'node:fs/promises';
import path from 'node:path';
import assert from 'node:assert/strict';
const {chromium}=createRequire(import.meta.url)(process.env.PLAYWRIGHT_MODULE||'playwright');
const root=path.resolve(process.env.SWORDNOTE_WEB_BUILD||'build/web');
// All network requests are intercepted. No real staging credentials or traffic.
const origin='https://hall-note-staging.swordhall.tech';
const mime={'.js':'application/javascript','.mjs':'application/javascript','.wasm':'application/wasm','.json':'application/json','.html':'text/html','.png':'image/png','.svg':'image/svg+xml','.otf':'font/otf','.ttf':'font/ttf'};
const browser=await chromium.launch({executablePath:process.env.CHROMIUM||undefined,args:['--no-sandbox','--disable-gpu']});
try{
 for(const viewport of (process.env.LANDSCAPE_ONLY?[{width:844,height:390}]:[{width:390,height:844},{width:844,height:390}])){
  let state='connected',postCount=0,logoutCount=0;
  const context=await browser.newContext({viewport,serviceWorkers:'block'});
  const page=await context.newPage();
  const errors=[];page.on('pageerror',e=>errors.push(String(e)));page.on('console',m=>{if(m.type()==='error') console.log('console error',m.text().slice(0,180))});
  await context.route('**/*',async route=>{
   const req=route.request(),u=new URL(req.url());
   if(u.origin!==origin)return route.abort();
   if(u.pathname==='/api/hall-session/status'||u.pathname==='/api/hall-session/logout'){
    assert.equal(req.method(),'POST');assert.equal(req.postData(),'{}');
    if(u.pathname.endsWith('/logout')){state='signed-out';logoutCount++;return route.fulfill({status:200,json:{status:state}})}
    postCount++;
    return route.fulfill({status:state==='connected'?200:state==='restricted'?403:401,json:state==='connected'?{status:state,productId:'swordnote',plan:'free'}:{status:state}});
   }
   if(u.pathname==='/client/note/session')return route.fulfill({status:200,contentType:'text/html',body:'<h1>Private sign-in fixture</h1>'});
   if(!u.pathname.startsWith('/app/note/'))return route.fulfill({status:404,body:'not found'});
   const name=u.pathname.slice('/app/note/'.length)||'index.html';
   const filename=path.resolve(root,name);
   if(!filename.startsWith(root+'/'))return route.abort();
   try{if(!(await stat(filename)).isFile())return route.fulfill({status:404});return route.fulfill({status:200,contentType:mime[path.extname(filename)]||'application/octet-stream',body:await readFile(filename)})}catch{return route.fulfill({status:404})}
  });
  await page.goto(origin+'/app/note/#/settings',{waitUntil:'domcontentloaded',timeout:30000});
  await page.locator('flutter-view').waitFor({timeout:90000});
  const semantics=page.locator('flt-semantics-placeholder');
  if(await semantics.count())await semantics.click({force:true,timeout:5000}).catch(()=>{});
  await page.waitForTimeout(3000);
  await page.mouse.click(viewport.width-63,27);
  await page.waitForTimeout(1800);
  await page.screenshot({path:'/tmp/hall-note-home-'+viewport.width+'.png'});
  await page.mouse.click(viewport.width*0.875,viewport.height-30);
  await page.waitForTimeout(2000);
  await page.screenshot({path:'/tmp/hall-note-settings-'+viewport.width+'.png'});
  console.log('viewport',viewport,'body', (await page.locator('body').innerText()).slice(0,600),'posts',postCount,'errors',errors.slice(0,3));
  await page.screenshot({path:'/tmp/hall-note-'+viewport.width+'.png'});
  await page.mouse.move(viewport.width*0.55,viewport.height*0.65);
  await page.mouse.wheel(0,2600);await page.waitForTimeout(700);
  if(viewport.width===844){await page.mouse.wheel(0,2600);await page.waitForTimeout(700);}
  await page.screenshot({path:'/tmp/hall-note-bottom-'+viewport.width+'.png'});
  assert(postCount>0,'real Settings panel did not request its verified session');
  if(viewport.width===390){
    state='restricted';await page.mouse.click(195,585);await page.waitForTimeout(650);
    assert(postCount>=2);await page.screenshot({path:'/tmp/hall-note-restricted-390.png'});
    await page.mouse.click(195,625);await page.waitForTimeout(650);
    assert.equal(logoutCount,1);assert.equal(state,'signed-out');
    await page.screenshot({path:'/tmp/hall-note-logout-390.png'});
  }
  assert.deepEqual(errors,[]);
  console.log('RESULT',viewport,'posts',postCount,'logout',logoutCount);
  await context.close();
 }
}finally{await browser.close()}
