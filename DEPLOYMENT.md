# Production Deployment Guide — Telugu Tailor AI Assistant

This project has **three** deployable components plus your existing **Supabase** database:

| Component | Folder | Host | Key Files |
|---|---|---|---|
| **Backend API** | `backend/` | **Render** (Python FastAPI) | `render.yaml`, `backend/Procfile`, `backend/requirements.txt` |
| **Web Frontend** | `src/` | **Vercel** (React + Vite) | `vercel.json`, `src/services/apiConfig.ts` |
| **Database & Auth** | `supabase/` | **Supabase** (existing project) | `supabase/migrations/` (unchanged) |
| **Android App** | `flutter_app/` | **Google Play Console** (APK / AAB) | `flutter_app/lib/services/gemini_agent_service.dart` |

> **Security Rule:** NEVER commit `.env`, `.env.local`, `backend/.env`, `*.jks`, `*.keystore`, or `key.properties` to GitHub. Only keep `GEMINI_API_KEY` on **Render** (server-side). Never put `GEMINI_API_KEY` or Supabase `service_role` keys inside Vercel (`VITE_*`) or Flutter (`--dart-define`).

---

## Stage 1 — Push Production-Ready Code to GitHub

1. Open PowerShell in the project folder:
   ```powershell
   cd d:\Projects\Tailoring_Assistant_AI
   git status
   ```
   Verify that `.env`, `.env.local`, `backend/.env`, and `backend/.venv/` do **NOT** appear in the list.
2. Stage, commit, and push:
   ```powershell
   git add .
   git commit -m "Prepare Python FastAPI backend and production deployment configs"
   git push origin main
   ```
3. Verify on GitHub: open `https://github.com/ramyasri31072006/Tailoring_Assistant_AI` and confirm `backend/`, `render.yaml`, and `vercel.json` appear, and no `.env` or `.venv` files were uploaded.

---

## Stage 2 — Deploy FastAPI Backend on Render

1. Open **https://dashboard.render.com** and sign in with **GitHub**.
2. Click **New +** → **Web Service**.
3. Connect repository **`ramyasri31072006/Tailoring_Assistant_AI`** (branch `main`).
4. Enter these exact settings:
   - **Name**: `telugu-tailor-ai-backend`
   - **Root Directory**: `backend`
   - **Runtime**: `Python 3`
   - **Build Command**: `pip install -r requirements.txt`
   - **Start Command**: `uvicorn app.main:app --host 0.0.0.0 --port $PORT`
   - **Health Check Path**: `/health`
   - **Instance Type**: `Free` (or Starter for always-on)
5. Under **Environment Variables**, click **Add Environment Variable** for each row:
   - `PYTHON_VERSION` = `3.13.5`
   - `ENVIRONMENT` = `production`
   - `LOG_LEVEL` = `INFO`
   - `GEMINI_API_KEY` = *(paste your secret key from local `.env`)*
   - `GEMINI_MODEL` = `gemini-4-hydrogen`
   - `GEMINI_TIMEOUT_MS` = `25000`
   - `GEMINI_MAX_ATTEMPTS` = `2`
   - `SUPABASE_URL` = *(paste `VITE_SUPABASE_URL` from local `.env.local`)*
   - `SUPABASE_ANON_KEY` = *(paste `VITE_SUPABASE_ANON_KEY` from local `.env.local`)*
   - `SUPABASE_STORAGE_BUCKET` = `sample-photos`
   - `RATE_LIMIT_PER_MINUTE` = `30`
   - `CORS_ORIGINS` = `http://localhost:5173` *(you will update this to your exact Vercel URL after Stage 3!)*
6. Click **Create Web Service** and wait for the deploy log to show `Your service is live`.
7. Copy your live backend URL (e.g. `https://telugu-tailor-ai-backend.onrender.com`).
8. **Verify**:
   - Open `https://<your-backend>.onrender.com/health` → must show `{"ok":true}`.
   - Open `https://<your-backend>.onrender.com/api/health` → must show `{"ok":true}`.
   - Open `https://<your-backend>.onrender.com/docs` → Swagger UI loads.
   - Run in PowerShell:
     ```powershell
     Invoke-RestMethod -Uri "https://<your-backend>.onrender.com/api/agent/parse-deadline" -Method Post -ContentType "application/json" -Body '{"spokenText":"tomorrow","referenceDateIso":"2026-12-25"}'
     ```
     Must return JSON with `deadlineIso`, `daysFromToday`, `teluguConfirmation`, `englishConfirmation`.

*(Alternative: in Render click **New +** → **Blueprint**, select this repo — Render reads `render.yaml` automatically and prompts only for `sync: false` secrets.)*

---

## Stage 3 — Deploy Web Frontend on Vercel

1. Open **https://vercel.com/new** and sign in with **GitHub**.
2. Click **Import** next to **`ramyasri31072006/Tailoring_Assistant_AI`**.
3. Confirm settings (auto-detected from `vercel.json`):
   - **Framework Preset**: `Vite`
   - **Root Directory**: `./` *(leave blank / repo root)*
   - **Build Command**: `npm run build`
   - **Output Directory**: `dist`
