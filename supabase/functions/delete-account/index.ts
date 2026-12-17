import { createClient } from "npm:@supabase/supabase-js@2";
import { handle } from "./handler.ts";

// Supabase sets both of these. The service role key never leaves the server.
const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false, autoRefreshToken: false } },
);

Deno.serve((request) => handle(request, admin));
