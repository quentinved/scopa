-- The campaign's third road: nine regions of six tables after Lombardia, so the road is a
-- hundred and fourteen tables. They are added at its end and every row keeps the number it
-- has, so this only widens the checks to 114 tables and 342 stars, which SQLite does by
-- building the table again.
--
-- Run once, after 015, and before deploying the Worker that counts in 114 (which goes out
-- before the app release that brings the third road):
--   wrangler d1 execute scopa --remote --file migrations/016-campaign-third-road.sql
--
-- Safe to run again, and `schema.sql` starts a fresh database already counted in 114. Do not
-- run 012 or 015 after it: each builds the table with its own narrower checks again.
--
-- Foreign keys are checked at the end, as D1 advises for a rebuild, so a row whose player is
-- missing is carried over rather than failing the copy.
PRAGMA defer_foreign_keys = true;

DROP TABLE IF EXISTS campaign_progress_next;
CREATE TABLE campaign_progress_next (
  player_id  TEXT PRIMARY KEY REFERENCES players(id),
  stage      INTEGER NOT NULL CHECK (stage BETWEEN 1 AND 114),
  stars      INTEGER NOT NULL CHECK (stars BETWEEN 0 AND 342),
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

INSERT OR IGNORE INTO campaign_road (tables) VALUES (114);
