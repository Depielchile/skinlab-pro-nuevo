-- SKINLAB PRO V1 — ESQUEMA INICIAL PARA BASE VACÍA
-- Destino exclusivo: proyecto Supabase SKINLAB-PRO-DEV.
-- NO ejecutar en SKINLAB-PRO (producción).
-- Esta migración crea estructura; no carga datos reales ni usuarios.
-- Revisar y probar en desarrollo antes de cualquier despliegue.

BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ---------------------------------------------------------------------------
-- 1. CLIENTES
-- ---------------------------------------------------------------------------
CREATE TABLE public.clients (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name text NOT NULL,
  first_name text,
  last_name text,
  phone text,
  email text,
  birth_date date,
  general_notes text,
  status text NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'archived')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT clients_id_owner_id_key UNIQUE (id, owner_id)
);

CREATE INDEX idx_clients_owner_name ON public.clients(owner_id, full_name);
CREATE INDEX idx_clients_owner_phone ON public.clients(owner_id, phone);

-- ---------------------------------------------------------------------------
-- 2. SERVICIOS Y PLANES
-- ---------------------------------------------------------------------------
CREATE TABLE public.services (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  name text NOT NULL,
  description text,
  price bigint NOT NULL DEFAULT 0 CHECK (price >= 0),
  duration_minutes integer CHECK (duration_minutes IS NULL OR duration_minutes >= 0),
  iva_mode text NOT NULL DEFAULT 'not_set'
    CHECK (iva_mode IN ('included', 'additional', 'exempt', 'not_set')),
  active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT services_id_owner_id_key UNIQUE (id, owner_id)
);

CREATE INDEX idx_services_owner_active ON public.services(owner_id, active);

