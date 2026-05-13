-- JAKDATA operational intelligence foundation.
-- This migration is additive: it preserves the current Streamlit tables
-- (users, warga, foto_ktp, audit_log) and adds normalized structures for
-- scalable regional intelligence, citizen records, business visibility, and AI.

CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE IF NOT EXISTS region_provinces (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(32) UNIQUE NOT NULL,
    name VARCHAR(160) NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS region_cities (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    province_id UUID NOT NULL REFERENCES region_provinces(id) ON DELETE RESTRICT,
    code VARCHAR(64) UNIQUE NOT NULL,
    name VARCHAR(160) NOT NULL,
    city_type VARCHAR(32) NOT NULL DEFAULT 'city'
        CHECK (city_type IN ('city', 'regency', 'administrative_regency')),
    created_at TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS region_districts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    city_id UUID NOT NULL REFERENCES region_cities(id) ON DELETE RESTRICT,
    code VARCHAR(96) UNIQUE NOT NULL,
    name VARCHAR(160) NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP NOT NULL DEFAULT NOW(),
    UNIQUE (city_id, name)
);

CREATE TABLE IF NOT EXISTS region_villages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    district_id UUID NOT NULL REFERENCES region_districts(id) ON DELETE RESTRICT,
    code VARCHAR(128) UNIQUE NOT NULL,
    name VARCHAR(160) NOT NULL,
    postal_code VARCHAR(16),
    created_at TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP NOT NULL DEFAULT NOW(),
    UNIQUE (district_id, name)
);

CREATE TABLE IF NOT EXISTS region_rws (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    village_id UUID NOT NULL REFERENCES region_villages(id) ON DELETE RESTRICT,
    number INTEGER NOT NULL CHECK (number BETWEEN 1 AND 999),
    created_at TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP NOT NULL DEFAULT NOW(),
    UNIQUE (village_id, number)
);

CREATE TABLE IF NOT EXISTS region_rts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    rw_id UUID NOT NULL REFERENCES region_rws(id) ON DELETE RESTRICT,
    number INTEGER NOT NULL CHECK (number BETWEEN 1 AND 999),
    created_at TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP NOT NULL DEFAULT NOW(),
    UNIQUE (rw_id, number)
);

CREATE INDEX IF NOT EXISTS idx_region_cities_province ON region_cities(province_id);
CREATE INDEX IF NOT EXISTS idx_region_districts_city ON region_districts(city_id);
CREATE INDEX IF NOT EXISTS idx_region_villages_district ON region_villages(district_id);
CREATE INDEX IF NOT EXISTS idx_region_rws_village ON region_rws(village_id);
CREATE INDEX IF NOT EXISTS idx_region_rts_rw ON region_rts(rw_id);

CREATE TABLE IF NOT EXISTS households (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_number VARCHAR(64),
    rt_id UUID REFERENCES region_rts(id) ON DELETE SET NULL,
    village_id UUID REFERENCES region_villages(id) ON DELETE SET NULL,
    address TEXT NOT NULL,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    economic_status VARCHAR(64),
    assistance_status VARCHAR(64) DEFAULT 'unknown',
    vulnerability_score NUMERIC(5,2) CHECK (vulnerability_score IS NULL OR vulnerability_score BETWEEN 0 AND 100),
    source_warga_id INTEGER REFERENCES warga(id) ON DELETE SET NULL,
    created_by_username VARCHAR(100) REFERENCES users(username) ON UPDATE CASCADE ON DELETE SET NULL,
    created_at TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP NOT NULL DEFAULT NOW(),
    UNIQUE (rt_id, household_number)
);

CREATE TABLE IF NOT EXISTS residents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID REFERENCES households(id) ON DELETE SET NULL,
    nik_hash CHAR(64) UNIQUE,
    full_name VARCHAR(255) NOT NULL,
    gender VARCHAR(16) CHECK (gender IS NULL OR gender IN ('male', 'female', 'unknown')),
    birth_date DATE,
    phone_hash CHAR(64),
    is_head_of_household BOOLEAN NOT NULL DEFAULT FALSE,
    civil_status VARCHAR(64),
    occupation VARCHAR(160),
    education_level VARCHAR(80),
    assistance_status VARCHAR(64) DEFAULT 'unknown',
    source_warga_id INTEGER REFERENCES warga(id) ON DELETE SET NULL,
    created_at TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_households_rt ON households(rt_id);
