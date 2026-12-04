-- SKINLAB PRO V1 — PRUEBA CONTROLADA DE AISLAMIENTO RLS
-- Proyecto exclusivo: SKINLAB-PRO-DEV.
-- Ejecutar en SQL Editor. No usar en producción.
-- La transacción termina con ROLLBACK: no deja registros de prueba.
--
-- Usuarios de prueba creados en Auth:
-- A: b736cdb2-7f8d-4811-b30c-d82265aab3af
-- B: 5cedbabf-7353-4e9b-bb44-780582ab068b
--
-- IMPORTANTE:
-- Esta prueba simula el contexto JWT y cambia al rol authenticated.
-- Si SET LOCAL ROLE falla, DETENERSE y no eliminar esa línea ni ejecutar
-- el resto como postgres: eso invalidaría la prueba de RLS.

BEGIN;

-- A) Simular usuario A y crear un cliente ficticio.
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

-- Resultado esperado: 1
SELECT
  'A ve su propio registro (esperado 1)' AS prueba,
  count(*) AS resultado
FROM public.clients
WHERE id = 'a1000000-0000-4000-8000-000000000001';

-- B) Cambiar al usuario B. Debe ver cero registros de A.
SELECT set_config('request.jwt.claim.sub', '5cedbabf-7353-4e9b-bb44-780582ab068b', true);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"5cedbabf-7353-4e9b-bb44-780582ab068b","role":"authenticated"}',
  true
);

-- Resultado esperado: 0
SELECT
  'B no ve el registro de A (esperado 0)' AS prueba,
  count(*) AS resultado
FROM public.clients
WHERE id = 'a1000000-0000-4000-8000-000000000001';

-- B) Intento de insertar un registro atribuido a A.
-- Debe fallar por RLS. El SAVEPOINT permite continuar después del error.
SAVEPOINT intento_insercion_cruzada;
INSERT INTO public.clients (id, owner_id, full_name, status)
VALUES (
  'b2000000-0000-4000-8000-000000000002',
  'b736cdb2-7f8d-4811-b30c-d82265aab3af',
  'NO DEBE INSERTARSE',
  'active'
);
-- Si la sentencia anterior no falla, la política no está protegiendo
-- correctamente la inserción. Si falla, PostgreSQL aborta hasta el savepoint.
ROLLBACK TO SAVEPOINT intento_insercion_cruzada;
RELEASE SAVEPOINT intento_insercion_cruzada;

-- C) Volver a A. Debe seguir viendo su registro.
SELECT set_config('request.jwt.claim.sub', 'b736cdb2-7f8d-4811-b30c-d82265aab3af', true);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"b736cdb2-7f8d-4811-b30c-d82265aab3af","role":"authenticated"}',
  true
);

-- Resultado esperado: 1
SELECT
  'A conserva acceso a su registro (esperado 1)' AS prueba,
  count(*) AS resultado
FROM public.clients
WHERE id = 'a1000000-0000-4000-8000-000000000001';

-- Deshacer todos los datos temporales.
ROLLBACK;

-- NOTA SOBRE FOTOGRAFÍAS:
-- RLS de storage.objects no se valida solo consultando la tabla desde SQL.
-- La prueba definitiva requiere subir/leer un archivo usando sesiones
-- autenticadas de A y B desde la app o Supabase client, con archivos ficticios.
