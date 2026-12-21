import { sqliteTable, text, integer, primaryKey } from 'drizzle-orm/sqlite-core';

export const drivers = sqliteTable('drivers', {
  rally: text('rally').notNull(),
  driver: text('driver').notNull(),
  revision: integer('revision').notNull(),
  entry: text('entry').notNull()
}, t => [primaryKey({columns:[t.rally, t.driver]})]);