CREATE INDEX IF NOT EXISTS idx_households_village ON households(village_id);
CREATE INDEX IF NOT EXISTS idx_residents_household ON residents(household_id);
CREATE INDEX IF NOT EXISTS idx_residents_source_warga ON residents(source_warga_id);

CREATE TABLE IF NOT EXISTS economic_categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(64) UNIQUE NOT NULL,
    name VARCHAR(160) NOT NULL,
    description TEXT,
    created_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS resident_economic_profiles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    resident_id UUID NOT NULL REFERENCES residents(id) ON DELETE CASCADE,
    category_id UUID REFERENCES economic_categories(id) ON DELETE SET NULL,
    monthly_income_estimate NUMERIC(14,2),
    employment_type VARCHAR(80),
    income_stability VARCHAR(64),
    debt_risk_level VARCHAR(32) CHECK (debt_risk_level IS NULL OR debt_risk_level IN ('low', 'medium', 'high', 'critical')),
    assessed_at TIMESTAMP NOT NULL DEFAULT NOW(),
    assessed_by_username VARCHAR(100) REFERENCES users(username) ON UPDATE CASCADE ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS assistance_programs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code VARCHAR(64) UNIQUE NOT NULL,
    name VARCHAR(160) NOT NULL,
    provider VARCHAR(160),
    program_type VARCHAR(80),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS assistance_enrollments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    program_id UUID NOT NULL REFERENCES assistance_programs(id) ON DELETE RESTRICT,
    resident_id UUID REFERENCES residents(id) ON DELETE CASCADE,
    household_id UUID REFERENCES households(id) ON DELETE CASCADE,
    status VARCHAR(32) NOT NULL DEFAULT 'proposed'
        CHECK (status IN ('proposed', 'verified', 'approved', 'distributed', 'rejected', 'stopped')),
    amount NUMERIC(14,2),
    start_date DATE,
    end_date DATE,
    verification_notes TEXT,
    created_at TIMESTAMP NOT NULL DEFAULT NOW(),
    CHECK (resident_id IS NOT NULL OR household_id IS NOT NULL)
);

CREATE INDEX IF NOT EXISTS idx_assistance_enrollments_program ON assistance_enrollments(program_id);
CREATE INDEX IF NOT EXISTS idx_assistance_enrollments_resident ON assistance_enrollments(resident_id);
CREATE INDEX IF NOT EXISTS idx_assistance_enrollments_household ON assistance_enrollments(household_id);

CREATE TABLE IF NOT EXISTS business_entities (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    business_type VARCHAR(48) NOT NULL
        CHECK (business_type IN ('umkm', 'warung', 'warmindo', 'market_vendor', 'supplier', 'other')),
    name VARCHAR(255) NOT NULL,
    owner_resident_id UUID REFERENCES residents(id) ON DELETE SET NULL,
    rt_id UUID REFERENCES region_rts(id) ON DELETE SET NULL,
    village_id UUID REFERENCES region_villages(id) ON DELETE SET NULL,
    address TEXT,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    sector VARCHAR(120),
    employee_count INTEGER CHECK (employee_count IS NULL OR employee_count >= 0),
    monthly_revenue_estimate NUMERIC(16,2),
    supply_dependency_level VARCHAR(32) CHECK (supply_dependency_level IS NULL OR supply_dependency_level IN ('low', 'medium', 'high', 'critical')),
    transaction_visibility_level VARCHAR(32) NOT NULL DEFAULT 'unknown'
        CHECK (transaction_visibility_level IN ('unknown', 'manual', 'partial', 'integrated')),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS business_supply_links (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    buyer_business_id UUID NOT NULL REFERENCES business_entities(id) ON DELETE CASCADE,
    supplier_business_id UUID REFERENCES business_entities(id) ON DELETE SET NULL,
    external_supplier_name VARCHAR(255),
    commodity VARCHAR(160) NOT NULL,
    estimated_monthly_value NUMERIC(16,2),
    dependency_level VARCHAR(32) CHECK (dependency_level IS NULL OR dependency_level IN ('low', 'medium', 'high', 'critical')),
    created_at TIMESTAMP NOT NULL DEFAULT NOW(),
    CHECK (supplier_business_id IS NOT NULL OR external_supplier_name IS NOT NULL)
);

CREATE TABLE IF NOT EXISTS business_transaction_summaries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    business_id UUID NOT NULL REFERENCES business_entities(id) ON DELETE CASCADE,
    period_start DATE NOT NULL,
    period_end DATE NOT NULL,
    transaction_count INTEGER CHECK (transaction_count IS NULL OR transaction_count >= 0),
    gross_value NUMERIC(16,2),
    cashless_value NUMERIC(16,2),
    supplier_cost_value NUMERIC(16,2),
    notes TEXT,
    created_at TIMESTAMP NOT NULL DEFAULT NOW(),
    CHECK (period_end >= period_start),
    UNIQUE (business_id, period_start, period_end)
);

