// End-to-end Windows rehearsal. Only the temporary assembly gets these endpoints,
// paths, fake installer pins and fake Quick Drive. No game, Steam or public writes.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { DatabaseSync } from 'node:sqlite';
import { createServer } from 'node:http';
import { once } from 'node:events';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { mkdtempSync, readFileSync, rmSync, writeFileSync, mkdirSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { api } from './service.mjs';

const source=fileURLToPath(new URL('.',import.meta.url));
const read=name=>readFileSync(join(source,name),'utf8');
const event=JSON.parse(read('christmas.json'));
const sha=bytes=>createHash('sha256').update(bytes).digest('hex');
const run=promisify(execFile);
function i32(n){const b=Buffer.alloc(4);b.writeInt32LE(n);return b;}
function name(s){return Buffer.concat([i32(s.length+1),Buffer.from(s+'\0')]);}

function save(index) {
  const stage=event.stages[index];
  const weather={clear:'CLEAR',lightrain:'LIGHT_RAIN',heavyclouds:'HEAVY_CLOUDS'};
  const date=Buffer.alloc(8);date.writeBigInt64LE(638700000000000000n+BigInt(index));
  return Buffer.concat([Buffer.from('GVAS'),i32(3),Buffer.alloc(60),i32(1),
    name(stage?stage.world+'FullForward':'StockForward'),i32(1),name('SubaruImprezaS3'),name('A8_Evo3'),
    name('EWeatherType::WT_'+(stage?weather[stage.weather]:'CLEAR')),
    ...[251000,5000,4,0,82000,81000,83000].map(i32),date]);
}

test('First-time driver joins without a save, recovers a dropped receipt and finishes all stages', {
  skip:process.platform!=='win32',timeout:90000
},async()=>{
  const folder=mkdtempSync(join(tmpdir(),'ContourChristmasRally-'));
  const path=name=>join(folder,name);
  const db=new DatabaseSync(':memory:');
  db.exec(read('drizzle/0000_shakedown.sql'));
  const binding={prepare(sql){const s=db.prepare(sql);return {bind(...args){
    return {first:()=>s.get(...args),run:()=>({meta:s.run(...args)}),all:()=>({results:s.all(...args)})};
  }}}};
  let now=Date.parse(event.opens), dropped=false;
  const installers=new Set(event.stages.map(s=>s.installer));
  const server=createServer(async(req,res)=>{
    if(installers.has(req.url.slice(1))) return res.end(readFileSync(path('fixture.exe')));
    const chunks=[];
    for await(const chunk of req) chunks.push(chunk);
    const body=Buffer.concat(chunks);
    const input=new Request(base+req.url,{method:req.method,headers:req.headers,body});
    if(JSON.parse(body).type==='finish') now+=250000;
    const result=await api(input,binding,event,now);
    if(!dropped && result.ok && JSON.parse(body).type==='finish'){
      dropped=true;
      res.writeHead(503).end();
    }else{
      res.writeHead(result.status,{'Content-Type':'application/json'});
      res.end(await result.text());
    }
  });
  server.listen(0,'127.0.0.1');
  await once(server,'listening');
  const base='http://127.0.0.1:'+server.address().port;
  const env={...process.env,RALLY_FIXTURE:folder};
  const shell=cmd=>run('powershell.exe',['-NoProfile','-NonInteractive','-Command',"$ErrorActionPreference='Stop';"+cmd],
    {cwd:folder,env,windowsHide:true,timeout:50000}).catch(e=>{throw Error(e.stdout+'\n'+e.stderr+'\n'+e.message);});
  try {
    mkdirSync(path('launcher/ACR-Quick-Drive'),{recursive:true});
    // No existing profile or timed run. The first race creates the first row.
    const pins=JSON.parse(read('stage-files.json'));
    for(const [i,s] of event.stages.entries()) {
      const files=Object.keys(pins[s.slug]);
      for(const f of files) pins[s.slug][f]=sha(f);
      writeFileSync(path(s.installer+'.txt'),files.join('\n'));
      writeFileSync(path(s.world),save(i));
      const stage=s.world+'FullForward',car='SubaruImprezaS3';
      const selection={stage,car,mode:'hotlap',world:s.world,build:event.build,start_clock:s.clock,
        weather:s.weather,wetness_percent:s.wetness,snow_percent:s.snow};
      writeFileSync(path(stage+'.json'),JSON.stringify({adapter_ready:true,selection}));
      writeFileSync(path(stage+'.park'),JSON.stringify({id:s.slug,state:'park',detail:
        ['Service park confirmed',stage,car,'hotlap',s.world,s.time,s.clock,s.weather,'wetness='+s.wetness+'%','snow=0%'].join(' ')}));
    }
    writeFileSync(path('stage-files.json'),JSON.stringify(pins));
    writeFileSync(path('Game.ps1'),"function Assert-QuickDriveGameClosed {} \nfunction Find-QuickDriveGame { [pscustomobject]@{Build='26756580';Paks=$env:RALLY_FIXTURE} }");
    writeFileSync(path('Fixture.cs'),String.raw`
using System;
using System.IO;
class Fixture {
  static void Main(string[] args) {
    string name=Path.GetFileName(System.Reflection.Assembly.GetExecutingAssembly().Location);
    Directory.SetCurrentDirectory(Environment.GetEnvironmentVariable("RALLY_FIXTURE"));
    if (name!="Quick Drive.exe") {
      Directory.CreateDirectory("~mods");
      foreach(string f in File.ReadAllLines(name+".txt")) File.WriteAllText(Path.Combine("~mods",f),f);
    } else if(args[1]=="Catalog") Console.WriteLine("{\"adapter_ready\":true}");
    else if(args[1]=="Preview") Console.WriteLine(File.ReadAllText(args[3]+".json"));
    else {
      if(args[1]=="Start"){
        File.Copy(args[3]+".park","status",true);
        File.WriteAllText("pending",args[3].Replace("FullForward",""));
      } else if(args[1]=="Status" && File.Exists("pending")) {
        File.Copy(File.ReadAllText("pending"),"save",true);
        File.Delete("pending");
      }
      Console.WriteLine(File.ReadAllText("status"));
    }
  }
}`);
    const compiler=String.raw`$c="$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe";`;
    await shell(compiler+'& $c /nologo /out:fixture.exe Fixture.cs; if($LASTEXITCODE){throw "fixture build"}');
    const bytes=readFileSync(path('fixture.exe'));
    writeFileSync(path('launcher/ACR-Quick-Drive/Quick Drive.exe'),bytes);
    writeFileSync(path('downloads.json'),JSON.stringify(Object.fromEntries([...installers].map(n=>[n,{sha:sha(bytes),url:base+'/'+n}]))));
    const driver=read('Driver.cs').replace(/public const string Site = ".*?";/,'public const string Site = "'+base+'";')
      .replace(/readonly string Save = .*?;/,'readonly string Save = Path.Combine(Local,"save");');
    const setup=read('StageSetup.cs')
      .replace(/const string ExeHash = ".*?";/,'const string ExeHash = "'+sha(bytes)+'";')
      .replace(/readonly string Local = .*?;/,'readonly string Local = Environment.GetEnvironmentVariable("RALLY_FIXTURE");')
      .replace(/readonly string Root = .*?;/,'readonly string Root = Local;');
    assert.ok(!driver.includes('https:') && !setup.includes('SpecialFolder') && setup.includes('Root = Local;'));
    writeFileSync(path('StageSetup.cs'),setup);
    writeFileSync(path('Driver.cs'),driver);
    for(const file of ['christmas.json','LocalResults.cs']) writeFileSync(path(file),read(file));
    await shell(compiler+String.raw`
      & $c /nologo /target:library /out:test.dll /r:System.Security.dll /r:System.IO.Compression.FileSystem.dll /r:System.Web.Extensions.dll "/r:$([System.Management.Automation.PSObject].Assembly.Location)" /resource:Game.ps1,Game.ps1 /resource:christmas.json,christmas.json /resource:downloads.json,downloads.json /resource:stage-files.json,stage-files.json StageSetup.cs Driver.cs LocalResults.cs
      if($LASTEXITCODE){throw "client build"}
      [void][Reflection.Assembly]::LoadFrom((Resolve-Path test.dll))
      $client=[QuickDrive.Rally.RallyClient]::new([Action[string]]{param($msg) Write-Host $msg})
      if ($client.Status()['entry']){throw 'expected empty'}
      $r=$client.Join('SubaruImprezaS3','Open')
      try { $client.Drive($r['entry']);throw 'missed outage' } catch { if (!$client.Pending){throw} }
      $client=[QuickDrive.Rally.RallyClient]::new([Action[string]]{param($msg) Write-Host $msg})
      $r=$client.SendReceipt()
      for($i=1;$i -lt [QuickDrive.Rally.RallyClient]::Stages.Length;$i++){
        if([QuickDrive.Rally.RallyClient]::Done($r['entry']) -ne $i){throw "wrong stage"}
        $r=$client.Drive($r['entry'])
      }
      if ($client.Pending){throw "missing receipt"}
      foreach ($stage in [QuickDrive.Rally.RallyClient]::Stages) {
        $i=[array]::IndexOf([QuickDrive.Rally.RallyClient]::Stages,$stage)
        $park=$client.StartLocalStage($i,'SubaruImprezaS3')
        if (!$park.Contains($stage['world']+'FullForward') -or !$park.Contains($stage['clock'])) {throw 'Partner stage mismatch'}
      }
`);
    assert.equal(dropped,true);
    const board=await (await api(new Request(base+'/api/board'),binding,event,now)).json();
    assert.equal(board.count,1);
    assert.equal(board.rows[0].rank,1);
    assert.equal(board.rows[0].totalMs,251000*event.stages.length);
  }finally{
    server.close();
    db.close();
    rmSync(folder,{recursive:true,force:true,maxRetries:5,retryDelay:100});
  }
});
