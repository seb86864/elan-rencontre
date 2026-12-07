# Élan Rencontre — migration Supabase

La branche `supabase-free-migration` conserve le site principal intact et prépare une version de test statique avec Supabase Auth et la base des membres.

## Installation de la base
1. Ouvrir le projet Supabase Élan Rencontre.
2. Aller dans **SQL Editor > New query**.
3. Copier tout le fichier [supabase-setup.sql](./supabase-setup.sql) puis cliquer **Run**.
4. Vérifier que les tables `profiles`, `likes` et `messages` sont créées et que le script s'est terminé sans erreur.

## Authentification
Dans **Authentication > URL Configuration**, mettre comme Site URL l'adresse du site de test et ajouter cette même adresse aux Redirect URLs. Vérifier que le fournisseur Email est activé. Si la confirmation par email est obligatoire, le membre devra cliquer sur le lien reçu avant de se connecter.

## Déploiement d'essai Cloudflare Pages
1. Cloudflare Dashboard > **Workers & Pages > Create > Pages > Connect to Git**.
2. Choisir le dépôt `seb86864/elan-rencontre`.
3. Sélectionner la branche `supabase-free-migration`.
4. Framework preset : **None** ; Build command : vide ; Build output directory : `/` ou le dossier racine proposé par Cloudflare.
5. Déployer l'aperçu. Ne pas basculer le site principal avant les tests.

## Tests indispensables
- Inscription avec une adresse de test, confirmation email si activée, puis connexion.
- Vérifier que le profil apparaît et que bio/intérêts peuvent être modifiés.
- Créer un deuxième compte de test et vérifier la liste de membres.
- Tester J'aime et message entre ces deux comptes.
- Vérifier qu'un compte ne peut pas lire les messages d'autres membres.
- Tester ordinateur et téléphone.

## Sécurité / limites
La page utilise uniquement l'URL du projet et la clé publishable/anon de Supabase. Ne jamais intégrer une clé `service_role` dans le HTML public.
Cette branche est un prototype fonctionnel à tester, pas encore un service prêt pour le public : photos de profil, modération/signalement/blocage, vérification d'âge, conditions d'utilisation, politique de confidentialité, conformité RGPD, anti-spam et paiement ne sont pas finalisés. Les profils d'accueil sont des exemples fictifs.


## Photos de profil, blocage et signalement

Après le script principal `supabase-setup.sql`, exécuter également `supabase-safety-photos.sql` dans le SQL Editor Supabase. Il configure le bucket public des avatars (JPG/PNG/WebP, 5 Mo maximum), limite l’envoi et la modification des photos au dossier propre à chaque compte, puis ajoute les tables sécurisées de blocage et de signalement. Le formulaire de profil permet désormais de choisir et envoyer une photo. Les cartes de membres proposent le signalement et le blocage ; le blocage masque le profil dans la liste de l’utilisateur et les règles SQL empêchent les likes/messages dans les deux sens. Les signalements restent à examiner manuellement depuis Supabase (aucun panneau de modération n’est encore créé).
