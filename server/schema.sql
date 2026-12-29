-- One row for each person who has entered. The token itself is never stored, only its hash.
CREATE TABLE IF NOT EXISTS players (
  id TEXT PRIMARY KEY,
  token_hash TEXT NOT NULL UNIQUE,
  -- One of the game's own names. Nothing here says who the player really is.
  nickname TEXT NOT NULL UNIQUE,
  rules_version TEXT NOT NULL,
  joined_at INTEGER NOT NULL,
  is_banned INTEGER NOT NULL DEFAULT 0
);

-- Who was offered a week's prize, and the adult who claimed it.
CREATE TABLE IF NOT EXISTS prizes (
  week TEXT NOT NULL,
  player TEXT NOT NULL,
  -- Stays readable after the player has left.
  nickname TEXT NOT NULL,
  offered_at INTEGER NOT NULL,
  claimed_at INTEGER,
  paid_at INTEGER,
  -- The adult's address, encrypted. Removed once the prize is paid.
  email TEXT,
  PRIMARY KEY (week, player)
);
CREATE INDEX IF NOT EXISTS prizes_by_player ON prizes (player);
-- Whatever happens, a week's prize can only be claimed once.
CREATE UNIQUE INDEX IF NOT EXISTS one_claim_a_week ON prizes (week) WHERE claimed_at IS NOT NULL;

-- The newest code sent for each player's prize, with the encrypted address it went to.
CREATE TABLE IF NOT EXISTS email_codes (
  player TEXT PRIMARY KEY,
  week TEXT NOT NULL,
  email TEXT NOT NULL,
  code_hash TEXT NOT NULL,
  expires_at INTEGER NOT NULL,
  tries INTEGER NOT NULL DEFAULT 0
);
-- Limits how many codes are sent. Rows are removed after a day.
CREATE TABLE IF NOT EXISTS email_sends (
  email_hash TEXT NOT NULL,
  player TEXT NOT NULL,
  sent_at INTEGER NOT NULL
);

-- Each player's best run of each week. Old weeks stay, which makes them the archive.
CREATE TABLE IF NOT EXISTS entries (
  week TEXT NOT NULL,
  player TEXT NOT NULL,
  score INTEGER NOT NULL,
  received_at INTEGER NOT NULL,
  run TEXT NOT NULL,
  is_disqualified INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (week, player)
);
CREATE INDEX IF NOT EXISTS standings ON entries (week, score DESC, received_at);

-- Reefs that were given to a player and not played to the end yet.
CREATE TABLE IF NOT EXISTS open_runs (
  seed TEXT PRIMARY KEY,
  player TEXT NOT NULL,
  week TEXT NOT NULL,
  given_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS open_runs_by_player ON open_runs (player);
