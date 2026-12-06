import { createClient } from "@supabase/supabase-js";

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY;

function readStorage(storage: Storage, key: string) {
  try {
    return storage.getItem(key);
  } catch {
    return null;
  }
}

function writeStorage(storage: Storage, key: string, value: string) {
  try {
    storage.setItem(key, value);
    return true;
  } catch {
    return false;
  }
}

function removeStorage(storage: Storage, key: string) {
  try {
    storage.removeItem(key);
  } catch {
    // Storage can be unavailable in privacy-restricted browser contexts.
  }
}

/**
 * Safari may restrict localStorage around a cross-site OAuth return. Mirror
 * the Supabase auth state into sessionStorage so the current tab can finish
 * sign-in even when localStorage is unavailable.
 */
const authStorage = {
  getItem(key: string) {
    return readStorage(window.localStorage, key) ?? readStorage(window.sessionStorage, key);
  },
  setItem(key: string, value: string) {
    writeStorage(window.localStorage, key, value);
    writeStorage(window.sessionStorage, key, value);
  },
  removeItem(key: string) {
    removeStorage(window.localStorage, key);
    removeStorage(window.sessionStorage, key);
  },
};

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
    storage: authStorage,
    persistSession: true,
    autoRefreshToken: true,
    // Let Supabase consume the OAuth callback and publish the session through
    // onAuthStateChange/getSession. The callback page only renders progress.
    detectSessionInUrl: true,
  },
});
