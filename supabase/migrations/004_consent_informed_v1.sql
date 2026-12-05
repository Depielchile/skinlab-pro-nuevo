-- SKINLAB PRO V1.3 — consentimiento informado versionado (DEV)
-- Aplicar exclusivamente en el proyecto Supabase SKINLAB-PRO-DEV.
-- No modifica ni elimina tablas o datos existentes.

BEGIN;

CREATE TABLE IF NOT EXISTS public.consent_templates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  consent_type text NOT NULL CHECK (consent_type IN (
    'evaluation','treatment','clinical_photography','marketing_photography'
  )),
  title text NOT NULL,
  version integer NOT NULL CHECK (version > 0),
  document_text text NOT NULL,
  active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT consent_templates_owner_type_version_key UNIQUE (owner_id, consent_type, version),
  CONSTRAINT consent_templates_id_owner_key UNIQUE (id, owner_id)
);

CREATE INDEX IF NOT EXISTS idx_consent_templates_owner_active
  ON public.consent_templates(owner_id, consent_type, active);

CREATE TABLE IF NOT EXISTS public.client_consents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  client_id uuid NOT NULL,
  assessment_id uuid,
  treatment_session_id uuid,
  template_id uuid,
  consent_type text NOT NULL CHECK (consent_type IN (
    'evaluation','treatment','clinical_photography','marketing_photography'
  )),
  document_title_snapshot text NOT NULL,
  document_version_snapshot integer NOT NULL CHECK (document_version_snapshot > 0),
  document_text_snapshot text NOT NULL,
  decision text NOT NULL CHECK (decision IN ('granted','denied','withdrawn')),
  signer_full_name text NOT NULL,
  signer_identifier text,
  accepted_at timestamptz NOT NULL DEFAULT now(),
  typed_signature text,
  witness_name text,
  evidence_notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT client_consents_client_owner_fkey
    FOREIGN KEY (client_id, owner_id)
    REFERENCES public.clients(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT client_consents_assessment_owner_fkey
    FOREIGN KEY (assessment_id, owner_id)
    REFERENCES public.assessments(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT client_consents_session_owner_fkey
    FOREIGN KEY (treatment_session_id, owner_id)
    REFERENCES public.treatment_sessions(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT client_consents_template_owner_fkey
    FOREIGN KEY (template_id, owner_id)
    REFERENCES public.consent_templates(id, owner_id) ON DELETE RESTRICT,
  CONSTRAINT client_consents_id_owner_key UNIQUE (id, owner_id)
);

CREATE INDEX IF NOT EXISTS idx_client_consents_owner_client_date
  ON public.client_consents(owner_id, client_id, accepted_at DESC);

ALTER TABLE public.consent_templates ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.client_consents ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS consent_templates_owner_all ON public.consent_templates;
CREATE POLICY consent_templates_owner_all ON public.consent_templates
  FOR ALL TO authenticated
  USING (owner_id = auth.uid())
  WITH CHECK (owner_id = auth.uid());

DROP POLICY IF EXISTS client_consents_owner_select ON public.client_consents;
CREATE POLICY client_consents_owner_select ON public.client_consents
  FOR SELECT TO authenticated
  USING (owner_id = auth.uid());

DROP POLICY IF EXISTS client_consents_owner_insert ON public.client_consents;
CREATE POLICY client_consents_owner_insert ON public.client_consents
  FOR INSERT TO authenticated
  WITH CHECK (owner_id = auth.uid());

REVOKE ALL ON TABLE public.consent_templates, public.client_consents FROM PUBLIC, anon;
GRANT SELECT, INSERT, UPDATE ON TABLE public.consent_templates TO authenticated;
GRANT SELECT, INSERT ON TABLE public.client_consents TO authenticated;

COMMIT;

-- Verificación de seguridad: se espera RLS habilitado en ambas tablas.
SELECT c.relname AS table_name, c.relrowsecurity AS rls_enabled
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
  AND c.relname IN ('consent_templates','client_consents')
ORDER BY c.relname;
