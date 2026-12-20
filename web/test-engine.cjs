// Open both pages against the local game files. Run with Playwright and Chromium.
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const path=require('node:path');
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROMIUM||'/usr/bin/chromium',args:['--no-sandbox','--disable-webgl']});
 try{
  const ctx=await browser.newContext({viewport:{width:852,height:393},isMobile:true,hasTouch:true});
  const errors=[];
  ctx.on('page',p=>{p.setDefaultTimeout(5000);p.on('pageerror',e=>errors.push(e.message))});
  await ctx.route('**/*',r=>{
   const file=new URL(r.request().url()).pathname.slice(1)||'index.html';
   return ['index.html','cpu3d.js','spa-engine.wav'].includes(file)
    ?r.fulfill({path:path.join(__dirname,file)}):r.abort()
  });
  const spa=await ctx.newPage();
  await spa.goto('https://test.local/');
  await spa.evaluate(()=>{
   localStorage.setItem('spa26.autoBrake','true');
   localStorage.setItem('spa26.manual','true');
   localStorage.setItem('spa26.pb1','untouched')
  });
  const [page]=await Promise.all([ctx.waitForEvent('page'),spa.tap('.soundLink')]);
  await page.waitForFunction(()=>window.active3D);
  const tap=key=>page.tap('#'+key);
  const state=()=>page.evaluate(()=>({v,x,d,gear:engine.gear,run,lap,time,testDrive,soloEngine,referenceTone,trace:trace.length,
   shifts:!shifts.hidden,rpm:engine.rpm,vol:vol.value,controls:localStorage.getItem('spa26.manual'),pb:localStorage.getItem('spa26.pb1')}));
  await tap('sweep');
  await page.waitForFunction(()=>v>5&&ctx.state==='running');
  await tap('hold');
  const held=await state();
  assert.equal(held.testDrive,'hold');
  await page.waitForTimeout(170);
  assert(Math.abs((await state()).v-held.v)<.001);
  assert((await state()).referenceTone);
  await tap('profileToggle');const old=await state();
  assert(!old.referenceTone&&old.run&&old.gear===held.gear&&Math.abs(old.v-held.v)<.001);
  await tap('profileToggle');assert((await state()).referenceTone);
  assert.equal(await spa.evaluate(()=>referenceTone),false);
  await tap('isolate');assert((await state()).soloEngine);
  await page.locator('#loudness').fill('64');
  assert.equal((await state()).vol,'64');
  await tap('labCamera');assert.equal(await page.evaluate(()=>window.viewMode),1);
  await tap('pull');
  // Advance the real frame loop through two Spa lap distances efficiently.
  // Restore animation and audio after the fast-forward.
  const pass=await page.evaluate(()=>{
   const next=window.requestAnimationFrame,render=window.softwareSpa,sound=motor,prior=last;
   const seen=new Set();
   try{
    window.requestAnimationFrame=()=>{};window.softwareSpa=()=>{};motor=null;
    for(let i=0;i<3500;i++){frame(last+50);seen.add(engine.gear)}
   }finally{window.requestAnimationFrame=next;window.softwareSpa=render;motor=sound;last=prior}
   return {seen:Array.from(seen),splits:splits.length}
  });
  const fast=await state();
  assert.deepEqual(pass.seen,[1,2,3,4,5,6,7,8]);
  assert(fast.d>14008&&fast.v>90&&fast.x===0&&fast.time===0&&fast.lap===1&&fast.trace===1&&pass.splits===0);
  assert.equal(fast.pb,'untouched');
  assert.equal(fast.controls,'true');
  await tap('labPause');
  const paused=await state();assert(!paused.run);
  await page.waitForTimeout(120);assert.equal((await state()).d,paused.d);
  await tap('sweep');await page.keyboard.down('ArrowDown');
  await page.waitForFunction(()=>v<89);await page.keyboard.up('ArrowDown');
  assert.equal((await state()).testDrive,'pedals');
  await tap('returnZero');
  assert.equal((await state()).d,0);assert.equal((await state()).rpm,3900);
  await tap('testGear');assert((await state()).shifts);
  for(const [width,height] of [[852,393],[390,844],[360,740],[640,320]]){
   await page.setViewportSize({width,height});
   for(const id of ['up','down','hold','pull','testGear','returnZero','labPause','labCamera','isolate','profileToggle']){
    assert(await page.evaluate(id=>{
     const a=document.getElementById(id),b=a.getBoundingClientRect();
     return b.left>=0&&b.right<=innerWidth&&a.contains(document.elementFromPoint(b.x+b.width/2,b.y+b.height/2))
    },id),id+' obscured at '+width+'x'+height)
   }
  }
  await tap('up');await page.waitForFunction(()=>engine.gear===2);await tap('down');
  await page.waitForFunction(()=>engine.gear===1);
  await page.evaluate(()=>window.dispatchEvent(new Event('blur')));
  assert.equal((await state()).run,false);
  await tap('idle');assert.equal((await state()).v,0);
  await page.click('#bench a');await page.waitForSelector('#go');
  assert.equal(await spa.evaluate(()=>localStorage.getItem('spa26.pb1')),'untouched');
  assert.deepEqual(errors,[]);
  console.log('PASS separate straight, 8 gears, speed hold, brake, volume, isolation, camera, pause, reset, mobile controls and untouched Spa records')
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
