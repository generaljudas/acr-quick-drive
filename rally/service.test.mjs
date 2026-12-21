import test from 'node:test';
import assert from 'node:assert/strict';
import { DatabaseSync } from 'node:sqlite';
import { readFileSync } from 'node:fs';
import { api } from './service.mjs';
const read = path => readFileSync(new URL(path,import.meta.url),'utf8');
const event = JSON.parse(read('christmas.json'));
const start = Date.parse(event.opens), end = Date.parse(event.closes);
const join = {type:'join',car:'SubaruImprezaS3',division:'Open',checked:true};
function store() {
  const db = new DatabaseSync(':memory:');
  db.exec(read('drizzle/0000_shakedown.sql'));
  return {prepare(sql) {
    const stmt = db.prepare(sql);
    return {bind(...values) {
      return {first:()=>stmt.get(...values),all:()=>({results:stmt.all(...values)}),run:()=>({meta:stmt.run(...values)})};
    }};
  }};
}
const url = 'https://test.invalid/api/';
function submit(db, data, now=start, key='a'.repeat(64)) {
  const body=JSON.stringify({event:event.id,...data});
  return api(new Request(url+'entry',{method:'POST',headers:{'X-Rally-Key':key,'Content-Length':String(body.length)},body}),db,event,now);
}
async function board(db,query='',now=start) {
  return (await api(new Request(url+'board'+query),db,event,now)).json();
}
function park(i) {
  const s=event.stages[i];
  return {type:'start',ss:i+1,build:event.build,edition:s.edition,
    park:['Service park confirmed',s.world+'FullForward',join.car,'hotlap',s.world,s.time,s.clock,s.weather,
      'wetness='+s.wetness+'%','snow='+s.snow+'%'].join(' ')};
}
function result(i,token) {
  const s=event.stages[i];
  return {...park(i),type:'finish',token,stage:s.world+'FullForward',car:join.car,weather:s.weather,
    sectors:[82000,81000,83000],timeMs:246000,penaltyMs:5000,totalMs:251000};
}

test('complete Christmas Rally with retries, exact scoring, stage boards and no public keys',async()=>{
  const db=store();
  assert.equal((await board(db)).count,0);
  const first=await (await submit(db,join)).json();
  assert.deepEqual(await (await submit(db,join)).json(),first);
  let now=start;
  for (const [i] of event.stages.entries()) {
    const {entry}=await (await submit(db,park(i),now)).json();
    const token=entry.active.token;
    assert.equal((await (await submit(db,park(i),now)).json()).entry.active.token,token);
    const finish=result(i,token);
    assert.equal((await submit(db,finish,now)).status,409);
    now+=246001;
    for(const patch of [{sectors:[246000]}, {penaltyMs:0}, {weather:'storm'}, {stage:'other'}, {car:'other'}, {token:'fake'}])
      assert.equal((await submit(db,{...finish,...patch},now)).status,409);
    const receipt=await (await submit(db,finish,now)).json();
    assert.equal(receipt.entry.results.length,i+1);
    assert.deepEqual((await (await submit(db,finish,end)).json()).entry,receipt.entry);
    assert.equal((await submit(db,{...finish,sectors:[81000,82000,83000]},now)).status,409);
    const stage=await board(db,'?ss='+(i+1));
    assert.equal(stage.rows[0].totalMs,251000);
    assert.equal(stage.rows[0].rank,1);
    assert.equal(JSON.stringify(stage).includes(token),false);
    assert.equal((await board(db,'',now)).rows[0].rank,i===event.stages.length-1?1:null);
  }
  assert.equal((await board(db,'?division=Advanced')).rows.length,0);
  assert.equal((await board(db,'?class=Classic+RWD')).rows.length,0);
  assert.equal((await board(db,'',end)).rows[0].totalMs,251000*event.stages.length);
});
test('reject unverified entry, wrong build, conditions, stage order and late starts',async()=>{
  const db=store();
  assert.equal((await submit(db,join,start,'')).status,401);
  for (const patch of [{event:'other'}, {checked:false}, {division:'Bad'}]) assert.equal((await submit(db,{...join,...patch})).status,409);
  await submit(db,join);
  for (const patch of [{edition:6},{ss:2},{build:'other'},{park:park(0).park.replace('snow=0','snow=2')}])
    assert.equal((await submit(db,{...park(0),...patch})).status,409);
  assert.equal((await submit(db,park(0),end)).status,409);
  assert.equal((await board(db,'',end)).rows[0].status,'DNS');
  const concurrent=await Promise.all([submit(db,park(0)),submit(db,park(0))]);
  const accepted=concurrent.filter(r=>r.ok);
  assert.ok(accepted.length && concurrent.every(r=>r.ok || r.status===409));
  const tokens=await Promise.all(accepted.map(async r=>(await r.json()).entry.active.token));
  assert.equal(new Set(tokens).size,1);
  assert.equal((await board(db,'',end)).rows[0].status,'DNF');
});
