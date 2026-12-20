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
  const ac=new OfflineAudioContext(1,48000*7,48000);
  const bytes=Uint8Array.from(atob(wav),c=>c.charCodeAt(0)).buffer;
  const buffer=await ac.decodeAudioData(bytes.slice(0));
  const enginePack=Promise.resolve(enabled?bytes:null);
  const master=ac.createGain();master.gain.value=0;master.connect(ac.destination);
  const run=true,d=0,vol={value:100},maxSpeed=[0,24,35];let v=0;
  const motor=eval(code+';buildMotor(ac,master)');
  await new Promise(resolve=>setTimeout(resolve,80));
  motor.update(.01,1,0,0);
  const sequence=[[2.1,21,1,1],[2.8,21,2,1],[2.9,21,2,1],[3.5,21,1,0],[3.7,21,1,0],[4,21,1,0],[4.6,21,1,0],[5.2,21,1,0],[5.8,21,1,0],[6.4,21,1,0]];
  const tasks=sequence.map(([at,speed,gear,gas])=>ac.suspend(at).then(()=>{
   v=speed;if(at===4||at===6.4)motor.quiet();else motor.update(.2,gear,gas,0,at===5.2?6.4:0,0,at===5.8?1:0);
   return ac.resume()
  }));
  const out=(await ac.startRendering()).getChannelData(0);await Promise.all(tasks);
  function rms(t){let sum=0;for(let i=Math.round(t*48000);i<Math.round(t*48000)+4800;i++)sum+=out[i]*out[i];return Math.sqrt(sum/4800)}
  return [buffer.duration,rms(.9),rms(2.6),rms(2.8),rms(3.2),rms(4.5),out.reduce((a,b)=>Math.max(a,Math.abs(b)),0),rms(5),rms(5.6),rms(6.2),rms(6.8)]
 },{code,wav,enabled});
 console.log(enabled?'sample mix':'fallback',results);
 const [duration,start,gas,cut,recovered,paused,peak,coast,kerb,cockpit,muted]=results;
 assert(Math.abs(duration-3.9)<.001&&start>0&&gas>.04&&cut<gas*.75&&recovered>cut&&paused<.0001&&peak<1);
 assert(kerb>coast*1.1 && cockpit>0 && muted<.0001);
 if(enabled)assert(start>.06 && coast>.045)
 }
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
