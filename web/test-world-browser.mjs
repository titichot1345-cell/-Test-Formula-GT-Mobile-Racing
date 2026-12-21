import { preview } from 'vite';
import { chromium } from 'playwright';
import assert from 'node:assert/strict';
const server=await preview({base:'/race/',preview:{host:'127.0.0.1',port:0}});
const root='http://127.0.0.1:'+server.httpServer.address().port+'/race/';
try{
for(const gpu of [false,true]){
 const browser=await chromium.launch({executablePath:process.env.CHROMIUM,args:gpu?['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']:['--disable-webgl']});
 try{
  const page=await browser.newPage({viewport:{width:812,height:375},hasTouch:true,isMobile:true});
  const errors=[];
  page.on('pageerror',e=>{console.error(e);errors.push(e.message)});
  page.setDefaultTimeout(90000);
  await page.goto(root+(gpu?'?track=SUZ':''));
  if(!gpu){
   assert.equal(await page.locator('#trackSelect option').count(),24);
   await page.selectOption('#trackSelect','MAD');
   await page.waitForURL(/track=MAD/);
   await page.waitForFunction(()=>window.selectedCircuit?.id==='MAD');
   assert.equal(await page.textContent('#lengthText'),'5.414 km');
   if(process.env.SHOTS)await page.screenshot({path:process.env.SHOTS+'/venues.png'});
  }
  await page.waitForFunction(m=>window.lastView===m,gpu?'gpu':'cpu');
  await page.tap('#go');
  await page.keyboard.down('ArrowUp');
  await page.waitForFunction(()=>run&&v>0&&d>0);
  assert.equal(await page.evaluate(()=>window.lastView),gpu?'gpu':'cpu');
  assert.deepEqual(errors,[]);
  console.log('PASS drive',page.url(),gpu?'gpu':'cpu');
 }finally{await browser.close()}
}
}finally{server.httpServer.close()}
