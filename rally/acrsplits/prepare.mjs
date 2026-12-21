/* Build the partner files from the same release pins the launcher enforces.
   Node 24. Reads a public Contour checkout at the reviewed commit. */
import {readFileSync, writeFileSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import assert from 'node:assert/strict';
import {resolve} from 'node:path';
import {createHash} from 'node:crypto';

const file=name=>new URL(name,import.meta.url);
const read=name=>JSON.parse(readFileSync(file('../'+name+'.json')));
const event=read('christmas'), pins=read('stage-files'), downloads=read('downloads');
const contour='47c456b081139315caed98c3c72d8994a056d434';
const base='https://github.com/generaljudas/contour-track-painter';
const regions={
  'el-habal':['MX','México','Sinaloa tribute / Hafren survey, Wales'],
  'panuco-forward':['MX','México','Sinaloa tribute / North Wales survey'],
  'castle-creek':['US','Estados Unidos','Yavapai County, Arizona']
};
const catalog=[], stages=[];
const road={url:base+'/releases/download/stages-2026.12.19/Contour-Road-Data.zip',
  sha256:'709c6efa62c425597674223fd0a2bc24c51b65c2433a693029a5ef4750f7b8de'};
const hash=value=>createHash('sha256').update(JSON.stringify(value)).digest('hex');
if(!process.argv[2]) throw Error('Pass the public Contour source directory');
for (const [i,s] of event.stages.entries()) {
  assert.ok(regions[s.slug] && /^ContourLidar[a-f0-9]{12}$/.test(s.world),'Review route and region for '+s.slug);
  const [country_code,country,setting]=regions[s.slug];
  const id=s.world+'FullForward';
  const slug='contour_'+s.slug.replaceAll('-','_');
  assert.ok(!catalog.some(c=>c.id===id||c.slug===slug));
  catalog.push({id,slug,name:s.name,country,country_code,variant:'Full',source:'Contour',
    source_url:'https://generaljudas.github.io/contour-track-painter/#'+s.slug});
  const path='driver/checksums/'+s.slug+'.json';
  const release=JSON.parse(execFileSync('git',['-C',resolve(process.argv[2]),'show',contour+':'+path],{encoding:'utf8'}));
  const files=Object.fromEntries(Object.entries(release.files).map(([f,v])=>[
    v.role==='paint'?f.replace(/_\d+_P\./,'_'+(81+s.edition)+'_P.'):f,v.sha256]));
  assert.deepEqual(files,pins[s.slug]);
  assert.equal(Object.keys(files).length,6);
  assert.ok(Object.keys(files).every(f=>f.includes(s.world.slice(12))));
  const gates=release.timing_gates_m;
  assert.equal(gates.length,4);
  assert.ok(gates.every((g,n)=>Number.isFinite(g)&&g>=0&&(!n||g>gates[n-1])));
  assert.ok(Math.abs(gates[3]-gates[0]-s.km*1000)<0.001);
  const installer=downloads[s.installer];
  assert.ok(installer.url.startsWith(base+'/releases/download/stages-2026.12.19/'));
  assert.match(installer.sha,/^[a-f0-9]{64}$/);
  stages.push({ss:i+1,id,name:s.name,world:s.world,edition:s.edition,setting,
    direction:'Forward',timed_distance_m:gates[3]-gates[0],gates_from_road_origin_m:gates,
    reference_file:s.slug+'/road.json',checksums_url:base+'/blob/'+contour+'/'+path,
    conditions:{time_of_day:s.time,start_clock:s.clock,weather:s.weather,wetness_percent:s.wetness,
      snow_percent:s.snow,dynamic:false,random:false},
    installer:{url:installer.url,sha256:installer.sha},installed_files_sha256:files});
}
const proposed={schema:'contour-christmas-rally/1',status:'proposal',name:'Christmas Rally',
  client_reference:'Faviogames/ACR-Splits@481227ea27adce55993bd2b5671e9303705f44b0',
  steam_build:event.build,game_mode:'DefaultFreePractice',quick_drive_mode:'hotlap',
  window_utc:{opens_inclusive:event.opens,closes_exclusive:event.closes},
  policy:{one_car:true,stage_order:'sequential',scored_attempts_per_stage:1,rank_requires_all_stages:true,
    total_ms:'sum of each accepted official stage time, penalties already included',ties:'shared competition rank',
    receipt_required_before_close:true,existing_personal_bests:false,pilot_confirms_upload:true},
  divisions:event.divisions,cars:event.cars.map(c=>({...c,hp_per_tonne:+(1000*c.hp/c.kg).toFixed(1)})),
  road_data:road,stages};
for(const [name,value] of Object.entries({'catalog-additions':catalog,event:{...proposed,revision:hash(proposed)}})){
  const output=JSON.stringify(value,null,2)+'\n';
  if(process.argv.includes('--check')) assert.equal(readFileSync(file(name+'.json'),'utf8').replaceAll('\r\n','\n'),output);
  else writeFileSync(file(name+'.json'),output);
}
console.log('Checked '+stages.length+' stages and '+stages.length*6+' installed files. Revision '+hash(proposed));
