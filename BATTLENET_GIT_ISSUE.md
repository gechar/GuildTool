# Battle.net force des mises à jour de WoW Classic Beta : cause et correctif

## Symptôme

Plusieurs fois par jour, le bouton **Play** de Battle.net pour WoW Classic Beta (`wow_classic_beta`) devient **Update**. L'agent « cherche » longtemps, puis :
- soit affiche un contenu déjà téléchargé à 100 %,
- soit affiche un popup : impossible d'écrire, relancer Battle.net en administrateur.

## Cause (confirmée par les logs de l'agent Battle.net)

Logs : `C:\ProgramData\Battle.net\Agent\Agent.9824\Logs\`

- `AgentNGDP-*.log` : `Unable to fix permissions` à la fin de chaque `OP_UPDATE` de `wow_classic_beta`.
- `AgentErrors-*.log` : **854 échecs**, tous sur des fichiers de
  `_classic_beta_/Interface/AddOns/GuildTool/.git/objects/...`
  avec `fix_permissions ... failed to remove read only flag from file attributes` (error 2118), même via `AgentAsAdmin`.

Mécanisme :
1. L'addon **GuildTool** est un dépôt git **situé dans le dossier d'installation du jeu**.
2. À chaque commit, git écrit de nouveaux fichiers dans `.git/objects/` et les marque en **lecture seule**. C'est le comportement normal de git.
3. Pendant une mise à jour ou une vérification, l'agent Battle.net parcourt **tout** `_classic_beta_` (y compris `Interface/AddOns`) et tente de réparer les attributs et permissions.
4. Il échoue sur ces objets git. Ils sont en lecture seule et peuvent être tenus ouverts par VS Code ou git au même moment. L'agent marque alors l'installation comme non à jour, et le bouton **Update** revient en boucle.

Les horaires concordent : les échecs de l'agent tombent dans les mêmes créneaux que les commits de GuildTool (le 18-10-2026 : commits à 19:23, 20:55 et 21:33 ; échecs à 19:21, 19:46, …).

Ce n'est donc pas VS Code ni Claude en eux-mêmes : c'est **la présence du dossier `.git` dans le dossier du jeu**.

## Correctif proposé : sortir le dossier `.git` du dossier du jeu

Le principe : utiliser `git init --separate-git-dir`. Le code de l'addon reste exactement où il est. Seule la base git (`.git/`) part hors de l'installation WoW. À sa place, git laisse un petit **fichier texte** `.git` qui contient :

```
gitdir: C:/Users/Gabriel/dev/GuildTool.git
```

### Étapes

1. Terminer la tâche en cours, puis **fermer VS Code** (pour libérer les fichiers `.git`).
2. Vérifier qu'il n'y a pas de travail en cours non sauvegardé (`git status`). Ce n'est pas obligatoire, le working tree n'est pas touché, mais c'est plus prudent.
3. Lancer :

   ```bash
   git -C "C:/Program Files (x86)/World of Warcraft/_classic_beta_/Interface/AddOns/GuildTool" init --separate-git-dir "C:/Users/Gabriel/dev/GuildTool.git"
   ```

   Cette commande **déplace** le dépôt existant (historique, branches, remotes, config) vers `C:/Users/Gabriel/dev/GuildTool.git` et le remplace par le fichier pointeur. Rien n'est perdu.
4. Vérifier :

   ```bash
   git -C "C:/Program Files (x86)/World of Warcraft/_classic_beta_/Interface/AddOns/GuildTool" log -3 --oneline
   ```

   L'historique doit être identique à avant.
5. Rouvrir VS Code sur le même dossier GuildTool.

### Impact sur le développement de l'addon : aucun

- Le dossier de travail (`GuildTool/*.lua`, `.toc`, `media/`, etc.) **ne bouge pas**. WoW charge l'addon exactement comme avant.
- `git status`, `commit`, `push`, `pull`, les branches, l'historique et les remotes fonctionnent normalement, car git suit le fichier pointeur de façon transparente.
- VS Code (onglet Source Control) et Claude Code reconnaissent ce format nativement. C'est le même mécanisme que pour les submodules et les worktrees git.
- `.gitignore` et `.gitattributes` restent dans le dossier de l'addon, comme avant.

### Points d'attention

- **Ne pas supprimer** le fichier `.git` (le pointeur) dans GuildTool, ni le dossier `C:/Users/Gabriel/dev/GuildTool.git`.
- Si l'addon est copié ailleurs (par exemple de `_classic_beta_` vers un autre client), le fichier `.git` copié pointera vers le même dépôt. C'est sans danger, mais à savoir.
- Si un script ou un outil référence explicitement `GuildTool/.git/...` comme **dossier**, il faudra l'adapter. C'est rare.

## Autre dépôt git à traiter

`_classic_\Interface\AddOns - Copie (2)\BagBrother\.git` peut provoquer le même problème sur `wow_classic`. Si ce dossier de copie ne sert plus, le supprimer. Sinon, appliquer la même méthode.

## Alternative (si on préfère)

Garder le projet entièrement hors du jeu (par exemple `C:/Users/Gabriel/dev/GuildTool/`) et créer dans AddOns une jonction : `mklink /J "...\AddOns\GuildTool" "C:\Users\Gabriel\dev\GuildTool"`. C'est moins recommandé, parce que l'agent Battle.net peut suivre la jonction et retomber sur le même problème.
