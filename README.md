# Guild Tool

Outil de guilde pour **WoW Forever** : préparer, mener et mémoriser les raids. Events Raid-Helper, compos par lockout,
assignations par boss, fiches des membres, métiers, loot council en raid et historique des loots.

Trois composants travaillent ensemble :

| Composant | Où | Rôle |
|---|---|---|
| **Addon** | `Interface/AddOns/GuildTool` (ce dossier) | Fenêtre de la guilde en jeu, loot council `/tlc`, carte d'assignation, relevé des persos (talents, équipement, métiers). |
| **Appli** (`GuildTool.exe`) | `Bridge/` | Sur le PC de chaque membre : relie le jeu, Raid-Helper et le serveur ; connexion Discord ; mise à jour automatique. |
| **Serveur de guilde** | `Cloud/` | Supabase (offre gratuite) : données partagées, droits des officiers, clé Raid-Helper, bot Discord. |

```mermaid
flowchart LR
  Jeu["Addon (jeu)"] -- "SavedVariables (au /reload)" --> Appli["Appli GuildTool.exe"]
  Appli -- "Import.lua (lu au /reload)" --> Jeu
  Appli <-- "synchro en direct" --> Serveur["Serveur Supabase"]
  Serveur <-- "API v4 (clé gardée côté serveur)" --> RH["Raid-Helper"]
  Serveur -- "bot" --> Discord["Discord"]
  Jeu <-- "canal de l'addon (guilde / raid)" --> Jeu2["Addons des autres joueurs"]
```

Version actuelle : voir `APP_VERSION` dans `Bridge/app.py` et `Cloud/public/version.json`.

---

## Fonctions

**Dans l'appli et en jeu**
- **Calendar** : events Raid-Helper, création / modification / suppression (officiers, raids communautaires pour tous),
  inscription en un clic, absences partagées, notes du jour, couleurs par type (Main, Commu, compo visible, archivé).
- **Compos** : compos par semaine de lockout (reset mercredi 5 h), liées à un event ; remplissage automatique, buffs de
  raid, alertes (non inscrit, perso déjà pris, cadenas), compos communautaires faites par le créateur de l'event.
- **Assigns** : cartes par boss (formes, flèches, sorts, marqueurs) éditées dans l'appli ; noms remplis selon rôles,
  classes et spés ; carte partagée au raid en jeu (`<commande> map`).
- **Members** : talents des deux spés, équipement réel, métiers, présence aux raids, loots, image choisie par le joueur.
- **Loots** : historique des attributions de la guilde (vues Player, Items, History).

**Appli seulement**
- **Craft** : toutes les recettes du jeu (export ProfDB), recherche par nom, métier, type, infobulle ou joueur.
- **Settings** : apparence (partagée avec le jeu), phases et raids, réglages Admin (salons Discord, template et events
  de référence Raid-Helper, rôle officier, officiers temporaires).

**En jeu seulement**
- **`/tlc`** : loot council. Objets échangeables, choix des joueurs (Bis, Up+, Up, Off Spec, PvP, Mog), suggestions
  des officiers, jets (un par réservation SoftRes, « Add rolls »), attribution et échange automatique, colonne SR à
  partir du CSV de softres.it. `/tlc trade` : objets attribués pas encore échangés.
- **Bouton de mini-carte** : clic = fenêtre de la guilde, Maj + clic = `/tlc`, Alt + clic = `/tlc trade`.

**Serveur**
- Archivage : au changement de lockout, les events des salons Main et Commu passent dans leurs salons d'archive.
- Étiquette `[Main]` / `[Commu]` en tête de la description des events.
- Alerte des officiers par le bot quand un joueur d'une compo se déclare en retard, incertain ou absent.

---

## Installer (membres)

