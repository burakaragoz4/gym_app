-- Lesson lengths the trainer can pick from when planning, in minutes. Kept
-- on the server so the list changes without a new app release.

CREATE TABLE studio_settings (
    id BOOLEAN PRIMARY KEY DEFAULT TRUE CHECK (id),
    lesson_durations INTEGER[] NOT NULL DEFAULT '{30,45,60,90}',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO studio_settings (id) VALUES (TRUE);
