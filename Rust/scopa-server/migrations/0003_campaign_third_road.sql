-- The campaign's third road, as the Worker's Server/migrations/016-campaign-third-road.sql:
-- nine regions of six tables after Lombardia, so the road is a hundred and fourteen tables.
-- They are added at its end and every row keeps its number, so this only widens the checks
-- the baseline made (60 tables, 180 stars) to 114 and 342, by building the table again.
--
-- On a database imported from a D1 that ran 016 already it rebuilds the same table, which
-- changes nothing. Foreign keys are checked at the end of the migration's transaction, so a
-- row D1 let in without its player is carried over rather than failing the copy.
PRAGMA defer_foreign_keys = ON;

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
