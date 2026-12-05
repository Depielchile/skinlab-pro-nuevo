/* SKINLAB PRO · Adaptador DEV de clientes
 * No se conecta a producción. Requiere un cliente Supabase creado con la
 * URL y la publishable key del proyecto SKINLAB-PRO-DEV.
 */
(function () {
  'use strict';

  const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

  function parseLegacyNotes(value) {
    if (!value) return {};
    try {
      const parsed = JSON.parse(value);
      return parsed && typeof parsed === 'object' ? parsed : { notes: value };
    } catch (_) {
      return { notes: value };
    }
  }

  function toLegacy(row) {
    const extra = row.profile_data && typeof row.profile_data === 'object' ? row.profile_data : parseLegacyNotes(row.general_notes);
    return {
      id: row.id,
      name: row.full_name || [row.first_name, row.last_name].filter(Boolean).join(' '),
      birth: row.birth_date || '',
      phone: row.phone || '',
      email: row.email || '',
      city: extra.city || '',
      status: row.status === 'archived' ? 'Archivada' : 'Activa',
      allergies: extra.allergies || '',
      history: extra.history || '',
      notes: extra.notes || '',
      created: row.created_at ? new Date(row.created_at).toLocaleDateString('es-CL') : '',
      updated: row.updated_at || null,
      photos: []
    };
  }

  function fromLegacy(client, ownerId) {
    const name = String(client.name || '').trim();
    if (!name) throw new Error('El nombre de la clienta es obligatorio.');
    const extra = {
      city: client.city || '',
      allergies: client.allergies || '',
      history: client.history || '',
      notes: client.notes || ''
    };
    return {
      owner_id: ownerId,
      full_name: name,
      phone: String(client.phone || '').trim() || null,
      email: String(client.email || '').trim() || null,
      birth_date: client.birth || null,
      general_notes: client.general_notes || null,
      profile_data: extra,
      status: client.status === 'Archivada' ? 'archived' : 'active'
    };
  }

  async function currentUser(supabase) {
    const { data, error } = await supabase.auth.getUser();
    if (error) throw error;
    if (!data.user) throw new Error('La sesión expiró. Vuelve a ingresar.');
    return data.user;
  }

  function create(supabase) {
    if (!supabase) throw new Error('Falta la conexión con Supabase DEV.');

    return {
      async list() {
        const user = await currentUser(supabase);
        const { data, error } = await supabase
          .from('clients')
          .select('id,owner_id,full_name,first_name,last_name,phone,email,birth_date,general_notes,profile_data,status,created_at,updated_at')
          .eq('owner_id', user.id)
          .order('created_at', { ascending: false });
        if (error) throw error;
        return (data || []).map(toLegacy);
      },

      async save(client) {
        const user = await currentUser(supabase);
        const payload = fromLegacy(client, user.id);
        let query;
        if (UUID.test(String(client.id || ''))) {
          query = supabase.from('clients').update(payload).eq('id', client.id).eq('owner_id', user.id);
        } else {
          query = supabase.from('clients').insert(payload);
        }
        const { data, error } = await query
          .select('id,owner_id,full_name,first_name,last_name,phone,email,birth_date,general_notes,profile_data,status,created_at,updated_at')
          .single();
        if (error) throw error;
        return toLegacy(data);
      },

      async archive(clientId) {
        if (!UUID.test(String(clientId || ''))) {
          throw new Error('El identificador de la clienta no es válido.');
        }
        const user = await currentUser(supabase);
        const { error } = await supabase.from('clients')
          .update({ status: 'archived' })
          .eq('id', clientId).eq('owner_id', user.id);
        if (error) throw error;
      }
    };
  }

  window.SKINLAB_DEV_CLIENTS = Object.freeze({ create, toLegacy, fromLegacy });
})();
