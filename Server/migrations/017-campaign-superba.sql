-- The campaign's last region, La Superba: six tables after the third road, so the road is a
-- hundred and twenty tables. They are added at its end and every row keeps the number it
-- has, so this only widens the checks to 120 tables and 360 stars, which SQLite does by
-- building the table again.
--
-- Run once, after 016, and before deploying the Worker that counts in 120 (which goes out
-- before the app release that brings La Superba):
--   wrangler d1 execute scopa --remote --file migrations/017-campaign-superba.sql
--
-- Safe to run again, and `schema.sql` starts a fresh database already counted in 120. Do not
-- run 012, 015 or 016 after it: each builds the table with its own narrower checks again.
--
-- Foreign keys are checked at the end, as D1 advises for a rebuild, so a row whose player is
-- missing is carried over rather than failing the copy.
PRAGMA defer_foreign_keys = true;

DROP TABLE IF EXISTS campaign_progress_next;
CREATE TABLE campaign_progress_next (
  player_id  TEXT PRIMARY KEY REFERENCES players(id),
  stage      INTEGER NOT NULL CHECK (stage BETWEEN 1 AND 120),
  stars      INTEGER NOT NULL CHECK (stars BETWEEN 0 AND 360),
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

INSERT OR IGNORE INTO campaign_road (tables) VALUES (120);
