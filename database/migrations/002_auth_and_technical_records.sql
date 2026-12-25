-- Migration 002: Managed Auth ownership, row-level security, and technical office records.
-- Requires Neon Managed Auth and the Neon Data API.
ALTER TABLE public.organizations ADD COLUMN IF NOT EXISTS owner_auth_id text;
ALTER TABLE public.daily_reports ADD COLUMN IF NOT EXISTS location text;
CREATE UNIQUE INDEX IF NOT EXISTS idx_organizations_owner_auth_id
  ON public.organizations(owner_auth_id) WHERE owner_auth_id IS NOT NULL;

CREATE TABLE IF NOT EXISTS public.technical_records (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  organization_id uuid NOT NULL REFERENCES public.organizations(id) ON DELETE CASCADE,
  project_id uuid REFERENCES public.projects(id) ON DELETE CASCADE,
  module_key varchar(60) NOT NULL,
  record_no varchar(100),
  title varchar(240) NOT NULL,
  status varchar(40) NOT NULL DEFAULT 'مسودة',
  due_date date,
  payload jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_by_auth_id text NOT NULL DEFAULT auth.user_id(),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_technical_records_org_module
  ON public.technical_records(organization_id,module_key,created_at DESC);
CREATE INDEX IF NOT EXISTS idx_technical_records_project
  ON public.technical_records(project_id,module_key,created_at DESC);
ALTER TABLE public.technical_records ENABLE ROW LEVEL SECURITY;

-- RLS is enabled for all ERP tables. The legacy users table deliberately has no
-- policy because it contains password hashes and is not used by Managed Auth.
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'organizations','projects','users','project_members','contracts','boq_items',
    'daily_reports','daily_labor','daily_equipment','inspections','inspection_items',
    'rfis','drawings','drawing_revisions','quantity_sheets','quantity_lines','warehouses',
    'inventory_items','inventory_transactions','suppliers','purchase_requests',
    'purchase_request_lines','purchase_orders','purchase_order_lines','payment_certificates',
    'expenses','documents','audit_logs','technical_records'
  ] LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t);
  END LOOP;
END $$;

DROP POLICY IF EXISTS org_owner_access ON public.organizations;
CREATE POLICY org_owner_access ON public.organizations FOR ALL
  USING (owner_auth_id = auth.user_id()) WITH CHECK (owner_auth_id = auth.user_id());
DROP POLICY IF EXISTS project_org_access ON public.projects;
CREATE POLICY project_org_access ON public.projects FOR ALL
  USING (organization_id IN (SELECT id FROM public.organizations WHERE owner_auth_id=auth.user_id()))
  WITH CHECK (organization_id IN (SELECT id FROM public.organizations WHERE owner_auth_id=auth.user_id()));

DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'contracts','boq_items','daily_reports','inspections','rfis','drawings',
    'quantity_sheets','warehouses','purchase_requests','purchase_orders',
    'payment_certificates','expenses'
  ] LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I', t||'_project_access', t);
    EXECUTE format(
      'CREATE POLICY %I ON public.%I FOR ALL USING (project_id IN
       (SELECT p.id FROM public.projects p WHERE p.organization_id IN
       (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id())))
       WITH CHECK (project_id IN
       (SELECT p.id FROM public.projects p WHERE p.organization_id IN
       (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id())))',
      t||'_project_access', t
    );
  END LOOP;
END $$;

DROP POLICY IF EXISTS project_members_access ON public.project_members;
CREATE POLICY project_members_access ON public.project_members FOR ALL
 USING (project_id IN (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id())))
 WITH CHECK (project_id IN (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id())));

DROP POLICY IF EXISTS daily_labor_access ON public.daily_labor;
CREATE POLICY daily_labor_access ON public.daily_labor FOR ALL
 USING (report_id IN (SELECT r.id FROM public.daily_reports r WHERE r.project_id IN
 (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id()))))
 WITH CHECK (report_id IN (SELECT r.id FROM public.daily_reports r WHERE r.project_id IN
 (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id()))));

DROP POLICY IF EXISTS daily_equipment_access ON public.daily_equipment;
CREATE POLICY daily_equipment_access ON public.daily_equipment FOR ALL
 USING (report_id IN (SELECT r.id FROM public.daily_reports r WHERE r.project_id IN
 (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id()))))
 WITH CHECK (report_id IN (SELECT r.id FROM public.daily_reports r WHERE r.project_id IN
 (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id()))));

