// Offline development store. No network endpoint or user-supplied clock.
import { DatabaseSync } from 'node:sqlite';
import { randomUUID } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { transition, standings } from './rules.mjs';

const read = name => JSON.parse(readFileSync(new URL(name, import.meta.url)));
const event = read('christmas.json');
const manifest = JSON.stringify([event, read('stage-files.json')]);

export function openTiming(path, clock = Date.now) {
  const db = new DatabaseSync(path);
  try {
    db.exec(`
      PRAGMA busy_timeout = 3000;
      CREATE TABLE IF NOT EXISTS events (id TEXT PRIMARY KEY, manifest TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS entries (
        event TEXT NOT NULL, driver TEXT NOT NULL, state TEXT NOT NULL,
        PRIMARY KEY(event, driver)
      );`);
    db.prepare('INSERT OR IGNORE INTO events VALUES (?, ?)').run(event.id, manifest);
    if (db.prepare('SELECT manifest FROM events WHERE id=?').get(event.id).manifest !== manifest)
      throw new Error('Event changed. Choose a new event ID.');
  } catch (err) {
    db.close();
    throw err;
  }

  return {
    close: () => db.close(),
    board(filters) {
      const entries = db.prepare('SELECT state FROM entries WHERE event=?').all(event.id);
      return standings(event, entries.map(row => JSON.parse(row.state)), clock(), filters);
    },
    record(driver, action) {
      if (typeof driver !== 'string' || !driver.trim()) throw new Error('Missing driver ID');
      db.exec('BEGIN IMMEDIATE');
      try {
        const row = db.prepare('SELECT state FROM entries WHERE event=? AND driver=?').get(event.id, driver);
        const entry = row && JSON.parse(row.state);
        const command = action.type === 'start' ? { ...action, token: randomUUID() } : action;
        const next = transition(event, entry, command, clock());
        db.prepare('INSERT INTO entries VALUES (?, ?, ?) ON CONFLICT(event,driver) DO UPDATE SET state=excluded.state')
          .run(event.id, driver, JSON.stringify(next));
        db.exec('COMMIT');
        return next;
      } catch (err) {
        db.exec('ROLLBACK');
        throw err;
      }
    }
  };
}