CREATE INDEX IF NOT EXISTS idx_business_entities_rt ON business_entities(rt_id);
CREATE INDEX IF NOT EXISTS idx_business_entities_village ON business_entities(village_id);
CREATE INDEX IF NOT EXISTS idx_business_supply_links_buyer ON business_supply_links(buyer_business_id);
CREATE INDEX IF NOT EXISTS idx_business_transaction_summaries_business ON business_transaction_summaries(business_id);

CREATE TABLE IF NOT EXISTS field_reports (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    reporter_username VARCHAR(100) REFERENCES users(username) ON UPDATE CASCADE ON DELETE SET NULL,
    report_type VARCHAR(80) NOT NULL,
    severity VARCHAR(32) NOT NULL DEFAULT 'info'
        CHECK (severity IN ('info', 'low', 'medium', 'high', 'critical')),
    title VARCHAR(255) NOT NULL,
    description TEXT NOT NULL,
    village_id UUID REFERENCES region_villages(id) ON DELETE SET NULL,
    rt_id UUID REFERENCES region_rts(id) ON DELETE SET NULL,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    occurred_at TIMESTAMP,
    created_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS operational_alerts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    source_report_id UUID REFERENCES field_reports(id) ON DELETE SET NULL,
    alert_type VARCHAR(80) NOT NULL,
    severity VARCHAR(32) NOT NULL
        CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    status VARCHAR(32) NOT NULL DEFAULT 'open'
        CHECK (status IN ('open', 'acknowledged', 'in_progress', 'resolved', 'dismissed')),
    title VARCHAR(255) NOT NULL,
    description TEXT,
    village_id UUID REFERENCES region_villages(id) ON DELETE SET NULL,
    rt_id UUID REFERENCES region_rts(id) ON DELETE SET NULL,
    assigned_to_username VARCHAR(100) REFERENCES users(username) ON UPDATE CASCADE ON DELETE SET NULL,
    opened_at TIMESTAMP NOT NULL DEFAULT NOW(),
    resolved_at TIMESTAMP
);

CREATE TABLE IF NOT EXISTS public_sentiment_reports (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    village_id UUID REFERENCES region_villages(id) ON DELETE SET NULL,
    rt_id UUID REFERENCES region_rts(id) ON DELETE SET NULL,
    source VARCHAR(80) NOT NULL,
    topic VARCHAR(160) NOT NULL,
    sentiment_score NUMERIC(5,2) CHECK (sentiment_score IS NULL OR sentiment_score BETWEEN -100 AND 100),
    sample_size INTEGER CHECK (sample_size IS NULL OR sample_size >= 0),
    summary TEXT,
    observed_at TIMESTAMP NOT NULL DEFAULT NOW(),
    created_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS area_risk_scores (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    village_id UUID REFERENCES region_villages(id) ON DELETE CASCADE,
    rt_id UUID REFERENCES region_rts(id) ON DELETE CASCADE,
    risk_domain VARCHAR(80) NOT NULL,
    score NUMERIC(5,2) NOT NULL CHECK (score BETWEEN 0 AND 100),
    confidence NUMERIC(5,2) CHECK (confidence IS NULL OR confidence BETWEEN 0 AND 100),
    drivers JSONB NOT NULL DEFAULT '[]'::jsonb,
    calculated_at TIMESTAMP NOT NULL DEFAULT NOW(),
    UNIQUE (village_id, rt_id, risk_domain, calculated_at),
    CHECK (village_id IS NOT NULL OR rt_id IS NOT NULL)
);

CREATE TABLE IF NOT EXISTS anomaly_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    anomaly_type VARCHAR(80) NOT NULL,
    severity VARCHAR(32) NOT NULL
        CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    entity_type VARCHAR(80) NOT NULL,
    entity_id UUID,
    village_id UUID REFERENCES region_villages(id) ON DELETE SET NULL,
    rt_id UUID REFERENCES region_rts(id) ON DELETE SET NULL,
    evidence JSONB NOT NULL DEFAULT '{}'::jsonb,
    detected_at TIMESTAMP NOT NULL DEFAULT NOW(),
    status VARCHAR(32) NOT NULL DEFAULT 'new'
        CHECK (status IN ('new', 'reviewing', 'confirmed', 'false_positive', 'resolved'))
);

