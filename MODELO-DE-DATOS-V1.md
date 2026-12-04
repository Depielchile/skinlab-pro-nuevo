# SKINLAB PRO — Modelo de datos V1

Estado: diseño propuesto para revisión. Este documento NO aplica cambios a Supabase, no modifica la aplicación publicada y no contiene datos reales de pacientes.

## 1. Principios

- Una cuenta administradora en V1. El esquema incluye `owner_id` donde corresponda para permitir separar datos por profesional en una futura versión.
- Datos relacionales; no guardar toda la aplicación dentro de un único JSON.
- Integridad referencial entre clientes, evaluaciones, planes, sesiones, productos, pagos y agenda.
- Los datos clínicos/cosméticos y las fotografías son privados.
- Mantener trazabilidad: no borrar silenciosamente sesiones ni movimientos de dinero.
- Las sesiones conservan una fotografía histórica de los productos y lotes usados, aunque después cambie la ficha maestra.
- Entorno de demostración separado, con datos ficticios y sin acceso a la base real.

## 2. Entidades y campos principales

### profiles
Cuenta profesional propietaria.
- id (UUID, PK; coincide con auth.users.id)
- display_name
- business_name
- created_at, updated_at

V1: una cuenta administradora. No crear roles ni flujos de invitación todavía.

### clients
- id (UUID, PK)
- owner_id (UUID, FK profiles.id)
- first_name, last_name
- document_number (opcional; evitar solicitarlo si no es necesario)
- birth_date (opcional)
- phone, email
- address (opcional)
- emergency_contact_name, emergency_contact_phone (opcionales)
- general_notes
- status (active, archived)
- created_at, updated_at

Índices: owner_id; búsqueda por nombre y teléfono. Evitar usar el RUT como identificador obligatorio.

### assessments
Evaluación inicial o de control.
- id (UUID, PK)
- owner_id (FK profiles.id)
- client_id (FK clients.id)
- assessed_at
- assessment_type (initial, follow_up)
- skin_type (opcional)
- skin_concerns (texto o catálogo versionable)
- health_conditions (relación en assessment_health_conditions)
- other_health_condition (texto opcional)
- none_of_listed_conditions (boolean)
- allergies, medications, relevant_history (opcionales)
- observations
- consent_status, consent_recorded_at (si se incorpora consentimiento digital)
- created_at, updated_at

### assessment_health_conditions
- assessment_id (FK assessments.id)
- condition_code (código controlado)
- condition_label_snapshot (texto para preservar cómo se mostraba)
PK compuesta: assessment_id + condition_code.
No inferir diagnósticos ni convertir respuestas del cliente en diagnósticos profesionales.

### treatment_plans
Plan o tratamiento contratado/propuesto.
- id (UUID, PK)
- owner_id (FK profiles.id)
- client_id (FK clients.id)
- title
- description
- status (draft, proposed, active, completed, cancelled, archived)
- planned_sessions
- currency (CLP en V1)
- agreed_total_amount (entero en pesos, no float)
- started_at, target_end_at
- notes
- created_at, updated_at

El importe acordado se conserva como dato contractual. Los totales pagados y saldos se calculan desde pagos y ajustes válidos, no se editan manualmente.

### treatment_sessions
Cada atención efectivamente realizada o registrada.
- id (UUID, PK)
- owner_id (FK profiles.id)
- treatment_plan_id (FK treatment_plans.id)
- client_id (FK clients.id)
- session_number
- performed_at
- status (scheduled, completed, cancelled, no_show)
- procedure_notes
- response_reported
- professional_observations
- aftercare_instructions
- next_follow_up_at (opcional)
- created_at, updated_at

Una sesión cancelada o marcada como no asistida no cuenta como sesión realizada. No eliminar sesiones completadas para corregir errores: permitir anulación con motivo y registro de auditoría.

### session_products
Detalle de productos/activos usados en una sesión. Una sesión puede tener varios.
- id (UUID, PK)
- owner_id (FK profiles.id)
- treatment_session_id (FK treatment_sessions.id)
- product_id (FK products.id; nullable si se registra un producto puntual no catalogado)
- ingredient_id (FK ingredients.id; nullable)
- product_name_snapshot
- brand_snapshot
- declared_composition_snapshot
- concentration_snapshot (texto tal como aparece declarado)
- lot_number_snapshot
- expiry_date_snapshot
- quantity_used (opcional)
- usage_notes
- manufacturer_instructions_snapshot (opcional)
- recorded_at

Guardar snapshot para que las modificaciones futuras del catálogo no cambien el registro histórico. No asumir que una concentración o composición existe si no fue ingresada/documentada.

### session_photos
- id (UUID, PK)
- owner_id (FK profiles.id)
- client_id (FK clients.id)
- treatment_session_id (FK treatment_sessions.id, nullable para fotos de evaluación)
- storage_path (ruta privada, nunca URL pública permanente)
- photo_type (before, after, follow_up, other)
- captured_at
- notes
- created_at

