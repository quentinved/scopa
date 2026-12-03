-- The campaign's fourth road: three regions of six tables after La Superba, so the road is a
-- hundred and thirty-eight tables. They are added at its end and every row keeps the number it
-- has, so this only widens the checks to 138 tables and 414 stars, which SQLite does by
-- building the table again.
--
-- Run once, after 017, and before deploying the Worker that counts in 138 (which goes out
-- before the app release that brings the fourth road):
--   wrangler d1 execute scopa --remote --file migrations/018-campaign-fourth-road.sql
--
-- Safe to run again, and `schema.sql` starts a fresh database already counted in 138. Do not
-- run 012, 015, 016 or 017 after it: each builds the table with its own narrower checks again.
--
-- Foreign keys are checked at the end, as D1 advises for a rebuild, so a row whose player is
-- missing is carried over rather than failing the copy.
PRAGMA defer_foreign_keys = true;

DROP TABLE IF EXISTS campaign_progress_next;
CREATE TABLE campaign_progress_next (
  player_id  TEXT PRIMARY KEY REFERENCES players(id),
  stage      INTEGER NOT NULL CHECK (stage BETWEEN 1 AND 138),
  stars      INTEGER NOT NULL CHECK (stars BETWEEN 0 AND 414),
  mark       TEXT,
  livery     TEXT,
  cornice    TEXT,
  updated_at TEXT NOT NULL
);

INSERT INTO campaign_progress_next (player_id, stage, stars, mark, livery, cornice, updated_at)
SELECT player_id, stage, stars, mark, livery, cornice, updated_at FROM campaign_progress;

DROP TABLE campaign_progress;
ALTER TABLE campaign_progress_next RENAME TO campaign_progress;

CREATE INDEX IF NOT EXISTS campaign_by_stars ON campaign_progress (stars DESC, stage DESC, updated_at ASC);
CREATE INDEX IF NOT EXISTS campaign_by_stage ON campaign_progress (stage, updated_at DESC);

INSERT OR IGNORE INTO campaign_road (tables) VALUES (138);
