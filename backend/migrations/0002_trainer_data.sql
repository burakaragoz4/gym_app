-- Trainer-managed data: members, their private lessons, training plans and
-- measurements. A member exists before (and independently of) a login account;
-- account_id is filled in once the member registers through an invite.

CREATE TABLE members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_id UUID UNIQUE REFERENCES accounts (id) ON DELETE SET NULL,
    full_name TEXT NOT NULL CHECK (btrim(full_name) <> ''),
    phone TEXT NOT NULL DEFAULT '',
    goal TEXT,
    status TEXT NOT NULL DEFAULT 'new'
        CHECK (status IN ('new', 'active', 'passive')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE workout_days (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    member_id UUID NOT NULL REFERENCES members (id) ON DELETE CASCADE,
    title TEXT NOT NULL CHECK (btrim(title) <> ''),
    position INTEGER NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    -- Lets lessons reference a day together with its owner, so a lesson can
    -- never point at another member's training day.
    UNIQUE (id, member_id)
);

CREATE INDEX workout_days_member_idx ON workout_days (member_id, position);

CREATE TABLE workout_exercises (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    day_id UUID NOT NULL REFERENCES workout_days (id) ON DELETE CASCADE,
    name TEXT NOT NULL CHECK (btrim(name) <> ''),
    sets INTEGER NOT NULL CHECK (sets BETWEEN 1 AND 20),
    reps INTEGER NOT NULL CHECK (reps BETWEEN 1 AND 200),
    rest_seconds INTEGER NOT NULL CHECK (rest_seconds BETWEEN 0 AND 900),
    position INTEGER NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX workout_exercises_day_idx ON workout_exercises (day_id, position);

CREATE TABLE lessons (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    member_id UUID NOT NULL REFERENCES members (id) ON DELETE CASCADE,
    starts_at TIMESTAMPTZ NOT NULL,
    ends_at TIMESTAMPTZ NOT NULL,
    lesson_type TEXT NOT NULL CHECK (btrim(lesson_type) <> ''),
    note TEXT NOT NULL DEFAULT '',
    status TEXT NOT NULL DEFAULT 'approved'
        CHECK (status IN ('requested', 'approved', 'rejected', 'cancelled')),
    workout_day_id UUID,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (ends_at > starts_at),
    FOREIGN KEY (workout_day_id, member_id)
        REFERENCES workout_days (id, member_id)
        ON DELETE SET NULL (workout_day_id),
    -- There is a single trainer, so two approved lessons may never overlap.
    -- Enforced here so concurrent requests cannot both succeed.
    CONSTRAINT lessons_no_overlap
        EXCLUDE USING gist (tstzrange(starts_at, ends_at) WITH &&)
        WHERE (status = 'approved')
);

CREATE INDEX lessons_member_idx ON lessons (member_id, starts_at);

CREATE TABLE measurements (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    member_id UUID NOT NULL REFERENCES members (id) ON DELETE CASCADE,
    measured_on DATE NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX measurements_member_idx
    ON measurements (member_id, measured_on DESC);

CREATE TABLE measurement_values (
    measurement_id UUID NOT NULL REFERENCES measurements (id) ON DELETE CASCADE,
    field TEXT NOT NULL CHECK (field IN (
        'weight_kg', 'height_cm', 'waist_cm', 'hip_cm', 'chest_cm',
        'arm_cm', 'leg_cm', 'body_fat_percent'
    )),
    value DOUBLE PRECISION NOT NULL CHECK (value > 0),
    PRIMARY KEY (measurement_id, field)
);
