import type { Handler } from "@netlify/functions";
import { createHmac, timingSafeEqual } from "node:crypto";

const response = (statusCode: number, body: string) => ({
  statusCode,
  headers: { "Content-Type": "text/plain" },
  body,
});

function verifyStripeSignature(payload: string, header: string, secret: string): boolean {
  const parts = header.split(",").map((part) => part.split("="));
  const timestamp = parts.find(([key]) => key === "t")?.[1];
  const signatures = parts.filter(([key]) => key === "v1").map(([, value]) => value);
  if (!timestamp || !signatures.length) return false;
  const age = Math.abs(Date.now() / 1000 - Number(timestamp));
  if (!Number.isFinite(age) || age > 300) return false;
  const expected = createHmac("sha256", secret).update(`${timestamp}.${payload}`).digest("hex");
  return signatures.some((sig) => {
    try { return timingSafeEqual(Buffer.from(sig, "hex"), Buffer.from(expected, "hex")); }
    catch { return false; }
  });
}

export const handler: Handler = async (event) => {
  if (event.httpMethod !== "POST") return response(405, "Method not allowed");
  const secret = process.env.STRIPE_WEBHOOK_SECRET;
  const supabaseUrl = process.env.SUPABASE_URL;
  const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!secret || !supabaseUrl || !serviceKey) return response(503, "Webhook configuration missing");
  const signature = event.headers["stripe-signature"];
  const payload = event.body || "";
  if (!signature || !verifyStripeSignature(payload, signature, secret)) return response(400, "Invalid Stripe signature");

  try {
    const stripeEvent = JSON.parse(payload) as { type: string; data: { object: any } };
    const obj = stripeEvent.data.object;
    let userId: string | undefined;
    let premium = false;
    let subscriptionId: string | null = null;
    let customerId: string | null = null;
    let premiumUntil: string | null = null;

    if (stripeEvent.type === "checkout.session.completed" || stripeEvent.type === "checkout.session.async_payment_succeeded") {
      if (obj.mode !== "subscription" || obj.payment_status !== "paid") return response(200, "Ignored: not a paid subscription");
      userId = obj.client_reference_id || obj.metadata?.supabase_user_id;
      subscriptionId = typeof obj.subscription === "string" ? obj.subscription : obj.subscription?.id || null;
      customerId = typeof obj.customer === "string" ? obj.customer : obj.customer?.id || null;
      premium = true;
    } else if (stripeEvent.type === "customer.subscription.updated" || stripeEvent.type === "customer.subscription.deleted") {
      userId = obj.metadata?.supabase_user_id;
      subscriptionId = obj.id || null;
      customerId = typeof obj.customer === "string" ? obj.customer : obj.customer?.id || null;
      premium = stripeEvent.type !== "customer.subscription.deleted" && ["active", "trialing"].includes(obj.status);
      premiumUntil = obj.current_period_end ? new Date(obj.current_period_end * 1000).toISOString() : null;
    } else {
      return response(200, "Event ignored");
    }
    if (!userId) return response(400, "Missing Supabase user ID");
    const update = await fetch(`${supabaseUrl}/rest/v1/profiles?id=eq.${encodeURIComponent(userId)}`, {
      method: "PATCH",
      headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}`, "Content-Type": "application/json", Prefer: "return=minimal" },
      body: JSON.stringify({ is_premium: premium, stripe_customer_id: customerId, stripe_subscription_id: subscriptionId, premium_until: premiumUntil, updated_at: new Date().toISOString() }),
    });
    if (!update.ok) {
      console.error("Supabase premium update failed:", update.status, await update.text());
      return response(500, "Could not update member premium status");
    }
    return response(200, "Premium status updated");
  } catch (error) {
    console.error("stripe-webhook:", error);
    return response(500, "Webhook processing failed");
  }
};
