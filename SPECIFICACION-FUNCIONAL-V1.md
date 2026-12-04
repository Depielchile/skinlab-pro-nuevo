# SKINLAB PRO — Especificación funcional v1
Fecha: 2026-12-04
Estado: planificación aprobada; no publicar en producción hasta completar pruebas.

## 1. Objetivo y alcance
Aplicación web privada de gestión para DEPIELCHILE, inicialmente de uso exclusivo de una cuenta administradora. Debe funcionar en computador, tablet y teléfono mediante navegador, con interfaz adaptable. La arquitectura debe permitir incorporar múltiples profesionales en una futura versión, aislando los datos de cada cuenta, pero el multiusuario no forma parte del alcance inicial.

## 2. Principios de construcción
- Definir datos, relaciones, permisos y validaciones antes de implementar pantallas.
- Separar desarrollo, demostración y producción.
- No probar cambios destructivos con datos reales.
- No publicar afirmaciones de sincronización, respaldo o seguridad hasta probarlas.
- Mantener historial de cambios en información financiera y clínica relevante.
- Las listas maestras alimentan formularios; los registros históricos conservan una instantánea de lo que se utilizó.
- Todos los formularios deben ser usables en pantallas pequeñas: etiquetas y controles juntos, sin desbordamiento horizontal.
- Accesibilidad táctil, mensajes de error claros, confirmación de acciones destructivas y recuperación ante fallos.

## 3. Identidad y experiencia
- Usar el logo oficial SKINLAB PRO proporcionado por la propietaria: loto fucsia/rosado con detalles dorados, marco dorado y fondo marfil con ondas rosa/celeste.
- No sustituir ni reinterpretar el símbolo del loto.
- Paleta de referencia: marfil, beige, champagne, dorado suave, rosa/fucsia del loto y tonos oscuros para texto.
- Estética editorial, minimalista y profesional.
- En escritorio: navegación lateral y panel administrativo amplio.
- En móvil: navegación compacta y formularios de una columna.
- PWA instalable opcional; el acceso web por navegador debe funcionar sin instalación.

## 4. Módulos funcionales
1. Panel principal: resumen de agenda, clientas, tratamientos activos, ingresos recibidos y saldos pendientes.
2. Clientas: ficha, contacto, fecha de nacimiento/edad calculada, datos relevantes y consentimiento/documentación cuando corresponda.
3. Evaluaciones: evaluación cutánea, antecedentes de salud declarados, observaciones y evolución.
4. Tratamientos y planes: servicio, clienta, valor total, número de sesiones, fechas, estado y observaciones.
5. Sesiones: fecha, número de sesión, procedimiento realizado, activos/productos usados, lote, cantidad, técnica, fotografías y observaciones.
6. Protocolos: plantillas reutilizables, etapas seleccionables, ordenables y personalizables.
7. Rutinas: AM/PM, pasos, productos y seguimiento de uso y respuesta.
8. Biblioteca de activos/productos: catálogo maestro con ficha técnica, marcas y productos comerciales.
9. Agenda: citas, estados, enlaces de Google Calendar y WhatsApp.
10. Cobranza: pagos, abonos, cuotas, anulaciones, saldos y trazabilidad.
11. Finanzas: ventas, pagos efectivamente recibidos, pendientes, informes mensuales/anuales e IVA configurable por operación (incluido, adicional o exento).
12. Inventario: productos, existencias y movimientos (fase posterior a los módulos base).
13. Configuración y respaldos: datos del centro, preferencias, exportación y restauración.

## 5. Reglas específicas confirmadas

### 5.1 Planes y registros financieros
- Todo plan debe poder editarse y eliminarse con permisos de administradora.
- Antes de eliminar un plan con sesiones, fotografías o pagos asociados, mostrar advertencia y ofrecer anulación/archivo en lugar de borrado irreversible.
- Las sesiones y pagos deben poder corregirse con registro de auditoría.
- Los totales se calculan desde los movimientos: valor del plan, pagos válidos, saldo pendiente, sesiones realizadas y restantes.
- Anular un pago conserva el movimiento y su motivo; no se elimina silenciosamente.
- No permitir que una edición del plan altere importes históricos de pagos ya registrados sin una acción explícita y auditada.

### 5.2 Evaluación y antecedentes de salud
- Opciones en filas compactas con casilla junto a la etiqueta; una columna en móvil.
- Incluir “Otra condición” con texto opcional y “Ninguna de las anteriores”.
- Campo de observaciones.
- Guardar selecciones al editar.
- Los antecedentes son datos sensibles: acceso restringido, recopilación mínima necesaria y uso de datos ficticios en demostración.

