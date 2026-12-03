-- SKINLAB PRO 3.0
-- Migracion 002: almacenamiento privado y flexible para los modulos de la app.
-- No elimina ni modifica las cinco tablas relacionales creadas anteriormente.

create table if not exists public.app_records (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  record_type text not null check (
    record_type in (
      'clients',
      'assessments',
      'treatments',
      'protocols',
      'routines',
      'ingredients',
      'appointments',
      'payments',
      'settings'
    )
  ),
  record_id text not null,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (owner_id, record_type, record_id)
);

create index if not exists app_records_owner_type_idx
  on public.app_records (owner_id, record_type);

create index if not exists app_records_updated_at_idx
  on public.app_records (updated_at desc);

alter table public.app_records enable row level security;

drop policy if exists "Private owner access" on public.app_records;

create policy "Private owner access"
  on public.app_records
  for all
  to authenticated
  using (auth.uid() = owner_id)
  with check (auth.uid() = owner_id);

grant select, insert, update, delete
  on table public.app_records
  to authenticated;
