-- SKINLAB PRO — Diagnóstico consolidado de solo lectura
-- Ejecutar una sola vez en Supabase SQL Editor.
-- Devuelve una única fila JSON con metadatos. No lee filas de clientas ni modifica objetos/datos.

SELECT jsonb_pretty(jsonb_build_object(
  'rls_tables', COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'schema', n.nspname,
      'table', c.relname,
      'rls_enabled', c.relrowsecurity,
      'rls_forced', c.relforcerowsecurity
    ) ORDER BY n.nspname, c.relname)
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname IN ('public', 'storage') AND c.relkind = 'r'
  ), '[]'::jsonb),

  'policies', COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'schema', schemaname,
      'table', tablename,
      'name', policyname,
      'permissive', permissive,
      'roles', roles,
      'command', cmd,
      'using', qual,
      'with_check', with_check
    ) ORDER BY schemaname, tablename, policyname)
    FROM pg_policies
    WHERE schemaname IN ('public', 'storage')
  ), '[]'::jsonb),

  'check_constraints', COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'table', c.conrelid::regclass::text,
      'name', c.conname,
      'definition', pg_get_constraintdef(c.oid, true)
    ) ORDER BY c.conrelid::regclass::text, c.conname)
    FROM pg_constraint c
    WHERE c.contype = 'c' AND c.connamespace = 'public'::regnamespace
  ), '[]'::jsonb),

  'foreign_keys', COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'table', c.conrelid::regclass::text,
      'name', c.conname,
      'definition', pg_get_constraintdef(c.oid, true),
      'on_delete', CASE c.confdeltype
        WHEN 'a' THEN 'NO ACTION' WHEN 'r' THEN 'RESTRICT'
        WHEN 'c' THEN 'CASCADE' WHEN 'n' THEN 'SET NULL'
        WHEN 'd' THEN 'SET DEFAULT' END,
      'on_update', CASE c.confupdtype
        WHEN 'a' THEN 'NO ACTION' WHEN 'r' THEN 'RESTRICT'
        WHEN 'c' THEN 'CASCADE' WHEN 'n' THEN 'SET NULL'
        WHEN 'd' THEN 'SET DEFAULT' END
    ) ORDER BY c.conrelid::regclass::text, c.conname)
    FROM pg_constraint c
    WHERE c.contype = 'f' AND c.connamespace = 'public'::regnamespace
  ), '[]'::jsonb),

  'indexes', COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'schema', schemaname,
      'table', tablename,
      'name', indexname,
      'definition', indexdef
    ) ORDER BY tablename, indexname)
    FROM pg_indexes
    WHERE schemaname = 'public'
  ), '[]'::jsonb),

  'triggers', COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'schema', event_object_schema,
      'table', event_object_table,
      'name', trigger_name,
      'event', event_manipulation,
      'timing', action_timing,
      'definition', action_statement
    ) ORDER BY event_object_table, trigger_name, event_manipulation)
    FROM information_schema.triggers
    WHERE event_object_schema = 'public'
  ), '[]'::jsonb),

  'public_routines', COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'name', p.proname,
      'arguments', pg_get_function_identity_arguments(p.oid),
      'result', pg_get_function_result(p.oid),
      'security_definer', p.prosecdef,
      'definition', pg_get_functiondef(p.oid)
    ) ORDER BY p.proname)
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
  ), '[]'::jsonb),

  'storage_buckets', COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'id', id,
      'name', name,
      'public', public,
      'file_size_limit', file_size_limit,
      'allowed_mime_types', allowed_mime_types
    ) ORDER BY name)
    FROM storage.buckets
  ), '[]'::jsonb)
)) AS supabase_diagnostic;