DROP POLICY IF EXISTS inspection_items_access ON public.inspection_items;
CREATE POLICY inspection_items_access ON public.inspection_items FOR ALL
 USING (inspection_id IN (SELECT i.id FROM public.inspections i WHERE i.project_id IN
 (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id()))))
 WITH CHECK (inspection_id IN (SELECT i.id FROM public.inspections i WHERE i.project_id IN
 (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id()))));

DROP POLICY IF EXISTS drawing_revisions_access ON public.drawing_revisions;
CREATE POLICY drawing_revisions_access ON public.drawing_revisions FOR ALL
 USING (drawing_id IN (SELECT d.id FROM public.drawings d WHERE d.project_id IN
 (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id()))))
 WITH CHECK (drawing_id IN (SELECT d.id FROM public.drawings d WHERE d.project_id IN
 (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id()))));

DROP POLICY IF EXISTS quantity_lines_access ON public.quantity_lines;
CREATE POLICY quantity_lines_access ON public.quantity_lines FOR ALL
 USING (sheet_id IN (SELECT q.id FROM public.quantity_sheets q WHERE q.project_id IN
 (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id()))))
 WITH CHECK (sheet_id IN (SELECT q.id FROM public.quantity_sheets q WHERE q.project_id IN
 (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id()))));

DROP POLICY IF EXISTS inventory_items_org_access ON public.inventory_items;
CREATE POLICY inventory_items_org_access ON public.inventory_items FOR ALL
 USING (organization_id IN (SELECT id FROM public.organizations WHERE owner_auth_id=auth.user_id()))
 WITH CHECK (organization_id IN (SELECT id FROM public.organizations WHERE owner_auth_id=auth.user_id()));
DROP POLICY IF EXISTS suppliers_org_access ON public.suppliers;
CREATE POLICY suppliers_org_access ON public.suppliers FOR ALL
 USING (organization_id IN (SELECT id FROM public.organizations WHERE owner_auth_id=auth.user_id()))
 WITH CHECK (organization_id IN (SELECT id FROM public.organizations WHERE owner_auth_id=auth.user_id()));

DROP POLICY IF EXISTS inventory_transactions_access ON public.inventory_transactions;
CREATE POLICY inventory_transactions_access ON public.inventory_transactions FOR ALL
 USING (warehouse_id IN (SELECT w.id FROM public.warehouses w WHERE w.project_id IN
 (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id()))))
 WITH CHECK (warehouse_id IN (SELECT w.id FROM public.warehouses w WHERE w.project_id IN
 (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id()))));

DROP POLICY IF EXISTS purchase_request_lines_access ON public.purchase_request_lines;
CREATE POLICY purchase_request_lines_access ON public.purchase_request_lines FOR ALL
 USING (request_id IN (SELECT r.id FROM public.purchase_requests r WHERE r.project_id IN
 (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id()))))
 WITH CHECK (request_id IN (SELECT r.id FROM public.purchase_requests r WHERE r.project_id IN
 (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id()))));

DROP POLICY IF EXISTS purchase_order_lines_access ON public.purchase_order_lines;
CREATE POLICY purchase_order_lines_access ON public.purchase_order_lines FOR ALL
 USING (purchase_order_id IN (SELECT po.id FROM public.purchase_orders po WHERE po.project_id IN
 (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id()))))
 WITH CHECK (purchase_order_id IN (SELECT po.id FROM public.purchase_orders po WHERE po.project_id IN
 (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id()))));

DROP POLICY IF EXISTS documents_project_access ON public.documents;
CREATE POLICY documents_project_access ON public.documents FOR ALL
 USING (project_id IN (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id())))
 WITH CHECK (project_id IN (SELECT p.id FROM public.projects p WHERE p.organization_id IN
 (SELECT o.id FROM public.organizations o WHERE o.owner_auth_id=auth.user_id())));

DROP POLICY IF EXISTS audit_logs_org_access ON public.audit_logs;
CREATE POLICY audit_logs_org_access ON public.audit_logs FOR ALL
 USING (organization_id IN (SELECT id FROM public.organizations WHERE owner_auth_id=auth.user_id()))
 WITH CHECK (organization_id IN (SELECT id FROM public.organizations WHERE owner_auth_id=auth.user_id()));
DROP POLICY IF EXISTS technical_records_org_access ON public.technical_records;
CREATE POLICY technical_records_org_access ON public.technical_records FOR ALL
 USING (organization_id IN (SELECT id FROM public.organizations WHERE owner_auth_id=auth.user_id()))
 WITH CHECK (organization_id IN (SELECT id FROM public.organizations WHERE owner_auth_id=auth.user_id()));
