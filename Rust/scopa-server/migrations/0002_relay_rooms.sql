-- The v1 relay tables that are open, so a restart is a blip rather than every friend game lost.
-- A Durable Object kept its room in storage; this is the same record. The sockets are not
-- kept: phones reconnect within RelaySession's backoff and are welcomed back to their seat.
CREATE TABLE IF NOT EXISTS relay_rooms (
  code       TEXT PRIMARY KEY,
  host       TEXT NOT NULL,      -- the opener's player id: they deal
  host_name  TEXT NOT NULL,
  capacity   INTEGER NOT NULL,
  opened_at  INTEGER NOT NULL    -- milliseconds since 1970, as the Durable Object stored it
);
