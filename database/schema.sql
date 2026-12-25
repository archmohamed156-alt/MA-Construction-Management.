-- MA Construction Management AI
-- PostgreSQL schema v1.0. Tenant-scoped construction ERP foundation.
-- Apply with: psql "$DATABASE_URL" -f database/schema.sql
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE IF NOT EXISTS organizations (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 name varchar(200) NOT NULL,
 name_ar varchar(200),
 tax_number varchar(80),
 phone varchar(40),
 email varchar(254),
 address text,
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS users (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 organization_id uuid NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
 full_name varchar(200) NOT NULL,
 email varchar(254) NOT NULL,
 password_hash text NOT NULL,
 role varchar(30) NOT NULL DEFAULT 'engineer' CHECK (role IN ('owner','admin','project_manager','engineer','storekeeper','accountant','viewer')),
 is_active boolean NOT NULL DEFAULT true,
 last_login_at timestamptz,
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE (organization_id,email)
);
CREATE TABLE IF NOT EXISTS projects (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 organization_id uuid NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
 code varchar(80) NOT NULL,
 name varchar(240) NOT NULL,
 name_ar varchar(240),
 client_name varchar(240),
 consultant_name varchar(240),
 location text,
 project_type varchar(80),
 status varchar(30) NOT NULL DEFAULT 'planning' CHECK (status IN ('planning','active','on_hold','completed','cancelled')),
 start_date date,
 planned_end_date date,
 actual_end_date date,
 contract_value numeric(18,2) NOT NULL DEFAULT 0,
 currency char(3) NOT NULL DEFAULT 'EGP',
 description text,
 created_by uuid REFERENCES users(id) ON DELETE SET NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE (organization_id,code)
);
CREATE TABLE IF NOT EXISTS project_members (
 project_id uuid NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
 user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 project_role varchar(40) NOT NULL DEFAULT 'engineer',
 created_at timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY(project_id,user_id)
);
CREATE TABLE IF NOT EXISTS contracts (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 project_id uuid NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
 contract_no varchar(100) NOT NULL,
 title varchar(240) NOT NULL,
 party_name varchar(240),
 contract_value numeric(18,2) NOT NULL DEFAULT 0,
 start_date date,
 end_date date,
 retention_percent numeric(6,3) NOT NULL DEFAULT 0,
 advance_percent numeric(6,3) NOT NULL DEFAULT 0,
 status varchar(30) NOT NULL DEFAULT 'draft',
 terms text,
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(project_id,contract_no)
);
CREATE TABLE IF NOT EXISTS boq_items (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 project_id uuid NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
 parent_id uuid REFERENCES boq_items(id) ON DELETE SET NULL,
 item_code varchar(100) NOT NULL,
 description text NOT NULL,
 description_ar text,
 unit varchar(30) NOT NULL,
 quantity numeric(18,4) NOT NULL DEFAULT 0,
 unit_rate numeric(18,4) NOT NULL DEFAULT 0,
 amount numeric(18,2) GENERATED ALWAYS AS (quantity * unit_rate) STORED,
 section varchar(160),
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(project_id,item_code)
);
CREATE TABLE IF NOT EXISTS daily_reports (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 project_id uuid NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
 report_date date NOT NULL,
 weather varchar(100),
 work_summary text NOT NULL,
 safety_notes text,
 delays text,
 visitors text,
 prepared_by uuid REFERENCES users(id) ON DELETE SET NULL,
 status varchar(20) NOT NULL DEFAULT 'draft',
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(project_id,report_date,prepared_by)
);
CREATE TABLE IF NOT EXISTS daily_labor (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 report_id uuid NOT NULL REFERENCES daily_reports(id) ON DELETE CASCADE,
 trade varchar(100) NOT NULL,
 headcount integer NOT NULL DEFAULT 0 CHECK(headcount >= 0),
 hours numeric(6,2) NOT NULL DEFAULT 8
);
CREATE TABLE IF NOT EXISTS daily_equipment (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 report_id uuid NOT NULL REFERENCES daily_reports(id) ON DELETE CASCADE,
 equipment_name varchar(160) NOT NULL,
 quantity numeric(12,2) NOT NULL DEFAULT 1,
 operating_hours numeric(8,2) NOT NULL DEFAULT 0,
 notes text
);
CREATE TABLE IF NOT EXISTS inspections (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 project_id uuid NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
 ir_number varchar(100) NOT NULL,
 inspection_type varchar(100) NOT NULL,
 location text,
 requested_date date NOT NULL DEFAULT CURRENT_DATE,
 inspection_date date,
 requested_by uuid REFERENCES users(id) ON DELETE SET NULL,
 inspector varchar(200),
 status varchar(30) NOT NULL DEFAULT 'submitted' CHECK(status IN ('draft','submitted','approved','rejected','approved_with_comments','cancelled')),
 remarks text,
 UNIQUE(project_id,ir_number)
);
CREATE TABLE IF NOT EXISTS inspection_items (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 inspection_id uuid NOT NULL REFERENCES inspections(id) ON DELETE CASCADE,
 description text NOT NULL,
 result varchar(30) NOT NULL DEFAULT 'pending',
 comments text
);
CREATE TABLE IF NOT EXISTS rfis (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 project_id uuid NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
 rfi_number varchar(100) NOT NULL,
 subject varchar(240) NOT NULL,
 question text NOT NULL,
 response text,
 raised_by uuid REFERENCES users(id) ON DELETE SET NULL,
 due_date date,
 status varchar(30) NOT NULL DEFAULT 'open',
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(project_id,rfi_number)
);
CREATE TABLE IF NOT EXISTS drawings (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 project_id uuid NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
 drawing_no varchar(120) NOT NULL,
 title varchar(240) NOT NULL,
 discipline varchar(80),
 current_revision varchar(30),
 status varchar(30) NOT NULL DEFAULT 'for_review',
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(project_id,drawing_no)
);
CREATE TABLE IF NOT EXISTS drawing_revisions (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 drawing_id uuid NOT NULL REFERENCES drawings(id) ON DELETE CASCADE,
 revision varchar(30) NOT NULL,
 issue_date date,
 purpose varchar(40),
 status varchar(30) NOT NULL DEFAULT 'submitted',
 file_url text,
 notes text,
 UNIQUE(drawing_id,revision)
);
CREATE TABLE IF NOT EXISTS quantity_sheets (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 project_id uuid NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
 sheet_no varchar(100) NOT NULL,
 title varchar(240) NOT NULL,
 location text,
 prepared_by uuid REFERENCES users(id) ON DELETE SET NULL,
 status varchar(30) NOT NULL DEFAULT 'draft',
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(project_id,sheet_no)
);
CREATE TABLE IF NOT EXISTS quantity_lines (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 sheet_id uuid NOT NULL REFERENCES quantity_sheets(id) ON DELETE CASCADE,
 boq_item_id uuid REFERENCES boq_items(id) ON DELETE SET NULL,
 description text NOT NULL,
 unit varchar(30) NOT NULL,
 length numeric(18,4) NOT NULL DEFAULT 0,
 width numeric(18,4) NOT NULL DEFAULT 0,
 height numeric(18,4) NOT NULL DEFAULT 0,
 factor numeric(18,4) NOT NULL DEFAULT 1,
 quantity numeric(18,4) NOT NULL DEFAULT 0,
 notes text
);
CREATE TABLE IF NOT EXISTS warehouses (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 project_id uuid NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
 code varchar(80) NOT NULL,
 name varchar(200) NOT NULL,
 location text,
 UNIQUE(project_id,code)
);
CREATE TABLE IF NOT EXISTS inventory_items (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 organization_id uuid NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
 sku varchar(100) NOT NULL,
 name varchar(200) NOT NULL,
 name_ar varchar(200),
 unit varchar(30) NOT NULL,
 min_stock numeric(18,4) NOT NULL DEFAULT 0,
 UNIQUE(organization_id,sku)
);
CREATE TABLE IF NOT EXISTS inventory_transactions (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 warehouse_id uuid NOT NULL REFERENCES warehouses(id) ON DELETE CASCADE,
 item_id uuid NOT NULL REFERENCES inventory_items(id) ON DELETE RESTRICT,
 transaction_type varchar(20) NOT NULL CHECK(transaction_type IN ('receipt','issue','transfer_in','transfer_out','adjustment')),
 quantity numeric(18,4) NOT NULL CHECK(quantity > 0),
 unit_cost numeric(18,4) NOT NULL DEFAULT 0,
 reference_no varchar(100),
 transaction_date timestamptz NOT NULL DEFAULT now(),
 notes text,
 created_by uuid REFERENCES users(id) ON DELETE SET NULL
);
CREATE TABLE IF NOT EXISTS suppliers (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 organization_id uuid NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
 name varchar(240) NOT NULL,
 contact_person varchar(200),
 phone varchar(40),
 email varchar(254),
 address text,
 tax_number varchar(80),
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS purchase_requests (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 project_id uuid NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
 request_no varchar(100) NOT NULL,
 requested_by uuid REFERENCES users(id) ON DELETE SET NULL,
 needed_by date,
 status varchar(30) NOT NULL DEFAULT 'draft',
 notes text,
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(project_id,request_no)
);
CREATE TABLE IF NOT EXISTS purchase_request_lines (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 request_id uuid NOT NULL REFERENCES purchase_requests(id) ON DELETE CASCADE,
 item_id uuid REFERENCES inventory_items(id) ON DELETE SET NULL,
 description text NOT NULL,
 unit varchar(30) NOT NULL,
 quantity numeric(18,4) NOT NULL CHECK(quantity > 0)
);
CREATE TABLE IF NOT EXISTS purchase_orders (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 project_id uuid NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
 supplier_id uuid REFERENCES suppliers(id) ON DELETE SET NULL,
 po_number varchar(100) NOT NULL,
 order_date date NOT NULL DEFAULT CURRENT_DATE,
 delivery_date date,
 status varchar(30) NOT NULL DEFAULT 'draft',
 subtotal numeric(18,2) NOT NULL DEFAULT 0,
 tax_amount numeric(18,2) NOT NULL DEFAULT 0,
 total numeric(18,2) NOT NULL DEFAULT 0,
 notes text,
 UNIQUE(project_id,po_number)
);
CREATE TABLE IF NOT EXISTS purchase_order_lines (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 purchase_order_id uuid NOT NULL REFERENCES purchase_orders(id) ON DELETE CASCADE,
 item_id uuid REFERENCES inventory_items(id) ON DELETE SET NULL,
 description text NOT NULL,
 unit varchar(30) NOT NULL,
 quantity numeric(18,4) NOT NULL,
 unit_price numeric(18,4) NOT NULL,
 amount numeric(18,2) GENERATED ALWAYS AS (quantity * unit_price) STORED
);
CREATE TABLE IF NOT EXISTS payment_certificates (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 project_id uuid NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
 certificate_no varchar(100) NOT NULL,
 period_from date,
 period_to date,
 gross_amount numeric(18,2) NOT NULL DEFAULT 0,
 previous_amount numeric(18,2) NOT NULL DEFAULT 0,
 retention_amount numeric(18,2) NOT NULL DEFAULT 0,
 advance_recovery numeric(18,2) NOT NULL DEFAULT 0,
 deductions numeric(18,2) NOT NULL DEFAULT 0,
 net_amount numeric(18,2) NOT NULL DEFAULT 0,
 status varchar(30) NOT NULL DEFAULT 'draft',
 submitted_at date,
 approved_at date,
 UNIQUE(project_id,certificate_no)
);
CREATE TABLE IF NOT EXISTS expenses (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 project_id uuid NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
 expense_date date NOT NULL DEFAULT CURRENT_DATE,
 category varchar(100) NOT NULL,
 description text,
 amount numeric(18,2) NOT NULL CHECK(amount >= 0),
 payment_method varchar(50),
 reference_no varchar(100),
 created_by uuid REFERENCES users(id) ON DELETE SET NULL
);
CREATE TABLE IF NOT EXISTS documents (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 project_id uuid REFERENCES projects(id) ON DELETE CASCADE,
 category varchar(80) NOT NULL,
 title varchar(240) NOT NULL,
 file_name varchar(255) NOT NULL,
 storage_key text NOT NULL,
 mime_type varchar(120),
 file_size bigint,
 uploaded_by uuid REFERENCES users(id) ON DELETE SET NULL,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS audit_logs (
 id bigserial PRIMARY KEY,
 organization_id uuid NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
 user_id uuid REFERENCES users(id) ON DELETE SET NULL,
 action varchar(100) NOT NULL,
 entity_type varchar(100) NOT NULL,
 entity_id uuid,
 details jsonb NOT NULL DEFAULT '{}'::jsonb,
 created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_projects_org_status ON projects(organization_id,status);
CREATE INDEX IF NOT EXISTS idx_daily_reports_project_date ON daily_reports(project_id,report_date DESC);
CREATE INDEX IF NOT EXISTS idx_inventory_tx_warehouse_item_date ON inventory_transactions(warehouse_id,item_id,transaction_date DESC);
CREATE INDEX IF NOT EXISTS idx_documents_project_category ON documents(project_id,category);
CREATE INDEX IF NOT EXISTS idx_audit_org_created ON audit_logs(organization_id,created_at DESC);
