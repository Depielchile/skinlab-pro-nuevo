# SKINLAB PRO — Auditoría preliminar del esquema actual

Fecha: 2026-12-04
Rama revisada: `reconstruccion-v1`
Repositorio: `Depielchile/skinlab-pro-nuevo`

## Alcance

Se revisaron los documentos funcionales y el contenido de la carpeta `supabase/migrations` de la rama. Esta revisión es documental; no se accedió al panel de Supabase ni se consultó el esquema remoto. Por tanto, no confirma qué tablas existen actualmente en el proyecto Supabase conectado.

## Hallazgos comprobados en GitHub

### Migraciones presentes

En `supabase/migrations` aparecen:
- `002_app_records.sql`
- `003_atomic_sync.sql`

No aparece un archivo `001_*.sql` en esa carpeta de la rama revisada.

### Qué hace 002_app_records.sql

- Crea `public.app_records`.
- Guarda registros por propietario y tipo.
- El contenido principal se almacena en una columna `payload jsonb`.
- Activa RLS y agrega una política que limita el acceso al propietario autenticado.
- La lista de tipos incluye clientes, evaluaciones, tratamientos, protocolos, rutinas, ingredientes, agenda, pagos y configuración.

La migración incluye el comentario de que no elimina ni modifica cinco tablas relacionales creadas anteriormente, pero el archivo de migración que permitiría identificar esas tablas no está presente en la carpeta revisada.

### Qué hace 003_atomic_sync.sql

- Crea o reemplaza la función `public.save_skinlab_state`.
- La función guarda el estado completo recibido como JSON dentro del registro `settings/app-state` de `app_records`.
- Compara `updated_at` para detectar que otro dispositivo haya guardado cambios antes.
- No constituye por sí misma un modelo relacional para clientes, sesiones, productos o pagos.

## Riesgos y límites

1. No es seguro inferir el esquema remoto a partir de estos dos archivos.
2. No se puede afirmar que las cinco tablas mencionadas por 002 estén presentes o ausentes en Supabase.
3. La estrategia de guardar el estado completo como JSON puede ser útil para prototipos, pero no satisface el diseño relacional y la trazabilidad que requiere SKINLAB PRO V1.
4. No debemos borrar ni modificar `app_records`, `save_skinlab_state` ni las tablas existentes durante esta etapa.
5. No se debe ejecutar una migración nueva en el proyecto real hasta conocer su esquema y disponer de un proyecto de desarrollo separado.

## Decisión técnica propuesta

- Mantener las migraciones existentes intactas como legado.
- No reutilizar `app_records` como almacenamiento principal de la nueva aplicación.
- Crear el esquema relacional V1 en una base Supabase de desarrollo independiente.
- Mantener demo y producción también separadas.
- Verificar las tablas reales, políticas RLS, funciones, buckets y usuarios del proyecto antes de planificar cualquier migración o transición.
- Probar aislamiento de datos con dos cuentas ficticias antes de usar información real.

## Próximo paso técnico

Antes de redactar una migración ejecutable, confirmar el inventario del proyecto Supabase de desarrollo: tablas y columnas, restricciones, políticas RLS, funciones, buckets de Storage y configuración de autenticación. La inspección debe ser de solo lectura. No pegar claves secretas ni enlaces de recuperación de contraseña en el chat.

## Estado

- Auditoría documental: realizada.
- Esquema relacional: especificado en `MODELO-DE-DATOS-V1.md`.
- Migración relacional SQL: todavía no creada ni ejecutada.
- Supabase de producción: sin cambios realizados por esta auditoría.
