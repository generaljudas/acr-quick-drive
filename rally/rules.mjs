// Local domain model. The caller supplies authenticated identities, trusted
// time and game evidence. The rehearsal supplies fixtures for all three.
function requireRule(ok, message) {
  if (!ok) throw new Error(message);
}

export function expected(event, entry) {
  const stage = event.stages[entry.results.length];
  return {
    event: event.id, build: event.build, edition: stage.edition ?? event.edition,
    ss: entry.results.length + 1, stage: stage.world + 'FullForward',
    world: stage.world, car: entry.car, mode: 'hotlap',
    clock: stage.clock, weather: stage.weather, wetness: stage.wetness, snow: stage.snow ?? 0,
    dynamic: false, random: false, standalone: true, uploads: false
  };
}

function checkProof(event, entry, proof) {
  for (const [key, value] of Object.entries(expected(event, entry))) {
    requireRule(proof?.[key] === value, 'Mismatch in ' + key);
  }
}

export function transition(event, entry, action, now) {
  // A retried delivery may arrive after the next stage, or after closing.
  if (entry && action.type === 'finish') {
    const prior = entry.results.find(r => r.token === action.token);
    if (prior) {
      requireRule(prior.timeMs === action.timeMs && prior.penaltyMs === action.penaltyMs,
        'Conflicting result');
      return entry;
    }
  }
  requireRule(Number.isSafeInteger(now) && now >= Date.parse(event.opens) &&
    now < Date.parse(event.closes), 'Rally closed');
  if (action.type === 'join') {
    requireRule(typeof action.name === 'string' && action.name.trim() && action.name.length <= 60, 'Invalid name');
    const car = event.cars.find(c => c.id === action.car);
    requireRule(!entry && car && event.divisions.includes(action.division), 'Invalid or duplicate entry');
    requireRule(action.checked === true, 'Check every stage before joining');
    return { name: action.name, division: action.division, car: car.id, class: car.class,
      joined: now, results: [], active: null, retired: false };
  }
  requireRule(entry && !entry.retired && entry.results.length < event.stages.length, 'No stage available');
  if (action.type === 'start') {
    requireRule(!entry.active && typeof action.token === 'string' && action.token.length > 0 &&
      !entry.results.some(r => r.token === action.token), 'Attempt already used');
    checkProof(event, entry, action.proof);
    return { ...entry, active: { token: action.token, started: now } };
  }
  requireRule(entry.active && entry.active.token === action.token, 'No matching start');
  if (action.type === 'retire') return { ...entry, active: null, retired: true };
  requireRule(action.type === 'finish', 'Unknown action');
  checkProof(event, entry, action.proof);
  const { timeMs, penaltyMs, token } = action;
  requireRule(Number.isSafeInteger(timeMs) && timeMs > 0 && Number.isSafeInteger(penaltyMs) &&
    penaltyMs >= 0 && timeMs + penaltyMs <= Date.parse(event.closes) - Date.parse(event.opens),
    'Invalid game time');
  requireRule(now >= entry.active.started + timeMs, 'Time exceeds elapsed attempt');
  const result = { token, started: entry.active.started, received: now, timeMs, penaltyMs };
  return { ...entry, active: null, results: [...entry.results, result] };
}

// Adapted from ACR Daily's rankBy in server/src/leagues.js (MIT).
// Copyright (c) 2026 Ngoc Khanh Nguyen. See ACR-Daily-LICENSE.txt.
function rankBy(list) {
  list.sort((a, b) => a.totalMs - b.totalMs || a.name.localeCompare(b.name));
  list.forEach((row, i) => {
    const previous = list[i - 1];
    row.rank = previous?.totalMs === row.totalMs ? previous.rank : i + 1;
    row.gapMs = row.totalMs - list[0].totalMs;
  });
  return list;
}

export function standings(event, entries, now, { division, carClass, ss } = {}) {
  const ranked = [], others = [];
  if (ss !== undefined) requireRule(Number.isInteger(ss) && ss >= 1 && ss <= event.stages.length, 'Invalid stage');
  for (const e of entries) {
    if ((division && e.division !== division) || (carClass && e.class !== carClass)) continue;
    const results = ss ? e.results.slice(ss - 1, ss) : e.results;
    const done = e.results.length;
    const complete = ss ? results.length === 1 : done === event.stages.length;
    const status = complete ? 'Finished' : e.retired ? 'DNF' :
      now >= Date.parse(event.closes) ? (done || e.active ? 'DNF' : 'DNS') :
      e.active ? 'On stage' : done ? 'In progress' : 'Entered';
    const penaltyMs = results.reduce((sum, r) => sum + r.penaltyMs, 0);
    const totalMs = results.reduce((sum, r) => sum + r.timeMs, penaltyMs);
    const row = { name: e.name, division: e.division, car: e.car, class: e.class,
      status, done, totalMs, penaltyMs, rank: null, gapMs: null };
    (complete ? ranked : others).push(row);
  }
  return rankBy(ranked).concat(others.sort((a, b) => b.done - a.done || a.totalMs - b.totalMs));
}
