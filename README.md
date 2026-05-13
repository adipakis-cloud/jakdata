# jakdata
Aplikasi Pendataan Warga DKI Jakarta

## Run locally

```bash
pip install -r requirements.txt
streamlit run jakdata_app.py
```

Configure Streamlit secrets with `DATABASE_URL`, `ENCRYPT_KEY`, `SUPABASE_URL`, and `SUPABASE_KEY`.

## Architecture

- Phase 1 audit: `docs/architecture_audit.md`
- Database migrations: `db/migrations`
- Database notes: `db/README.md`
