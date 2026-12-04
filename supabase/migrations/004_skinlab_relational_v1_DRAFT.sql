-- SKINLAB PRO V1 — BORRADOR DE MIGRACIÓN RELACIONAL
-- DESTINO: SOLO un proyecto Supabase de DESARROLLO nuevo y aislado.
-- NO ejecutar en producción ni en el proyecto actual.
-- Requiere revisión, pruebas con datos ficticios y backup antes de cualquier despliegue.
--
-- Estrategia:
-- * Conserva clients, services, treatment_plans, treatment_sessions, payments y app_records.
-- * Extiende las tablas existentes sin eliminar columnas.
-- * Añade entidades relacionales faltantes.
-- * Usa auth.users como propietario (owner_id), compatible con el esquema observado.
-- * RLS por propietario y claves compuestas para impedir relaciones entre propietarios.
--
-- NOTA: este borrador se redactó a partir del inventario compartido. No se ha ejecutado
-- contra Supabase. Verificarlo en un proyecto de desarrollo antes de considerar su uso.

BEGIN;

-- ---------------------------------------------------------------------------
-- A. Extensiones seguras de tablas existentes
-- ---------------------------------------------------------------------------

ALTER TABLE public.clients
  ADD COLUMN IF NOT EXISTS first_name text,
  ADD COLUMN IF NOT EXISTS last_name text,
  ADD COLUMN IF NOT EXISTS general_notes text,
  ADD COLUMN IF NOT EXISTS status text NOT NULL DEFAULT 'active',
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

-- Preservar full_name actual. La separación de nombres es opcional y se podrá
-- completar desde la interfaz sin alterar el nombre histórico.
UPDATE public.clients
SET general_notes = notes
WHERE general_notes IS NULL AND notes IS NOT NULL;

ALTER TABLE public.treatment_plans
  ADD COLUMN IF NOT EXISTS title text,
  ADD COLUMN IF NOT EXISTS description text,
  ADD COLUMN IF NOT EXISTS planned_sessions integer,
  ADD COLUMN IF NOT EXISTS currency text NOT NULL DEFAULT 'CLP',
  ADD COLUMN IF NOT EXISTS agreed_total_amount bigint,
  ADD COLUMN IF NOT EXISTS started_at timestamptz,
  ADD COLUMN IF NOT EXISTS target_end_at timestamptz,
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

UPDATE public.treatment_plans
SET title = name
WHERE title IS NULL;

ALTER TABLE public.treatment_sessions
  ADD COLUMN IF NOT EXISTS client_id uuid,
  ADD COLUMN IF NOT EXISTS treatment_plan_id uuid,
  ADD COLUMN IF NOT EXISTS performed_at timestamptz,
  ADD COLUMN IF NOT EXISTS status text NOT NULL DEFAULT 'completed',
  ADD COLUMN IF NOT EXISTS procedure_notes text,
  ADD COLUMN IF NOT EXISTS response_reported text,
  ADD COLUMN IF NOT EXISTS professional_observations text,
  ADD COLUMN IF NOT EXISTS aftercare_instructions text,
  ADD COLUMN IF NOT EXISTS next_follow_up_at timestamptz,
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

-- Backfill desde relaciones ya existentes; las columnas antiguas plan_id/session_date
-- siguen intactas para compatibilidad temporal.
UPDATE public.treatment_sessions ts
SET treatment_plan_id = ts.plan_id
WHERE ts.treatment_plan_id IS NULL;

UPDATE public.treatment_sessions ts
SET client_id = tp.client_id
FROM public.treatment_plans tp
WHERE ts.plan_id = tp.id
  AND ts.owner_id = tp.owner_id
  AND ts.client_id IS NULL;

UPDATE public.treatment_sessions
SET performed_at = session_date::timestamptz
WHERE performed_at IS NULL AND session_date IS NOT NULL;

-- Solo se agrega la FK si no existe. client_id queda nullable hasta validar
-- que todos los registros históricos hayan podido rellenarse.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'treatment_sessions_client_id_owner_id_fkey'
      AND conrelid = 'public.treatment_sessions'::regclass
  ) THEN
    ALTER TABLE public.treatment_sessions
      ADD CONSTRAINT treatment_sessions_client_id_owner_id_fkey
      FOREIGN KEY (client_id, owner_id)
      REFERENCES public.clients(id, owner_id)
      ON DELETE RESTRICT;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'treatment_sessions_id_owner_id_key'
      AND conrelid = 'public.treatment_sessions'::regclass
  ) THEN
    ALTER TABLE public.treatment_sessions
      ADD CONSTRAINT treatment_sessions_id_owner_id_key UNIQUE (id, owner_id);
  END IF;
END $$;

ALTER TABLE public.payments
  ADD COLUMN IF NOT EXISTS status text NOT NULL DEFAULT 'posted',
  ADD COLUMN IF NOT EXISTS reference text,
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