4. Expand **Environment Variables** and add:
   - `VITE_SUPABASE_URL` = *(same as your Supabase project URL)*
   - `VITE_SUPABASE_ANON_KEY` = *(same publishable/anon key — NEVER `service_role`)*
   - `VITE_API_BASE_URL` = `https://<your-backend>.onrender.com` *(no trailing slash!)*
5. Click **Deploy**. Wait until you see the live URL (e.g. `https://tailoring-assistant-ai.vercel.app`).
6. **Now update Render CORS** (critical so the browser allows API calls!):
   - Go back to Render → your backend service → **Environment**.
   - Update `CORS_ORIGINS` to your exact Vercel URL (e.g. `https://tailoring-assistant-ai.vercel.app` — no trailing slash).
   - Click **Save Changes** (Render auto-redeploys).
7. **Verify**:
   - Open your Vercel URL, sign in with your Supabase account.
   - Confirm orders/customers load.
   - Click **“వివరాలు వినిపించు”** — verify full Telugu sentence audio plays from `/api/agent/tts` (not just numbers!).
   - Test deadline voice parsing on **కొత్త ఆర్డర్**.

---

## Stage 4 — Verify Supabase Production Settings

1. Open **https://supabase.com/dashboard** → select your project.
2. **Authentication → URL Configuration**:
   - Set **Site URL** to `https://<your-app>.vercel.app`.
   - Under **Redirect URLs**, add `https://<your-app>.vercel.app/**`.
3. **Database → Tables**:
   - Confirm `customers` and `orders` both show **RLS enabled**. Never disable RLS.
   - Confirm both migrations from `supabase/migrations/` have been applied (do NOT reset existing data).
4. **Storage** *(only needed if using `/api/storage/sample-photo` cross-device uploads)*:
   - Open **Storage → New bucket** → name it `sample-photos`.
   - Add RLS policies on `storage.objects` scoped to `bucket_id = 'sample-photos'` and `(storage.foldername(name))[1] = (select auth.uid())::text` for `INSERT`, `SELECT`, and `UPDATE` (required for upsert) `TO authenticated`.

---

## Stage 5 — Flutter Android Release Build (APK & AAB)

> Note: Run these steps on a computer with **Flutter SDK**, **Android Studio**, and **JDK 17** installed (`flutter doctor` passes). The `flutter_app/android/` folder has not been generated yet.

1. Generate the Android platform files (keeps your existing `lib/` and `pubspec.yaml` intact):
   ```powershell
   cd d:\Projects\Tailoring_Assistant_AI\flutter_app
   flutter create . --platforms=android --org com.telugutailor
   flutter pub get
   ```
2. Add permissions inside `flutter_app/android/app/src/main/AndroidManifest.xml` (inside `<manifest>`, above `<application>`):
   ```xml
   <uses-permission android:name="android.permission.INTERNET" />
   <uses-permission android:name="android.permission.RECORD_AUDIO" />
   <uses-permission android:name="android.permission.CAMERA" />
   ```
3. **Create a release signing keystore** (keep it safe & backed up — NEVER commit to GitHub):
   ```powershell
   keytool -genkey -v -keystore "$HOME\telugu-tailor-upload-keystore.jks" -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
   Create `flutter_app/android/key.properties` (already git-ignored):
   ```properties
   storePassword=YOUR_STORE_PASSWORD
   keyPassword=YOUR_KEY_PASSWORD
   keyAlias=upload
   storeFile=C:\\Users\\YOUR_USER\\telugu-tailor-upload-keystore.jks
   ```
   Follow the official Flutter Android signing steps in `android/app/build.gradle(.kts)` to read `key.properties` for the `release` buildType.
4. **Build release APK** (for direct testing on your phone — notice NO `GEMINI_API_KEY`!):
   ```powershell
   flutter build apk --release `
     --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co `
     --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_ANON_KEY `
     --dart-define=API_BASE_URL=https://<your-backend>.onrender.com
   ```
   Output: `flutter_app/build/app/outputs/flutter-apk/app-release.apk`
5. **Build Google Play App Bundle (AAB)**:
   ```powershell
   flutter build appbundle --release `
     --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co `
     --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_ANON_KEY `
     --dart-define=API_BASE_URL=https://<your-backend>.onrender.com
   ```
   Output: `flutter_app/build/app/outputs/bundle/release/app-release.aab`
6. **Publish to Google Play Console**:
   - Open **https://play.google.com/console** (one-time \$25 developer account required).
   - Click **Create app** → fill in app name, language (Telugu/English), category, privacy policy URL.
   - Open **Testing → Internal testing** → **Create new release** → upload `app-release.aab`.
   - Complete Store Listing, App Content (Data Safety, Permissions declaration), test on real Android devices, then promote to **Production**.
