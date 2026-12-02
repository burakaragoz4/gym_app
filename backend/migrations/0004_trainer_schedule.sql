-- The trainer's weekly working hours and dated to-dos / notes.

-- One row per working weekday (1 = Monday ... 7 = Sunday); a missing weekday
-- is a day off. Times are 24-hour "HH:MM", so text order is time order.
CREATE TABLE working_hours (
    weekday SMALLINT PRIMARY KEY CHECK (weekday BETWEEN 1 AND 7),
    starts_at TEXT NOT NULL CHECK (starts_at ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
    ends_at TEXT NOT NULL CHECK (ends_at ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
    CHECK (ends_at > starts_at)
);

CREATE TABLE agenda_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    on_date DATE NOT NULL,
    time_of_day TEXT CHECK (time_of_day ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
    title TEXT NOT NULL CHECK (btrim(title) <> ''),
    note TEXT NOT NULL DEFAULT '',
    done BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX agenda_items_date_idx ON agenda_items (on_date, time_of_day);
