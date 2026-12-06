import { createClient } from "@supabase/supabase-js";

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY;

if (!supabaseUrl || !supabaseAnonKey) {
  throw new Error(
    "Missing Supabase configuration. Set VITE_SUPABASE_URL and VITE_SUPABASE_ANON_KEY in recipe_app/.env.local.",
  );
}

/**
 * Browser-safe Supabase client.
 *
 * This client must only receive the publishable/anonymous key. Never replace
 * it with a service-role key: Vite bundles VITE_ variables into browser code.
 */
export const supabase = createClient(supabaseUrl, supabaseAnonKey, {
  auth: {
    // PantryPilot is a browser-only SPA. Implicit flow avoids requiring a
    // PKCE verifier to survive Safari's cross-site OAuth round trip.
    flowType: "implicit",
    persistSession: true,
    autoRefreshToken: true,
    // Let Supabase consume the OAuth callback and publish the session through
    // onAuthStateChange/getSession. The callback page only renders progress.
    detectSessionInUrl: true,
  },
});
