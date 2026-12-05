/* SKINLAB PRO · Adaptador DEV de evaluaciones */
(function () {
  'use strict';
  const CONDITIONS = [
    ['hypertension','Hipertensión arterial'],
    ['diabetes','Diabetes'],
    ['insulin_resistance','Resistencia a la insulina'],
    ['thyroid_condition','Alteración tiroidea declarada'],
    ['autoimmune_condition','Enfermedad autoinmune declarada'],
    ['pregnancy_breastfeeding','Embarazo o lactancia'],
    ['oncological_history','Antecedente oncológico declarado'],
    ['herpes_history','Antecedente de herpes'],
    ['keloid_tendency','Tendencia a queloides'],
    ['anticoagulant_use','Uso de anticoagulantes'],
    ['other','Otra condición declarada']
  ];
  async function userOf(sb) {
    const {data,error}=await sb.auth.getUser();
    if(error) throw error;
    if(!data.user) throw new Error('La sesión expiró. Vuelve a ingresar.');
    return data.user;
  }
  function create(sb) {
    return {
      async clients() {
        const u=await userOf(sb);
        const {data,error}=await sb.from('clients')
          .select('id,full_name,status')
          .eq('owner_id',u.id)
          .order('full_name');
        if(error) throw error;
        // El módulo Clientes considera activa toda ficha cuyo estado no sea "archived".
        // Aplicamos exactamente el mismo criterio aquí.
        return (data||[]).filter(client=>client.status!=='archived');
      },
      async list() {
        const u=await userOf(sb);
        const {data,error}=await sb.from('assessments')
          .select('id,client_id,assessed_at,assessment_type,skin_type,skin_concerns,other_health_condition,none_of_listed_conditions,allergies,medications,relevant_history,observations,consent_status,consent_recorded_at,skin_profile,created_at,clients(full_name)')
          .eq('owner_id',u.id).order('assessed_at',{ascending:false});
        if(error) throw error;
        const ids=(data||[]).map(x=>x.id);
        let conditions=[];
        if(ids.length){
          const r=await sb.from('assessment_health_conditions').select('assessment_id,condition_code,condition_label_snapshot').eq('owner_id',u.id).in('assessment_id',ids);
          if(r.error) throw r.error;
          conditions=r.data||[];
        }
        return (data||[]).map(x=>({...x,conditions:conditions.filter(c=>c.assessment_id===x.id)}));
      },
      async save(input) {
        const u=await userOf(sb);
        if(!input.client_id) throw new Error('Selecciona una clienta.');
        const selected=(input.condition_codes||[]).filter(code=>CONDITIONS.some(c=>c[0]===code));
        const payload={
          assessment_type:input.assessment_type||'initial',
          skin_type:input.skin_type||null,
          skin_concerns:input.skin_concerns||null,
          other_health_condition:input.other_health_condition||null,
          none_of_listed_conditions:input.none_of_listed_conditions===true,
          allergies:input.allergies||null,
          medications:input.medications||null,
          relevant_history:input.relevant_history||null,
          observations:input.observations||null,
          consent_status:input.consent_status||'pending',
          skin_profile:input.skin_profile||{}
        };
        if(input.id){
          const {data,error}=await sb.rpc('update_assessment_with_audit',{
            p_assessment_id:input.id,p_payload:payload,p_condition_codes:selected
          });
          if(error) throw error;
          return data;
        }
        const {data,error}=await sb.from('assessments').insert({...payload,owner_id:u.id,client_id:input.client_id})
          .select('id,client_id,assessed_at,assessment_type,skin_type,skin_concerns,other_health_condition,none_of_listed_conditions,allergies,medications,relevant_history,observations,consent_status,consent_recorded_at,skin_profile')
          .single();
        if(error) throw error;
        if(selected.length){
          const rows=selected.map(code=>({owner_id:u.id,assessment_id:data.id,condition_code:code,condition_label_snapshot:CONDITIONS.find(c=>c[0]===code)[1]}));
          const saved=await sb.from('assessment_health_conditions').insert(rows);
          if(saved.error) throw new Error('La evaluación se guardó, pero las condiciones declaradas no se pudieron asociar: '+saved.error.message);
        }
        return data;
      },
      async getConditions() { return CONDITIONS.map(c=>({code:c[0],label:c[1]})); }
    };
  }
  window.SKINLAB_DEV_ASSESSMENTS=Object.freeze({create});
})();
