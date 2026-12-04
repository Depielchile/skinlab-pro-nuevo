# SKINLAB PRO — Auditoría del esquema actual

Fecha: 2026-12-04
Rama de documentación: `reconstruccion-v1`
Repositorio: `Depielchile/skinlab-pro-nuevo`

## 1. Alcance y fuentes

Esta auditoría combina archivos SQL versionados en GitHub y consultas de metadatos ejecutadas por la propietaria en el SQL Editor de Supabase. Las consultas compartidas fueron de lectura. No se han modificado tablas ni datos mediante esta auditoría.

## 2. Tablas y columnas observadas

Se encontraron seis tablas en `public`, con 51 columnas:

### app_records (7)
- id uuid NOT NULL
- owner_id uuid NOT NULL
- record_type text NOT NULL
- record_id text NOT NULL
- payload jsonb NOT NULL
- created_at timestamptz NOT NULL
- updated_at timestamptz NOT NULL

### clients (7)
- id uuid NOT NULL
- owner_id uuid NOT NULL
- full_name text NOT NULL
- phone text nullable
- email text nullable
- birth_date date nullable
- notes text nullable
- created_at timestamptz NOT NULL

### payments (9)
- id uuid NOT NULL
- owner_id uuid NOT NULL
- client_id uuid NOT NULL
- plan_id uuid nullable
- amount numeric NOT NULL
- payment_date timestamptz NOT NULL
- payment_method text nullable
- notes text nullable
- created_at timestamptz NOT NULL

### services (9)
- id uuid NOT NULL
- owner_id uuid NOT NULL
- name text NOT NULL
- description text nullable
- price numeric NOT NULL
- duration_minutes integer nullable
- iva_mode text NOT NULL
- active boolean NOT NULL
- created_at timestamptz NOT NULL

### treatment_plans (11)
- id uuid NOT NULL
- owner_id uuid NOT NULL
- client_id uuid NOT NULL
- service_id uuid nullable
- name text NOT NULL
- status text NOT NULL
- start_date date nullable
- end_date date nullable
- notes text nullable
- created_at timestamptz NOT NULL

### treatment_sessions (8)
- id uuid
- owner_id uuid
- plan_id uuid
- session_number integer nullable
- session_date date nullable
- notes text nullable
- photo_paths ARRAY NOT NULL
- created_at timestamptz

## 3. Restricciones y relaciones confirmadas

### Identidad y propietario
- Las seis tablas tienen clave primaria `id`.
- El campo `owner_id` de las seis tablas referencia `auth.users(id)` con `ON DELETE CASCADE`.
- `clients`, `services` y `treatment_plans` tienen claves únicas compuestas `(id, owner_id)`.

### Relaciones entre tablas
- `treatment_plans(client_id, owner_id)` referencia `clients(id, owner_id)`.
- `treatment_plans(service_id, owner_id)` referencia `services(id, owner_id)`.
- `treatment_sessions(plan_id, owner_id)` referencia `treatment_plans(id, owner_id)`.
- `payments(client_id, owner_id)` referencia `clients(id, owner_id)`.
- `payments(plan_id, owner_id)` referencia `treatment_plans(id, owner_id)`.

Las relaciones entre entidades usan restricciones compuestas que refuerzan la coherencia de propietario. Las FK de clienta/plan/servicio no especifican cascada; el comportamiento observado es `NO ACTION`.

### CHECK constraints confirmadas
- `services.iva_mode`: valores permitidos `included`, `additional`, `exempt`.
- `payments.amount`: debe ser mayor que cero.
- `app_records.record_type`: valores permitidos `clients`, `assessments`, `treatments`, `protocols`, `routines`, `ingredients`, `appointments`, `payments`, `settings`.

## 4. Índices observados

Se encontraron índices para:
- Unicidad de `app_records(owner_id, record_type, record_id)`, clave primaria y consultas por propietario/tipo y fecha de actualización.
- Claves primarias y unicidad compuesta de clientas, servicios y planes.
- Búsqueda por propietario en clientas y servicios.
- Búsqueda de pagos por `(client_id, owner_id)`.
- Búsqueda de planes por `(client_id, owner_id)`.
- Búsqueda de sesiones por `(plan_id, owner_id)`.

No se debe agregar índices duplicados sin revisar consultas reales y planes de ejecución.

## 5. Seguridad RLS observada

RLS aparece habilitado en las seis tablas públicas: `app_records`, `clients`, `payments`, `services`, `treatment_plans`, `treatment_sessions`.

Cada tabla tiene una política `Private owner access`:
- Rol: `authenticated`.
- Comando: `ALL`.
- `USING`: `owner_id = auth.uid()` (en `app_records` aparece como `auth.uid() = owner_id`).
- `WITH CHECK`: la misma comparación de propietario.

Esto indica que las operaciones realizadas con el rol autenticado quedan limitadas a filas cuyo `owner_id` coincide con el usuario autenticado. RLS no está marcado como FORCE en estas tablas; eso no equivale a una exposición pública: los roles privilegiados y propietarios de tabla tienen comportamiento especial y deben mantenerse fuera del cliente.

### Storage de fotografías
Se observó un bucket:
- ID/nombre: `client-photos`.
- Público: `false` (privado).
- Límite de archivo: 10 MiB.
- MIME permitidos: JPEG, PNG y WebP.

