// Run with Playwright and Chromium installed. No external requests.
const {chromium}=require('playwright'),fs=require('node:fs'),assert=require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROMIUM||'/usr/bin/chromium',args:['--no-sandbox']});
 try{
 const page=await browser.newPage();
 const html=fs.readFileSync(__dirname+'/index.html','utf8');
 const code=html.slice(html.indexOf('function buildMotor('),html.indexOf('function startEngineAudio('));
 const wav=fs.readFileSync(__dirname+'/spa-engine.wav').toString('base64');
 for(const enabled of [true,false]){
 const results=await page.evaluate(async({code,wav,enabled})=>{
  const ac=new OfflineAudioContext(1,48000*11,48000);
  const bytes=Uint8Array.from(atob(wav),c=>c.charCodeAt(0)).buffer;
  const buffer=await ac.decodeAudioData(bytes.slice(0));
  const enginePack=Promise.resolve(enabled?bytes:null);
  const master=ac.createGain();master.gain.value=0;master.connect(ac.destination);
  const run=true,d=0,vol={value:100},maxSpeed=[0,24,35,46,57,67,77,85,94];let v=0;
  const motor=eval(code.replace('return {update,quiet,ignite','return {engineRPM,update,quiet,ignite')+';buildMotor(ac,master)');
  const speeds=[20,30,40,50,60,70,80,91];
  const rpm=speeds.map((v,i)=>Math.round(motor.engineRPM(i+1,v)));
  await new Promise(resolve=>setTimeout(resolve,80));
  motor.update(.01,1,0,0);
  const sequence=[[2.1,21,1,1],[2.8,21,2,1],[2.9,21,2,1],[3.5,21,1,0],[3.7,21,1,0],[4,21,1,0],[4.6,21,1,0],[5.2,21,1,0],[5.8,21,1,0],[6.4,21,1,0],[7,80,7,1],[7.15,80,7,1],[7.9,80,8,1],[8.05,80,8,1],[9,91,8,1],[9.6,91,8,1],[10.2,91,8,0],[10.6,91,8,0]];
  const tasks=sequence.map(([at,speed,gear,gas])=>ac.suspend(at).then(()=>{
   v=speed;if(at===4||at===6.4||at===10.6)motor.quiet();else motor.update(.2,gear,gas,0,at===5.2?6.4:0,0,at===5.8?1:0);
   return ac.resume()
  }));
  const out=(await ac.startRendering()).getChannelData(0);await Promise.all(tasks);
  function rms(t){let sum=0;for(let i=Math.round(t*48000);i<Math.round(t*48000)+4800;i++)sum+=out[i]*out[i];return Math.sqrt(sum/4800)}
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
  return [buffer.duration,rms(.9),rms(2.6),rms(2.8),rms(3.2),rms(4.5),out.reduce((a,b)=>Math.max(a,Math.abs(b)),0),rms(5),rms(5.6),rms(6.2),rms(6.8),tone(7.3),tone(8.25),tone(9.45),rms(9.8),rms(10.45),rms(10.85),rpm]
 },{code,wav,enabled});
 console.log(enabled?'sample mix':'fallback',results);
 const [duration,start,gas,cut,recovered,paused,peak,coast,kerb,cockpit,muted,seventh,eighth,fast,full,lift,stop,rpm]=results;
 assert.deepEqual(rpm,[8028,9900,10882,11432,11804,11993,11854,11686]);
 assert(Math.abs(seventh-593)<=5 && Math.abs(eighth-518)<=5 && Math.abs(fast-584)<=5);
 assert(full>.065 && full<.32 && lift<full && stop<.0001);
 assert(Math.abs(duration-3.9)<.001&&start>0&&gas>.04&&cut<gas*.75&&recovered>cut&&paused<.0001&&peak<1);
 assert(kerb>coast*1.1 && cockpit>0 && muted<.0001);
 if(enabled)assert(start>.06 && coast>.045)
 }
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
