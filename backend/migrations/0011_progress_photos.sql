-- Progress photos of a member's body, taken by the trainer. Kept in the
-- database so they share its access rules, cascade with the member and go
-- into the nightly backup.

CREATE TABLE progress_photos (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    member_id UUID NOT NULL REFERENCES members (id) ON DELETE CASCADE,
    taken_on DATE NOT NULL,
    pose TEXT NOT NULL CHECK (pose IN ('front', 'side', 'back')),
    content_type TEXT NOT NULL DEFAULT 'image/jpeg',
    content BYTEA NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX progress_photos_member_idx ON progress_photos (member_id, taken_on);
