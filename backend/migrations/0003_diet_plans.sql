-- Diet plans: a member has at most one active plan made of days, each with
-- meals. Starting a new plan archives the previous one instead of overwriting
-- it, so the history is kept.

ALTER TABLE members ADD COLUMN nutrition_notes TEXT NOT NULL DEFAULT '';

CREATE TABLE diet_plans (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    member_id UUID NOT NULL REFERENCES members (id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    archived_at TIMESTAMPTZ
);

CREATE UNIQUE INDEX diet_plans_one_active_idx
    ON diet_plans (member_id) WHERE archived_at IS NULL;

CREATE TABLE diet_days (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    plan_id UUID NOT NULL REFERENCES diet_plans (id) ON DELETE CASCADE,
    title TEXT NOT NULL CHECK (btrim(title) <> ''),
    position INTEGER NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX diet_days_plan_idx ON diet_days (plan_id, position);

CREATE TABLE diet_meals (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    day_id UUID NOT NULL REFERENCES diet_days (id) ON DELETE CASCADE,
    title TEXT NOT NULL CHECK (btrim(title) <> ''),
    description TEXT NOT NULL DEFAULT '',
    -- Optional 24-hour "HH:MM".
    time_of_day TEXT CHECK (time_of_day ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'),
    position INTEGER NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX diet_meals_day_idx ON diet_meals (day_id, position);
