# Paiements Stripe — Élan Rencontre (branche de test)

Cette intégration ajoute des boutons Premium (9,99 €/mois) et VIP (19,99 €/mois) et une fonction Netlify qui crée une session Stripe Checkout pour un membre connecté. Elle n'est pas encore publiée sur le site en production.

## Ce qui est inclus
- Les boutons d'abonnement dans la page Premium.
- Une fonction serveur `netlify/functions/create-checkout.mjs`.
- La fonction vérifie la session Supabase du membre auprès de Supabase Auth avant de demander une session Stripe.
- Les montants sont fixés côté serveur : Premium 9,99 €/mois ; VIP 19,99 €/mois. Le navigateur ne choisit pas le prix.
- La clé secrète Stripe n'est jamais placée dans le HTML.

## Configuration nécessaire dans Netlify
Dans **Site configuration > Environment variables**, ajouter :
- `STRIPE_SECRET_KEY` : clé secrète Stripe de test au début (préfixe `sk_test_`).
- `SUPABASE_URL` : URL du projet Supabase Élan.
- `SUPABASE_ANON_KEY` : clé publishable/anon Supabase.
- `SITE_URL` : URL exacte du site de test, par exemple `https://elan-rencontre.netlify.app`.

Puis redéployer la branche de test pour que la fonction Netlify soit disponible.

## Configuration Stripe
1. Créer un compte sur https://dashboard.stripe.com/register et terminer les vérifications demandées.
2. Ouvrir le Dashboard Stripe en **mode test**.
3. Dans Developers / API keys, copier la clé secrète de test et l'ajouter uniquement dans les variables Netlify.
4. Tester avec une carte de test Stripe, jamais avec une vraie carte.
5. Avant de passer en mode réel, renseigner les informations légales et bancaires, définir les conditions d'abonnement, le renouvellement, l'annulation, les remboursements et les mentions obligatoires.

## Important : étape non terminée
Cette version ouvre une page Stripe Checkout pour souscrire, mais elle **ne débloque pas automatiquement les fonctions Premium après paiement**. Il faut encore ajouter et tester un webhook Stripe signé qui confirme les abonnements, enregistre leur statut dans Supabase et traite les renouvellements/annulations. Ne pas annoncer le paiement comme prêt pour le public avant cette étape, les tests de bout en bout et la validation juridique/RGPD.

## Tester
- Sans connexion : le site demande de se connecter avant d'ouvrir Stripe.
- Avec un compte Supabase de test : bouton Premium/VIP ouvre Stripe Checkout.
- Annuler le checkout : retour sur le site avec `?paiement=annule`.
- Paiement réussi en mode test : retour sur le site avec `?paiement=succes`.
- Vérifier les logs de la fonction Netlify en cas d'erreur.

Ne jamais exposer `STRIPE_SECRET_KEY` ou une clé Supabase `service_role` dans le code HTML public, GitHub ou une capture d'écran.