### 5.3 Rutinas AM/PM
Cada paso de rutina puede asociar:
- Categoría/paso y producto.
- Marca y nombre comercial.
- Cantidad aplicada o indicada.
- Modo de uso.
- Frecuencia.
- Reacción informada por la clienta.
- Observación profesional y seguimiento.
- Indicador de uso/adherencia.
- Campo adicional libre.
Los campos específicos del producto se pueden dejar vacíos cuando no correspondan. Mantener historial cuando se sustituya un producto.

### 5.4 Protocolos
- Constructor de etapas por selección desde una biblioteca organizada por fases (preparación, procedimiento principal, finalización/cuidados posteriores).
- Permitir marcar múltiples etapas, ordenar, quitar y añadir etapas personalizadas mediante “Otros”.
- No exigir redactar toda la secuencia.
- Cada etapa puede tener detalle opcional: producto/activo, duración, técnica e indicaciones.
- La secuencia no es obligatoria ni universal; se adapta al protocolo y a la competencia profesional.

### 5.5 Biblioteca de activos y selección en sesiones
Biblioteca maestra inicial con entradas separadas:
- Exosomas.
- NAD+.
- ADN de salmón.
- PDRN.
- Otros activos cosméticos que se incorporen posteriormente.
No tratar NAD+, ADN de salmón y PDRN como sinónimos. No asumir equivalencia entre denominaciones comerciales y composición.
Cada activo/producto puede guardar: nombre, categoría, marca, nombre comercial, fabricante/proveedor, composición y concentración declaradas, lote/caducidad cuando corresponda, documentación, modo de uso declarado por fabricante y precauciones documentadas.
En el registro de sesión, seleccionar activos/productos desde la biblioteca; permitir varios y agregar un producto nuevo si no existe.
Cada sesión conserva una instantánea del nombre, marca, producto, lote y datos relevantes usados en esa fecha. Cambiar la biblioteca no modifica sesiones históricas.

## 6. Datos y arquitectura (diseño previo a implementación)
Entidades previstas:
- profiles (una cuenta inicial; estructura preparada para separación por propietario).
- clients.
- assessments.
- treatment_plans.
- treatment_sessions.
- session_products (relación sesión-producto con instantánea de datos).
- protocols y protocol_steps.
- routine_plans y routine_steps.
- ingredients (biblioteca de activos).
- products (marcas/productos comerciales vinculados a ingredientes).
- appointments.
- payments y payment_adjustments/audit_events.
- inventory_items y inventory_movements (fase posterior).
- app_settings.
- audit_log.
Las tablas con datos de clientas deben tener propietario y políticas de acceso en servidor. Las fotografías deben almacenarse en un bucket privado con rutas no públicas y políticas verificadas. La estructura debe evitar guardar todo el sistema como un único JSON sobrescribible.

## 7. Demostración para entrevistas
- Entorno demo independiente de producción y de la base real.
- Clientas, tratamientos, pagos, fotografías y reportes completamente ficticios.
- Acceso por navegador en computador sin instalación.
- Botón/indicador visible “ENTORNO DEMOSTRACIÓN”.
- No usar el computador de terceros para iniciar sesión en la cuenta real ni dejar credenciales guardadas.
- Preparar una presentación breve del problema, solución, módulos implementados y límites reales del prototipo.
- Solo mostrar funciones que estén efectivamente implementadas y probadas.

## 8. Calidad, seguridad y operación
- Pruebas funcionales para crear, leer, editar, anular y eliminar/archivar registros.
- Pruebas de permisos y acceso no autorizado.
- Pruebas de sincronización en dos dispositivos y resolución de conflictos.
- Pruebas de carga de imágenes, permisos y eliminación/retención.
- Exportación y restauración verificadas antes de producción.
- Migraciones versionadas y probadas en entorno de desarrollo.
- No incluir claves secretas en el frontend; solo claves públicas diseñadas para cliente y protegidas por políticas RLS.
- No cargar datos reales de clientas hasta verificar autenticación, permisos, almacenamiento privado, respaldo y recuperación.

## 9. Orden de trabajo
Fase 0: respaldo del repositorio y auditoría del código actual (realizada parcialmente).
Fase 1: cerrar modelo de datos, reglas de negocio y mapa de pantallas.
Fase 2: preparar entornos separados (desarrollo, demo y producción) y configuración segura.
Fase 3: autenticación y permisos.
Fase 4: clientas y evaluaciones.
Fase 5: biblioteca de activos/productos, tratamientos y sesiones.
Fase 6: protocolos y rutinas.
Fase 7: agenda, cobranza y finanzas.
Fase 8: inventario, informes y exportaciones.
Fase 9: pruebas integrales, demo y publicación.

## 10. Criterio de aceptación
Un módulo no se considera terminado por verse bien. Debe permitir crear, consultar, editar, corregir, archivar/eliminar según reglas, validar datos, gestionar errores y conservar historial donde corresponda; además debe funcionar en móvil y escritorio.
