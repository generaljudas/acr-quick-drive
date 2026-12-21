import { expected, standings, transition } from './rules.mjs';

function reply(body, status = 200) {
  return Response.json(body, {status, headers:{'Cache-Control':'no-store'}});
}

async function fingerprint(value) {
  const hash = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(value));
  return Array.from(new Uint8Array(hash), b => b.toString(16).padStart(2,'0')).join('');
}

function command(event, entry, data, driver, now) {
  const {type, ss, token, timeMs, penaltyMs, sectors} = data;
  if (type === 'join') {
    if (entry && entry.car === data.car && entry.division === data.division) return entry;
    return transition(event, entry, {type, name:'#' + driver.slice(0,9).toUpperCase(),
      checked:data.checked, division:data.division, car:data.car}, now);
  }
  if (!entry) throw Error('Join first');
  if (type === 'retire') return transition(event, entry, {type,token}, now);
  if (!Number.isInteger(ss) || ss < 1 || ss > event.stages.length) throw Error('Invalid stage');
  const stage = event.stages[ss-1];
  const proof = expected(event, {...entry, results:entry.results.slice(0,ss-1)});
  const park = ['Service park confirmed', proof.stage, entry.car, proof.mode, stage.world,
    stage.time, stage.clock, stage.weather, 'wetness='+stage.wetness+'%', 'snow='+stage.snow+'%'].join(' ');
  if (data.park !== park || data.edition !== stage.edition || data.build !== event.build)
    throw Error('Service park or release mismatch');
  if (type === 'start' && ss === entry.results.length + 1) {
    if (entry.active) return entry;
    return transition(event, entry, {type, proof, token:crypto.randomUUID()}, now);
  }
  if (type !== 'finish' || (entry.results[ss-1]?.token ?? (ss === entry.results.length+1 && entry.active?.token)) !== token ||
      typeof token !== 'string') throw Error('Wrong attempt or stage');
  if (data.stage !== proof.stage || data.car !== entry.car || data.weather !== stage.weather ||
      !Array.isArray(sectors) || sectors.length !== 3 || !sectors.every(t => Number.isSafeInteger(t) && t > 0 && t < 86400000) ||
      sectors.reduce((a,b)=>a+b,0) !== timeMs || timeMs + penaltyMs !== data.totalMs ||
      timeMs < stage.km * 3600000 / 300) throw Error('Invalid result');
  const prior = entry.results[ss-1];
  if (prior && prior.sectors.join() !== sectors.join()) throw Error('Conflicting splits');
  const next = transition(event, entry, {type,token,proof,timeMs,penaltyMs}, now);
  if (!prior) next.results[ss-1].sectors = sectors;
  return next;
}

export async function api(request, db, event, now = Date.now()) {
  const url = new URL(request.url);
  if (request.method === 'GET' && url.pathname === '/api/board') {
    const {results} = await db.prepare('SELECT entry FROM drivers WHERE rally=?').bind(event.id).all();
    const entries = results.map(r => JSON.parse(r.entry));
    const params = url.searchParams;
    const ss = params.has('ss') ? Number(params.get('ss')) : undefined;
    if (ss !== undefined && (!Number.isInteger(ss) || !event.stages[ss-1])) return reply({error:'Invalid stage'},400);
    return reply({now, count:entries.length, rows:standings(event,entries,now,
      {ss,division:params.get('division'),carClass:params.get('class')})});
  }
  if (url.pathname !== '/api/entry' || request.method !== 'POST') return reply({error:'Not found'},404);
  const key = request.headers.get('X-Rally-Key');
  if (!key || !/^[0-9a-f]{64}$/.test(key)) return reply({error:'Missing driver key'},401);
  if (!(Number(request.headers.get('content-length')) > 0 && Number(request.headers.get('content-length')) <= 4096))
    return reply({error:'Invalid request size'},413);
  const data = await request.json().catch(()=>null);
  if (data?.event !== event.id) return reply({error:'Download the latest rally client'},409);
  const driver = await fingerprint(key);
  const row = await db.prepare('SELECT revision,entry FROM drivers WHERE rally=? AND driver=?').bind(event.id,driver).first();
  const entry = row ? JSON.parse(row.entry) : null;
  const closed = now < Date.parse(event.opens) || now >= Date.parse(event.closes);
  if (data.type === 'status') return reply({entry,closed});
  let next;
  try { next = command(event,entry,data,driver,now); }
  catch (e) { return reply({error:e.message},409); }
  if (next !== entry) {
    const result = row ?
      await db.prepare('UPDATE drivers SET entry=?, revision=revision+1 WHERE rally=? AND driver=? AND revision=?')
        .bind(JSON.stringify(next), event.id, driver, row.revision).run() :
      await db.prepare('INSERT OR IGNORE INTO drivers SELECT ?,?,1,? WHERE (SELECT count(*) FROM drivers WHERE rally=?) < 500')
        .bind(event.id, driver, JSON.stringify(next), event.id).run();
    if (result.meta.changes !== 1) return reply({error:'Entry changed or rally full. Refresh and try again.'},409);
  }
  return reply({entry:next,closed});
}
