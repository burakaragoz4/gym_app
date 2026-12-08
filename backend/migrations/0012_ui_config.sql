-- Remote UI settings edited in the supervisor panel. Every save is a draft
-- row; publishing marks one row live. Older rows stay for rollback.

ALTER TABLE accounts ADD COLUMN is_supervisor BOOLEAN NOT NULL DEFAULT FALSE;

CREATE TABLE ui_configs (
    id BIGSERIAL PRIMARY KEY,
    config JSONB NOT NULL,
    note TEXT NOT NULL DEFAULT '',
    created_by UUID REFERENCES accounts (id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    published_at TIMESTAMPTZ
);

-- The live configuration is the most recently published row.
CREATE INDEX ui_configs_published_idx ON ui_configs (published_at DESC)
    WHERE published_at IS NOT NULL;