Las fotos se almacenan en bucket privado. Acceso mediante políticas verificadas y enlaces temporales firmados. No incluir fotografías reales en demo.

### protocols
Plantillas reutilizables de protocolo.
- id (UUID, PK)
- owner_id (FK profiles.id)
- name
- description
- status (active, archived)
- created_at, updated_at

### protocol_steps
- id (UUID, PK)
- protocol_id (FK protocols.id)
- phase (skin_prep, main_treatment, finishing_aftercare, custom)
- step_name
- sort_order
- product_or_active_notes (opcional)
- duration_minutes (opcional)
- technique (opcional)
- instructions (opcional)

Permitir varias etapas, ordenar y quitar etapas. La etapa custom solo requiere nombre. No imponer una secuencia universal.

### routine_plans
Rutina domiciliaria vinculada a cliente.
- id (UUID, PK)
- owner_id (FK profiles.id)
- client_id (FK clients.id)
- title
- status (active, replaced, completed, archived)
- valid_from, valid_until
- general_notes
- created_at, updated_at

### routine_steps
- id (UUID, PK)
- routine_plan_id (FK routine_plans.id)
- time_of_day (AM, PM, other)
- sort_order
- product_name, brand, commercial_name
- quantity
- instructions
- frequency
- adherence_status (unknown, uses, partial, stopped)
- client_reported_reaction
- professional_follow_up
- extra_notes

Al reemplazar una rutina, cerrar la vigencia anterior y crear una nueva; no sobrescribir el historial.

### ingredients
Catálogo de principios/ingredientes.
- id (UUID, PK)
- owner_id (FK profiles.id)
- canonical_name
- category (opcional)
- description (opcional)
- reference_notes (opcional)
- status (active, archived)
- created_at, updated_at

Los nombres NAD+, ADN de salmón, PDRN y exosomas son entradas distintas. No tratarlos como sinónimos.

### products
Catálogo de productos comerciales.
- id (UUID, PK)
- owner_id (FK profiles.id)
- ingredient_id (FK ingredients.id, nullable)
- brand
- commercial_name
- manufacturer_or_supplier
- declared_composition
- declared_concentration
- manufacturer_instructions
- documented_precautions
- documentation_notes
- status (active, archived)
- created_at, updated_at

### appointments
Agenda.
- id (UUID, PK)
- owner_id (FK profiles.id)
- client_id (FK clients.id, nullable para bloque personal)
- title
- starts_at, ends_at
- status (booked, confirmed, completed, cancelled, no_show)
- notes
- google_calendar_event_id (nullable)
- created_at, updated_at

Guardar solo el identificador externo de Google Calendar y los datos necesarios para sincronizar. No almacenar tokens de Google en tablas accesibles al cliente.

### payments
Registro de abonos recibidos.
- id (UUID, PK)
- owner_id (FK profiles.id)
- client_id (FK clients.id)
- treatment_plan_id (FK treatment_plans.id, nullable si no se asocia a plan)
- amount (entero CLP positivo)
- received_at
- payment_method
- reference (opcional)
- notes
- status (posted, voided)
- created_at, updated_at

No editar el importe de un pago confirmado sin dejar rastro. Para corregirlo, generar ajuste/anulación auditada y registrar el pago correcto.

### payment_adjustments
Ajustes y anulaciones de pagos.
- id (UUID, PK)
- owner_id (FK profiles.id)
- payment_id (FK payments.id)
- adjustment_type (void, correction, refund)
- amount (entero CLP)
- reason
- created_at

Los reportes excluyen pagos anulados y aplican ajustes según su tipo. Toda operación debe ser consistente y auditable.

### audit_log
Registro de acciones sensibles.
- id (UUID, PK)
- owner_id (FK profiles.id)
- actor_user_id (UUID)
- entity_type
- entity_id
- action (create, update, archive, void, delete_attempt, etc.)
- reason (opcional, obligatorio para anulaciones)
- before_data (JSONB limitado a los campos necesarios; no duplicar fichas completas sensibles)
- after_data (JSONB limitado a los campos necesarios)
- created_at

No usar audit_log como almacenamiento principal. Restringir lectura y escritura a funciones/operaciones autorizadas.

### app_settings
- id (UUID, PK)
- owner_id (FK profiles.id, único)
- business_display_name
- currency (CLP)
- tax_configuration (preferencias generales; no imponer un tratamiento tributario por defecto)
- created_at, updated_at

La condición de IVA se registra por operación, no se deduce automáticamente de que un servicio sea estético.

