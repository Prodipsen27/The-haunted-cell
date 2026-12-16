import { createHash } from "node:crypto";
import { DatabaseSync } from "node:sqlite";
import type { Match } from "./rules.ts";

export function guestHash(key: unknown): string | null {
  if (typeof key !== "string" || !/^[a-f0-9]{64}$/.test(key)) return null;
  return createHash("sha256").update(key).digest("hex");
}

export function openResults(path: string, now = Date.now()) {
  const db = new DatabaseSync(path);
  db.exec(`
    PRAGMA journal_mode = WAL;
    CREATE TABLE IF NOT EXISTS rounds (
      id TEXT PRIMARY KEY,
      guest_a TEXT NOT NULL,
      guest_b TEXT NOT NULL,
      started_at INTEGER NOT NULL,
      finished_at INTEGER,
      outcome TEXT,
      final_tick INTEGER,
      final_state TEXT
    ) STRICT;
    CREATE INDEX IF NOT EXISTS rounds_guest_a ON rounds(guest_a, finished_at);
    CREATE INDEX IF NOT EXISTS rounds_guest_b ON rounds(guest_b, finished_at);
  `);
  db.prepare("UPDATE rounds SET outcome = 'interrupted', finished_at = ? WHERE outcome IS NULL").run(now);
  const insert = db.prepare("INSERT INTO rounds (id, guest_a, guest_b, started_at) VALUES (?, ?, ?, ?)");
  const finish = db.prepare(`
    UPDATE rounds SET outcome = ?, finished_at = ?, final_tick = ?, final_state = ?
    WHERE id = ? AND outcome IS NULL
  `);
  const history = db.prepare(`
    SELECT id, outcome, finished_at, final_tick
    FROM rounds
    WHERE (guest_a = ? OR guest_b = ?) AND outcome IS NOT NULL
    ORDER BY finished_at DESC, id DESC LIMIT 10
  `);
  return {
    start(id: string, guestA: string, guestB: string, startedAt = Date.now()) {
      insert.run(id, guestA, guestB, startedAt);
    },
    finish(match: Match, finishedAt = Date.now()) {
      if (!match.result) throw new Error("Cannot store a round before it ends");
      finish.run(match.result, finishedAt, match.tick, JSON.stringify(match), match.id);
    },
    history(guest: string) {
      return history.all(guest, guest);
    },
    close() { db.close(); },
  };
}
