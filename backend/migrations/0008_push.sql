-- Push notifications: where each signed-in phone can be reached, and the
-- messages waiting to be sent. Messages are queued in the same transaction
-- as the change they announce and sent by a background task.

CREATE TABLE device_tokens (
    token TEXT PRIMARY KEY CHECK (char_length(token) BETWEEN 10 AND 4096),
    account_id UUID NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
    platform TEXT NOT NULL CHECK (platform IN ('ios', 'android')),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX device_tokens_account_idx ON device_tokens (account_id);

CREATE TABLE notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    account_id UUID NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    body TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    sent_at TIMESTAMPTZ,
    attempts INTEGER NOT NULL DEFAULT 0
);

CREATE INDEX notifications_pending_idx
    ON notifications (created_at) WHERE sent_at IS NULL;

-- Set once the "lesson soon" reminder has been queued.
ALTER TABLE lessons ADD COLUMN reminder_queued_at TIMESTAMPTZ;
