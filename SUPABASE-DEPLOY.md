# Élan Rencontre — branche de migration Supabase

Cette branche prépare le remplacement de Netlify Identity par Supabase Auth et les profils Supabase. Elle ne doit pas être publiée en production avant les étapes ci-dessous.

## 1. Créer la table des profils
Dans Supabase, ouvrez le projet Élan Rencontre, puis **SQL Editor > New query**.
Copiez le contenu de [supabase-setup.sql](./supabase-setup.sql), cliquez sur **Run** et vérifiez qu'il se termine sans erreur.

## 2. Vérifier la configuration Auth
Dans Supabase : **Authentication > URL Configuration**
- Site URL : l'URL de votre site publié (par exemple l'adresse Cloudflare Pages ou Netlify)
- Redirect URLs : ajoutez cette URL et son chemin de confirmation si nécessaire.
Dans Authentication > Providers, vérifiez que Email est activé.

## 3. Publier la branche
Publiez la branche `supabase-free-migration` comme site de test (Cloudflare Pages ou autre hébergement statique), pas encore sur le site public principal.

## 4. Tester avant de lancer
- créer un compte avec une adresse de test ;
- confirmer le courriel si Supabase le demande ;
- se connecter ;
- vérifier que le profil apparaît ;
- tester un pseudo déjà utilisé ;
- tester sur mobile et ordinateur.

## Sécurité
La page utilise uniquement l'URL Supabase et la clé publishable/anon du navigateur. **Ne jamais mettre la clé `service_role` dans le HTML public.** Les profils fictifs visibles en page d'accueil restent des exemples ; les likes, la messagerie, les photos, la modération, les CGU et la politique de confidentialité ne sont pas encore développés.

## Limites de cette version
L'inscription/connexion et la création/lecture du profil sont préparées. Ce dépôt n'a pas encore été testé en production contre Supabase. Ne pas annoncer le site comme prêt à accueillir publiquement des membres tant que les tests ci-dessus ne sont pas passés.