-- ---------------------------------------------------------------------------
-- B. Evaluaciones y condiciones declaradas
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.assessments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  client_id uuid NOT NULL,
  assessed_at timestamptz NOT NULL DEFAULT now(),
  assessment_type text NOT NULL DEFAULT 'initial'
    CHECK (assessment_type IN ('initial', 'follow_up')),
  skin_type text,
  skin_concerns text,
  other_health_condition text,
  none_of_listed_conditions boolean NOT NULL DEFAULT false,
  allergies text,
  medications text,
  relevant_history text,
  observations text,
  consent_status text,
  consent_recorded_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT assessments_id_owner_id_key UNIQUE (id, owner_id),
  CONSTRAINT assessments_client_owner_fkey
    FOREIGN KEY (client_id, owner_id)
    REFERENCES public.clients(id, owner_id) ON DELETE RESTRICT
);

CREATE TABLE IF NOT EXISTS public.assessment_health_conditions (
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  assessment_id uuid NOT NULL,
  condition_code text NOT NULL,
  condition_label_snapshot text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (assessment_id, condition_code),
  CONSTRAINT assessment_conditions_assessment_owner_fkey
    FOREIGN KEY (assessment_id, owner_id)
    REFERENCES public.assessments(id, owner_id) ON DELETE CASCADE
);

-- ---------------------------------------------------------------------------
-- C. Catálogo de ingredientes y productos
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.ingredients (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  canonical_name text NOT NULL,
  category text,
  description text,
  reference_notes text,
  status text NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'archived')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT ingredients_id_owner_id_key UNIQUE (id, owner_id)
);

CREATE TABLE IF NOT EXISTS public.products (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  ingredient_id uuid,
  brand text,
  commercial_name text NOT NULL,
  manufacturer_or_supplier text,
  declared_composition text,
  declared_concentration text,
  manufacturer_instructions text,
  documented_precautions text,
  documentation_notes text,
  status text NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'archived')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT products_id_owner_id_key UNIQUE (id, owner_id),
  CONSTRAINT products_ingredient_owner_fkey
    FOREIGN KEY (ingredient_id, owner_id)
    REFERENCES public.ingredients(id, owner_id) ON DELETE RESTRICT
);

