-- SKINLAB PRO V1 — Verificación post-migración (SOLO LECTURA)
-- Ejecutar en el SQL Editor del proyecto Supabase DE DESARROLLO,
-- después de aplicar 004_skinlab_relational_v1_DRAFT.sql allí.
-- No consulta registros de clientas ni modifica objetos/datos.

WITH expected_tables(table_name) AS (
  VALUES
    ('assessments'),
    ('assessment_health_conditions'),
    ('ingredients'),
    ('products'),
    ('session_products'),
    ('session_photos'),
    ('protocols'),
    ('protocol_steps'),
    ('routine_plans'),
    ('routine_steps'),
    ('appointments'),
    ('payment_adjustments'),
    ('finance_operations'),
    ('app_settings'),
    ('audit_log')
),
table_check AS (
  SELECT
    e.table_name,
    (c.oid IS NOT NULL) AS exists,
    COALESCE(c.relrowsecurity, false) AS rls_enabled
  FROM expected_tables e
  LEFT JOIN pg_class c
    ON c.relname = e.table_name
   AND c.relnamespace = 'public'::regnamespace
   AND c.relkind = 'r'
),
policy_check AS (
  SELECT
    t.table_name,
    EXISTS (
      SELECT 1
      FROM pg_policies p
      WHERE p.schemaname = 'public'
        AND p.tablename = t.table_name
        AND p.policyname = t.table_name || '_owner_access'
        AND p.roles @> ARRAY['authenticated']::name[]
        AND p.cmd = 'ALL'
        AND p.qual ILIKE '%auth.uid%'
        AND p.with_check ILIKE '%auth.uid%'
    ) AS owner_policy_ok
  FROM table_check t
),
fk_check AS (
  SELECT
    conrelid::regclass::text AS table_name,
    conname AS constraint_name,
    pg_get_constraintdef(oid, true) AS definition
  FROM pg_constraint
  WHERE contype = 'f'
    AND connamespace = 'public'::regnamespace
)
SELECT jsonb_pretty(jsonb_build_object(
  'tables', (
    SELECT jsonb_agg(jsonb_build_object(
      'table', t.table_name,
      'exists', t.exists,
      'rls_enabled', t.rls_enabled,
      'owner_policy_ok', p.owner_policy_ok,
      'status', CASE
        WHEN t.exists AND t.rls_enabled AND p.owner_policy_ok THEN 'OK'
        ELSE 'REVIEW'
      END
    ) ORDER BY t.table_name)
    FROM table_check t
    JOIN policy_check p USING (table_name)
  ),
  'foreign_keys', COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'table', f.table_name,
      'constraint', f.constraint_name,
      'definition', f.definition
    ) ORDER BY f.table_name, f.constraint_name)
    FROM fk_check f
    WHERE f.table_name LIKE 'public.%'
  ), '[]'::jsonb),
  'photo_bucket', (
    SELECT jsonb_build_object(
      'exists', EXISTS (
        SELECT 1 FROM storage.buckets WHERE id = 'client-photos'
      ),
      'is_private', (
        SELECT NOT public FROM storage.buckets WHERE id = 'client-photos'
      )
    )
  )
)) AS post_migration_check;
