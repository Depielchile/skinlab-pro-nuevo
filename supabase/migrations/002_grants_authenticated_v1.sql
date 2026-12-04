-- SKINLAB PRO V1 — PRIVILEGIOS SQL MINIMOS PARA authenticated
-- Aplicar exclusivamente en SKINLAB-PRO-DEV.
-- Complementa RLS; no sustituye ni elimina las políticas existentes.
-- No concede DELETE. Las bajas deben gestionarse mediante estados/archivo
-- y los ajustes financieros mediante operaciones trazables.

BEGIN;

GRANT USAGE ON SCHEMA public TO authenticated;

GRANT SELECT, INSERT, UPDATE ON TABLE
  public.app_settings,
  public.appointments,
  public.assessment_health_conditions,
  public.assessments,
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
TO authenticated;

GRANT SELECT ON TABLE public.audit_log TO authenticated;

COMMIT;

-- Verificación: debe mostrar SELECT, INSERT y UPDATE para las 19 tablas
-- operativas, y solo SELECT para audit_log.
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
