-- SKINLAB PRO V1.2 — datos estructurados de evaluación cutánea
-- Destino exclusivo: SKINLAB-PRO-DEV.
BEGIN;

ALTER TABLE public.assessments
  ADD COLUMN IF NOT EXISTS skin_profile jsonb NOT NULL DEFAULT '{}'::jsonb;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'assessments_skin_profile_object_check'
      AND conrelid = 'public.assessments'::regclass
  ) THEN
    ALTER TABLE public.assessments
      ADD CONSTRAINT assessments_skin_profile_object_check
      CHECK (jsonb_typeof(skin_profile) = 'object');
  END IF;
END $$;

COMMIT;
