import { readFileSync, mkdirSync, copyFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { resolve } from 'node:path';
import { applyBrand } from './brand/pages.mjs';

const root=fileURLToPath(new URL('../',import.meta.url));
const read=f=>readFileSync(resolve(root,f),'utf8');
const event=JSON.parse(read('rally/christmas.json'));
const zip=readFileSync(resolve(root,'dist/Christmas-Rally.zip'));
const sha=createHash('sha256').update(zip).digest('hex');
const partner=readFileSync(resolve(root,'dist/Christmas-Rally-Partner.zip'));
const partnerSha=createHash('sha256').update(partner).digest('hex');
const routes=event.stages.map((s,i)=>{
  const weather={clear:'Clear',lightrain:'Light rain',heavyclouds:'Heavy clouds'}[s.weather]??s.weather;
  const map=read('rally/'+s.slug+'.svg').replace('<svg ', '<svg class="route" role="img" aria-label="Forward route outline" ');
  return '<article><figure><!--terrain-->'+map+
    '<span class="number">SS '+String(i+1).padStart(2,'0')+'</span><span class="direction">Forward</span></figure>'+
    '<div class="info"><h2>'+s.name+'</h2><p class="stats">'+s.km.toFixed(2)+' km <span>'+s.clock+'</span>'+weather+'</p>'+
    '<p class="desc">Starting wetness '+s.wetness+'% · Snow '+s.snow+'%</p></div></article>';
}).join('');
const html=applyBrand(read('rally/public.html').replace('<!--km-->',event.stages.reduce((n,s)=>n+s.km,0).toFixed(2))
  .replace('<!--size-->',Math.ceil(zip.length/1000)).replace('<!--sha-->',sha)
  .replace('<!--routes-->',()=>routes).replace('/*manifest*/',()=>JSON.stringify(event)));
const icon=readFileSync(resolve(root,'rally/brand/Contour.ico')).toString('base64');
const credits=['LICENSE','rally/ACR-Daily-LICENSE.txt','rally/Contour-LICENSE.txt'].map(read).join('\n');
const config=resolve(root,'.openai/hosting.json');
const worker=[read('rally/rules.mjs'),read('rally/service.mjs').replace(/^import .*rules\.mjs';/m,''),
  'const data='+JSON.stringify({event,html,credits,icon,sha,zip:zip.toString('base64'),
    partnerSha,partner:partner.toString('base64')})+';',read('rally/worker.mjs')].join('\n');
const {default:site}=await import('data:text/javascript;base64,'+Buffer.from(worker).toString('base64'));
const response=await site.fetch(new Request('https://test.invalid/Christmas-Rally.zip'),{});
if (response.status!==200 || !zip.equals(Buffer.from(await response.arrayBuffer()))) throw Error('Download mismatch');
const testUrl='https://test.invalid/Christmas-Rally-Partner.zip';
const pack=await site.fetch(new Request(testUrl),{});
const sums=await site.fetch(new Request(testUrl+'.sha256'),{});
if (!partner.equals(Buffer.from(await pack.arrayBuffer())) || !(await sums.text()).startsWith(partnerSha))
  throw Error('Partner download mismatch');
const home=await site.fetch(new Request('https://test.invalid/'),{});
if (home.status!==200 || !(await home.text()).includes(sha)) throw Error('Missing page or checksum');
new Function(html.split('<script>')[1].split('</script>')[0]);
mkdirSync(resolve(root,'dist/server'),{recursive:true});
mkdirSync(resolve(root,'dist/.openai'),{recursive:true});
writeFileSync(resolve(root,'dist/server/index.js'),worker);
copyFileSync(config,resolve(root,'dist/.openai/hosting.json'));
console.log('Verified page and ZIP '+sha);
