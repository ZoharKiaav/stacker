-- Forward-compatibility repair for databases whose legacy vKloud migration
-- timestamp caused upstream migration 0196_worthless_ravenous to be skipped.
--
-- The current schema snapshots already include this column. This migration
-- repairs existing installations without changing fresh-install behaviour.
ALTER TABLE "compose"
    ADD COLUMN IF NOT EXISTS "pullImages" boolean DEFAULT false NOT NULL;
