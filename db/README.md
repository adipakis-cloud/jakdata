# JAKDATA Database Foundation

The database is the primary foundation for JAKDATA.

## Migration model

- SQL migrations live in `db/migrations`.
- `jakdata_app.py` applies migrations during `init_db()`.
- Applied files are tracked in the `schema_migrations` table.
- Migrations must be additive unless a planned data migration explicitly coordinates reads, writes, and rollback.

## Current baseline

The legacy operational tables remain:

- `users`
- `warga`
- `foto_ktp`
- `audit_log`

The new foundation adds normalized domains for:

- regional hierarchy
- households and residents
- economic categories and assistance status
- local businesses and supply links
- field reports, alerts, sentiment, risk scores, anomalies
- AI recommendations and execution logs

## Local runtime

Required Streamlit secrets:

```toml
DATABASE_URL = "postgresql://user:password@localhost:5432/jakdata"
ENCRYPT_KEY = "replace-with-fernet-key"
SUPABASE_URL = "https://example.supabase.co"
SUPABASE_KEY = "replace-with-service-key"
```

Run locally:

```bash
pip install -r requirements.txt
streamlit run jakdata_app.py
```
