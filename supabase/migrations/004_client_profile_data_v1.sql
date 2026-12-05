-- SKINLAB PRO V1.1 — ampliar ficha personal sin mezclar notas estructuradas
-- Ejecutar exclusivamente en SKINLAB-PRO-DEV.
BEGIN;
ALTER TABLE public.clients
  ADD COLUMN IF NOT EXISTS profile_data jsonb NOT NULL DEFAULT '{}'::jsonb;
ALTER TABLE public.clients
  ADD CONSTRAINT clients_profile_data_object_check
  CHECK (jsonb_typeof(profile_data) = 'object');
COMMIT;
