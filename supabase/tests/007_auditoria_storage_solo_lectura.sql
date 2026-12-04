-- SKINLAB PRO DEV — auditoría de configuración de Storage
-- Solo lectura. No sube, descarga ni elimina archivos.
-- Ejecutar en SQL Editor del proyecto SKINLAB-PRO-DEV.

with bucket_check as (
  select
    id,
    name,
    public,
    file_size_limit,
    allowed_mime_types
  from storage.buckets
  where id = 'client-photos'
),
policy_check as (
  select
    policyname,
    cmd,
    roles,
    qual,
    with_check
  from pg_policies
  where schemaname = 'storage'
    and tablename = 'objects'
    and policyname in (
      'client_photos_select_owner',
      'client_photos_insert_owner',
      'client_photos_update_owner',
      'client_photos_delete_owner'
    )
),
expected(policyname, cmd) as (
  values
    ('client_photos_select_owner', 'SELECT'),
    ('client_photos_insert_owner', 'INSERT'),
    ('client_photos_update_owner', 'UPDATE'),
    ('client_photos_delete_owner', 'DELETE')
),
policy_results as (
  select
    e.policyname,
    e.cmd,
    (p.policyname is not null) as exists,
    p.roles,
    p.qual,
    p.with_check
  from expected e
  left join policy_check p
    on p.policyname = e.policyname
   and p.cmd = e.cmd
)
select
  'bucket_exists' as check_name,
  exists(select 1 from bucket_check) as passed,
  coalesce((select 'public=' || public::text || ', max_bytes=' || file_size_limit::text
            from bucket_check), 'No existe el bucket client-photos') as detail
union all
select
  'bucket_is_private',
  exists(select 1 from bucket_check where public = false),
  coalesce((select 'public=' || public::text from bucket_check), 'Bucket no encontrado')
union all
select
  'mime_types_configured',
  exists(select 1 from bucket_check
         where allowed_mime_types @> array['image/jpeg','image/png','image/webp']::text[]),
  coalesce((select allowed_mime_types::text from bucket_check), 'Bucket no encontrado')
union all
select
  'policy_' || policyname,
  exists,
  'command=' || cmd || '; roles=' || coalesce(roles::text, 'NULL')
    || '; using=' || coalesce(qual, 'NULL')
    || '; with_check=' || coalesce(with_check, 'NULL')
from policy_results
order by check_name;
