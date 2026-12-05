-- SKINLAB PRO V1.3 — actualización auditada de evaluaciones DEV
BEGIN;

CREATE OR REPLACE FUNCTION public.update_assessment_with_audit(
  p_assessment_id uuid,
  p_payload jsonb,
  p_condition_codes text[] DEFAULT ARRAY[]::text[]
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_owner uuid := auth.uid();
  v_before jsonb;
  v_after jsonb;
  v_codes text[] := COALESCE(p_condition_codes, ARRAY[]::text[]);
BEGIN
  IF v_owner IS NULL THEN
    RAISE EXCEPTION 'Se requiere una sesión autenticada.';
  END IF;

  SELECT to_jsonb(a) INTO v_before
  FROM public.assessments a
  WHERE a.id = p_assessment_id AND a.owner_id = v_owner
  FOR UPDATE;

  IF v_before IS NULL THEN
    RAISE EXCEPTION 'Evaluación no encontrada o sin permisos.';
  END IF;

  UPDATE public.assessments
  SET assessment_type = COALESCE(NULLIF(p_payload->>'assessment_type',''), assessment_type),
      skin_type = NULLIF(p_payload->>'skin_type',''),
      skin_concerns = NULLIF(p_payload->>'skin_concerns',''),
      other_health_condition = NULLIF(p_payload->>'other_health_condition',''),
      none_of_listed_conditions = COALESCE((p_payload->>'none_of_listed_conditions')::boolean,false),
      allergies = NULLIF(p_payload->>'allergies',''),
      medications = NULLIF(p_payload->>'medications',''),
      relevant_history = NULLIF(p_payload->>'relevant_history',''),
      observations = NULLIF(p_payload->>'observations',''),
      consent_status = NULLIF(p_payload->>'consent_status',''),
      consent_recorded_at = CASE WHEN p_payload->>'consent_status' = 'recorded'
        THEN COALESCE(consent_recorded_at, now()) ELSE NULL END,
      skin_profile = COALESCE(p_payload->'skin_profile','{}'::jsonb)
  WHERE id = p_assessment_id AND owner_id = v_owner
  RETURNING to_jsonb(assessments.*) INTO v_after;

  DELETE FROM public.assessment_health_conditions
  WHERE assessment_id = p_assessment_id AND owner_id = v_owner;

  INSERT INTO public.assessment_health_conditions
    (owner_id, assessment_id, condition_code, condition_label_snapshot)
  SELECT v_owner, p_assessment_id, c.code, c.label
  FROM (
    SELECT DISTINCT unnest(v_codes) AS code
  ) x
  JOIN (VALUES
    ('hypertension','Hipertensión arterial'),
    ('diabetes','Diabetes'),
    ('insulin_resistance','Resistencia a la insulina'),
    ('thyroid_condition','Alteración tiroidea declarada'),
    ('autoimmune_condition','Enfermedad autoinmune declarada'),
    ('pregnancy_breastfeeding','Embarazo o lactancia'),
    ('oncological_history','Antecedente oncológico declarado'),
    ('herpes_history','Antecedente de herpes'),
    ('keloid_tendency','Tendencia a queloides'),
    ('anticoagulant_use','Uso de anticoagulantes'),
    ('other','Otra condición declarada')
  ) AS c(code,label) ON c.code = x.code;

  INSERT INTO public.audit_log
    (owner_id, actor_user_id, entity_type, entity_id, action, before_data, after_data)
  VALUES
    (v_owner, v_owner, 'assessment', p_assessment_id, 'update',
     v_before, v_after || jsonb_build_object('condition_codes',to_jsonb(v_codes)));

  RETURN v_after;
END;
$$;

REVOKE ALL ON FUNCTION public.update_assessment_with_audit(uuid,jsonb,text[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_assessment_with_audit(uuid,jsonb,text[]) TO authenticated;

COMMIT;
