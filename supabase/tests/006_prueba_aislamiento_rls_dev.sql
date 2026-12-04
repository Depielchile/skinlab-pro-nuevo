-- SKINLAB PRO V1 — PRUEBA RLS CONSOLIDADA (DOS USUARIOS)
-- Ejecutar SOLO en SKINLAB-PRO-DEV, nunca en producción.
-- Crea un cliente ficticio bajo A, prueba A y B, muestra UNA sola tabla
-- de resultados y revierte todos los cambios con ROLLBACK.
--
-- A: b736cdb2-7f8d-4811-b30c-d82265aab3af
-- B: 5cedbabf-7353-4e9b-bb44-780582ab068b
--
-- Si SET LOCAL ROLE authenticated falla, detenerse. No quitar esa línea.
-- La tabla temporal solo recopila resultados de esta sesión; no es persistente.

BEGIN;

CREATE TEMP TABLE rls_test_results (
  orden integer PRIMARY KEY,
  prueba text NOT NULL,
  resultado integer NOT NULL,
  esperado integer NOT NULL,
  correcto boolean NOT NULL
) ON COMMIT DROP;

GRANT INSERT ON TABLE pg_temp.rls_test_results TO authenticated;

-- Crear el registro ficticio como A, sujeto a RLS.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', 'b736cdb2-7f8d-4811-b30c-d82265aab3af', true);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"b736cdb2-7f8d-4811-b30c-d82265aab3af","role":"authenticated"}',
  true
);

INSERT INTO public.clients (id, owner_id, full_name, first_name, last_name, status)
VALUES (
  'a1000000-0000-4000-8000-000000000001',
  'b736cdb2-7f8d-4811-b30c-d82265aab3af',
  'CLIENTE FICTICIO RLS A',
  'CLIENTE',
  'PRUEBA A',
  'active'
);

-- Prueba 1: A debe ver su propio registro (1).
WITH check_result AS (
  SELECT count(*)::integer AS n
  FROM public.clients
  WHERE id = 'a1000000-0000-4000-8000-000000000001'
)
INSERT INTO pg_temp.rls_test_results
SELECT 1, 'A ve su propio registro', n, 1, n = 1 FROM check_result;

-- Cambiar al usuario B dentro de la misma transacción.
SELECT set_config('request.jwt.claim.sub', '5cedbabf-7353-4e9b-bb44-780582ab068b', true);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"5cedbabf-7353-4e9b-bb44-780582ab068b","role":"authenticated"}',
  true
);

-- Prueba 2: B no debe ver el registro de A (0).
WITH check_result AS (
  SELECT count(*)::integer AS n
  FROM public.clients
  WHERE id = 'a1000000-0000-4000-8000-000000000001'
)
INSERT INTO pg_temp.rls_test_results
SELECT 2, 'B no ve el registro de A', n, 0, n = 0 FROM check_result;

-- Prueba 3: B no debe poder modificar el registro de A (0 filas).
WITH changed AS (
  UPDATE public.clients
  SET full_name = 'B NO DEBE MODIFICAR A'
  WHERE id = 'a1000000-0000-4000-8000-000000000001'
  RETURNING id
),
check_result AS (
  SELECT count(*)::integer AS n FROM changed
)
INSERT INTO pg_temp.rls_test_results
SELECT 3, 'B no puede modificar el registro de A', n, 0, n = 0
FROM check_result;

-- Volver al usuario A.
SELECT set_config('request.jwt.claim.sub', 'b736cdb2-7f8d-4811-b30c-d82265aab3af', true);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"b736cdb2-7f8d-4811-b30c-d82265aab3af","role":"authenticated"}',
  true
);

-- Prueba 4: A sigue viendo el registro y conserva el nombre original.
WITH check_result AS (
  SELECT count(*)::integer AS n
  FROM public.clients
  WHERE id = 'a1000000-0000-4000-8000-000000000001'
    AND full_name = 'CLIENTE FICTICIO RLS A'
)
INSERT INTO pg_temp.rls_test_results
SELECT 4, 'A conserva acceso y el dato original', n, 1, n = 1
FROM check_result;

-- Salir del rol authenticated para leer la tabla temporal.
RESET ROLE;

-- UNA SOLA TABLA DE RESULTADOS.
SELECT orden, prueba, resultado, esperado, correcto
FROM pg_temp.rls_test_results
ORDER BY orden;

-- Revierte el cliente ficticio y elimina la tabla temporal al cerrar.
ROLLBACK;

-- Límite de esta prueba:
-- No valida Storage. La prueba de fotos requiere operaciones reales de
-- subida/lectura con sesiones autenticadas de A y B desde la aplicación.
