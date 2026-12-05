# Consola de validación — SKINLAB PRO DEV

## Objetivo
Esta consola es una aplicación aislada para validar el proyecto Supabase `SKINLAB-PRO-DEV`. No sustituye todavía la aplicación principal y no debe conectarse a producción.

## Archivo
- `dev/index.html`
- Configuración pública exclusiva DEV: `config/supabase-dev.js`

## Funciones implementadas
1. Inicio y cierre de sesión con usuarios de prueba de Supabase Auth.
2. Lectura de clientes bajo RLS.
3. Alta de clientes ficticios en `public.clients`.
4. Selección de una imagen JPEG, PNG o WebP de hasta 10 MB.
5. Carga a bucket privado `client-photos`, bajo la carpeta del UID autenticado.
6. Inserción de metadatos en `public.session_photos`.
7. Lectura mediante URL firmada temporal.
8. Si falla la inserción de metadatos después de subir el archivo, se intenta retirar el objeto recién creado.

## Reglas de seguridad
- No usar nombres, teléfonos, correos, fechas de nacimiento, antecedentes ni fotografías de clientas reales.
- No introducir claves Secret ni service_role en el navegador.
- No se incluye ninguna clave privilegiada.
- No modificar el proyecto Supabase de producción.
- No desplegar este directorio como versión de producción.

## Validación que todavía requiere una sesión real
La consola debe abrirse desde un origen HTTPS que pueda cargar el SDK de Supabase y el archivo de configuración. Después se inicia sesión con uno de los usuarios ficticios existentes y se registra una clienta y una imagen ficticias. El resultado de la prueba debe confirmar alta, carga, metadatos y lectura privada.

Para comprobar aislamiento entre usuarios, repetir la lectura y el acceso a un objeto de A desde una sesión B distinta. La prueba SQL de RLS ya realizada cubre las políticas de tablas bajo claims simulados, pero no sustituye esta prueba de Storage con sesiones reales.

## Estado
La consola y su configuración están creadas en la rama `reconstruccion-v1`. Todavía no se ha conectado ni desplegado la aplicación principal a este proyecto.
