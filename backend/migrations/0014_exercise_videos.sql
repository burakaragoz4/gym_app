-- The trainer's exercise video library. A video is shown for every exercise
-- whose name matches (case and Turkish letters ignored). The files live on
-- the media volume, named by id; this table only describes them.

CREATE TABLE exercise_videos (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL CHECK (char_length(btrim(name)) BETWEEN 1 AND 80),
    -- name folded for matching: lowercase, Turkish letters as ASCII, single spaces.
    name_key TEXT NOT NULL UNIQUE,
    size_bytes BIGINT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
