// Supabase Auth "Send SMS" hook -> httpSMS (Android phone with the team SIM sends the OTP).
//
// Demo-only route: a personal SIM is not a DLT-registered sender; production needs a
// registered Indian SMS provider. Test phone numbers in Supabase Auth never reach here.
//
// Secrets (Supabase -> Edge Functions -> Secrets):
//   SEND_SMS_HOOK_SECRET  "v1,whsec_..." generated when the hook is enabled
//   HTTPSMS_API_KEY       from https://httpsms.com/settings
//   HTTPSMS_FROM          the gateway phone's own number, e.g. +9198XXXXXXXX
// Deploy with JWT verification OFF (the hook runs before the user has a JWT).
// Never logs phone numbers or codes.
import { Webhook } from "https://esm.sh/standardwebhooks@1.0.0";

const JSON_HEADERS = { "Content-Type": "application/json" };

function fail(status: number, message: string): Response {
  return new Response(JSON.stringify({ error: { http_code: status, message } }), {
    status,
    headers: JSON_HEADERS,
  });
}

function e164(phone: string): string {
  const digits = phone.replace(/[^\d+]/g, "");
  return digits.startsWith("+") ? digits : `+${digits}`;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return fail(405, "method not allowed");

  const secret = Deno.env.get("SEND_SMS_HOOK_SECRET");
  const apiKey = Deno.env.get("HTTPSMS_API_KEY");
  const from = Deno.env.get("HTTPSMS_FROM");
  if (!secret || !apiKey || !from) return fail(500, "sms hook not configured");

  const payload = await req.text();
  let user: { phone?: string };
  let sms: { otp?: string };
  try {
    const wh = new Webhook(secret.replace("v1,whsec_", ""));
    ({ user, sms } = wh.verify(payload, Object.fromEntries(req.headers)) as {
      user: { phone?: string };
      sms: { otp?: string };
    });
  } catch {
    return fail(401, "invalid signature");
  }
  if (!user?.phone || !sms?.otp || !/^\d{6}$/.test(sms.otp)) return fail(400, "bad payload");

  const content =
    `Aarogya-Saathi OTP: ${sms.otp}. 5 minute mein expire hoga. Kisi ke saath share na karein.`;

  try {
    const resp = await fetch("https://api.httpsms.com/v1/messages/send", {
      method: "POST",
      headers: { "x-api-key": apiKey, ...JSON_HEADERS },
      body: JSON.stringify({ content, from: e164(from), to: e164(user.phone) }),
      signal: AbortSignal.timeout(4000), // Supabase gives HTTP hooks 5 s in total
    });
    if (!resp.ok) {
      console.error(`httpSMS rejected the request: http ${resp.status}`);
      return fail(502, "sms provider error");
    }
  } catch (err) {
    console.error(`httpSMS unreachable: ${(err as Error).name}`);
    return fail(503, "sms provider unreachable");
  }

  return new Response(JSON.stringify({}), { status: 200, headers: JSON_HEADERS });
});
