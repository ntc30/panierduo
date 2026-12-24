import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Content-Type": "application/json",
};

interface PushPayload {
  household_id?: string;
  actor_user_id?: string;
  title?: string;
  body?: string;
  list_id?: string;
}

interface ServiceAccount {
  client_email: string;
  private_key: string;
  project_id: string;
}

function base64UrlEncode(input: Uint8Array | string): string {
  const bytes =
    typeof input === "string" ? new TextEncoder().encode(input) : input;
  let binary = "";
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const clean = pem
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\s+/g, "");
  const raw = atob(clean);
  const bytes = new Uint8Array(raw.length);
  for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
  return bytes.buffer;
}

async function getGoogleAccessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claim = base64UrlEncode(
    JSON.stringify({
      iss: sa.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: now,
      exp: now + 3600,
    }),
  );
  const signingInput = `${header}.${claim}`;

  const cryptoKey = await crypto.subtle.importKey(
    "pkcs8",
    pemToArrayBuffer(sa.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    cryptoKey,
    new TextEncoder().encode(signingInput),
  );
  const jwt = `${signingInput}.${base64UrlEncode(new Uint8Array(signature))}`;

  const tokenRes = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });
  if (!tokenRes.ok) {
    throw new Error(`OAuth token error: ${tokenRes.status} ${await tokenRes.text()}`);
  }
  const tokenJson = await tokenRes.json();
  return tokenJson.access_token as string;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: CORS_HEADERS });
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(JSON.stringify({ error: "Missing authorization" }), {
        status: 401,
        headers: CORS_HEADERS,
      });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

    // Vérifie l'identité du demandeur via son JWT.
    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const {
      data: { user },
      error: authErr,
    } = await userClient.auth.getUser();
    if (authErr || !user) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: CORS_HEADERS,
      });
    }

    const payload = (await req.json()) as PushPayload;
    const householdId = payload.household_id?.trim();
    const title = payload.title?.trim();
    const body = payload.body?.trim() ?? "";

    if (!householdId || !title) {
      return new Response(
        JSON.stringify({ error: "household_id and title are required" }),
        { status: 400, headers: CORS_HEADERS },
      );
    }

    // Vérifie que l'appelant est membre du foyer ciblé.
    const { data: membership } = await userClient
      .from("household_members")
      .select("user_id")
      .eq("household_id", householdId)
      .eq("user_id", user.id)
      .maybeSingle();

    if (!membership) {
      return new Response(JSON.stringify({ error: "Forbidden" }), {
        status: 403,
        headers: CORS_HEADERS,
      });
    }

    const saRaw = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
    if (!saRaw) {
      return new Response(
        JSON.stringify({
          ok: true,
          configured: false,
          message:
            "Secret FIREBASE_SERVICE_ACCOUNT_JSON non configuré dans Supabase.",
        }),
        { status: 200, headers: CORS_HEADERS },
      );
    }

    const sa = JSON.parse(saRaw) as ServiceAccount;
    const adminClient = createClient(supabaseUrl, serviceRoleKey);

    const { data: tokens } = await adminClient
      .from("device_push_tokens")
      .select("id, token, user_id, platform")
      .eq("household_id", householdId)
      .neq("user_id", payload.actor_user_id ?? user.id);

    if (!tokens || tokens.length === 0) {
      return new Response(
        JSON.stringify({ ok: true, configured: true, sent: 0 }),
        { status: 200, headers: CORS_HEADERS },
      );
    }

    const accessToken = await getGoogleAccessToken(sa);
    const fcmEndpoint = `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;

    let sent = 0;
    const staleIds: string[] = [];

    for (const row of tokens) {
      const listId = payload.list_id?.trim() ?? "";
      const targetLink = listId
        ? `https://panierduo.pages.dev/?list_id=${encodeURIComponent(listId)}`
        : "https://panierduo.pages.dev/";
      const fcmRes = await fetch(fcmEndpoint, {
        method: "POST",
        headers: {
          Authorization: `Bearer ${accessToken}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          message: {
            token: row.token,
            notification: { title, body },
            data: {
              household_id: householdId,
              list_id: listId,
              title,
              body,
            },
            android: {
              priority: "HIGH",
              notification: {
                sound: "default",
                color: "#10B981",
                click_action: "FLUTTER_NOTIFICATION_CLICK",
              },
            },
            webpush: {
              notification: {
                title,
                body,
                icon: "https://panierduo.pages.dev/icons/Icon-192.png?v=3",
                badge: "https://panierduo.pages.dev/icons/Icon-192.png?v=3",
                data: {
                  household_id: householdId,
                  list_id: listId,
                  url: targetLink,
                },
              },
              fcm_options: {
                link: targetLink,
              },
            },
          },
        }),
      });

      if (fcmRes.ok) {
        sent++;
      } else {
        const errText = await fcmRes.text();
        if (errText.includes("UNREGISTERED") || errText.includes("INVALID_ARGUMENT")) {
          staleIds.push(row.id);
        }
      }
    }

    if (staleIds.length > 0) {
      await adminClient.from("device_push_tokens").delete().in("id", staleIds);
    }

    return new Response(
      JSON.stringify({
        ok: true,
        configured: true,
        sent,
        cleaned: staleIds.length,
      }),
      { status: 200, headers: CORS_HEADERS },
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: String(err) }),
      { status: 500, headers: CORS_HEADERS },
    );
  }
});
