-- SKINLAB PRO V1 — RETIRAR PRIVILEGIOS EXCESIVOS
-- Aplicar exclusivamente en SKINLAB-PRO-DEV.
-- Mantiene SELECT/INSERT/UPDATE en tablas operativas y SELECT en audit_log.
-- Retira DELETE, TRUNCATE, REFERENCES y TRIGGER del rol authenticated.

BEGIN;

REVOKE DELETE, TRUNCATE, REFERENCES, TRIGGER ON TABLE
  public.app_settings,
  public.appointments,
  public.assessment_health_conditions,
  public.assessments,
  public.audit_log,
  public.clients,
  public.finance_operations,
  public.ingredients,
  public.payment_adjustments,
  public.payments,
  public.products,
  public.protocol_steps,
  public.protocols,
  public.routine_plans,
  public.routine_steps,
  public.services,
  public.session_photos,
  public.session_products,
  public.treatment_plans,
  public.treatment_sessions
FROM authenticated;

COMMIT;

-- Verificación: esperado en tablas operativas: INSERT, SELECT, UPDATE.
-- En audit_log: SELECT solamente.
SELECT
  table_name,
  privilege_type
FROM information_schema.role_table_grants
WHERE grantee = 'authenticated'
  AND table_schema = 'public'
  AND table_name IN (
    'app_settings','appointments','assessment_health_conditions','assessments',
    'audit_log','clients','finance_operations','ingredients','payment_adjustments',
    'payments','products','protocol_steps','protocols','routine_plans','routine_steps',
    'services','session_photos','session_products','treatment_plans','treatment_sessions'
  )
ORDER BY table_name, privilege_type;
