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
    persistSession: true,
    autoRefreshToken: true,
    // OAuth callbacks are exchanged explicitly by OAuthCallbackPage so the
    // PKCE code cannot be consumed concurrently by the auth provider.
    detectSessionInUrl: false,
  },
});