### finance_operations
Registro de ventas/cargos para separar venta acordada de dinero recibido.
- id (UUID, PK)
- owner_id (FK profiles.id)
- client_id (FK clients.id, nullable)
- treatment_plan_id (FK treatment_plans.id, nullable)
- description
- gross_amount (entero CLP)
- tax_mode (included, additional, exempt, not_set)
- tax_rate (nullable; solo cuando corresponda y sea confirmado)
- tax_amount (nullable)
- operation_date
- status (valid, voided)
- created_at, updated_at

Los reportes separan ventas/cargos, pagos efectivamente recibidos y saldos pendientes. La aplicación no determina por sí sola la afectación tributaria; la configuración debe ser explícita y revisable.

## 3. Relaciones

- profiles 1:N clients, assessments, treatment_plans, appointments, payments, products, ingredients.
- clients 1:N assessments, treatment_plans, treatment_sessions, session_photos, routine_plans, appointments, payments.
- treatment_plans 1:N treatment_sessions, payments y finance_operations.
- treatment_sessions 1:N session_products y session_photos.
- products 1:N session_products; ingredients 1:N products y session_products.
- protocols 1:N protocol_steps.
- routine_plans 1:N routine_steps.
- payments 1:N payment_adjustments.
- profiles 1:1 app_settings.

## 4. Reglas de cálculo

- Sesiones realizadas: contar treatment_sessions con status = completed.
- Sesiones pendientes: sesiones planificadas menos completadas; no permitir resultados negativos.
- Pagado: suma de pagos válidos asociados al plan, aplicando anulaciones/ajustes.
- Saldo: monto acordado menos pagado; mostrar saldo negativo como crédito a favor, no ocultarlo.
- Ventas/cargos: sumar finance_operations válidas por fecha de operación.
- Recaudación: sumar pagos válidos por fecha de recepción.
- No mezclar fecha de venta con fecha de pago.
- Los importes CLP se almacenan como enteros para evitar errores de decimales.

## 5. Seguridad y privacidad

- Activar Row Level Security (RLS) en todas las tablas con información de clientes o negocio.
- Política base: el usuario autenticado solo puede leer/escribir filas cuyo owner_id coincida con auth.uid().
- Verificar también las relaciones: un usuario no puede asociar una sesión, foto, pago o cita a un cliente/plan que pertenezca a otro owner_id.
- No exponer service_role key en frontend. La clave publicable puede estar en frontend solo con RLS correctamente configurado.
- Bucket de fotos privado, con políticas por propietario y rutas no predecibles.
- No incluir datos reales de clientes en pruebas, capturas, documentación ni demo.
- Minimizar los datos personales recopilados y limitar los campos sensibles.
- Registrar y probar permisos antes de cargar información real.

## 6. Restricciones e índices

- Todas las tablas operativas deben tener PK UUID y timestamps.
- FKs con borrado restrictivo o soft-delete/archive cuando haya historial dependiente.
- Índices por owner_id y FKs; índices adicionales por fecha para reportes.
- Restricciones CHECK para estados, montos positivos y fechas coherentes.
- Evitar cascadas que borren sesiones, pagos o fotografías históricas.
- La unicidad de número de sesión debe definirse dentro de cada plan.
- Las operaciones financieras deben escribirse en transacciones atómicas.

## 7. Entorno de demostración

La demo debe usar un proyecto/base separados de producción, usuarios de prueba y datos completamente ficticios. Debe mostrar una etiqueta visible “ENTORNO DEMOSTRACIÓN”. No debe consultar ni sincronizar con la base real. No debe contener nombres, teléfonos, fotos, correos ni pagos de clientes reales. Si se presenta en un computador ajeno, usar una sesión de demostración sin credenciales reales guardadas.

## 8. Orden recomendado de implementación

1. Revisar esquema/migraciones actuales y confirmar qué existe realmente.
2. Crear migración relacional V1 en un entorno Supabase de desarrollo separado.
3. Probar RLS con dos usuarios de prueba y verificar aislamiento.
4. Implementar clientes y evaluaciones.
5. Implementar planes, sesiones, productos usados y fotografías privadas.
6. Implementar pagos, ajustes, auditoría y reportes.
7. Implementar protocolos, rutinas y agenda.
8. Construir demo ficticia independiente.
9. Ejecutar pruebas de móvil, escritorio, permisos, cálculos y recuperación.
10. Solo después de aprobación explícita, planificar migración/despliegue de producción.

## 9. Decisiones pendientes antes de migrar

- Confirmar si se necesita guardar RUT; recomendación: opcional, no obligatorio.
- Definir lista inicial de condiciones de salud que aparecerán en evaluación.
- Confirmar catálogo inicial de medios de pago.
- Definir qué campos tributarios se mostrarán, sin asumir el tratamiento IVA de cada prestación.
- Revisar si habrá consentimiento informado digital y cómo se conservará su evidencia.

---
Este documento es una especificación técnica inicial, no asesoría médica, legal ni tributaria. Toda migración debe probarse en desarrollo antes de tocar producción.
