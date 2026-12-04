-- SKINLAB PRO: guardado atomico para evitar que un telefono sobrescriba cambios recientes del otro.
create or replace function public.save_skinlab_state(
  p_payload jsonb,
  p_expected_updated_at timestamptz default null
)
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_updated timestamptz;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  select updated_at
    into v_updated
    from public.app_records
   where owner_id = auth.uid()
     and record_type = 'settings'
     and record_id = 'app-state'
   for update;

  if not found then
    insert into public.app_records (
      owner_id, record_type, record_id, payload, updated_at
    )
    values (
      auth.uid(), 'settings', 'app-state', p_payload, clock_timestamp()
    )
    on conflict (owner_id, record_type, record_id) do nothing
    returning updated_at into v_updated;

    if not found then
      select updated_at
        into v_updated
        from public.app_records
       where owner_id = auth.uid()
         and record_type = 'settings'
         and record_id = 'app-state';
      return jsonb_build_object('saved', false, 'current_updated_at', v_updated);
    end if;

    return jsonb_build_object('saved', true, 'current_updated_at', v_updated);
  end if;

  if p_expected_updated_at is null or v_updated is distinct from p_expected_updated_at then
    return jsonb_build_object('saved', false, 'current_updated_at', v_updated);
  end if;

  update public.app_records
     set payload = p_payload,
         updated_at = clock_timestamp()
   where owner_id = auth.uid()
     and record_type = 'settings'
     and record_id = 'app-state'
  returning updated_at into v_updated;

  return jsonb_build_object('saved', true, 'current_updated_at', v_updated);
end;
$$;

grant execute on function public.save_skinlab_state(jsonb, timestamptz) to authenticated;
