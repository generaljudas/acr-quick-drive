import { readFileSync, mkdirSync, copyFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { resolve } from 'node:path';

const root=fileURLToPath(new URL('../',import.meta.url));
const read=f=>readFileSync(resolve(root,f),'utf8');
const event=JSON.parse(read('rally/christmas.json'));
const zip=readFileSync(resolve(root,'dist/Christmas-Rally.zip'));
const sha=createHash('sha256').update(zip).digest('hex');
const routes=event.stages.map((s,i)=>{
  const weather={clear:'Clear',lightrain:'Light rain',heavyclouds:'Heavy clouds'}[s.weather]??s.weather;
  const map=read('rally/'+s.slug+'.svg');
  return '<article><div class="line kicker"><span>SS0'+(i+1)+'</span><span>'+s.km.toFixed(2)+' km</span></div>'+
    map+'<h3>'+s.name+'</h3><p>'+s.clock+' · '+weather+' · '+s.wetness+'% wet</p></article>';
}).join('');
const html=read('rally/public.html').replace('<!--km-->',event.stages.reduce((n,s)=>n+s.km,0).toFixed(2))
  .replace('<!--sha-->',sha).replace('<!--routes-->',()=>routes).replace('/*manifest*/',()=>JSON.stringify(event));
const credits=['LICENSE','rally/ACR-Daily-LICENSE.txt','rally/Contour-LICENSE.txt'].map(read).join('\n');
const config=resolve(root,'.openai/hosting.json');
const worker=[read('rally/rules.mjs'),read('rally/service.mjs').replace(/^import .*rules\.mjs';/m,''),
  'const data='+JSON.stringify({event,html,credits,zip:zip.toString('base64')})+';',read('rally/worker.mjs')].join('\n');
const {default:site}=await import('data:text/javascript;base64,'+Buffer.from(worker).toString('base64'));
const response=await site.fetch(new Request('https://test.invalid/Christmas-Rally.zip'),{});
if (response.status!==200 || !zip.equals(Buffer.from(await response.arrayBuffer()))) throw Error('Download mismatch');
const home=await site.fetch(new Request('https://test.invalid/'),{});
if (home.status!==200 || !(await home.text()).includes(sha)) throw Error('Missing page or checksum');
new Function(html.split('<script>')[1].split('</script>')[0]);
mkdirSync(resolve(root,'dist/server'),{recursive:true});
mkdirSync(resolve(root,'dist/.openai'),{recursive:true});
writeFileSync(resolve(root,'dist/server/index.js'),worker);
copyFileSync(config,resolve(root,'dist/.openai/hosting.json'));
console.log('Verified page and ZIP '+sha);
