-- Which notifications each account wants. A missing row means the
-- defaults: everything on, except lesson reminders for trainers.

CREATE TABLE notification_preferences (
    account_id UUID PRIMARY KEY REFERENCES accounts (id) ON DELETE CASCADE,
    -- Members: new, cancelled and answered lessons.
    lesson_updates BOOLEAN NOT NULL DEFAULT TRUE,
    reminders BOOLEAN NOT NULL,
    reminder_minutes INTEGER NOT NULL DEFAULT 120
        CHECK (reminder_minutes IN (60, 120, 1440)),
    -- Trainers: new lesson requests and lessons cancelled by members.
    lesson_requests BOOLEAN NOT NULL DEFAULT TRUE,
    -- Trainers: members changing their own notes.
    member_updates BOOLEAN NOT NULL DEFAULT TRUE,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- The trainer's own reminder is tracked apart from the member's.
ALTER TABLE lessons ADD COLUMN trainer_reminder_queued_at TIMESTAMPTZ;

-- What a notification is about, so the app can open the right screen when
-- it is tapped: 'lesson_request' (trainer) or 'lessons' (member).
ALTER TABLE notifications ADD COLUMN kind TEXT NOT NULL DEFAULT 'general';
