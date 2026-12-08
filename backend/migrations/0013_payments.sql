-- What each member pays the trainer: a monthly fee and the payments taken.
-- Amounts are whole kuruş (1/100 TRY) so sums are exact. Only the trainer
-- sees these; member endpoints never return them.

CREATE TABLE member_fees (
    member_id UUID PRIMARY KEY REFERENCES members (id) ON DELETE CASCADE,
    monthly_cents BIGINT NOT NULL CHECK (monthly_cents BETWEEN 0 AND 100000000),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    member_id UUID NOT NULL REFERENCES members (id) ON DELETE CASCADE,
    paid_on DATE NOT NULL,
    amount_cents BIGINT NOT NULL CHECK (amount_cents BETWEEN 1 AND 100000000),
    note TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX payments_member_month_idx ON payments (member_id, paid_on);
