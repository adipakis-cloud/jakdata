# JAKDATA Phase 1 Architecture Audit

Date: 2026-05-13

## 1. Current Architecture Summary

### Runtime and application shape

- Current runtime is a single Streamlit application in `jakdata_app.py`.
- The application combines UI rendering, CSS, authentication, database access, schema creation, file upload logic, dashboard queries, and admin workflows in one file.
- Local execution is Python-first:
  - `streamlit run jakdata_app.py`
  - dependencies listed in `requirements.txt`
  - PostgreSQL connection read from `st.secrets["DATABASE_URL"]`
- There is no separate backend API layer, no frontend framework, and no Prisma/Node project in the repository.

### Backend structure

- Backend logic exists as in-process Streamlit functions:
  - PostgreSQL connection helpers: `get_db`, `run_query`, `run_query_one`
  - auth helpers: `login`, `logout`, `hash_password`
  - data workflows: citizen input, coordinator management, audit log, photo archive
- SQL is embedded directly in UI functions, which makes business rules hard to test independently.
- Existing tables created inline:
  - `users`
  - `warga`
  - `foto_ktp`
  - `audit_log`

### Frontend structure

- Frontend is Streamlit page functions:
  - dashboard
  - citizen input
  - citizen list
  - coordinator management
  - photo archive
  - audit log
  - account settings
- CSS is embedded in `jakdata_app.py`.
- There are no reusable page/component modules yet.

### Prisma schema

- No `schema.prisma`, `package.json`, or Node/Prisma project exists.
- The current source of truth was inline PostgreSQL DDL inside `init_db`.
- This change introduces additive SQL migrations under `db/migrations` instead of adding an unused Prisma layer prematurely.

### Auth flow

- Username/password auth is handled inside Streamlit session state.
- Passwords are SHA-256 hashes without per-user salt or adaptive password hashing.
- Brute-force protection exists through `login_attempts` and `locked_until`.
- Role gates exist in UI navigation and page handlers for Admin-only pages.

### Territory hierarchy

- DKI Jakarta hierarchy is currently hardcoded in the Python constant `WILAYAH_DKI`.
- The previous database stored territory as text columns on `users` and `warga`.
- There were no normalized province/city/district/village/RW/RT tables.

### API consistency

- There is no HTTP API layer.
- Data access is inconsistent because SQL queries are embedded in page functions.
- Error handling in `run_query` currently returns empty results or false on failure, which can hide operational issues.

### AI module placement

- No AI module exists yet.
- There is no persistence model for AI reasoning, audit, execution, risk scoring, anomaly detection, or recommendations.

### Operational dashboard structure

- Dashboard currently focuses on counts, coordinator performance, and simple regional aggregation.
- It does not yet include operational alerts, risk scores, anomaly events, business circulation, assistance distribution, or AI recommendations.

## 2. Critical Problems

1. **Database source of truth was embedded in application startup**
   - Inline DDL blocks are difficult to review, version, test, roll back, or promote between environments.

2. **Territory is stored as free text**
   - City, district, village, RW, and RT values can drift from official hierarchy.
   - Aggregations and authorization scopes become fragile as data grows.

3. **Citizen model is too flat**
   - `warga` stores a person record but does not model households, household heads, assistance enrollment, economic status history, or vulnerability scoring.

4. **Business intelligence domain is missing**
   - UMKM, warung, warmindo, supply links, and transaction visibility have no tables.

5. **Operational intelligence domain is missing**
   - Field reports, alerts, sentiment, risk scoring, anomaly events, and recommendation lifecycle are not persisted.

6. **Auth and security need strengthening**
   - SHA-256 password hashing is not sufficient for long-term production use.
   - Role checks are UI-level and should eventually move into service/query boundaries.

7. **Single-file architecture blocks maintainability**
   - UI, data access, schema, auth, and storage concerns are tightly coupled.

## 3. Scalability Risks

- **Data quality risk:** text-based regional fields will create duplicate spellings and inconsistent hierarchy.
- **Operational risk:** migration failures are hard to diagnose if schema changes are hidden inside app startup.
- **Security risk:** weak password hashing and broad query helpers increase exposure as roles expand.
- **Performance risk:** dashboard aggregation on free-text columns and missing indexes will degrade with larger citizen records.
- **AI governance risk:** AI recommendations without persisted context, confidence, review status, and execution logs cannot be audited.
- **Frontend risk:** large Streamlit page functions will become difficult to extend for field workflows and dashboards.

## 4. Recommended Database Improvements

Implemented in this phase:

- Added SQL migration runner with `schema_migrations`.
- Added normalized regional hierarchy:
  - `region_provinces`
  - `region_cities`
  - `region_districts`
  - `region_villages`
  - `region_rws`
  - `region_rts`
- Seeded DKI province/city/district/village data from the existing `WILAYAH_DKI` constant.
- Added citizen foundation:
  - `households`
  - `residents`
  - `economic_categories`
  - `resident_economic_profiles`
  - `assistance_programs`
  - `assistance_enrollments`
- Added business foundation:
  - `business_entities`
  - `business_supply_links`
  - `business_transaction_summaries`
- Added intelligence and AI foundation:
  - `field_reports`
  - `operational_alerts`
  - `public_sentiment_reports`
  - `area_risk_scores`
  - `anomaly_events`
  - `ai_recommendations`
  - `ai_execution_logs`

Next recommended database steps:

1. Backfill `households` and `residents` from existing `warga`.
2. Replace new citizen writes so they create normalized `households` and `residents` records together with legacy `warga` until migration is complete.
3. Move region selectors from hardcoded Python data to `region_*` tables.
4. Add stronger identity fields:
   - salted password hashes
   - resident NIK hash for matching
   - encrypted sensitive fields only where needed
5. Add data access policies by role and territory scope.
6. Add operational materialized views for dashboard performance.

## 5. Recommended Folder Structure

Recommended near-term Python-first structure:

```text
jakdata/
  app.py
  config/
    settings.py
  core/
    security.py
    audit.py
    database.py
  data/
    regions.py
  repositories/
    users.py
    citizens.py
    regions.py
    businesses.py
    intelligence.py
  services/
    auth_service.py
    citizen_service.py
    business_service.py
    intelligence_service.py
    ai_orchestration_service.py
  pages/
    dashboard.py
    input_warga.py
    data_warga.py
    manajemen_tim.py
    archive_foto.py
    audit_log.py
    pengaturan.py
  storage/
    supabase_storage.py
  db/
    migrations/
    seeds/
  docs/
```

Recommended later API/frontend split if the platform outgrows Streamlit:

```text
backend/
  app/
    api/
    core/
    models/
    repositories/
    services/
    workers/
  db/
    migrations/
frontend/
  src/
    app/
    components/
    features/
    lib/
ai/
  prompts/
  orchestration/
  evaluators/
docs/
```

## Current Phase 1 Implementation Notes

- `db/migrations/001_operational_intelligence_foundation.sql` is additive and does not remove existing tables.
- `jakdata_app.py` now applies SQL migrations once and records them in `schema_migrations`.
- The app seeds normalized DKI province/city/district/village records on startup.
- RW and RT tables are intentionally not fully preseeded; they should be created from operational assignments and household/citizen input to avoid fake administrative units.
