# Telugu Tailor AI Assistant — Python FastAPI Backend

Migrated from the TypeScript/Express backend (`server.ts`) to Python **FastAPI** while preserving full compatibility with the React web frontend (`src/`), Flutter mobile app (`flutter_app/`), and existing Supabase Postgres schema & RLS policies (`supabase/`).

## Structure

```text
backend/
├── app/
│   ├── main.py                  # FastAPI app, CORS, router wiring, prod SPA serving
│   ├── config.py                # Environment loading (.env, ../.env.local, ../.env)
│   ├── database/
│   │   └── supabase_client.py   # Anon/JWT-scoped Supabase client & auth dependency
│   ├── models/
│   │   ├── agent.py             # Request/response schemas for /api/agent/*
│   │   ├── auth.py              # Auth user schemas
│   │   └── tailor.py            # Customer, Order, Garment, Storage schemas
│   ├── routes/
│   │   ├── health.py            # GET /api/health
│   │   ├── agent.py             # POST /api/agent/*
│   │   ├── auth.py              # GET /api/auth/me
│   │   ├── data.py              # /api/data, /api/customers*, /api/orders*
│   │   ├── storage.py           # POST /api/storage/sample-photo
│   │   └── notifications.py     # POST /api/notifications/whatsapp-url
│   ├── services/
│   │   ├── gemini_service.py    # Google GenAI SDK wrapper
│   │   └── supabase_service.py  # RLS-scoped repository & storage upload
│   └── utils/
│       ├── deadline_parser.py   # Deterministic Telugu/English relative date parser
│       ├── errors.py            # HTTP error mapping matching server.ts
│       └── notifications.py     # Telugu WhatsApp message/URL builder
├── tests/
│   └── test_api.py              # Pytest unit & API contract tests
├── requirements.txt
└── .env.example
```

## Setup

### 1. Create virtual environment & install dependencies

```powershell
cd d:\Projects\Tailoring_Assistant_AI\backend
python -m venv .venv
.\.venv\Scripts\pip.exe install -r requirements.txt
```

### 2. Configure environment variables

Copy `.env.example` to `backend/.env` (or rely on the existing root `.env.local` and `.env`, which `app/config.py` loads automatically as fallbacks):

- `GEMINI_API_KEY` — Required for `/api/agent/*` Gemini calls.
- `GEMINI_MODEL` — Optional, defaults to `gemini-4-hydrogen` (matching `server.ts`).
- `GEMINI_TIMEOUT_MS` — Optional, defaults to `25000`.
- `GEMINI_MAX_ATTEMPTS` — Optional, defaults to `2` (avoids hanging on transient upstream `503` spikes).
- `SUPABASE_URL` / `VITE_SUPABASE_URL` — Supabase project URL.
- `SUPABASE_ANON_KEY` / `VITE_SUPABASE_ANON_KEY` — Supabase public/publishable anon key (never use `service_role`).
- `SUPABASE_STORAGE_BUCKET` — Optional, defaults to `sample-photos`.
- `APP_URL`, `PORT` (default `3000`), `CORS_ORIGINS`, `ENVIRONMENT`.

## Run the Server

```powershell
cd d:\Projects\Tailoring_Assistant_AI\backend
.\.venv\Scripts\uvicorn.exe app.main:app --host 0.0.0.0 --port 3000 --reload
```

Interactive API docs are available at:
- Swagger UI: `http://localhost:3000/docs`
- OpenAPI JSON: `http://localhost:3000/openapi.json`

### Running with the React Frontend

1. Start the FastAPI backend on port `3000` (command above).
2. In a second terminal from the project root, start Vite:
   ```powershell
   npx vite --port 5173
   ```
   `vite.config.ts` proxies all `/api/*` requests to `http://127.0.0.1:3000`.

### Production Mode

Build the frontend with `npm run build`, then run FastAPI with `ENVIRONMENT=production` to serve `dist/` and `/api/*` from the same server:

```powershell
$env:ENVIRONMENT="production"
.\.venv\Scripts\uvicorn.exe app.main:app --host 0.0.0.0 --port 3000
```

## API Endpoints

| Method | Path | Auth | Description |
|---|---|---|---|
| `GET` | `/api/health` | Public | Returns `{ "ok": true }` |
| `POST` | `/api/agent/parse-deadline` | Public | Parse Telugu/English deadline phrase |
| `POST` | `/api/agent/parse-garment` | Public | Split spoken garments & measurements |
| `POST` | `/api/agent/morning-briefing` | Public | Generate Telugu/English morning briefing |
| `POST` | `/api/agent/voice-command` | Public | Interpret global voice command intent |
| `POST` | `/api/agent/tts` | Public | Synthesize full Telugu speech (`audio/mpeg`) via `gTTS` |
| `GET` | `/api/auth/me` | Bearer JWT | Verify Supabase session & return user |
| `GET` | `/api/data` | Bearer JWT | Load all customers & orders (RLS) |
| `GET` / `PUT` / `DELETE` | `/api/customers` / `/api/customers/{phone}` | Bearer JWT | Manage customers (RLS) |
| `GET` / `POST` / `PUT` / `DELETE` | `/api/orders` / `/api/orders/{order_id}` | Bearer JWT | Manage orders (RLS) |
| `POST` | `/api/orders/{order_id}/complete` | Bearer JWT | Mark order completed |
| `POST` | `/api/orders/{order_id}/pickup` | Bearer JWT | Mark completed order picked up |
| `POST` | `/api/storage/sample-photo` | Bearer JWT | Upload garment sample image to Storage |
| `POST` | `/api/notifications/whatsapp-url` | Public | Build Telugu WhatsApp completion link |

## Testing

```powershell
cd d:\Projects\Tailoring_Assistant_AI\backend
.\.venv\Scripts\pytest.exe -v
```

## Flutter & Database Notes

- The existing `flutter_app/` requires **no changes** and remains intact.
- The existing Supabase Postgres schema (`supabase/migrations/`) is **unchanged**.
- All Supabase endpoints verify the caller's Bearer JWT and execute PostgREST queries with that JWT so RLS (`auth.uid() = owner_id`) remains enforced.
- For `/api/storage/sample-photo`, ensure the bucket named in `SUPABASE_STORAGE_BUCKET` (default `sample-photos`) exists in your Supabase project with appropriate RLS storage policies.
