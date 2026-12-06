import { createClient } from "@supabase/supabase-js";

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY;

const isPkceVerifierKey = (key: string) => key.endsWith("-code-verifier");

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
 * Keep the short-lived PKCE verifier in both browser storage scopes. Safari
 * can discard localStorage during a cross-site OAuth round trip, while the
 * tab's sessionStorage remains available. Auth sessions still prefer
 * localStorage and only fall back to sessionStorage when necessary.
 */
const authStorage = {
  getItem(key: string) {
    const localValue = readStorage(window.localStorage, key);
    if (localValue !== null) return localValue;
    return readStorage(window.sessionStorage, key);
  },
  setItem(key: string, value: string) {
    const localSaved = writeStorage(window.localStorage, key, value);
    if (isPkceVerifierKey(key)) writeStorage(window.sessionStorage, key, value);
    else if (!localSaved) writeStorage(window.sessionStorage, key, value);
  },
  removeItem(key: string) {
    removeStorage(window.localStorage, key);
    if (isPkceVerifierKey(key) || readStorage(window.sessionStorage, key) !== null) {
      removeStorage(window.sessionStorage, key);
    }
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
    flowType: "pkce",
    storage: authStorage,
    persistSession: true,
    autoRefreshToken: true,
    // Let Supabase consume the OAuth callback and publish the session through
    // onAuthStateChange/getSession. The callback page only renders progress.
    detectSessionInUrl: true,
  },
});