CREATE TABLE public.treatment_plans (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  client_id uuid NOT NULL,
  service_id uuid,
  name text NOT NULL,
  description text,
  status text NOT NULL DEFAULT 'draft'
    CHECK (status IN ('draft', 'proposed', 'active', 'completed', 'cancelled', 'archived')),
  planned_sessions integer CHECK (planned_sessions IS NULL OR planned_sessions >= 0),
  currency text NOT NULL DEFAULT 'CLP',
  agreed_total_amount bigint CHECK (agreed_total_amount IS NULL OR agreed_total_amount >= 0),
  start_date date,
  end_date date,
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT treatment_plans_id_owner_id_key UNIQUE (id, owner_id),
  CONSTRAINT treatment_plans_client_owner_fkey
    FOREIGN KEY (client_id, owner_id) REFERENCES public.clients(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT treatment_plans_service_owner_fkey
    FOREIGN KEY (service_id, owner_id) REFERENCES public.services(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT treatment_plans_dates_check
    CHECK (end_date IS NULL OR start_date IS NULL OR end_date >= start_date)
);

CREATE INDEX idx_plans_owner_client ON public.treatment_plans(owner_id, client_id);
CREATE INDEX idx_plans_owner_status ON public.treatment_plans(owner_id, status);

-- ---------------------------------------------------------------------------
-- 3. SESIONES
-- ---------------------------------------------------------------------------
CREATE TABLE public.treatment_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  plan_id uuid NOT NULL,
  client_id uuid NOT NULL,
  session_number integer CHECK (session_number IS NULL OR session_number > 0),
  session_date timestamptz,
  status text NOT NULL DEFAULT 'completed'
    CHECK (status IN ('scheduled', 'completed', 'cancelled', 'no_show', 'voided')),
  procedure_notes text,
  response_reported text,
  professional_observations text,
  aftercare_instructions text,
  next_follow_up_at timestamptz,
  void_reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT treatment_sessions_id_owner_id_key UNIQUE (id, owner_id),
  CONSTRAINT treatment_sessions_plan_owner_fkey
    FOREIGN KEY (plan_id, owner_id) REFERENCES public.treatment_plans(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT treatment_sessions_client_owner_fkey
    FOREIGN KEY (client_id, owner_id) REFERENCES public.clients(id, owner_id) ON DELETE RESTRICT
);

CREATE UNIQUE INDEX idx_sessions_plan_number
  ON public.treatment_sessions(owner_id, plan_id, session_number)
  WHERE session_number IS NOT NULL;
CREATE INDEX idx_sessions_owner_client_date
  ON public.treatment_sessions(owner_id, client_id, session_date DESC);

-- ---------------------------------------------------------------------------
-- 4. EVALUACIONES Y CONDICIONES DECLARADAS
-- ---------------------------------------------------------------------------
CREATE TABLE public.assessments (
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
    FOREIGN KEY (client_id, owner_id) REFERENCES public.clients(id, owner_id) ON DELETE RESTRICT
);

CREATE TABLE public.assessment_health_conditions (
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  assessment_id uuid NOT NULL,
  condition_code text NOT NULL,
  condition_label_snapshot text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (assessment_id, condition_code),
  CONSTRAINT assessment_conditions_assessment_owner_fkey
    FOREIGN KEY (assessment_id, owner_id) REFERENCES public.assessments(id, owner_id) ON DELETE CASCADE
);

CREATE INDEX idx_assessments_owner_client_date
  ON public.assessments(owner_id, client_id, assessed_at DESC);

-- ---------------------------------------------------------------------------
-- 5. INGREDIENTES, PRODUCTOS Y SNAPSHOT DE USO POR SESIÓN
-- ---------------------------------------------------------------------------
CREATE TABLE public.ingredients (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  canonical_name text NOT NULL,
  category text,
  description text,
  reference_notes text,
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT ingredients_id_owner_id_key UNIQUE (id, owner_id)
);

CREATE INDEX idx_ingredients_owner_status ON public.ingredients(owner_id, status);

CREATE TABLE public.products (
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
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT products_id_owner_id_key UNIQUE (id, owner_id),
  CONSTRAINT products_ingredient_owner_fkey
    FOREIGN KEY (ingredient_id, owner_id) REFERENCES public.ingredients(id, owner_id) ON DELETE RESTRICT
);

CREATE INDEX idx_products_owner_status ON public.products(owner_id, status);

CREATE TABLE public.session_products (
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
    FOREIGN KEY (product_id, owner_id) REFERENCES public.products(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT session_products_ingredient_owner_fkey
    FOREIGN KEY (ingredient_id, owner_id) REFERENCES public.ingredients(id, owner_id) ON DELETE RESTRICT
);

CREATE INDEX idx_session_products_owner_session
  ON public.session_products(owner_id, treatment_session_id);

-- ---------------------------------------------------------------------------
-- 6. FOTOGRAFÍAS (METADATOS; ARCHIVOS EN BUCKET PRIVADO)
-- ---------------------------------------------------------------------------
CREATE TABLE public.session_photos (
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
  CONSTRAINT session_photos_client_owner_fkey
    FOREIGN KEY (client_id, owner_id) REFERENCES public.clients(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT session_photos_session_owner_fkey
    FOREIGN KEY (treatment_session_id, owner_id)
    REFERENCES public.treatment_sessions(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT session_photos_path_owner_unique UNIQUE (owner_id, storage_path)
);

CREATE INDEX idx_session_photos_owner_client
  ON public.session_photos(owner_id, client_id, created_at DESC);

-- ---------------------------------------------------------------------------
-- 7. PROTOCOLOS Y RUTINAS
-- ---------------------------------------------------------------------------
CREATE TABLE public.protocols (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  name text NOT NULL,
  description text,
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT protocols_id_owner_id_key UNIQUE (id, owner_id)
);

CREATE TABLE public.protocol_steps (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  protocol_id uuid NOT NULL,
  phase text NOT NULL
    CHECK (phase IN ('skin_prep', 'main_treatment', 'finishing_aftercare', 'custom')),
  step_name text NOT NULL,
  sort_order integer NOT NULL DEFAULT 0,
  product_or_active_notes text,
  duration_minutes integer CHECK (duration_minutes IS NULL OR duration_minutes >= 0),
  technique text,
  instructions text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT protocol_steps_protocol_owner_fkey
    FOREIGN KEY (protocol_id, owner_id) REFERENCES public.protocols(id, owner_id) ON DELETE CASCADE
);

CREATE INDEX idx_protocol_steps_owner_order ON public.protocol_steps(owner_id, protocol_id, sort_order);

CREATE TABLE public.routine_plans (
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
    FOREIGN KEY (client_id, owner_id) REFERENCES public.clients(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT routine_plans_dates_check
    CHECK (valid_until IS NULL OR valid_from IS NULL OR valid_until >= valid_from)
);

CREATE TABLE public.routine_steps (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  routine_plan_id uuid NOT NULL,
  time_of_day text NOT NULL DEFAULT 'other' CHECK (time_of_day IN ('AM', 'PM', 'other')),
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
    FOREIGN KEY (routine_plan_id, owner_id) REFERENCES public.routine_plans(id, owner_id) ON DELETE CASCADE
);

CREATE INDEX idx_routine_plans_owner_client ON public.routine_plans(owner_id, client_id, status);
CREATE INDEX idx_routine_steps_owner_order ON public.routine_steps(owner_id, routine_plan_id, sort_order);

-- ---------------------------------------------------------------------------
-- 8. AGENDA
-- ---------------------------------------------------------------------------
CREATE TABLE public.appointments (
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
    FOREIGN KEY (client_id, owner_id) REFERENCES public.clients(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT appointments_dates_check CHECK (ends_at > starts_at)
);

CREATE INDEX idx_appointments_owner_starts ON public.appointments(owner_id, starts_at);

-- ---------------------------------------------------------------------------
-- 9. PAGOS, AJUSTES Y VENTAS/CARGOS
-- ---------------------------------------------------------------------------
CREATE TABLE public.payments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  client_id uuid NOT NULL,
  plan_id uuid,
  amount bigint NOT NULL CHECK (amount > 0),
  payment_date timestamptz NOT NULL DEFAULT now(),
  payment_method text,
  reference text,
  notes text,
  status text NOT NULL DEFAULT 'posted' CHECK (status IN ('posted', 'voided')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT payments_id_owner_id_key UNIQUE (id, owner_id),
  CONSTRAINT payments_client_owner_fkey
    FOREIGN KEY (client_id, owner_id) REFERENCES public.clients(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT payments_plan_owner_fkey
    FOREIGN KEY (plan_id, owner_id) REFERENCES public.treatment_plans(id, owner_id) ON DELETE RESTRICT
);

CREATE INDEX idx_payments_owner_client_date ON public.payments(owner_id, client_id, payment_date DESC);
CREATE INDEX idx_payments_owner_plan ON public.payments(owner_id, plan_id);

CREATE TABLE public.payment_adjustments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  payment_id uuid NOT NULL,
  adjustment_type text NOT NULL CHECK (adjustment_type IN ('void', 'correction', 'refund')),
  amount bigint NOT NULL CHECK (amount > 0),
  reason text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT payment_adjustments_payment_owner_fkey
    FOREIGN KEY (payment_id, owner_id) REFERENCES public.payments(id, owner_id) ON DELETE RESTRICT
);

CREATE INDEX idx_payment_adjustments_owner_payment
  ON public.payment_adjustments(owner_id, payment_id);

CREATE TABLE public.finance_operations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  client_id uuid,
  treatment_plan_id uuid,
  description text NOT NULL,
  gross_amount bigint NOT NULL CHECK (gross_amount >= 0),
  tax_mode text NOT NULL DEFAULT 'not_set'
    CHECK (tax_mode IN ('included', 'additional', 'exempt', 'not_set')),
  tax_rate numeric(7,4) CHECK (tax_rate IS NULL OR tax_rate >= 0),
  tax_amount bigint CHECK (tax_amount IS NULL OR tax_amount >= 0),
  operation_date date NOT NULL DEFAULT CURRENT_DATE,
  status text NOT NULL DEFAULT 'valid' CHECK (status IN ('valid', 'voided')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT finance_operations_client_owner_fkey
    FOREIGN KEY (client_id, owner_id) REFERENCES public.clients(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT finance_operations_plan_owner_fkey
    FOREIGN KEY (treatment_plan_id, owner_id) REFERENCES public.treatment_plans(id, owner_id) ON DELETE RESTRICT
);

CREATE INDEX idx_finance_operations_owner_date
  ON public.finance_operations(owner_id, operation_date DESC);

-- ---------------------------------------------------------------------------
-- 10. CONFIGURACIÓN Y AUDITORÍA
-- ---------------------------------------------------------------------------
CREATE TABLE public.app_settings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
  business_display_name text,
  currency text NOT NULL DEFAULT 'CLP',
  tax_configuration jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.audit_log (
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

CREATE INDEX idx_audit_log_owner_entity
  ON public.audit_log(owner_id, entity_type, entity_id, created_at DESC);

-- ---------------------------------------------------------------------------
-- 11. updated_at automático
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

DO $$
DECLARE
  t text;
  tables text[] := ARRAY[
    'clients','services','treatment_plans','treatment_sessions','assessments',
    'ingredients','products','protocols','routine_plans','appointments',
    'payments','finance_operations','app_settings'
  ];
BEGIN
  FOREACH t IN ARRAY tables LOOP
    EXECUTE format('CREATE TRIGGER %I BEFORE UPDATE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.set_updated_at()', 'trg_' || t || '_updated_at', t);
  END LOOP;
END $$;

-- ---------------------------------------------------------------------------
-- 12. RLS y políticas de propietario
-- ---------------------------------------------------------------------------
DO $$
DECLARE
  t text;
  tables text[] := ARRAY[
    'clients','services','treatment_plans','treatment_sessions','assessments',
    'assessment_health_conditions','ingredients','products','session_products',
    'session_photos','protocols','protocol_steps','routine_plans','routine_steps',
    'appointments','payments','payment_adjustments','finance_operations','app_settings'
  ];
BEGIN
  FOREACH t IN ARRAY tables LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t);
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR ALL TO authenticated USING (owner_id = (SELECT auth.uid())) WITH CHECK (owner_id = (SELECT auth.uid()))',
      t || '_owner_access', t
    );
  END LOOP;
END $$;

-- Audit log: lectura solo del propietario. No permitir escritura directa desde
-- el navegador; las escrituras deberán pasar por funciones/operaciones auditadas.
ALTER TABLE public.audit_log ENABLE ROW LEVEL SECURITY;
CREATE POLICY audit_log_owner_read
  ON public.audit_log FOR SELECT TO authenticated
  USING (owner_id = (SELECT auth.uid()));

-- ---------------------------------------------------------------------------
-- 13. Bucket privado para fotos y políticas de acceso
-- ---------------------------------------------------------------------------
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'client-photos',
  'client-photos',
  false,
  10485760,
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY client_photos_select_owner
  ON storage.objects FOR SELECT TO authenticated
  USING (
    bucket_id = 'client-photos'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  );

CREATE POLICY client_photos_insert_owner
  ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'client-photos'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  );

CREATE POLICY client_photos_update_owner
  ON storage.objects FOR UPDATE TO authenticated
  USING (
    bucket_id = 'client-photos'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  )
  WITH CHECK (
    bucket_id = 'client-photos'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  );

CREATE POLICY client_photos_delete_owner
  ON storage.objects FOR DELETE TO authenticated
  USING (
    bucket_id = 'client-photos'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  );

COMMIT;

-- Fin de la migración inicial.
-- Pendiente antes de producción:
-- * probar aislamiento RLS con dos usuarios de prueba;
-- * probar upload/download/delete de fotos;
-- * implementar lógica transaccional de ajustes/anulaciones;
-- * implementar RPC/triggers de auditoría para acciones sensibles;
-- * revisar reglas de negocio y cálculos financieros;
-- * añadir catálogo inicial de condiciones y métodos de pago desde la app.