CREATE TABLE IF NOT EXISTS ai_recommendations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    model_role VARCHAR(48) NOT NULL
        CHECK (model_role IN ('gpt_reasoning', 'claude_audit', 'manus_execution', 'local_orchestrator')),
    context_type VARCHAR(80) NOT NULL,
    context_id UUID,
    recommendation TEXT NOT NULL,
    rationale TEXT,
    confidence NUMERIC(5,2) CHECK (confidence IS NULL OR confidence BETWEEN 0 AND 100),
    status VARCHAR(32) NOT NULL DEFAULT 'draft'
        CHECK (status IN ('draft', 'reviewed', 'accepted', 'rejected', 'executed')),
    created_by_username VARCHAR(100) REFERENCES users(username) ON UPDATE CASCADE ON DELETE SET NULL,
    created_at TIMESTAMP NOT NULL DEFAULT NOW(),
    reviewed_at TIMESTAMP,
    executed_at TIMESTAMP
);

CREATE TABLE IF NOT EXISTS ai_execution_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    recommendation_id UUID REFERENCES ai_recommendations(id) ON DELETE SET NULL,
    executor_role VARCHAR(48) NOT NULL
        CHECK (executor_role IN ('gpt_reasoning', 'claude_audit', 'manus_execution', 'local_orchestrator', 'human_operator')),
    action VARCHAR(160) NOT NULL,
    input_payload JSONB NOT NULL DEFAULT '{}'::jsonb,
    output_payload JSONB NOT NULL DEFAULT '{}'::jsonb,
    status VARCHAR(32) NOT NULL DEFAULT 'started'
        CHECK (status IN ('started', 'succeeded', 'failed', 'cancelled')),
    error_message TEXT,
    started_at TIMESTAMP NOT NULL DEFAULT NOW(),
    finished_at TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_field_reports_village ON field_reports(village_id);
CREATE INDEX IF NOT EXISTS idx_field_reports_rt ON field_reports(rt_id);
CREATE INDEX IF NOT EXISTS idx_operational_alerts_status ON operational_alerts(status, severity);
CREATE INDEX IF NOT EXISTS idx_public_sentiment_reports_area ON public_sentiment_reports(village_id, rt_id);
CREATE INDEX IF NOT EXISTS idx_area_risk_scores_area ON area_risk_scores(village_id, rt_id, risk_domain);
CREATE INDEX IF NOT EXISTS idx_anomaly_events_status ON anomaly_events(status, severity);
CREATE INDEX IF NOT EXISTS idx_ai_recommendations_context ON ai_recommendations(context_type, context_id);

INSERT INTO economic_categories (code, name, description)
VALUES
    ('very_low_income', 'Very low income', 'Household or resident with critical economic vulnerability.'),
    ('low_income', 'Low income', 'Household or resident requiring periodic assistance review.'),
    ('middle_income', 'Middle income', 'Household or resident with stable baseline economy.'),
    ('productive_micro_business', 'Productive micro business', 'Resident or household with local micro-business activity.')
ON CONFLICT (code) DO NOTHING;

INSERT INTO assistance_programs (code, name, provider, program_type)
VALUES
    ('general_food_support', 'General food support', 'JAKDATA', 'food'),
    ('school_support', 'School support', 'JAKDATA', 'education'),
    ('health_support', 'Health support', 'JAKDATA', 'health'),
    ('micro_business_support', 'Micro business support', 'JAKDATA', 'economic')
ON CONFLICT (code) DO NOTHING;