CREATE TABLE IF NOT EXISTS public.session_products (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  treatment_session_id uuid NOT NULL,
  product_id uuid,
  ingredient_id uuid,
  product_name_snapshot text NOT NULL,
  brand_snapshot text,
  declared_composition_snapshot text,
  concentration_snapshot text,
  lot_number_snapshot text,
  expiry_date_snapshot date,
  quantity_used text,
  usage_notes text,
  manufacturer_instructions_snapshot text,
  recorded_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT session_products_session_owner_fkey
    FOREIGN KEY (treatment_session_id, owner_id)
    REFERENCES public.treatment_sessions(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT session_products_product_owner_fkey
    FOREIGN KEY (product_id, owner_id)
    REFERENCES public.products(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT session_products_ingredient_owner_fkey
    FOREIGN KEY (ingredient_id, owner_id)
    REFERENCES public.ingredients(id, owner_id) ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------------
-- D. Fotografías vinculadas a clienta y sesión
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.session_photos (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  client_id uuid NOT NULL,
  treatment_session_id uuid,
  storage_path text NOT NULL,
  photo_type text NOT NULL DEFAULT 'other'
    CHECK (photo_type IN ('before', 'after', 'follow_up', 'other')),
  captured_at timestamptz,
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT session_photos_id_owner_id_key UNIQUE (id, owner_id),
  CONSTRAINT session_photos_client_owner_fkey
    FOREIGN KEY (client_id, owner_id)
    REFERENCES public.clients(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT session_photos_session_owner_fkey
    FOREIGN KEY (treatment_session_id, owner_id)
    REFERENCES public.treatment_sessions(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT session_photos_storage_path_owner_unique UNIQUE (owner_id, storage_path)
);

-- ---------------------------------------------------------------------------
-- E. Protocolos y pasos
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.protocols (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  name text NOT NULL,
  description text,
  status text NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'archived')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT protocols_id_owner_id_key UNIQUE (id, owner_id)
);

CREATE TABLE IF NOT EXISTS public.protocol_steps (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  protocol_id uuid NOT NULL,
  phase text NOT NULL
    CHECK (phase IN ('skin_prep', 'main_treatment', 'finishing_aftercare', 'custom')),
  step_name text NOT NULL,
  sort_order integer NOT NULL DEFAULT 0,
  product_or_active_notes text,
  duration_minutes integer,
  technique text,
  instructions text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT protocol_steps_protocol_owner_fkey
    FOREIGN KEY (protocol_id, owner_id)
    REFERENCES public.protocols(id, owner_id) ON DELETE CASCADE,
  CONSTRAINT protocol_steps_duration_check
    CHECK (duration_minutes IS NULL OR duration_minutes >= 0)
);

-- ---------------------------------------------------------------------------
-- F. Rutinas y pasos
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.routine_plans (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  client_id uuid NOT NULL,
  title text NOT NULL,
  status text NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'replaced', 'completed', 'archived')),
  valid_from date,
  valid_until date,
  general_notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT routine_plans_id_owner_id_key UNIQUE (id, owner_id),
  CONSTRAINT routine_plans_client_owner_fkey
    FOREIGN KEY (client_id, owner_id)
    REFERENCES public.clients(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT routine_plans_dates_check
    CHECK (valid_until IS NULL OR valid_from IS NULL OR valid_until >= valid_from)
);

CREATE TABLE IF NOT EXISTS public.routine_steps (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  routine_plan_id uuid NOT NULL,
  time_of_day text NOT NULL DEFAULT 'other'
    CHECK (time_of_day IN ('AM', 'PM', 'other')),
  sort_order integer NOT NULL DEFAULT 0,
  product_name text,
  brand text,
  commercial_name text,
  quantity text,
  instructions text,
  frequency text,
  adherence_status text NOT NULL DEFAULT 'unknown'
    CHECK (adherence_status IN ('unknown', 'uses', 'partial', 'stopped')),
  client_reported_reaction text,
  professional_follow_up text,
  extra_notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT routine_steps_plan_owner_fkey
    FOREIGN KEY (routine_plan_id, owner_id)
    REFERENCES public.routine_plans(id, owner_id) ON DELETE CASCADE
);

-- ---------------------------------------------------------------------------
-- G. Agenda
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.appointments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  client_id uuid,
  title text NOT NULL,
  starts_at timestamptz NOT NULL,
  ends_at timestamptz NOT NULL,
  status text NOT NULL DEFAULT 'booked'
    CHECK (status IN ('booked', 'confirmed', 'completed', 'cancelled', 'no_show')),
  notes text,
  google_calendar_event_id text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT appointments_id_owner_id_key UNIQUE (id, owner_id),
  CONSTRAINT appointments_client_owner_fkey
    FOREIGN KEY (client_id, owner_id)
    REFERENCES public.clients(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT appointments_dates_check CHECK (ends_at > starts_at)
);

-- ---------------------------------------------------------------------------
-- H. Pagos, ajustes y operaciones comerciales
-- ---------------------------------------------------------------------------

-- Necesaria para FK compuesta desde ajustes. No altera la PK actual.
DO $
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'payments_id_owner_id_key'
      AND conrelid = 'public.payments'::regclass
  ) THEN
    ALTER TABLE public.payments
      ADD CONSTRAINT payments_id_owner_id_key UNIQUE (id, owner_id);
  END IF;
END $;

CREATE TABLE IF NOT EXISTS public.payment_adjustments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  payment_id uuid NOT NULL,
  adjustment_type text NOT NULL
    CHECK (adjustment_type IN ('void', 'correction', 'refund')),
  amount bigint NOT NULL CHECK (amount > 0),
  reason text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT payment_adjustments_payment_owner_fkey
    FOREIGN KEY (payment_id, owner_id)
    REFERENCES public.payments(id, owner_id) ON DELETE RESTRICT
);

CREATE TABLE IF NOT EXISTS public.finance_operations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  client_id uuid,
  treatment_plan_id uuid,
  description text NOT NULL,
  gross_amount bigint NOT NULL CHECK (gross_amount >= 0),
  tax_mode text NOT NULL DEFAULT 'not_set'
    CHECK (tax_mode IN ('included', 'additional', 'exempt', 'not_set')),
  tax_rate numeric(7,4),
  tax_amount bigint,
  operation_date date NOT NULL DEFAULT CURRENT_DATE,
  status text NOT NULL DEFAULT 'valid'
    CHECK (status IN ('valid', 'voided')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT finance_operations_client_owner_fkey
    FOREIGN KEY (client_id, owner_id)
    REFERENCES public.clients(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT finance_operations_plan_owner_fkey
    FOREIGN KEY (treatment_plan_id, owner_id)
    REFERENCES public.treatment_plans(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT finance_operations_tax_rate_check
    CHECK (tax_rate IS NULL OR tax_rate >= 0)
);

-- ---------------------------------------------------------------------------
-- I. Configuración y bitácora
-- ---------------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.app_settings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
  business_display_name text,
  currency text NOT NULL DEFAULT 'CLP',
  tax_configuration jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.audit_log (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  actor_user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  entity_type text NOT NULL,
  entity_id uuid,
  action text NOT NULL,
  reason text,
  before_data jsonb,
  after_data jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------------
-- J. Índices
-- ---------------------------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_assessments_owner_client_date
  ON public.assessments(owner_id, client_id, assessed_at DESC);
CREATE INDEX IF NOT EXISTS idx_assessment_conditions_owner
  ON public.assessment_health_conditions(owner_id, assessment_id);
CREATE INDEX IF NOT EXISTS idx_ingredients_owner_status
  ON public.ingredients(owner_id, status);
CREATE INDEX IF NOT EXISTS idx_products_owner_status
  ON public.products(owner_id, status);
CREATE INDEX IF NOT EXISTS idx_session_products_owner_session
  ON public.session_products(owner_id, treatment_session_id);
CREATE INDEX IF NOT EXISTS idx_session_photos_owner_client
  ON public.session_photos(owner_id, client_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_protocols_owner_status
  ON public.protocols(owner_id, status);
CREATE INDEX IF NOT EXISTS idx_protocol_steps_owner_protocol_order
  ON public.protocol_steps(owner_id, protocol_id, sort_order);
CREATE INDEX IF NOT EXISTS idx_routine_plans_owner_client
  ON public.routine_plans(owner_id, client_id, status);
CREATE INDEX IF NOT EXISTS idx_routine_steps_owner_plan_order
  ON public.routine_steps(owner_id, routine_plan_id, sort_order);
CREATE INDEX IF NOT EXISTS idx_appointments_owner_starts
  ON public.appointments(owner_id, starts_at);
CREATE INDEX IF NOT EXISTS idx_payment_adjustments_owner_payment
  ON public.payment_adjustments(owner_id, payment_id);
CREATE INDEX IF NOT EXISTS idx_finance_operations_owner_date
  ON public.finance_operations(owner_id, operation_date DESC);
CREATE INDEX IF NOT EXISTS idx_audit_log_owner_entity
  ON public.audit_log(owner_id, entity_type, entity_id, created_at DESC);

CREATE UNIQUE INDEX IF NOT EXISTS idx_treatment_sessions_plan_number
  ON public.treatment_sessions(owner_id, plan_id, session_number)
  WHERE session_number IS NOT NULL;

-- ---------------------------------------------------------------------------
-- K. RLS: habilitar en todas las tablas nuevas
-- ---------------------------------------------------------------------------

ALTER TABLE public.assessments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assessment_health_conditions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ingredients ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.session_products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.session_photos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.protocols ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.protocol_steps ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.routine_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.routine_steps ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.appointments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment_adjustments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.finance_operations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_log ENABLE ROW LEVEL SECURITY;

-- Políticas owner-scoped. En tablas nuevas solo se crean si aún no existen.
DO $$
DECLARE
  t text;
  tables text[] := ARRAY[
    'assessments','assessment_health_conditions','ingredients','products',
    'session_products','session_photos','protocols','protocol_steps',
    'routine_plans','routine_steps','appointments','payment_adjustments',
    'finance_operations','app_settings'
  ];
BEGIN
  FOREACH t IN ARRAY tables LOOP
    IF NOT EXISTS (
      SELECT 1 FROM pg_policies
      WHERE schemaname = 'public'
        AND tablename = t
        AND policyname = t || '_owner_access'
    ) THEN
      EXECUTE format(
        'CREATE POLICY %I ON public.%I FOR ALL TO authenticated USING (owner_id = (SELECT auth.uid())) WITH CHECK (owner_id = (SELECT auth.uid()))',
        t || '_owner_access', t
      );
    END IF;
  END LOOP;
END $$;

-- La bitácora no admite escritura directa desde el cliente.
-- Las inserciones deben implementarse mediante funciones/triggers controlados.
DO $
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'audit_log'
      AND policyname = 'audit_log_owner_read'
  ) THEN
    CREATE POLICY audit_log_owner_read
      ON public.audit_log
      FOR SELECT TO authenticated
      USING (owner_id = (SELECT auth.uid()));
  END IF;
END $;

COMMIT;

-- ---------------------------------------------------------------------------
-- PENDIENTES DE IMPLEMENTACIÓN (no son errores de SQL):
-- 1. Validar en desarrollo los datos históricos antes de convertir client_id a NOT NULL.
-- 2. Implementar triggers/funciones para updated_at y auditoría transaccional.
-- 3. Implementar Storage policies y subida/lectura de fotos en rutas {auth.uid()}/...
--    El bucket client-photos actual es privado; no cambiar sus políticas aquí.
-- 4. Decidir la transición de photo_paths a session_photos después de migrar rutas.
-- 5. Implementar lógica transaccional de anulaciones/reembolsos y cálculos financieros.
-- 6. Probar RLS con dos usuarios y pruebas de acceso cruzado antes de producción.
-- 7. Añadir el backfill desde app_records solo después de inspeccionar su payload sin
--    exponer datos personales innecesarios.
