// AdMob rewarded-ad server-side verification (SSV) callback.
//
// AdMob calls this URL after a user finishes a rewarded ad:
//   GET /functions/v1/admob-ssv?ad_network=..&ad_unit=..&reward_amount=..
//       &reward_item=..&timestamp=..&transaction_id=..&user_id=..
//       &signature=..&key_id=..
//
// We verify the ECDSA signature with Google's published keys, then credit
// the user (5 coins, max 10 ads a day) once per transaction_id.
// Set this URL in AdMob > Ad unit > Server-side verification.
// Deploy with --no-verify-jwt: Google has no Supabase login; the signature
// is the authentication.

import { createClient } from "npm:@supabase/supabase-js@2";

const KEYS_URL = "https://www.gstatic.com/admob/reward/verifier-keys.json";
const db = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

let keyCache: { at: number; keys: Map<string, CryptoKey> } | null = null;

function b64ToBytes(b64: string): Uint8Array {
  const s = b64.replace(/-/g, "+").replace(/_/g, "/");
  const pad = s.length % 4 === 0 ? "" : "=".repeat(4 - (s.length % 4));
  return Uint8Array.from(atob(s + pad), (c) => c.charCodeAt(0));
}

async function googleKeys(): Promise<Map<string, CryptoKey>> {
  if (keyCache && Date.now() - keyCache.at < 6 * 3600_000) return keyCache.keys;
  const res = await fetch(KEYS_URL);
  const json = await res.json() as { keys: { keyId: number; base64: string }[] };
  const keys = new Map<string, CryptoKey>();
  for (const k of json.keys) {
    keys.set(
      String(k.keyId),
      await crypto.subtle.importKey(
        "spki",
        b64ToBytes(k.base64),
        { name: "ECDSA", namedCurve: "P-256" },
        false,
        ["verify"],
      ),
    );
  }
  keyCache = { at: Date.now(), keys };
  return keys;
}

/// AdMob signs with DER-encoded ECDSA; WebCrypto wants raw r||s (64 bytes).
function derToRaw(der: Uint8Array): Uint8Array {
  let i = 2;
  if (der[1] & 0x80) i += der[1] & 0x7f;
  const readInt = () => {
    if (der[i] !== 0x02) throw new Error("bad der");
    const len = der[i + 1];
    let v = der.slice(i + 2, i + 2 + len);
    i += 2 + len;
    while (v.length > 32 && v[0] === 0) v = v.slice(1);
    const out = new Uint8Array(32);
    out.set(v, 32 - v.length);
    return out;
  };
  const r = readInt();
  const s = readInt();
  const raw = new Uint8Array(64);
  raw.set(r, 0);
  raw.set(s, 32);
  return raw;
}

Deno.serve(async (req) => {
  const url = new URL(req.url);
  const query = url.search.slice(1);
  const sigAt = query.indexOf("&signature=");
  if (sigAt < 0) return new Response("missing signature", { status: 400 });

  // Signed content is everything before "&signature=".
  const message = new TextEncoder().encode(query.slice(0, sigAt));
  const p = url.searchParams;
  const keyId = p.get("key_id") ?? "";
  const signature = p.get("signature") ?? "";
  const userId = p.get("user_id") ?? "";
  const tx = p.get("transaction_id") ?? "";

  const key = (await googleKeys()).get(keyId);
  if (!key) return new Response("unknown key", { status: 403 });
  let ok = false;
  try {
    ok = await crypto.subtle.verify(
      { name: "ECDSA", hash: "SHA-256" },
      key,
      derToRaw(b64ToBytes(signature)),
      message,
    );
  } catch (_) {
    ok = false;
  }
  if (!ok) return new Response("bad signature", { status: 403 });

  // AdMob's "Verify" button in the console sends a test call without a user.
  if (!userId || !tx) return new Response("ok (test)", { status: 200 });

  const { data, error } = await db.rpc("credit_ad_reward", {
    p_user: userId,
    p_transaction: tx,
  });
  if (error) {
    console.error(error);
    return new Response("error", { status: 500 });
  }
  return new Response(data ? "ok" : "not credited", { status: 200 });
});
