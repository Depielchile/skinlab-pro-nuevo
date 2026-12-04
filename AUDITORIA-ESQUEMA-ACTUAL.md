# SKINLAB PRO — Auditoría del esquema actual

Fecha: 2026-12-04
Rama de documentación: `reconstruccion-v1`
Repositorio: `Depielchile/skinlab-pro-nuevo`

## 1. Alcance y fuentes

Esta auditoría combina:
- Revisión de los archivos SQL versionados en GitHub en la rama `reconstruccion-v1`.
- Inventario de tablas y columnas consultado por la propietaria directamente en el SQL Editor del proyecto Supabase SKINLAB-PRO y compartido en la conversación.
- Inventario de restricciones y claves consultado mediante `pg_constraint` y compartido por la propietaria.

Todas las consultas ejecutadas hasta ahora son de lectura. No se han modificado tablas ni datos mediante esta auditoría.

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
- id uuid NOT NULL
- owner_id uuid NOT NULL
- plan_id uuid NOT NULL
- session_number integer nullable
- session_date date nullable
- notes text nullable
- photo_paths ARRAY NOT NULL
- created_at timestamptz NOT NULL

## 3. Restricciones y relaciones confirmadas

La consulta sobre `pg_constraint` confirma las siguientes claves y restricciones:

### Identidad y propietario
- `clients.id`, `services.id`, `treatment_plans.id`, `treatment_sessions.id`, `payments.id` y `app_records.id` son claves primarias.
- `clients.owner_id`, `services.owner_id`, `treatment_plans.owner_id`, `treatment_sessions.owner_id`, `payments.owner_id` y `app_records.owner_id` tienen FK hacia `auth.users.id`.
- `clients` y `services` tienen restricción UNIQUE compuesta `(id, owner_id)`.
- `treatment_plans` tiene restricción UNIQUE compuesta `(id, owner_id)`.

### Relaciones entre tablas
- `treatment_plans(client_id, owner_id)` referencia `clients(id, owner_id)`.
- `treatment_plans(service_id, owner_id)` referencia `services(id, owner_id)`.
- `treatment_sessions(plan_id, owner_id)` referencia `treatment_plans(id, owner_id)`.
- `payments(client_id, owner_id)` referencia `clients(id, owner_id)`.
- `payments(plan_id, owner_id)` referencia `treatment_plans(id, owner_id)`.

Estas claves compuestas refuerzan que una fila no pueda enlazarse con una clienta, servicio o plan de otro propietario.

### Restricciones CHECK observadas
- `services.iva_mode` tiene una restricción CHECK llamada `services_iva_mode_check`.
- `payments.amount` tiene una restricción CHECK llamada `payments_amount_check`.
- `app_records.record_type` tiene una restricción CHECK llamada `app_records_record_type_check`.

No se ha consultado todavía el texto de las expresiones CHECK; por tanto, no se afirma cuáles son sus valores permitidos.

## 4. Lectura técnica inicial

### Elementos que ya existen
- Ficha básica de clientas.
- Catálogo básico de servicios con precio, duración e indicador `iva_mode`.
- Planes de tratamiento vinculados a clienta y opcionalmente a un servicio.
- Sesiones vinculadas a planes.
- Pagos vinculados a clienta y opcionalmente a plan.
- Claves compuestas para validar coherencia de propietario en las relaciones principales.

### Limitaciones visibles
- `clients` mantiene una ficha básica; no se observan campos estructurados para evaluaciones, antecedentes declarados, alergias, medicamentos ni consentimientos.
- `treatment_plans` no muestra un campo de importe acordado ni cantidad planificada de sesiones.
- `treatment_sessions` almacena `photo_paths` como arreglo; no se observa una entidad separada de fotografías con tipo, fecha, notas y relación propia.
- No aparecen tablas dedicadas a productos, ingredientes/activos, detalle de productos usados en sesión, protocolos, pasos de protocolo, rutinas, pasos de rutina, citas o auditoría.
- `payments.amount` y `services.price` son `numeric`; hay que revisar precisión y reglas de cálculo antes de diseñar reportes.
- `app_records.payload` es JSONB y debe tratarse como almacenamiento legado mientras se migra funcionalidad al modelo relacional.

Estas son limitaciones del inventario observado; no prueban que no existan funciones o estructuras adicionales fuera de las seis tablas listadas.

## 5. Migraciones versionadas en GitHub

En la carpeta `supabase/migrations` de la rama revisada aparecen:
- `002_app_records.sql`
- `003_atomic_sync.sql`

No aparece un archivo `001_*.sql` en esa carpeta.

### 002_app_records.sql
Crea `public.app_records`, almacena contenido principal en `payload jsonb`, activa RLS y crea una política por propietario. El comentario menciona cinco tablas relacionales creadas previamente, pero el archivo correspondiente no está presente en la carpeta revisada.

### 003_atomic_sync.sql
Crea o reemplaza `public.save_skinlab_state`, que guarda el estado completo recibido como JSON dentro de `app_records` en el registro `settings/app-state` y compara `updated_at` para detectar cambios concurrentes. No sustituye el modelo relacional necesario para V1.

## 6. Lo que todavía NO sabemos

El inventario actual no muestra:
- Texto de las expresiones CHECK.
- Índices adicionales.
- Políticas RLS efectivamente instaladas en cada tabla.
- Triggers.
- Funciones existentes en la base.
- Buckets y políticas de Storage.
- Si hay filas reales, volumen de datos o registros JSON que deban migrarse.
- Reglas ON DELETE/ON UPDATE de las claves foráneas.

Tampoco confirma la correspondencia exacta entre las migraciones versionadas y el estado remoto.

## 7. Decisión técnica

1. No borrar ni reemplazar las seis tablas existentes.
2. No ejecutar todavía migraciones de escritura en el proyecto Supabase actual.
3. Diseñar extensiones relacionales que aprovechen las tablas existentes donde resulte seguro.
4. Añadir tablas para evaluaciones, condiciones declaradas, fotos, catálogo de activos/productos, productos por sesión, protocolos, rutinas, agenda y auditoría según el alcance aprobado.
5. Definir snapshots para preservar datos históricos de productos y reglas de pagos.
6. Preparar y probar la migración primero en un proyecto Supabase de desarrollo separado.
7. Mantener demo, desarrollo y producción aislados.

## 8. Siguiente inspección de solo lectura

Antes de generar SQL ejecutable, consultar:
- Políticas RLS por tabla.
- Expresiones CHECK y acciones ON DELETE/ON UPDATE.
- Triggers y funciones relevantes.
- Buckets de Storage.

## 9. Estado

- Inventario de tablas: realizado.
- Inventario de columnas: realizado (51 columnas).
- Relaciones y restricciones: inspección inicial realizada.
- RLS: pendiente.
- Storage y funciones: pendiente.
- Diseño relacional: documentado en `MODELO-DE-DATOS-V1.md`.
- Migración relacional V1: no creada ni ejecutada.
- Cambios en Supabase durante esta auditoría: ninguno.
