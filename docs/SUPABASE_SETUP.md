# Connect your own Supabase project

Takes about 15 minutes. Skip it to run the demo.

1. **Create a project** at [supabase.com](https://supabase.com).
2. **Create the table.** Open SQL Editor, paste `supabase/migrations/20261217000000_create_visits.sql` and run it.
3. **Create a Google login.** In [Google Cloud Console](https://console.cloud.google.com), set up the OAuth consent screen, then create an OAuth client ID of type **Web application**. Add this authorised redirect URI:
   `https://<your-project>.supabase.co/auth/v1/callback`
4. **Turn on Google.** In Supabase, go to Authentication > Sign In / Providers > Google and paste the client ID and client secret. The secret belongs only here, never in this repository.
5. **Allow the app's link.** In Authentication > URL Configuration, add this redirect URL:
   `com.example.shopvisits://auth-callback`
6. **Add the settings.** Create `Config/Supabase.local.xcconfig` (ignored by git). Leave `https://` off the host:

   ```
   SUPABASE_HOST = <your-project>.supabase.co
   SUPABASE_PUBLISHABLE_KEY = <your publishable key>
   ```
7. Run `./run.sh`. The first screen now shows **Continue with Google**.

Use the **publishable** key, which is designed to ship inside apps. Never use the secret or `service_role` key: it bypasses row level security.

To go back to the demo, delete `Config/Supabase.local.xcconfig`.

## Check it worked

1. Sign in, log a visit and wait for "Synced". The row should appear in Table Editor > visits.
2. Turn off the Mac's Wi-Fi, log another visit, then quit and reopen the app. It should be listed as not synced.
3. Turn Wi-Fi on. It should sync without a tap.
