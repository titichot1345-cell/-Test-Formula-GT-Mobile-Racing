// Run with Playwright and Chromium installed. No external requests.
const {chromium}=require('playwright'),fs=require('node:fs'),assert=require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROMIUM||'/usr/bin/chromium',args:['--no-sandbox']});
 try{
 const page=await browser.newPage();
 const html=fs.readFileSync(__dirname+'/index.html','utf8');
 const code='"use strict";'+html.slice(html.indexOf('const ratios='),html.indexOf('function shift('))+html.slice(html.indexOf('function buildMotor('),html.indexOf('function startEngineAudio('));
 const wav=fs.readFileSync(__dirname+'/spa-engine.wav').toString('base64');
 // Render the full signal at real frame intervals. Sample one steady
 // speed in each gear, measured independently of the HUD RPM.
 for(const alternate of [false,true]){
 const bins=await page.evaluate(async({code,wav,alternate})=>{
  const sr=44100,ac=new OfflineAudioContext(1,sr*11,sr);
  const master=ac.createGain();master.connect(ac.destination);
  let v=0;
  const run=true,d=200,vol={value:100};
  const enginePack=Promise.resolve(Uint8Array.from(atob(wav),c=>c.charCodeAt(0)).buffer);
  const {motor,engine}=eval(code+';({motor:buildMotor(ac,master),engine})');
  await motor.ready;
  const speeds=[20,30,40,50,60,70,80,91,91,91,91];
  function step(i){
   const j=Math.floor(i/30);
   v=speeds[j];engine.update(1/30,Math.min(8,j+1),v,1);
   motor.update(engine,0,0,0,0,true,alternate)
  }
  step(0);
  const events=Array.from({length:329},(_,i)=>ac.suspend((i+1)/30).then(()=>{
   step(i+1);return ac.resume()
  }));
  const signal=(await ac.startRendering()).getChannelData(0);await Promise.all(events);
  // Six firings in two crank revolutions give a tone at RPM / 20.
  return speeds.map((_,j)=>{
   const start=j*sr+Math.round(.37*sr);
   let peak=0,freq=0;
   const target=([8028,9900,10882,11432,11804,11993,11854,11686,11686,11686,11686][j])/(alternate?40:20);
   for(let hz=alternate?Math.floor(target)-12:250;hz<=(alternate?Math.ceil(target)+12:690);hz+=alternate?1:2){
    const k=2*Math.cos(2*Math.PI*hz/sr);
    let a=0,b=0;
    for(let i=0;i<sr/2;i++){
     const y=signal[start+i]*(1-Math.cos(4*Math.PI*i/sr))+k*a-b;
     b=a;a=y
    }
    const power=a*a+b*b-k*a*b;
    if(power>peak){peak=power;freq=hz}
   }
   return freq
  })
 },{code,wav,alternate});
 console.log(alternate?'B bank frequencies (Hz)':'A firing frequencies (Hz)',bins);
 const expected=[401,495,544,572,590,600,593,584,584,584,584];
 bins.forEach((hz,i)=>assert(Math.abs(hz-expected[i]/(alternate?2:1))<=5,'pitch mismatch at second '+i));
 }
 // Render both timbres at identical RPM, then switch without resetting.
 // Compare low crank orders (2/3) with the exhaust orders (6/12).
 for(const enabled of [true,false]){
 const bands=await page.evaluate(async({code,wav,enabled})=>{
  const sr=44100,ac=new OfflineAudioContext(1,sr*6,sr);
  const master=ac.createGain();master.connect(ac.destination);
  let v=91;
  const run=true,d=500,vol={value:100};
  const enginePack=Promise.resolve(enabled?Uint8Array.from(atob(wav),c=>c.charCodeAt(0)).buffer:null);
  const {motor,engine}=eval(code+';({motor:buildMotor(ac,master),engine})');
  await motor.ready;
  engine.update(.4,8,v,1);engine.update(.4,8,v,1);
  motor.update(engine,0,0,0,0,true,false);
  const tasks=[2,4].map(t=>ac.suspend(t).then(()=>{
   motor.update(engine,0,0,0,0,true,t===2);return ac.resume()
  }));
  const out=(await ac.startRendering()).getChannelData(0);await Promise.all(tasks);
  const base=engine.rpm/120;
  function power(t,order){
   const pos=Math.round(t*sr),len=sr;
   let max=0;
   for(let df=-3;df<=3;df++){
    const k=2*Math.cos(2*Math.PI*(base*order+df)/sr);
    let a=0,b=0;
    for(let i=0;i<len;i++){
     const w=.5-.5*Math.cos(2*Math.PI*i/len);
     const y=out[pos+i]*w+k*a-b;b=a;a=y
    }
    max=Math.max(max,a*a+b*b-k*a*b)
   }
   return max
  }
  return [0,2,4].map(t=>{
   const segment=out.subarray(Math.round((t+.7)*sr),Math.round((t+1.7)*sr));
   const rms=Math.sqrt(segment.reduce((s,x)=>s+x*x,0)/segment.length);
   const peak=segment.reduce((m,x)=>Math.max(m,Math.abs(x)),0);
   const p=[2,3,6,12].map(n=>power(t+.7,n));
   return {rms,peak,p,ratio:(p[0]+p[1])/(p[2]+p[3])}
  })
 },{code,wav,enabled});
 console.log('A/B/A low-order energy ratios',enabled,bands.map(v=>v.ratio));
 for(const v of bands)assert(v.rms>.055&&v.rms<.35&&v.peak<1&&v.p.every(Number.isFinite));
 assert(bands[1].ratio>1.5&&bands[1].ratio>Math.max(bands[0].ratio,bands[2].ratio)*4);
 assert(bands[1].p[2]>1,'V6 firing component must remain audible');
 assert(bands[0].ratio<.8&&bands[2].ratio<.8);
 }
 // The test page can remove road, transmission and wind noise while
 // leaving the engine path live. Stress the kerb channel to hear the cut.
 const [withRoad,solo,restored]=await page.evaluate(async code=>{
  const ac=new OfflineAudioContext(1,48000*3,48000),master=ac.createGain();
  master.connect(ac.destination);
  const run=true,d=300,v=70,vol={value:100},enginePack=null;
  const {motor,engine}=eval(code+';({motor:buildMotor(ac,master),engine})');
  engine.update(.2,6,v,0);engine.update(.2,6,v,0);
  motor.update(engine,0,6.5);
  const events=[1,2].map(t=>ac.suspend(t).then(()=>{
   motor.update(engine,0,6.5,0,0,t===1);return ac.resume()
  }));
  const out=(await ac.startRendering()).getChannelData(0);await Promise.all(events);
  return [0,1,2].map(i=>Math.sqrt(out.subarray(i*48000+24000,(i+1)*48000)
   .reduce((sum,x)=>sum+x*x,0)/24000))
 },code);
 assert(solo>.025&&solo<Math.min(withRoad,restored)*.8);
 console.log('PASS engine-only monitoring and return to full mix');
 for(const enabled of [true,false]){
 const results=await page.evaluate(async({code,wav,enabled})=>{
  const ac=new OfflineAudioContext(1,48000*11,48000);
  const bytes=Uint8Array.from(atob(wav),c=>c.charCodeAt(0)).buffer;
  const buffer=await ac.decodeAudioData(bytes.slice(0));
  const tail=buffer.getChannelData(0).subarray(Math.round(3.4*ac.sampleRate));
  if(tail.length!==134400||Math.abs(tail[0]-tail.at(-1))>.15||
     tail.reduce((s,x)=>s+x*x,0)/tail.length<.008)throw Error('Missing or broken Silverstone loop');
  const enginePack=Promise.resolve(enabled?bytes:null);
  const master=ac.createGain();master.gain.value=0;master.connect(ac.destination);
  const run=true,d=0,vol={value:100};let v=0;
  const {motor,engineRPM,engine}=eval(code+';({motor:buildMotor(ac,master),engineRPM,engine})');
  await motor.ready;
  function update(dt,gear,gas,offset=0,view=0){
   engine.update(dt,gear,v,gas);
   motor.update(engine,0,offset,0,view)
  }
  const speeds=[20,30,40,50,60,70,80,91];
  const rpm=speeds.map((v,i)=>Math.round(engineRPM(i+1,v)));
  update(.01,1,0);
  const sequence=[[2.1,21,1,1],[2.8,21,2,1],[2.9,21,2,1],[3.5,21,1,0],[3.7,21,1,0],[4,21,1,0],[4.6,21,1,0],[5.2,21,1,0],[5.8,21,1,0],[6.4,21,1,0],[7,80,7,1],[7.15,80,7,1],[7.9,80,8,1],[8.05,80,8,1],[9,91,8,1],[9.6,91,8,1],[10.2,91,8,0],[10.6,91,8,0]];
  const tasks=sequence.map(([at,speed,gear,gas])=>ac.suspend(at).then(()=>{
   v=speed;if(at===4||at===6.4||at===10.6)motor.quiet();else update(.2,gear,gas,at===5.2?6.4:0,at===5.8?1:0);
   return ac.resume()
  }));
  const out=(await ac.startRendering()).getChannelData(0);await Promise.all(tasks);
  function rms(t,count=4800){
   let sum=0;
   const start=Math.round(t*48000);
   for(let i=start;i<start+count;i++)sum+=out[i]*out[i];
   return Math.sqrt(sum/count)
  }
  // Average the settled portions of the coast and kerb windows. Comparing
  // isolated 100 ms peaks confuses a changing sample envelope with tyre noise.
  const coast=rms(4.75,21600),kerb=rms(5.35,21600);
  // Locate the strongest firing tone in a half-second Hann window.
  function tone(t){
   let peak=0,hz=0;
   for(let f=480;f<=640;f+=2){
    const k=2*Math.cos(2*Math.PI*f/48000);
    let a=0,b=0;
    for(let i=0;i<24000;i++){
     const y=out[Math.round(t*48000)+i]*(1-Math.cos(2*Math.PI*i/24000))+k*a-b;
     b=a;a=y
    }
    const power=a*a+b*b-k*a*b;
    if(power>peak){peak=power;hz=f}
   }
   return hz
  }
  return [buffer.duration,rms(.9),rms(2.6),rms(2.8),rms(3.2),rms(4.5),out.reduce((a,b)=>Math.max(a,Math.abs(b)),0),coast,kerb,rms(6.2),rms(6.8),tone(7.3),tone(8.25),tone(9.45),rms(9.8),rms(10.45),rms(10.85),rpm]
 },{code,wav,enabled});
 console.log(enabled?'sample mix':'fallback',results);
 const [duration,start,gas,cut,recovered,paused,peak,coast,kerb,cockpit,muted,seventh,eighth,fast,full,lift,stop,rpm]=results;
 assert.deepEqual(rpm,[8028,9900,10882,11432,11804,11993,11854,11686]);
 assert(Math.abs(seventh-593)<=5 && Math.abs(eighth-518)<=5 && Math.abs(fast-584)<=5);
 assert(full>.065 && full<.32 && lift<full && stop<.0001);
 assert(Math.abs(duration-6.2)<.001&&start>0&&gas>.04&&cut<gas*.75&&recovered>cut&&paused<.0001&&peak<1);
 assert(kerb>coast*1.1 && cockpit>0 && muted<.0001);
 if(enabled)assert(start>.06 && coast>.045)
 }
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
