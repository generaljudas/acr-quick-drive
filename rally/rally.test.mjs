import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { expected, transition, standings } from './rules.mjs';
import { openTiming } from './timing.mjs';

const event = JSON.parse(readFileSync(new URL('christmas.json', import.meta.url)));
const open = Date.parse(event.opens), close = Date.parse(event.closes);
const enter = { type: 'join', name: 'Kit', car: event.cars[0].id, division: 'Open', checked: true };
const joined = transition(event, null, enter, open);
const proof = expected(event, joined);
const start = { type: 'start', proof, token: 'one' };
const finish = { type: 'finish', proof, token: 'one', timeMs: 300000, penaltyMs: 5000 };
const running = transition(event, joined, start, open);

test('seven days, inclusive start and exclusive close', () => {
  assert.equal(close - open, 7 * 86400000);
  for (const time of [open - 1, close, NaN])
    assert.throws(() => transition(event, null, enter, time), /closed/);
  assert.throws(() => transition(event, running, finish, close), /closed/);
  assert.equal(transition(event, running, finish, close - 1).results.length, 1);
});

test('entry and attempts cannot be replaced', () => {
  for (const patch of [{ car: 'unknown' }, { division: 'x' }, { checked: false }])
    assert.throws(() => transition(event, null, { ...enter, ...patch }, open));
  assert.throws(() => transition(event, joined, enter, open));
  assert.throws(() => transition(event, joined, finish, open));
  assert.throws(() => transition(event, running, start, open));
  const dnf = transition(event, running, { type: 'retire', token: 'one' }, open);
  assert.throws(() => transition(event, dnf, start, open));
  assert.deepEqual(standings(event, [dnf, joined], close).map(r => r.status), ['DNF', 'DNS']);
});

test('reject every changed session field at start and finish', () => {
  for (const key of Object.keys(proof)) {
    const bad = { ...proof, [key]: null };
    assert.throws(() => transition(event, joined, { ...start, proof: bad }, open), /Mismatch/);
    assert.throws(() => transition(event, running, { ...finish, proof: bad }, close - 1), /Mismatch/);
  }
});

test('reject invalid times, stale stages, foreign attempts and conflicting retries', () => {
  for (const patch of [{ token: 'other' }, { timeMs: 1.1 }, { timeMs: 0 },
    { penaltyMs: -1 }, { penaltyMs: '500' }, { timeMs: Infinity }])
    assert.throws(() => transition(event, running, { ...finish, ...patch }, close - 1));
  assert.throws(() => transition(event, running, finish, open + 1));
  const next = transition(event, running, finish, open + 300000);
  assert.throws(() => transition(event, next, { ...start, token: 'two' }, close - 1));
  assert.equal(transition(event, next, finish, close), next);
  assert.throws(() => transition(event, next, { ...finish, penaltyMs: 0 }, close));
  assert.equal(standings(event, [next], open + 300000)[0].rank, null);
});

test('durable progress, tied totals, stage positions, penalties and separate filters', t => {
  const dir = mkdtempSync(join(tmpdir(), 'rally-test-'));
  const file = join(dir, 'timing.sqlite');
  let now = open;
  let db = openTiming(file, () => now);
  t.after(() => { db.close(); rmSync(dir, { recursive: true }); });
  for (const [i, name] of ['Kit','Jay','Sam','Fran'].entries()) {
    const car = event.cars[i].id;
    const division = i === 2 ? 'Advanced' : 'Open';
    let e = db.record(name, { ...enter, name, car, division });
    for (let ss = 0; ss < event.stages.length; ss++) {
      const proof = expected(event, e);
      const { active } = db.record(name, { type: 'start', proof });
      const msg = { ...finish, proof, token: active.token, penaltyMs: i < 2 ? 0 : i * 1000 };
      now += 310000;
      e = db.record(name, msg);
      assert.deepEqual(db.record(name, msg), e);
      if (!ss) {
        db.close();
        db = openTiming(file, () => now);
        assert.throws(() => db.record(name, enter));
      }
    }
  }
  now = close;
  assert.deepEqual(db.board().map(r => r.rank), [1, 1, 3, 4]);
  assert.deepEqual(db.board({ ss: 2 }).map(r => r.gapMs), [0, 0, 2000, 3000]);
  assert.deepEqual(db.board({ carClass: 'WRC 4WD' }).map(r => r.gapMs), [0, 1000 * event.stages.length]);
  assert.equal(db.board({ division: 'Advanced' })[0].totalMs, 302000 * event.stages.length);
  assert.equal(db.board({ division: 'Open', carClass: 'WRC 4WD' })[0].rank, 1);
});

for (const count of [4, 5]) {
  test(count + ' stages require every finish and each stage edition', () => {
    const stages = Array.from({ length: count }, (_, i) => ({
      ...event.stages[0], world: 'ContourLidar' + String(i).padStart(12, '0'), edition: 6 + i
    }));
    const longer = { ...event, stages };
    let now = open, e = transition(longer, null, enter, now);
    for (const [i, stage] of stages.entries()) {
      const proof = expected(longer, e);
      assert.equal(proof.ss, i + 1);
      assert.equal(proof.stage, stage.world + 'FullForward');
      assert.equal(proof.edition, 6 + i);
      assert.equal(standings(longer, [e], now)[0].rank, null);
      const token = 'ss-' + i;
      e = transition(longer, e, { type: 'start', proof, token }, now);
      now += finish.timeMs;
      e = transition(longer, e, { ...finish, proof, token }, now);
    }
    const [row] = standings(longer, [e], now);
    assert.equal(row.totalMs, count * (finish.timeMs + finish.penaltyMs));
    assert.equal(row.rank, 1);
    assert.throws(() => transition(longer, e, start, now), /No stage/);
  });
}
