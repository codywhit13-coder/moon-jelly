-- One row for each person who has entered. The token itself is never stored, only its hash.
CREATE TABLE IF NOT EXISTS players (
  id TEXT PRIMARY KEY,
  token_hash TEXT NOT NULL UNIQUE,
  nickname TEXT NOT NULL,
  -- The nickname without spaces or capitals, so nobody can copy another player's name.
  nickname_key TEXT NOT NULL UNIQUE,
  rules_version TEXT NOT NULL,
  joined_at INTEGER NOT NULL,
  is_banned INTEGER NOT NULL DEFAULT 0,
  -- Encrypted. Only used to contact a winner.
  email TEXT,
  email_hash TEXT,
  email_is_verified INTEGER NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX IF NOT EXISTS one_player_per_email ON players (email_hash) WHERE email_is_verified = 1;

-- The newest code sent to each player.
CREATE TABLE IF NOT EXISTS email_codes (
  player TEXT PRIMARY KEY,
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

-- The highest run number used by each player in a week, so no reef can be tried twice.
CREATE TABLE IF NOT EXISTS run_numbers (
  week TEXT NOT NULL,
  player TEXT NOT NULL,
  number INTEGER NOT NULL,
  PRIMARY KEY (week, player)
);
