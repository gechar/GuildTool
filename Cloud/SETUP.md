# Guild Tool : installer le serveur de la guilde (Supabase, gratuit)

À faire une seule fois (20 à 30 minutes), sans carte bancaire. Ce dossier `Cloud` contient :

| Fichier | Rôle |
|---|---|
| `supabase/migrations/20261008000000_raidplanner.sql` | tables, règles de sécurité (qui lit / qui écrit), dossiers de fichiers |
| `supabase/functions/api/index.ts` | fonction serveur : choix du serveur Discord, rôles, officiers, clé Raid-Helper |
| `public/` | `index.html`, `version.json`, `GuildTool.exe` : à déposer dans le dossier de fichiers public `releases` |

Plan gratuit Supabase : 500 Mo de base, 1 Go de fichiers, 5 Go de téléchargements par mois, 500 000 appels de fonction.
**Le projet se met en pause après 7 jours sans activité** (aucun Sync de personne) : on le relance d'un clic
dans le tableau de bord, rien n'est perdu.

---

## 1. Projet Supabase

1. Crée un compte sur <https://supabase.com> (connexion avec GitHub ou e-mail) puis **New project** :
   nom `guild-tool`, mot de passe de base (garde-le), région **Central EU (Frankfurt)**.
2. **Project Settings > API** (ou **Data API**) : note l'**URL du projet** (`https://xxxx.supabase.co`) et la clé
   **anon / public** (pas la clé *service_role*, qui doit rester secrète).

## 2. Discord (l'application de ton bot)

1. <https://discord.com/developers/applications> > l'application de ton bot.
2. **OAuth2 > Redirects** : ajoute `https://xxxx.supabase.co/auth/v1/callback` (ton URL Supabase + `/auth/v1/callback`), **Save**.
3. Note le **Client ID** et clique **Reset Secret** pour copier le **Client Secret**.

## 3. Connexion Discord dans Supabase

1. Supabase > **Authentication > Sign In / Providers > Discord** : active-le, colle le Client ID et le Client Secret, **Save**.
2. **Authentication > URL Configuration > Redirect URLs** : ajoute `http://127.0.0.1:53134/callback`.

## 4. Base de données

**SQL Editor > New query** : colle tout le contenu de `supabase/migrations/20261008000000_raidplanner.sql`, puis **Run**.
(Crée les tables, les règles d'accès et les dossiers de fichiers `guild` et `releases`.)

## 5. Fonction serveur

1. **Edge Functions > Deploy a new function > Via Editor** : nom `api`, remplace le code par le contenu de
   `supabase/functions/api/index.ts`, **Deploy**.
2. **Edge Functions > Secrets** (ou *Manage secrets*) : ajoute `DISCORD_BOT_TOKEN` = le token de ton bot
   (sert à lire les noms des rôles ; le bot doit être sur le serveur de la guilde).

## 6. Site de téléchargement et mises à jour

**Storage > releases > Upload** : dépose les 3 fichiers de `public/` (`index.html`, `version.json`, `GuildTool.exe`).
Lien de téléchargement à donner à la guilde : `https://xxxx.supabase.co/storage/v1/object/public/releases/GuildTool.exe`.

## 7. Relier l'exe

Envoie à Claude **l'URL du projet** et **la clé anon** (elles ne sont pas secrètes). Il crée `Bridge/cloud.json` :

```json
{ "url": "https://xxxx.supabase.co", "anonKey": "eyJ..." }
```

puis recompile l'exe (le fichier est intégré dedans) et le remet dans `public/`.

**Ne jamais envoyer** : le Client Secret Discord, le token du bot, la clé *service_role*, le mot de passe de la base.

---

## Utilisation

1. **Login** (à droite de Settings) > **Se connecter avec Discord** : Discord s'ouvre dans le navigateur, tu acceptes.
2. Choisis le **serveur de ta guilde** : tes rôles s'affichent ; le propriétaire et les membres « Administrateur » /
   « Gérer le serveur » sont **admins**.
3. **Settings > Admin** :
   - (admin) **Rôle officier** : le rôle Discord qui donne les droits d'officier ;
   - (officier) **Officiers en plus** : donner les droits à un membre (il doit s'être connecté une fois) ;
   - (officier) **Nom affiché** de la guilde ; **clé Raid-Helper** (`/apikey` dans Discord), gardée sur le serveur.
4. **Officiers** : compos, assigns, onglets et cartes d'assigns, phases, images des raids. Les autres membres les
   voient en lecture seule (exe et addon). L'apparence reste réglable par chacun ; un officier peut **publier
   son apparence** (fond compris) comme apparence par défaut de la guilde (Settings > Appearance).
5. **Sync** : events Raid-Helper, puis seulement ce qui a changé depuis la dernière fois (chaque élément a sa date).
6. **Mes personnages** (menu Login) : l'œil barré rouge cache un perso ; il n'est jamais envoyé à la guilde,
   ni par l'exe ni par l'addon en jeu. « Cacher par défaut » cache les nouveaux persos.

## Mettre à jour l'exe pour la guilde

Claude augmente la version (`APP_VERSION` dans `app.py` et `public/version.json`) et recompile ; tu remplaces
`version.json` et `GuildTool.exe` dans **Storage > releases**. Au Sync suivant, chaque exe plus ancien
affiche « nouvelle version disponible » (clic = téléchargement).
