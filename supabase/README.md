# Supabase setup

1. In the Supabase SQL Editor for your project, run
   `migrations/202612020001_initial_schema.sql`.
2. Run `migrations/202612040001_add_order_pickup_date.sql` to add pickup tracking
   for orders. Income is recorded only after an order is marked as picked up.
3. Enable email/password sign-up in **Authentication → Providers**. New accounts
   are isolated by their authenticated user ID through the migration's RLS
   policies.
4. The web app uses `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` from
   `.env.local`. The public/publishable key is intended for client use; never
   put a `service_role` key in a browser or Flutter app.
5. Run the Flutter app with the same project URL and public key:

   ```powershell
   cd flutter_app
   flutter pub get
   flutter run --dart-define=SUPABASE_URL=https://uycfpsoibkokdljqvgmf.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_KEY
   ```

The web app stores customer and order records in Supabase after sign-in. Existing
browser `localStorage` records are not automatically imported. Photo binary
uploads are not configured: browser data URLs are stored inside garment JSON,
while Flutter photo paths remain device-local. Use Supabase Storage for
cross-device photo access.
