-- Measurement fields are now listed in the remote UI settings, so the
-- supervisor can add one (muscle mass, water ratio, ...) without a release.
-- The API checks a value's field against that list; the database only keeps
-- the name well formed.

ALTER TABLE measurement_values
    DROP CONSTRAINT IF EXISTS measurement_values_field_check;

ALTER TABLE measurement_values
    ADD CONSTRAINT measurement_values_field_format
    CHECK (field ~ '^[a-z][a-z0-9_]{1,39}$');
