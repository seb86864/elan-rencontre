import type { Handler } from "@netlify/functions";

const json = (statusCode: number, body: unknown) => ({
  statusCode,
  headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  body: JSON.stringify(body),
});

export const handler: Handler = async (event) => {
  if (event.httpMethod !== "POST") return json(405, { error: "Méthode non autorisée." });
  try {
    const stripeKey = process.env.STRIPE_SECRET_KEY;
    const priceId = process.env.STRIPE_PRICE_MONTHLY;
    const supabaseUrl = process.env.SUPABASE_URL;
    const supabaseAnonKey = process.env.SUPABASE_ANON_KEY;
    const siteUrl = process.env.SITE_URL || "https://www.elan-rencontre.fr";
    if (!stripeKey || !priceId || !supabaseUrl || !supabaseAnonKey) {
      return json(503, { error: "Paiement pas encore configuré : variables Stripe/Supabase manquantes." });
    }
    const token = event.headers.authorization?.replace(/^Bearer\s+/i, "");
    if (!token) return json(401, { error: "Connectez-vous avant de souscrire." });
    const authRes = await fetch(`${supabaseUrl}/auth/v1/user`, {
      headers: { apikey: supabaseAnonKey, Authorization: `Bearer ${token}` },
    });
    if (!authRes.ok) return json(401, { error: "Session membre invalide ou expirée." });
    const user = await authRes.json() as { id: string; email?: string };
    const form = new URLSearchParams({
      mode: "subscription",
      "line_items[0][price]": priceId,
      "line_items[0][quantity]": "1",
      success_url: `${siteUrl}/?premium=success&session_id={CHECKOUT_SESSION_ID}`,
      cancel_url: `${siteUrl}/?premium=cancel`,
      client_reference_id: user.id,
      customer_email: user.email || "",
      "subscription_data[metadata][supabase_user_id]": user.id,
      "metadata[supabase_user_id]": user.id,
    });
    const stripeRes = await fetch("https://api.stripe.com/v1/checkout/sessions", {
      method: "POST",
      headers: { Authorization: `Bearer ${stripeKey}`, "Content-Type": "application/x-www-form-urlencoded" },
      body: form,
    });
    const checkout = await stripeRes.json() as { url?: string; error?: { message?: string } };
    if (!stripeRes.ok || !checkout.url) return json(502, { error: checkout.error?.message || "Stripe n’a pas pu créer la session." });
    return json(200, { url: checkout.url });
  } catch (error) {
    console.error("create-checkout:", error);
    return json(500, { error: "Erreur interne lors de la préparation du paiement." });
  }
};
