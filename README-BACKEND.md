# MA Construction Management API

## Important
This repository currently contains a public demo website and the backend foundation. Do not put real company data, credentials, database URLs, API keys, or customer documents in this repository. Configure secrets only in the hosting provider's environment-variable settings.

## Database
Apply `database/schema.sql` to a new PostgreSQL database. The schema includes organizations/users/roles, projects/contracts, BOQ, daily site reports, labor/equipment, inspections, RFIs, drawings/revisions, quantity sheets, warehouses/inventory, procurement, payment certificates, expenses, documents, and audit logs.

## Backend
Build from the repository root using `Dockerfile`. Required environment variables:
- `DATABASE_URL`: PostgreSQL connection URL (use the provider's private/internal URL when app and database share a region).
- `JWT_SECRET_KEY`: a unique random secret of at least 32 bytes.
- `MA_SETUP_KEY`: a one-time setup key used only to create the first owner account.

After deploying and applying the schema:
1. Call `POST /setup/first-owner` once with `setup_key`, `organization_name`, `full_name`, `email`, and a strong password (12+ characters).
2. Remove `MA_SETUP_KEY` from the service environment immediately after creating the owner.
3. Sign in through `POST /auth/login`.
4. Use the returned bearer token for the protected project endpoints.

Health endpoint: `GET /health`.

## Current scope
The initial API implements health checks, one-time owner setup, login, and organization-scoped project listing/creation. Other ERP modules have database tables but their authenticated API workflows and UI integration still need implementation and testing. This is not yet a production-complete ERP.
