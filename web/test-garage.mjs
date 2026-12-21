import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {createHash} from 'node:crypto';
import {createPicker,readCar} from './garage.js';

const bytes=await readCar('w11',undefined,false,async path =>
  new Response(await readFile(new URL(path,import.meta.url))));
assert.equal(createHash('sha256').update(new Uint8Array(bytes)).digest('hex'),
  '6cb9351d04211faa63b660d42b2e0a7ea63aa799c8af5c42ec7999af438ff4d5');
const data=Buffer.from(bytes);
assert.equal(data.toString('ascii',0,4),'glTF');
assert.equal(data.readUInt32LE(8),data.length);
const json=JSON.parse(data.toString('utf8',20,20+data.readUInt32LE(12)));
assert.equal(json.meshes.length,43);
assert.equal(json.images.length,48);
assert.ok(json.images.every(i=>i.bufferView!==undefined));
await readCar('w11',undefined,true,async url=>{
  assert.equal(url,'./cars/w11.glb');
  return new Response(data);
});
await assert.rejects(readCar('w11',undefined,false,async()=>new Response('short')),/Incomplete/);
console.log('PASS W11 integrity, embedded images, production URL, short chunk rejection');

let shown,resolveSlow,disposed=false,signal,last;
const choose=createPicker(async (id,token)=>{
  if(id==='concept'){
    signal=token;
    return new Promise(resolve=>{resolveSlow=resolve});
  }
  if(id==='broken')throw Error('offline');
  return {id};
},model=>shown=model?.id??'lite',(...state)=>last=state);
const slow=choose('concept');
await choose('w11');
assert.ok(signal.aborted);
resolveSlow({id:'concept',dispose(){disposed=true}});
await slow;
assert.ok(disposed);
assert.equal(shown,'w11');
await choose('broken');
assert.deepEqual(last.slice(0,3),['w11','broken','error']);
assert.equal(shown,'w11');
await choose('lite');
assert.equal(shown,'lite');
console.log('PASS stale model disposal, failed switch rollback, return to lightweight car');

let active=0,peak=0;
const parallel=await readCar('w11',undefined,false,async path=>{
  const index=Number(path.slice(-2));
  peak=Math.max(peak,++active);
  await new Promise(resolve=>setTimeout(resolve,index===0?25:1));
  active--;
  return new Response(data.subarray(index*1000000,(index+1)*1000000));
});
assert.equal(peak,3);
assert.deepEqual(Buffer.from(parallel),data);
console.log('PASS three concurrent downloads, byte order preserved');

const totals=[];
const result=await readCar('w11',undefined,false,async url=>
  new Response(data.subarray(Number(url.slice(-2))*1e6,(Number(url.slice(-2))+1)*1e6)),
  (done,total)=>totals.push(done/total));
assert.equal(totals.length,17);
assert.equal(totals.at(-1),1);
assert.ok(totals.every((x,i)=>!i || x>totals[i-1]));
assert.deepEqual(Buffer.from(result),data);

let requests=0, cancelled=0;
function stall(url,{signal}){
  requests++;
  return new Promise((_,reject)=>signal.addEventListener('abort',()=>{
    cancelled++;
    reject(signal.reason);
  },{once:true}));
}
await assert.rejects(readCar('w11',undefined,false,(url,options)=>{
  if(url.endsWith('00')){requests++;return Promise.reject(Error('offline'))}
  return stall(url,options);
}),/offline/);
assert.equal(requests,3);
assert.equal(cancelled,2);
await assert.rejects(readCar('w11',undefined,false,stall,undefined,20),{name:'TimeoutError'});
assert.equal(cancelled,5);
const abort=new AbortController();
const waiting=readCar('w11',abort.signal,false,stall);
abort.abort();
await assert.rejects(waiting,{name:'AbortError'});
assert.equal(cancelled,8);
console.log('PASS monotone progress, fail-fast cancellation, stalled request timeout and user cancellation');
