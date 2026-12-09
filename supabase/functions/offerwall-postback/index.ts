// Server-to-server postback from a survey/offerwall provider.
//
// The provider calls this URL when a user completes a survey or offer:
//   GET /functions/v1/offerwall-postback?user_id=..&tx_id=..&coins=..&type=survey|offer&sig=..
//
// sig = hex(HMAC-SHA256(OFFERWALL_SECRET, `${user_id}:${tx_id}:${coins}:${type}`))
//
// Each provider (BitLabs, CPX Research, AdGem, ayeT...) names these
// parameters and signs them in its own way: adapt `parse()` per provider when
// one is chosen. Negative `coins` means the provider reversed a reward
// (chargeback) and is recorded as such.
//
// Secrets: OFFERWALL_SECRET, plus SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY
// (set automatically by Supabase). Deploy with --no-verify-jwt because the
// provider has no Supabase login; the HMAC is the authentication.

import { createClient } from "npm:@supabase/supabase-js@2";

const secret = Deno.env.get("OFFERWALL_SECRET") ?? "";
const db = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

async function hmacHex(key: string, msg: string): Promise<string> {
  const k = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(key),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign("HMAC", k, new TextEncoder().encode(msg));
  return [...new Uint8Array(sig)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

function parse(url: URL) {
  const p = url.searchParams;
  return {
    userId: p.get("user_id") ?? "",
    txId: p.get("tx_id") ?? "",
    coins: Number.parseInt(p.get("coins") ?? "", 10),
    type: p.get("type") ?? "",
    sig: (p.get("sig") ?? "").toLowerCase(),
  };
}

Deno.serve(async (req) => {
  if (!secret) return new Response("not configured", { status: 500 });
  const { userId, txId, coins, type, sig } = parse(new URL(req.url));

  if (!userId || !txId || !Number.isInteger(coins) || coins === 0 ||
      (type !== "survey" && type !== "offer")) {
    return new Response("bad request", { status: 400 });
  }
  const expected = await hmacHex(secret, `${userId}:${txId}:${coins}:${type}`);
  if (!safeEqual(sig, expected)) return new Response("bad signature", { status: 403 });

  const { data, error } = await db.rpc("credit_provider_reward", {
    p_user: userId,
    p_source: type,
    p_ref: coins < 0 ? `${type}:${txId}:reversal` : `${type}:${txId}`,
    p_coins: coins,
  });
  if (error) {
    console.error(error);
    return new Response("error", { status: 500 });
  }
  // Providers retry until they get 200, so a duplicate is still a success.
  return new Response(data ? "ok" : "duplicate", { status: 200 });
});
