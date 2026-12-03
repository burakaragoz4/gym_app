-- Holds such as a plank are done for a time instead of repetitions. When set,
-- `reps` is kept at 1 so older apps still read a valid number.
ALTER TABLE workout_exercises
    ADD COLUMN duration_seconds INTEGER
        CHECK (duration_seconds BETWEEN 5 AND 3600);
