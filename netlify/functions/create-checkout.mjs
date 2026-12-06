import { getUser } from "@supabase/supabase-js";

const corsHeaders = {
  "Access-Control-Allow-Origin": process.env.SITE_URL || "https://elan-rencontre.netlify.app",
  "Access-Control-Allow-Headers": "authorization, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

export default async (req) => {
  if (req.method === "OPTIONS") return new Response("", { status: 204, headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Méthode non autorisée." }, 405);

  const stripeSecret = process.env.STRIPE_SECRET_KEY;
  const supabaseUrl = process.env.SUPABASE_URL;
  const supabaseKey = process.env.SUPABASE_ANON_KEY;
  const siteUrl = process.env.SITE_URL;

  if (!stripeSecret || !supabaseUrl || !supabaseKey || !siteUrl) {
    return json({ error: "Configuration serveur incomplète. Contactez l’administrateur." }, 500);
  }

  const token = (req.headers.get("authorization") || "").replace(/^Bearer\s+/i, "");
  if (!token) return json({ error: "Connectez-vous avant de souscrire." }, 401);

  // Vérifie le jeton Supabase auprès de Supabase Auth ; le client ne peut pas usurper un user_id.
  const userResponse = await fetch(`${supabaseUrl}/auth/v1/user`, {
    headers: { apikey: supabaseKey, Authorization: `Bearer ${token}` },
  });
  if (!userResponse.ok) return json({ error: "Session expirée. Reconnectez-vous." }, 401);
  const user = await userResponse.json();

  let body;
  try { body = await req.json(); } catch { return json({ error: "Requête invalide." }, 400); }
  const plan = body.plan;
  const plans = {
    premium: { name: "Élan Premium", amount: "999" },
    vip: { name: "Élan VIP", amount: "1999" },
  };
  if (!plans[plan]) return json({ error: "Abonnement inconnu." }, 400);

  const params = new URLSearchParams();
  params.set("mode", "subscription");
  params.set("success_url", `${siteUrl}/?paiement=succes`);
  params.set("cancel_url", `${siteUrl}/?paiement=annule`);
  params.set("client_reference_id", user.id);
  if (user.email) params.set("customer_email", user.email);
  params.set("line_items[0][price_data][currency]", "eur");
  params.set("line_items[0][price_data][unit_amount]", plans[plan].amount);
  params.set("line_items[0][price_data][recurring][interval]", "month");
  params.set("line_items[0][price_data][product_data][name]", plans[plan].name);
  params.set("metadata[supabase_user_id]", user.id);
  params.set("metadata[plan]", plan);

  const checkout = await fetch("https://api.stripe.com/v1/checkout/sessions", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${stripeSecret}`,
      "Content-Type": "application/x-www-form-urlencoded",
    },
    body: params,
  });
  const result = await checkout.json();
  if (!checkout.ok) return json({ error: "Stripe n’a pas pu créer la session de paiement.", detail: result.error?.message }, 502);
  return json({ url: result.url });
};

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
