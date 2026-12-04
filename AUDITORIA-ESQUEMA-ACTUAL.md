# SKINLAB PRO — Auditoría del esquema actual

Fecha: 2026-12-04
Rama de documentación: `reconstruccion-v1`
Repositorio: `Depielchile/skinlab-pro-nuevo`

## 1. Alcance y fuentes

Esta auditoría combina:
- Revisión de los archivos SQL versionados en GitHub en la rama `reconstruccion-v1`.
- Inventario de tablas y columnas consultado por la propietaria directamente en el SQL Editor del proyecto Supabase SKINLAB-PRO y compartido en la conversación.

La inspección de columnas es de solo lectura. No se han modificado tablas ni datos mediante esta auditoría.

## 2. Tablas encontradas en Supabase

La consulta de `information_schema.tables` devolvió seis tablas de tipo BASE TABLE en el esquema `public`:

1. `app_records`
2. `clients`
3. `payments`
4. `services`
5. `treatment_plans`
6. `treatment_sessions`

## 3. Columnas observadas

### app_records (7)
- id: uuid, NOT NULL
- owner_id: uuid, NOT NULL
- record_type: text, NOT NULL
- record_id: text, NOT NULL
- payload: jsonb, NOT NULL
- created_at: timestamp with time zone, NOT NULL
- updated_at: timestamp with time zone, NOT NULL

### clients (7)
- id: uuid, NOT NULL
- owner_id: uuid, NOT NULL
- full_name: text, NOT NULL
- phone: text, nullable
- email: text, nullable
- birth_date: date, nullable
- notes: text, nullable
- created_at: timestamp with time zone, NOT NULL

### payments (9)
- id: uuid, NOT NULL
- owner_id: uuid, NOT NULL
- client_id: uuid, NOT NULL
- plan_id: uuid, nullable
- amount: numeric, NOT NULL
- payment_date: timestamp with time zone, NOT NULL
- payment_method: text, nullable
- notes: text, nullable
- created_at: timestamp with time zone, NOT NULL

### services (9)
- id: uuid, NOT NULL
- owner_id: uuid, NOT NULL
- name: text, NOT NULL
- description: text, nullable
- price: numeric, NOT NULL
- duration_minutes: integer, nullable
- iva_mode: text, NOT NULL
- active: boolean, NOT NULL
- created_at: timestamp with time zone, NOT NULL

### treatment_plans (11)
- id: uuid, NOT NULL
- owner_id: uuid, NOT NULL
- client_id: uuid, NOT NULL
- service_id: uuid, nullable
- name: text, NOT NULL
- status: text, NOT NULL
- start_date: date, nullable
- end_date: date, nullable
- notes: text, nullable
- created_at: timestamp with time zone, NOT NULL

### treatment_sessions (8)
- id: uuid, NOT NULL
- owner_id: uuid, NOT NULL
- plan_id: uuid, NOT NULL
- session_number: integer, nullable
- session_date: date, nullable
- notes: text, nullable
- photo_paths: ARRAY, NOT NULL
- created_at: timestamp with time zone, NOT NULL

Total observado: 51 columnas en seis tablas.

## 4. Lectura técnica inicial

### Elementos que ya existen
- Ficha básica de clientas.
- Catálogo básico de servicios con precio, duración e indicador `iva_mode`.
- Planes de tratamiento vinculados a clienta y opcionalmente a un servicio.
- Sesiones vinculadas a planes.
- Pagos vinculados a clienta y opcionalmente a plan.
- Campo de propietario `owner_id` en todas las tablas observadas.

### Limitaciones visibles en las columnas
- `clients` mantiene una ficha básica; no se observan campos estructurados para evaluaciones, antecedentes declarados, alergias, medicamentos ni consentimientos.
- `treatment_plans` no muestra un campo de importe acordado ni cantidad planificada de sesiones.
- `treatment_sessions` almacena `photo_paths` como arreglo; no se observa una entidad separada de fotografías con tipo, fecha, notas y relación propia.
- No aparecen tablas dedicadas a productos, ingredientes/activos, detalle de productos usados en sesión, protocolos, pasos de protocolo, rutinas, pasos de rutina, citas o auditoría.
- `payments.amount` y `services.price` son `numeric`; hay que revisar precisión, restricciones y reglas de cálculo antes de diseñar reportes.
- `app_records.payload` es JSONB y debe tratarse como almacenamiento legado mientras se migra funcionalidad al modelo relacional.

Estas son limitaciones del inventario de columnas observado; no prueban que no existan funciones o estructuras adicionales fuera de las seis tablas listadas.

## 5. Migraciones versionadas en GitHub

En la carpeta `supabase/migrations` de la rama revisada aparecen:
- `002_app_records.sql`
- `003_atomic_sync.sql`

No aparece un archivo `001_*.sql` en esa carpeta.

### 002_app_records.sql
- Crea `public.app_records`.
- Guarda el contenido principal en `payload jsonb`.
- Activa RLS y crea una política de acceso por `owner_id`.
- El comentario menciona cinco tablas relacionales creadas previamente, pero el archivo correspondiente no está presente en la carpeta revisada.

### 003_atomic_sync.sql
- Crea o reemplaza `public.save_skinlab_state`.
- Guarda el estado completo recibido como JSON dentro de `app_records` en el registro `settings/app-state`.
- Compara `updated_at` para detectar cambios concurrentes.
- No sustituye el modelo relacional necesario para los módulos de SKINLAB PRO V1.

## 6. Lo que todavía NO sabemos

El inventario de columnas no muestra:
- Claves primarias y foráneas realmente declaradas.
- Restricciones CHECK y UNIQUE.
- Índices.
- Políticas RLS efectivamente instaladas en cada tabla.
- Triggers.
- Funciones existentes en la base.
- Buckets y políticas de Storage.
- Si hay filas reales, volumen de datos o registros JSON que deban migrarse.

Tampoco confirma la correspondencia exacta entre las migraciones versionadas y el estado actual de la base remota.

## 7. Decisión técnica

1. No borrar ni reemplazar las seis tablas existentes.
2. No ejecutar todavía migraciones de escritura en el proyecto Supabase actual.
3. Diseñar extensiones relacionales que aprovechen las tablas existentes donde resulte seguro.
4. Añadir tablas para evaluaciones, condiciones declaradas, fotos, catálogo de activos/productos, productos por sesión, protocolos, rutinas, agenda y auditoría según el alcance aprobado.
5. Definir una estrategia de snapshots para preservar datos históricos de productos y pagos.
6. Preparar y probar la migración primero en un proyecto Supabase de desarrollo separado.
7. Mantener demo, desarrollo y producción aislados.

## 8. Siguiente inspección de solo lectura

Antes de generar SQL ejecutable, consultar:
- PK/FK y restricciones.
- Políticas RLS por tabla.
- Triggers y funciones relevantes.
- Buckets de Storage.

Solo después se puede decidir cómo extender el esquema sin romper las relaciones existentes.

## 9. Estado

- Inventario de tablas: realizado.
- Inventario de columnas: realizado (51 columnas).
- Revisión de relaciones y restricciones: pendiente.
- Revisión de RLS: pendiente.
- Revisión de Storage y funciones: pendiente.
- Diseño relacional: documentado en `MODELO-DE-DATOS-V1.md`.
- Migración relacional V1: no creada ni ejecutada.
- Cambios en Supabase durante esta auditoría: ninguno.
