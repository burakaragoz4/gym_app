-- Studio-wide look chosen by the trainer: a single row of design tokens the
-- apps apply at start-up. Only plain values are stored, never code.

CREATE TABLE branding (
    id BOOLEAN PRIMARY KEY DEFAULT TRUE CHECK (id),
    -- "#RRGGBB"; null means the app's default.
    accent_color TEXT CHECK (accent_color ~ '^#[0-9A-F]{6}$'),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO branding (id) VALUES (TRUE);