1. Télécharger `GuildTool.exe` (https://github.com/gechar/GuildTool-releases/releases/latest/download/GuildTool.exe) et le lancer.
2. **Log in with Discord** : le serveur de la guilde est choisi tout seul.
3. Indiquer le dossier de WoW si l'appli ne le trouve pas.
4. Installer l'addon (archive `GuildTool.zip` ou ce dossier) dans `Interface/AddOns`, puis `/reload` en jeu.
5. En jeu : la commande de la guilde (`/gt` par défaut, choisie par un admin) ou le bouton de mini-carte.

L'appli se met à jour seule : une nouvelle version est proposée au lancement et à chaque synchronisation.

## Droits

- **Admin** : propriétaire du serveur Discord ou membre avec « Administrateur » / « Gérer le serveur ». Choisit le rôle
  officier, la commande, la phase et les réglages Raid-Helper.
- **Officier** : rôle officier choisi par un admin, ou droits temporaires donnés par un officier (appli ou jeu ; la
  demande la plus récente l'emporte). Modifie compos, assigns, phases et images.
- **Membre** : lecture seule ; s'inscrit aux events, crée des raids communautaires et leurs compos.
- Chacun peut cacher ses persos (menu Login) : ils ne sont jamais envoyés à la guilde.

---

## Développement

### Prérequis
- Windows, Python 3.11, `pip install --user pywebview pyinstaller pillow`.
- Le client WoW Forever (`_classic_beta_`) pour tester l'addon.

### Lancer l'appli depuis les sources
```powershell
python Bridge/app.py --debug
```
`GUILDTOOL_HOME` change le dossier de données (par défaut `%APPDATA%\GuildTool`) : utile pour tester sans toucher aux
vraies données.

### Compiler l'exe
```powershell
cd Bridge
python -m PyInstaller --noconfirm --onefile --windowed --name GuildTool --icon icon.ico --exclude-module numpy `
  --add-data "web;web" --add-data "cloud.json;." --distpath dist app.py
```
Sans `--exclude-module numpy`, l'exe passe de 21 à 31 Mo.

### Publier une version
1. Augmenter `APP_VERSION` dans `Bridge/app.py`.
2. Compiler, copier `Bridge/dist/GuildTool.exe` dans `Cloud/public/`, mettre la version et la date dans
   `Cloud/public/version.json`.
3. `python Bridge/package_addon.py` → `Cloud/public/GuildTool.zip` (addon sans données de la guilde).
4. Créer la release sur le dépôt PUBLIC `gechar/GuildTool-releases` (exe + version.json, gratuits en téléchargement) :
   `gh release create vX.Y.Z Cloud/public/GuildTool.exe Cloud/public/version.json Cloud/public/GuildTool.zip -R gechar/GuildTool-releases`
   (le zip sert à la mise à jour automatique de l'addon par l'exe : obligatoire).
   L'exe lit `releases/latest/download/version.json` (cloud.py `GITHUB_RELEASES`), Supabase > Storage > releases
   seulement en secours (plus besoin d'y déposer chaque version).
5. Mettre à jour `GUILDTOOL_RESUME.md` (historique daté), commit, tag `vX.Y.Z`, push.

Ne jamais remplacer l'exe pendant qu'il tourne : le fermer d'abord.

### Serveur (Supabase)
- Première installation : [`Cloud/SETUP.md`](Cloud/SETUP.md).
- Migrations (`Cloud/supabase/migrations/`, à lancer dans l'éditeur SQL, dans l'ordre) :
  `20261008000000_raidplanner.sql`, `20261013000000_char_images.sql`, `20261014000000_grant_tombstones.sql`.
- Fonction serveur `Cloud/supabase/functions/api/index.ts` : à redéployer (Edge Functions > `api`) après chaque
  modification. Une route inconnue répond 404 « Unknown route » quand la fonction n'est pas à jour.
- Secret de la fonction : `DISCORD_BOT_TOKEN`.

### Vérifier
- Python : `python -m py_compile Bridge/app.py Bridge/cloud.py Bridge/remote.py`.
- Lua (5.1) : syntaxe et nombre d'upvalues (60 au plus par fonction) ; l'addon ne se teste vraiment qu'en jeu
  (un nouveau fichier demande de relancer le jeu, pas seulement `/reload`).

---

## Arborescence

```
GuildTool/
├─ GuildTool.toc          ordre de chargement de l'addon
├─ Core.lua               base de données, import de l'appli, roster, lockouts, droits
├─ Comm.lua               échanges entre addons (métiers, équipement, talents, compos en direct)
├─ UI*.lua                fenêtre de la guilde (Calendar, Compos, Assigns, Members, Loots, Settings, carte)
├─ Loot.lua, SoftRes.lua  loot council /tlc et réservations SoftRes
├─ Minimap.lua            bouton de mini-carte
├─ Locale.lua             traductions françaises de l'addon
├─ Import.lua             écrit par l'appli (données de la guilde) : jamais versionné
├─ media/                 textures (seules celles livrées avec l'addon sont versionnées)
├─ Bridge/                appli : app.py (API pywebview), cloud.py (Supabase), remote.py (Raid-Helper, Discord,
│                         Wowhead), luaio.py (SavedVariables), web/ (interface HTML), package_addon.py
├─ Cloud/                 serveur : SETUP.md, supabase/ (migrations, fonction api), public/ (version.json)
└─ GUILDTOOL_RESUME.md    résumé technique détaillé et historique de toutes les versions
```

## Données et secrets

- Aucun secret dans le dépôt : la clé Raid-Helper et le jeton du bot sont des secrets Supabase ; `Bridge/cloud.json`
  ne contient que l'URL du projet et la clé publique « anon ».
- Ne jamais partager : le Client Secret Discord, le jeton du bot, la clé `service_role`, le mot de passe de la base.
- Non versionnés (`.gitignore`) : exe et zip compilés, `Import.lua`, images générées par l'appli.

## Documentation

- [`GUILDTOOL_RESUME.md`](GUILDTOOL_RESUME.md) : règles métier, flux de données, détails techniques, historique daté.
- [`Cloud/SETUP.md`](Cloud/SETUP.md) : installation du serveur de la guilde.