Las políticas sobre `storage.objects` limitan operaciones al bucket `client-photos` y exigen que la primera carpeta de la ruta coincida con `auth.uid()`. Hay una política general `ALL` y políticas específicas para SELECT, INSERT, UPDATE y DELETE. Son redundantes en alcance, pero las condiciones observadas usan el mismo control de propietario; no se observó en este resultado una política más amplia que anule ese filtro.

No se verificó mediante prueba real la descarga/carga de archivos ni la emisión de URLs firmadas. Las fotografías son datos sensibles: mantener bucket privado y rutas no predecibles, y probar permisos con dos usuarios antes de producción.

## 6. Funciones y triggers observados

No se encontraron triggers definidos por el usuario en el esquema `public`.

Se observaron dos funciones en `public`:

### `save_skinlab_state(p_payload jsonb, p_expected_updated_at timestamptz)`
- Devuelve JSONB.
- Requiere `auth.uid()` no nulo.
- Lee/escribe el registro `settings/app-state` de `app_records` para el usuario autenticado.
- Usa bloqueo de fila y control de `updated_at` para detectar conflictos de concurrencia.
- No está marcada como `SECURITY DEFINER`.
- Sigue siendo parte de la arquitectura de estado JSON legado; no debe asumirse que la nueva app relacional la necesita.

### `rls_auto_enable()`
- Función de evento marcada `SECURITY DEFINER`.
- Su definición indica que habilita RLS automáticamente en tablas nuevas creadas en `public`.
- Debe conservarse y revisarse cuidadosamente antes de cambiarla; no modificar funciones de infraestructura como parte de una migración funcional sin una razón y pruebas específicas.

## 7. Lectura técnica y limitaciones

### Elementos existentes
- Ficha básica de clientas.
- Catálogo básico de servicios con precio, duración e IVA configurable.
- Planes, sesiones y pagos con relaciones entre sí.
- Separación de registros por propietario mediante RLS y claves compuestas.
- Bucket privado para fotografías.

### Elementos que faltan en las tablas observadas
- Evaluaciones estructuradas y condiciones declaradas.
- Entidad independiente para fotos y metadatos por sesión.
- Biblioteca relacional de activos e inventario de productos.
- Relación de productos/activos usados en cada sesión con snapshot histórico.
- Protocolos y pasos de protocolo.
- Rutinas y pasos de rutina.
- Citas/agenda.
- Ajustes de pagos, trazabilidad y auditoría de cambios.

`treatment_plans` tampoco muestra importe acordado ni cantidad planificada de sesiones. `treatment_sessions.photo_paths` almacena rutas como arreglo, sin entidad fotográfica propia.

Estas conclusiones describen las tablas inspeccionadas, no descartan que exista información funcional adicional dentro de `app_records.payload` o en sistemas externos.

## 8. Migraciones versionadas en GitHub

En `supabase/migrations` de la rama revisada aparecen `002_app_records.sql` y `003_atomic_sync.sql`; no aparece `001_*.sql`.

- `002_app_records.sql` crea `app_records`, almacena `payload jsonb` y establece RLS por propietario. Su comentario menciona tablas relacionales previas cuyo archivo de migración no está en la carpeta revisada.
- `003_atomic_sync.sql` crea/reemplaza `save_skinlab_state`, que guarda el estado completo en `app_records`.

No se ha confirmado que esos archivos versionados representen toda la historia de cambios aplicados al proyecto remoto.

## 9. Decisiones técnicas

1. No borrar ni reemplazar las seis tablas existentes.
2. No modificar `save_skinlab_state` ni `rls_auto_enable` en esta fase.
3. Mantener el bucket de fotos privado.
4. Aprovechar las tablas relacionales existentes donde sea seguro.
5. Diseñar tablas nuevas para las capacidades faltantes, con `owner_id`, FK compuestas y políticas RLS equivalentes.
6. Mantener pagos auditables: correcciones mediante ajustes/anulaciones trazables, no eliminación silenciosa.
7. Mantener snapshots de producto, marca, lote y datos relevantes usados en cada sesión.
8. Probar el esquema nuevo en un proyecto Supabase de desarrollo separado; no aplicar cambios directamente en producción.
9. Mantener entornos de desarrollo, demo y producción aislados.

## 10. Pendientes antes de generar/aplicar migraciones

- Confirmar el estado real de los datos existentes y su volumen, sin exportar datos personales innecesarios.
- Verificar que la aplicación actual usa las tablas relacionales o `app_records`, y cómo.
- Probar las políticas de RLS y Storage con usuarios de prueba.
- Diseñar y validar la migración relacional en Supabase de desarrollo.
- Preparar estrategia de backup, migración y rollback antes de cualquier cambio productivo.

## 11. Estado

- Inventario de tablas y columnas: realizado (6 tablas, 51 columnas).
- Relaciones, CHECK constraints e índices: inspección realizada.
- RLS de tablas públicas: inspección realizada.
- Storage: bucket privado y políticas inspeccionadas; pruebas funcionales pendientes.
- Funciones y triggers: inspección realizada.
- Modelo relacional V1: documentado en `MODELO-DE-DATOS-V1.md`.
- Migración relacional V1: no creada ni ejecutada.
- Cambios realizados en Supabase durante esta auditoría: ninguno.
