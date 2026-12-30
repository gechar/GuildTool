# Guild Tool : résumé du projet

Addon WoW Forever (TOC 16001) + exe « Guild Tool » pour faire des compos de raid à partir des events Raid-Helper.
Quatre onglets (en jeu et dans l'exe) : **Calendar**, **Raid Comps** (par semaine de lockout), **Assigns**, **Members**.

## Flux de données
- **Jeu → exe** : `WTF/Account/<compte>/SavedVariables/GuildTool.lua` (`GuildToolDB`) : roster de guilde
  (`roster[nom] = {c, l, tag, note}`, tag = 1er mot de la note de guilde, en minuscules), semaines/compos, spés choisies,
  liens manuels, `resetAnchor`, `chars[nom] = {profs, gear}` (communication entre addons), `items[id] = {n, q}`, préférences.
- **Raid-Helper → exe** : API v4 `GET /api/v4/servers/{serverId}/events` puis `GET /api/v4/events/{id}`
  (header `Authorization: <clé /apikey>`). Les inscriptions ne donnent PAS le pseudo Discord unique, seulement le nom affiché + userId.
- **exe → jeu** : `Interface/AddOns/GuildTool/Import.lua`
  (`GuildToolImport = {t, events, weeks, specs, charSpecs, specIcons, appearance, absences, absT, phases, presets, assigns}`), relu au `/reload`.
- **Semaines** : `weeks["<début de semaine, epoch>"] = {t, comps = {{id, raid, event, valid, c = {[slot] = nom}}}}` ;
  la semaine au `t` le plus récent gagne (jeu ou exe). Les anciennes compos par event (`comps[event][raid]`) sont migrées
  automatiquement (`ns:MigrateComps` / `Bridge._migrate_comps`).
- **RCLootCouncil** : l'addon lit le global `RCLootCouncilLootDB.factionrealm[...][Nom-Royaume]`, l'exe lit
  `SavedVariables/RCLootCouncil.lua` (même structure). Entrées : `lootWon` (lien), `date`, `id` (« <epoch>-n »), `response`, `boss`, `instance`.
- **Objets (exe)** : nom/qualité depuis `GuildToolDB.items`, icône via l'API Wowhead Classic
  (`nether.wowhead.com/classic/tooltip/item/<id>`), cache dans `data.json items`.

## Communication entre addons (Comm.lua, préfixe « GuildTool », canal GUILD)
- `P\t<nom>\t<métier>:<rang>:<max>...` métiers principaux (`GetProfessions`, sinon compétences « abandonnables »).
- `G\t<nom>\t<slot>:<itemID>,...` équipement porté. `R` = « envoyez vos infos ». Envoi 15 s après la connexion,
  puis au changement d'équipement / de compétences (au plus toutes les 30 s).
- Identity.lua (depuis le 2026-11-25) : `E\t<perso>\t<appli 1/0>\t<pseudo|->\t<autres persos du compte>` (avec chaque
  envoi d'infos) ; `K\t<perso>\t<spé principale>\t<secondaire>\t<Main 0/1/2>\t<date>` (spés / Main choisies dans
  Members ; officier ou même joueur) ; `r\t<perso>` (demande ciblée), `R\tnoexe` (tous les persos sans l'appli) ;
  `Y\t<perso>\t<date>` = demande d'annuaire (joueur sans l'appli) -> un joueur avec l'appli répond (délai au hasard,
  annulé si un autre répond) par un envoi découpé lent (1/s) clé `D` = {t, d annuaire, c pseudos des persos partagés,
  o officiers, a admins, p spés choisies}, accepté seulement d'un expéditeur qui a annoncé l'appli (`E` à 1).

## Liaison inscription → joueur → perso (Core.lua `ResolveTag`/`FindChar` = app.py `_tag_for`/`_char_for`)
1. lien manuel : clic droit sur un inscrit en jeu (`GuildToolDB.links`) ou dans l'exe (`data.json links`, prioritaire)
2. pseudo Discord via token de bot (optionnel, Settings de l'exe)
3. heuristique en forme compacte (minuscules, sans ponctuation ni espaces : « Badboi » = « badboi. ») :
   un mot du nom affiché = un tag, ou le nom / prénom d'un perso taggé (noms Forever en 2 mots : « Sundance Pal »)
Pseudo d'un perso (depuis le 2026-11-25, plus de note de guilde) : celui de l'appli (perso partagé, `charTags`), sinon
celui annoncé en jeu (`GuildToolDB.tags`, messages `E`), sinon mon pseudo pour mes persos (`ns:TagOf`).
Puis perso = même tag + même classe + niveau ≥ Min lvl (`ui.minLevel`, 60 par défaut, réglable en jeu ; l'exe lit la valeur du jeu).
Le scan force « Show offline » du roster de guilde. Inscription non liée : clé `~NomAffiché#CLASSE`.

## Fichiers
- `Data.lua` / `Bridge/web/data.js` : phases, raids (image `bg`, `aspect`), `LAYOUT` (span en colonnes : 10 = 1, 20 = 2, 40 = 4),
  spés, buffs (GARDER SYNCHRONISÉS).
- `Core.lua` : DB, import, migration, roster, semaines de lockout, unités, placements, lockouts, mentions.
- `Autofill.lua` = `web/autofill.js` (`afPlan`) + `autofill()` dans `web/app.js`. `Comm.lua` : métiers, équipement, RCLootCouncil.
- `UI.lua` (outils graphiques, menus), `UI_Frame.lua` (fenêtre, onglets, sous-barre, glisser-déposer, barre de tri animée `ns.ChipBar`),
  `UI_Comps.lua` (compos de la semaine, tuile « + »), `UI_List.lua` (liste de droite, tri partagé), `UI_Calendar.lua`, `UI_Members.lua`.
- `media/bg_*.tga` (512×512, recadrées par SetTexCoord selon `aspect`), `Bridge/web/img/bg_*.jpg`, `media/specs/*.tga`.
- `Bridge/app.py` (API pywebview), `luaio.py` (parse SavedVariables / écrit Lua), `remote.py` (Raid-Helper, Discord, webhooks, Wowhead).
- `Bridge/web/` : interface HTML de l'exe. `Bridge/build.bat` : recompile `Bridge/dist/GuildTool.exe`.
- Config de l'exe (clé API, ID serveur, webhooks) : `%APPDATA%\GuildTool\config.json` (jamais dans l'addon).
  `GUILDTOOL_HOME` change ce dossier (tests).

## Règles métier
- **Semaines de lockout** : reset FIXE mercredi 5h heure locale (`ResetAnchor` / `FALLBACK_ANCHOR` = 7 janv. 2026 5h) ;
  le reset donné par le jeu est un mardi sur ce serveur, il n'est pas utilisé. Les semaines dont la clé n'est pas alignée
  sont redistribuées selon l'event de leurs compos (`NormalizeWeeks` / `_normalize_weeks`). Titre « 28 Oct - 4 Nov ».
  Nouvelle semaine = 2 compos du raid 20 de la phase, liées au 1er event de la semaine.
- **Calendar** : colonnes lundi → dimanche (semaine civile). La teinte suit les LOCKOUTS (mercredi → mardi) case par case :
  un lockout sur deux assombri (noir 14 %), les autres éclaircis (blanc 4 %). Survol = jour surligné + tout son lockout plus légèrement.
  Survol du titre de la sous-barre (mois, ou lockout dans Raid Comps) = sélecteur de mois (années empilées, 3 × 4 mois en 2 lettres,
  mois affiché en jaune, mois actuel bleuté, défilement vertical). Event rouge, vert si au moins une compo liée est validée (bouton V). Clic sur un jour =
  Raid Comps sur sa semaine ; clic sur un event = idem + sélection de sa 1re compo.
- **Raid Comps** : grille de 4 colonnes, compos de tailles mélangées. Titre = event lié (▼ pour changer ; seule la flèche + ~1 mot est cliquable, menu de même largeur), date/heure de l'event
  dessous, rôles à droite ; buffs de raid sur un léger fond gris avec « raid · effectif » à droite. Triangle rouge sur un perso dont le
  joueur n'est pas inscrit à l'event de la compo (« Not signed for that event », `SignedFor` / `signedFor`). Clic sur le fond d'une
  compo = sélection. Tuile « + » (taille d'une compo 10) : survol = la tuile se découpe en morceaux égaux, un par raid de la phase
  (ordre 10 > 20 > 40, image du raid), puis en morceaux par event de la semaine. Bouton ↻ par compo = la vider (2 clics).
  Fenêtre en jeu 1400×820, case SCALE en haut à droite (−/+ ou molette, 50 à 150 %).
- **Liste Signed** : inscrits de l'event de la compo sélectionnée, sinon de tous les events liés à une compo de la semaine.
  Sans sélection, les persos déjà placés dans la semaine sont masqués ; avec sélection, seuls ceux de la compo sélectionnée.
- **Clic sur un perso** : compo sélectionnée, sinon 1re compo d'un event où il est inscrit (jamais avec un reroll du même joueur,
  jamais dans un raid qu'il fait déjà cette semaine). Glisser-déposer libre (entre compos aussi).
- **« already in »** : un autre perso du joueur est dans une compo du même raid ET du même event de la semaine.
- **« locked » / cadenas** : le perso est dans deux compos du même raid la même semaine ; clic = défilement + surbrillance 2 s.
- **Buffs** (Data.lua = web/data.js, depuis 2.27.0) : de groupe = Tranquil Air (totem d'air, voir 2026-12-03 (8) et 2026-12-06 (1)), Mana Spring (chaman), Mana Tide (chaman
  Restoration), Vampiric Embrace et Dark Inspiration (prêtre Shadow). De raid (toute la compo) = Arcane Brilliance, Gift of the Wild,
  Fortitude, Spirit (tout prêtre), Battle Shout, Trueshot Aura (chasseur Beastmastery / Survival,
  CACHÉE sinon : `hideOff`), Leader of the Pack (Feral / Guardian), Moonkin Aura, Windfury, Grace of Air, Strength of
  Earth, Flametongue (tout chaman), Salvation (dès un paladin, en plus des blessings) puis une Greater Blessing par
  paladin : Kings, Might, Wisdom (plus de Light sur Forever). Debuffs (`RAID_DEBUFFS`, `RaidDebuffs` / `raidDebuffs` -> {on, alt, effect}) :
  Curse of the Elements (démoniste), Sunder Armor (guerrier ; Expose Armor si voleur sans guerrier), Faerie Fire
  (druide ; Curse of Recklessness si pas de druide et 2+ démonistes), Purge (chaman > prêtre « Dispel Magic » >
  familier du démoniste « Devour Magic », 1 seul buff), Tranquilizing Shot (chasseur). Variantes : `vars` + `v`.
  Affichage : icônes toujours en couleur, cadre fin vert (présent) / rouge (absent), aussi dans les groupes ; dans
  chaque bloc (buffs de raid, debuffs) les ABSENTS d'abord, serrés à gauche (`absentFirst`). Groupes : buffs de groupe
  à droite sur la ligne du titre, plus de « x/5 » (cadres de groupe moins hauts : jeu `layoutGroup` / `groupH`).
  Réglages (fenêtre d'apparence de Raid Comps, clés générales partagées exe <-> addon) : `buffSizeR` / `buffSizeG`
  (px, champs numériques), `buffBorder` (épaisseur du cadre, px), `buffInt` / `buffIconInt` (intensité du cadre / de
  l'icône, curseur : 100 % normal, 0 % noir). Jeu : `M()` / `LOOK` lus à chaque RefreshComps, `styleIcon` ; appli :
  variables CSS --bf-r, --bf-g, --bf-th, --bf-int, --bfi-int ; exe : `BUFF_PX` (bornes des px).
  Buffs de raid en lignes sur fond gris (un fond par ligne : jeu `rbBgs`, appli `.bw` par icône) ; debuffs (bloc à
  fond gris) serrés à DROITE de la dernière ligne de buffs s'ils y tiennent avec 10 px d'écart, sinon sur une ligne
  dessous, à droite (jeu : `buffFlow` / `placeBuffs`, hauteur de rangée = compo la plus haute ; appli : flex-wrap,
  `.rdeb` margin-left auto). Icônes : jeu = texture du sort lue dans le jeu (`spellIcon`), sinon Interface\Icons ;
  appli = fichiers locaux `web/icons/<nom>.jpg` (36×36, zamimg medium) : AJOUTER le fichier pour toute nouvelle icône.
  Plus de « raid · effectif ». Infobulle : « Missing - brought by: <classes / spés> ». Autofill répartit encore les
  chamans dans les groupes de mêlée (ancienne règle Windfury de groupe, pas modifiée).
- **Autofill** (depuis 2.27.0, autofill.js = Autofill.lua, testés identiques : scratchpad 6600ab14…/t_autofill.js) :
  compo sélectionnée (et ses sœurs du même event + raid), sinon toutes les compos de la semaine liées à un event, par
  groupe (event, raid) chronologique. Un perso jamais dans deux compos du même raid (`used[raid]`) ; un joueur peut
  avoir plusieurs persos dans des compos du même raid mais jamais deux sur le même event (`busy[event]`, même horaire).
  `afPlan(cands, size, comps, buffsOnly)` -> {comps, prefs} (Lua : plan, prefs) : compos équilibrées k = autant que
  les candidats (+ déjà placés) remplissent à 80 % (`AF_MIN_FILL`). Phase buffs (depuis le 2026-10-17, règles de
  l'utilisateur) : étapes `AF_STEPS` / `STEPS` dans l'ordre, chacune appliquée à toutes les compos équilibrées avant la
  suivante (compo qui l'a déjà = sautée) : Battle Shout (guerrier), Leader of the Pack (druide Feral / Guardian : tank
  G1, dps G2), Moonkin (G3 > 4), Mana Tide (chaman Resto, G4), 1er chaman (Strength of Earth, Flametongue, Windfury :
  G4 > 1 > 2 > 3), 2e chaman (Grace of Air : G1 > 4 > 2 > 3), 3e chaman (Tranquil Air + Mana Spring : G2), 4e (G3),
  prêtre (Fortitude + Spirit : G4 > 3), prêtre Shadow (Dark Inspiration + Vampiric Embrace, buffs de groupe :
  G4 > 3 ; ajouté le 2026-10-17, absent de la liste de l'utilisateur, sans lui le Shadow n'était jamais pris), druide (Gift of the Wild ; Resto G4 > 3), mage (G3 > 4 > 2), démoniste
  (G3 > 4 > 2), Sunder (guerrier OU voleur : `split`, la 1re compo prend la 1re option, les suivantes les autres),
  Faerie Fire (druide Balance > Guardian > Feral > Resto), Purge (chaman OU prêtre, split), chasseur (Tranquilizing
  Shot), paladins 1 à 3 (Kings + Salvation, Might, Wisdom). Une étape n'est JAMAIS sautée faute de place de
  rôle (avant : 3 heals déjà pris -> paladin Holy refusé dans une compo 10, 2e paladin donné à la 1re). Parmi les
  persos possibles (`tier`) : rôle encore nécessaire (tank / heal sous le minimum) > dps > tank / heal en surplus
  (heals jusqu'à 1,5 x) > n'importe lequel ; à égalité le statut. Toujours une place laissée pour 1 tank et 1 heal
  minimum (`fits`). Puis RÉSOLUTION DES CONFLITS (`afRepair` / `repair`, Autofill Buffs : après les étapes ; Autofill :
  après les tanks / heals requis) : priorités = 1 tank, 1 heal, puis les étapes dans l'ordre ; on applique le
  déplacement (vers une compo qui a de la place) ou l'échange de deux persos qui améliore le plus le nombre de compos
  satisfaisant chaque priorité, comparé priorité par priorité, tant qu'il y en a un ; puis les étapes de nouveau
  (réserve). Cas réel du 03/10 (4 compos de 10) : le paladin Protection d'une compo à 2 tanks passe dans la compo sans
  tank ni paladin, la 1re garde Kings avec le Retribution. Test : scratchpad roster_0310.json (REAL_ROSTER). L'interprétation « 2e Mana Tide (1er chaman, sans condition, raid) » = Strength of Earth + Flametongue (seuls
  totems de raid absents de la liste de l'utilisateur). Puis (Autofill seulement) tanks / heals requis niveau par
  niveau (1 tank puis 1 heal dans chaque compo, puis le 2e de chaque...), dps, surplus
  en équilibrant d'abord les CLASSES entre les compos, puis les présences incertaines (Late / Tentative / Bench d'une
  même classe : une par compo), puis la compo la moins remplie ; le reste dans les compos suivantes. Depuis le
  2026-10-17, Autofill COMPLÈTE (joueurs déjà placés gardés, plus de confirmation « Replace? » ; Clear pour vider) :
  nouveaux venus placés par `afPlaceNew` / `placeNew` (ordre placeRank, case libre du groupe voulu). Groupes (`afGroups` / `groupsOf`, `afFreeSlot` pour Autofill Buffs) : groupes
  de l'étape, sinon heals G4, Shadow / Balance G4 > 3, tanks G1, mêlées et chasseurs G2 > 1, casters G3 > 4 (sans
  Shadow / Balance) > 1 > 2 ; chamans dans des groupes distincts ; chaman Enhancement G2 > 1 > 3 > 4 et Elemental
  G3 > 2 > 4 > 1, avant les groupes de l'étape (`AF_SHAMAN_GROUPS` / `SHAMAN_GROUPS`) ; raid 10 : AUCUNE règle de
  groupe des raids 20 (G1 puis G2), chamans dispersés au maximum (groupe qui a le moins de chamans d'abord) ;
  raid 40 : + G5-8.
  Un perso jamais dans deux compos du même raid (`used[raid]`), un joueur jamais deux persos dans le même raid d'un
  même event (`busy["event:raid"]`, depuis le 2026-10-17 : avant, `busy[event]` empêchait de remplir le raid 10 / 40
  lié au même event Main que le raid 20). Raids 10 et 40 complétés seulement s'ils sont Main (appli : `comp.commu`
  exclu hors raid 20) ; raid 40 rempli comme un raid 20 pour l'instant (taille 20, cases 1-20, groupes 1-4). « Autofill Buffs » : phase buffs seule, joueurs déjà placés gardés, nouveaux dans une case libre
  de leur groupe voulu. Test JS = Lua (placement compris) : scratchpad 6600ab14…/t_autofill.js. Boutons : Autofill
  Buffs | Autofill | Clear (balai), largeurs proportionnelles au texte.
- **Mentions** : `<@userId>` notifie vraiment ; `@tag` sinon. En jeu : fenêtre de copie (Ctrl+C).

- **Apparence** (partagée exe ↔ addon, la plus récente gagne : `config.json appearance` / `GuildToolDB.appearance`) :
  opacité des images de compo (`compAlpha`), image de fond de fenêtre (`bg`, `bgAlpha`). L'image est choisie et recadrée dans l'exe
  (Settings, cadre au ratio 1400/820) : `%APPDATA%\GuildTool\bg_window.jpg` + `media/bg_window.tga` et `bg_window_blur.tga`
  (1024x512, flou pré-calculé). Visible telle quelle dans les zones vides, floutée sous les cases du calendrier et la liste Members
  (`ns:BlurBehind` découpe la texture floue / CSS backdrop-filter), invisible sous la sous-barre, les compos et la liste Signed/Rest.
  Page Settings en jeu : engrenage en haut à droite, plein cadre, Échap pour quitter (`UI_Settings.lua`).
- **Couleurs des lockouts** : `lockA` / `lockB` (hex, opacité 60 %), réglables des deux côtés (sélecteur de couleur du jeu en jeu).
  Recadrage dans l'exe : molette = zoom (le cadre grandit / rétrécit autour du curseur). Fond flouté aussi derrière la tuile « + ».
- **Exe sans cadre Windows** (`frameless=True`) : la barre du haut porte la classe `pywebview-drag-region` (cible directe
  seulement : `DRAG_REGION_DIRECT_TARGET_ONLY`) pour déplacer la fenêtre ; double-clic = agrandir ; boutons réduire / agrandir /
  fermer dans la barre (`win_minimize`, `win_toggle_max`, `win_close`) ; poignée de redimensionnement en bas à droite (`win_resize`).
- **Couleur de base** (`base`, gris « Discord » #1e1f24 par défaut) : bandeaux, panneaux, cases, bordures en sont dérivés
  (`ns.ApplyPalette` à la création de la fenêtre = au /reload ; variables CSS `--bg`, `--bg-rgb`... dans l'exe).
  **Verre de la liste Signed/Rest** (`listGlass`) : translucidité + flou du panneau de droite de Raid Comps.
- **Tuile « + »** : chaque morceau montre le nom du raid sur toute la largeur en bas et le nombre de joueurs en très grand en haut
  à droite. Exe : lettres remplies de l'image floutée (`img/bg_*_blur.jpg`, `layoutRaidParts`) avec liseré flou ; addon :
  texte blanc translucide + liseré doux (WoW ne sait pas flouter du texte).
- **Members** : colonnes resserrées et centrées sous leurs en-têtes (sauf perso : ancré à gauche, icône de classe puis pseudo ;
  niveau : ancré à droite), pas d'en-tête par joueur, nom Discord plus discret,
  survol = surbrillance, clic sur la ligne = détail.
- **Absences (Calendar)** : bouton « Absence » (rougeâtre) à droite de Today → mode sélection, clic sur des jours ; le bouton devient
  « Confirm » (verdâtre) et enregistre les jours (`GuildToolDB.absences` / `data.json absences`, partagés, le plus récent gagne).
  Jours d'absence teintés en rouge. Pour l'instant purement informatif.
- **Liste des lockouts** : dates découpées autour du tiret (`WeekParts`), tirets alignés sous celui du titre.
- **Titre de la sous-barre** : survol = sélecteur de mois (Calendar), liste verticale des lockouts (Raid Comps) ou liste des compos (Assigns).
- **Settings** : fenêtre flottante (1/4 largeur × 1/2 hauteur par défaut, position/taille dans `ui.setWin`), barre du haut pour la
  déplacer dans la fenêtre, coin pour la redimensionner, × / Échap pour fermer. Pas de Save : tout s'enregistre aussitôt, « Undo »
  annule à rebours (exe : pile `UNDO` de settings.js ; jeu : `SetAppearanceUndo`). Curseurs compacts « 30% » cliquables
  (Entrée valide, Échap annule). Aides en infobulle (`data-help` dans l'exe). Image de fond : l'exe garde une copie (`bg_undo/`) pour Undo.
- **Langue** : `appearance.lang` (« en » / « fr », partagé, le plus récent gagne). Exe : `i18n.js` (`L()`, textes fixes traduits en place) ;
  jeu : `Locale.lua` (`ns.L`, mois/jours) ; changer de langue en jeu recharge l'interface.
- **Phases** : éditées dans l'exe (Settings > Phases and raids) : `data.json phases` (None = Data.lua) exporté dans Import.lua
  (`phases`, `bg` = `raid_<clé>` pour un raid ajouté) ; `db.phases` remplace `ns.PHASES` en jeu. « New Raid » : nom, taille 10/20/40,
  image recadrée au format du cadre de compo (`RAID_RATIO` 0,6 / 1,25 / 2,5) → `APP_DIR/raids/<clé>.jpg` + `_blur.jpg` + `media/raid_<clé>.tga`.
  Poignée à six points = ordre des raids (et de la tuile « + »). Sélecteur de phase en haut à gauche : 5 numéros en perspective, molette.
- **Assigns** (onglet entre Raid Comps et Members) : icône feuille + crayon à droite du titre d'une compo ; compo choisie au survol du
  titre (« jj/mm - Raid #n », #n si le même raid apparaît plusieurs fois pour l'event). Onglets : Récap (groupes, classes, spés, rôles)
  + un par boss (`presets[raid].tabs[] = {id, name, img, phases[] = {id, name, img, items[]}}`, `bosses[] = {id, name, img}`),
  créés dans l'exe en mode **Config** (outils : sélection, nom à critères rôles/classes/spés + index, flèche, ligne, cercle, rectangle
  en deux clics, sort (liste `web/spells.js`, icônes vérifiées sur zamimg), icône de boss ronde ; taille, épaisseur, couleur, points
  déplaçables ; Undo, Ctrl+Z, Suppr ; enregistrement auto). Repère des éléments : 1000 × 625 (ratio de carte 1,6).
  Images : `APP_DIR/assign/<id>.jpg` + `media/assign/<id>.tga` (carte 1024×512, boss 128×128 au rond dans l'alpha).
  Noms changés à la main : `assigns[compId] = {t, n = {itemId = perso}}` (jeu et exe, le plus récent gagne). En jeu : affichage
  (lignes `CreateLine`, cercles en 40 segments + `media/disc.tga`) et changement de nom par clic (liste filtrée par la frappe).
- **Members** : critère de tri « Level » en plus (du plus haut au plus bas) ; pas de lignes d'en-tête par critère.
- **Assigns, outils (exe)** : sélection, nom de joueur (buste), texte (Aa), dessin libre, flèche, ligne, cercle, rectangle, sort,
  icône de rôle, marqueur de raid (`web/icons/mark_N.png` tirés de UI-RaidTargetingIcons.blp ; en jeu
  `Interface\TargetingFrame\UI-RaidTargetingIcon_N`), boss. Couleurs : palette + « + » (gardées dans `UI.aColors`).
  Maj+clic = sélectionner depuis n'importe quel outil (passe en Sélection), Ctrl+clic = plusieurs, Suppr = tout supprimer,
  glisser l'un = déplacer toute la sélection.
- **Noms d'assigns** : `crits[]` = blocs essayés dans l'ordre (« else » = secours), chacun rôles / classes / spés + index, ou
  interrupteur « Amount » = liste de N noms ; `action` = note sous le nom ; `exclude[]` = ids d'autres noms de l'onglet (toutes
  phases, résolution sur tout l'onglet) dont les persos ne sont pas candidats : champs « Exclude results of : » + liste déroulante
  « P1 #2 » (survol = nom surligné, sa phase affichée le temps du survol). Changements à la main : clé `id` (1re place) ou `id#k`.
  Maj / Ctrl enfoncé : classe `amod` sur body, les éléments deviennent cliquables quel que soit l'outil.
- **Sous-barre** : flèches en triangles ; Assigns : Today = prochaine compo à partir d'aujourd'hui, « Edit Comp » (Récap) = la compo
  dans Raid Comps. Sélecteurs du titre : fermeture 0,5 s après la sortie de la souris.
- **Page Assigns** : image ENTIÈRE du raid derrière la page (à l'upload, l'exe garde l'image entière `raids/<clé>_full.jpg` +
  `media/<tex>_full(_blur).tga`, `fullAspect` ; la copie recadrée sert aux compos), proportions réelles, hauteur de la page,
  ancrée à gauche. Fondu : zone choisie dans Settings > « Locate Fade » (rectangle aux angles adoucis ou ovale, `raid.fade =
  {shape, x, y, w, h}` en fractions de l'image) → masque flouté `raids/<clé>_fade.png` (exe, `mask-image`) et
  `media/<base>_fade.tga` (jeu, MaskTexture) ; sans zone : fondu à droite si l'image ne couvre pas la largeur (`media/fade_right.tga`).
  Opacité `appearance.assignAlpha`. Liste des persos (Raid Comps) et barre des sous-onglets d'Assigns : « List/Tab opacity »
  (`tabsAlpha`, fond seul) et « List/Tab Blurred » (`listGlass`, flou seul ; jeu : image floutée mélangée). Couleur du surlignage
  des onglets `appearance.hl` (jeu : `C.hl`, appliqué après /reload). Récap : icônes de rôle + nombre (sans texte, +50 %).
  « Edit Comp » visible sur tous les sous-onglets.
- **En-tête de compo** : icône Assigns à gauche du V ; plus de bouton reset (Clear de la liste suffit) ; croix 50 % plus grande,
  2e clic demandé (croix agrandie, rouge) si la compo contient des joueurs.
- **Compos** : plus de compos créées par défaut ; les compos vides existantes ont été supprimées une fois (`emptyCompsDropped`).
- **Noms des images** (media) : raid = `Phase1_MountHyjal.tga` (`tex` du raid), assigns = `Phase1_MountHyjal_Map1` / `_Boss1`
  (n° = index pour ce raid) ; anciens noms renommés une fois (`mediaNamesV1`).

## Diagnostic
- `/rp roster` : chaque perso lu, niveau, classe, note brute et tag retenu, plus le Min lvl.
- Tag = 1er mot de la note publique, au moins 2 caractères dont une lettre (« 0 » ou « - » ignorés).

## Historique
- 2026-10-05/06 v1 : addon + exe, synchro Raid-Helper v4, compos, buffs, mentions, webhook Discord.
- 2026-10-06 : icônes de spé Raid-Helper, en-tête des raids 10 sur 2 lignes, Autofill, règle Windfury, Salvation = 1er paladin.
- 2026-10-06 : correctif page grise (police graisse 500), Min lvl, liaison sans ponctuation, prénoms Forever, liens manuels en jeu.
- 2026-10-06 : tags d'un seul caractère ignorés, `/rp roster`, infobulle qui explique l'échec de liaison.
- 2026-10-06 : clic sur « already in » = 1re compo sans reroll ; lockouts hebdo (« locked », cadenas, navigation + surbrillance).
- 2026-10-06 v2 : onglets Calendar / Raid Comps / Members ; compos par semaine de lockout liées à des events ; images de fond
  par raid ; tuile « + » en deux étapes ; validation V ; sélection de compo ; barre de tri animée ; Members avec métiers et
  équipement (communication entre addons) et loot RCLootCouncil.

- 2026-10-06 : reset fixé au mercredi 5h, tuile « + » découpée avec images, raids triés 10 > 20 > 40, nouvelle image Hyjal,
  fenêtre en jeu agrandie + case SCALE, bouton reset par compo.

- 2026-10-06 : calendrier lundi → dimanche avec teinte par lockout (mercredi → mardi) plus marquée, sélecteur de mois, logo flouté,
  nouvelle image Barrow Deeps, correctif du premier /rp qui refermait la fenêtre aussitôt créée.

- 2026-10-06 : zone cliquable du titre de compo réduite, date de l'event sous le titre, fond gris des buffs de raid, images de raid
  plus discrètes, avertissement « not signed », équipement disposé comme la fenêtre de personnage (+ chemise), sélecteur de mois
  refermé 1,5 s après la sortie de la souris.

- 2026-10-06 : page Settings (jeu + exe, plein cadre), opacité des images de compo, image de fond de fenêtre recadrée dans l'exe
  (nette / floutée selon les zones), date des compos au format jj/mm - hh:mm.

- 2026-10-07 : zoom à la molette dans le recadrage, couleurs d'alternance des lockouts, liste des lockouts au survol du titre
  (Raid Comps), fond flouté derrière la tuile « + », logo de guilde retiré.

- 2026-10-07 : exe sans cadre Windows, barre du haut déplaçable, boutons système intégrés, poignée de redimensionnement.

- 2026-10-07 : Members recentré et cliquable, tuile « + » en grandes lettres, couleur de base et verre de la liste réglables,
  tirets de la liste des lockouts alignés sur le titre.

- 2026-10-07 : Members (perso à gauche, niveau à droite), lettres de la tuile « + » moins floutées avec contour sombre et nombre limité
  à la moitié de la largeur, mode Absence dans le calendrier.

- 2026-10-07 : Settings en fenêtre flottante avec Undo, curseurs compacts et infobulles ; option Français ; éditeur de phases et de
  raids (exe) ; sélecteur de phase en perspective ; onglet Assigns (éditeur Config dans l'exe, affichage et changement de noms en jeu) ;
  tri Members par niveau. Nouveaux fichiers : `Locale.lua`, `UI_Assigns.lua`, `media/disc.tga`, `media/assign_icon.tga`
  (redémarrer le jeu), `web/i18n.js`, `web/settings.js`, `web/assigns.js`, `web/spells.js`.

- 2026-10-07 : outils d'assigns (texte, dessin, rôle, marqueur, couleurs perso, Maj/Ctrl+clic, multi-sélection), noms à blocs
  « else », Action, Exclude, Amount ; récap en grille carrée ; Edit Comp / Next Raid / Today ; « Phase » au-dessus du sélecteur ;
  suppression d'une phase vide ; plus de compos par défaut ; sélecteurs refermés en 0,5 s ; images media nommées par phase et raid.

- 2026-10-07 : Exclude en liste déroulante (toutes phases de l'onglet, aperçu au survol), Maj/Ctrl+clic réparés, Next Raid retiré,
  flèches en triangles, icône Assigns à côté du V, bouton reset retiré, croix de suppression agrandie avec confirmation.
- 2026-10-07 : image du raid derrière Assigns (fondu, opacité réglable), barre d'onglets à opacité réglable et floutée,
  couleur du surlignage des onglets, récap des rôles en icônes, Edit Comp sur tous les sous-onglets.
  Nouveaux fichiers `media/bg_*_blur.tga` (redémarrer le jeu).
- 2026-10-08 : v2.0.0 : compte Discord et serveur de guilde sur **Supabase** (gratuit, voir `Cloud/SETUP.md`) :
  `Bridge/cloud.py` (Supabase Auth + fournisseur Discord en PKCE, retour sur 127.0.0.1:53134, session chiffrée DPAPI,
  REST : tables `docs` {guild_id, id, t, data} = week_*, assign_*, preset_*, phases, appearance ; `chars` = persos
  partagés par leur joueur ; `members` / `grants` ; fichiers `guild/<serveur>/{assign,raids,app}/*.jpg`). Synchro
  incrémentale : docs t > dernière réception, fichiers dont la date a changé, persos dont l'empreinte a changé.
  Règles SQL : lecture = membres, écriture docs/fichiers = officiers (`is_officer`). Fonction `Cloud/supabase/functions/api`
  (join, roles, settings, grant, rhkey, rhevents). Officier = admin du serveur Discord, rôle officier choisi par un admin,
  ou droits donnés par un officier ; non-officier connecté = lecture seule (exe : classe `readonly`, `canEdit` ;
  addon : `readOnly` dans Import.lua, `ns:CanEdit()`). Apparence locale (`appearance.local`), un officier peut publier
  l'apparence de guilde (doc `appearance` + `app/bg_window.jpg`). Persos : l'addon enregistre `myChars` ; menu Login =
  liste avec œil (cachés = `hiddenChars`, « Hide by default »), jamais envoyés (exe ni addon : `hidden` dans Import.lua).
  Liaison automatique inscrit → joueur → persos via les membres connectés (prioritaire sur la note de guilde).
  Titre = nom de la guilde (renommable), « Last Sync » = dernière synchro qui a changé quelque chose, compos à largeur
  fixe. `Bridge/cloud.json` {url, anonKey} à créer après l'installation. Bouton Login à droite de Settings (serveur,
  rôles, dossier WoW, comptes WoW : plusieurs comptes Battle.net, interrupteur « All licences » = tous les dossiers `<id>#n`,
  SavedVariables et RCLootCouncil fusionnés par `_merge_svs`). Settings en onglets Appearance / Phases & Raids / Admin.
  Members : sets du gestionnaire d'équipement (`C_EquipmentSet`) et talents des deux spés, envoyés par l'addon
  (messages « X » découpés, clés S / T1 / T2) et affichés à droite de l'équipement (onglet Talents).
- 2026-10-08 : Locate Fade : la forme est la zone qui DISPARAÎT, intensité `fade.k` (1 = bord net, 0 = progression jusqu'au
  centre, masque dessiné en formes concentriques), cadre bleu `raid.view` (angles droits, format de la page Assigns) = partie de
  l'image entière qui remplit le fond d'Assigns (jeu : cadre de l'image agrandi et décalé, masque inclus) ; tuile « + » avec
  l'image entière ; option « Assigns: no window background » (`assignNoBg`) ; croix de suppression qui grossit sur place ;
  Ctrl+Y / Redo et épaisseur des prochains traits dans l'éditeur ; récap : rôle en icône seule.
- 2026-10-08 : List/Tab opacity + List/Tab Blurred séparés (liste et barre d'onglets), image d'Assigns ancrée à gauche,
  Locate Fade (zone de fondu), image entière gardée à l'upload d'un raid. Nouveau fichier `media/fade_right.tga`.
- 2026-10-09 : détection du perso fiabilisée (Comm.lua : chaque partie — métiers, équipement, sets, talents — dans un pcall
  `collect`, erreurs dans `ns.commErrors` ; données toujours stockées même hors guilde, envoi seulement en guilde et si non caché) ;
  recettes scannées à l'ouverture d'un métier (TRADE_SKILL / CRAFT) → `chars[moi].recipes[métier]`, onglet Recipes dans
  Members (exe) ; `/rp me` = relevé forcé + diagnostic. « Last Sync » sur deux lignes. « Tab highlight » → **Highlight** :
  couleur des contours de sélection et du survol (exe : `--hl`/`--sel`, jeu : `C.hl`, registre `HL_TEX`) ; interrupteur
  **Gradient** (`hlGrad`, 2e couleur `hl2`, va-et-vient progressif sur 6 s). Outil Spell : icône point d'interrogation,
  **Source / Target** facultatives sur un sort placé (`it.src` / `it.dst` = {crits, exclude}, mêmes blocs que les noms,
  résolues comme des noms virtuels `<id>:src` / `<id>:dst`, changement à la main sur ces clés ; affichées à gauche / à droite
  de l'icône). Nouvelle icône de l'exe.
- 2026-10-09 : détection réparée : (1) le client Forever n'a plus `GetItemInfo` / `GetItemIcon` globaux (moteur récent →
  `C_Item.*`), l'appel plantait hors pcall juste après les métiers (seuls `profs` étaient stockés) ; (2) `UnitName` rend le
  prénom seul (« Sundance ») alors que le roster écrit « Sundance Pal » : `ns:MyName()` (Core.lua) cherche le perso dans le
  roster (prénom + classe), déplace ce qui était rangé sous le prénom (chars / myChars / hidden) ; Members (jeu et exe
  `_all_chars`) retrouvent aussi les anciennes entrées par prénom. **`/rp debug`** : rapport complet (fonctions présentes /
  absentes, réponses brutes des métiers, équipement, sets, talents, erreurs avec pile) dans `GuildToolDB.debugLog`,
  erreurs du relevé gardées dans `GuildToolDB.debugErrors` → lisibles dans le fichier SavedVariables après `/reload`.
- 2026-10-09 : v2.0.2. Rapport `/rp debug` du client Forever (1.60.1 build 70291) : API « retail » seulement — pas de
  GetNumTalentTabs / GetTalentInfo / GetTradeSkillLine / GetSkillLineInfo / GetItemInfo globaux ; présents : C_Item,
  C_EquipmentSet, C_TradeSkillUI, C_ClassTalents, C_Traits, C_SpecializationInfo, GetProfessions (5 index).
  Talents Forever : UN arbre de traits par classe avec les 3 arbres classiques côte à côte (écart > 1200 = nouvel arbre,
  méthode de GuildOS), rang / colonne = position / pas de la grille, nom + icône + n° de sort (`s`) par nœud ; seule la
  spé active se lit (`activeGroup`), l'autre est gardée de sa dernière activation. Recettes : `C_TradeSkillUI`
  (GetAllRecipeIDs / GetRecipeInfo.learned / GetRecipeSchematic.outputItemID, méthode de ProfDB), relues 1 s après le
  dernier TRADE_SKILL_LIST_UPDATE. Métiers : icône (`i`) + skillLine (`id`), affichés en icône + niveau (jeu et exe,
  table `PROF_ICON` par nom EN/FR). Exe : objets et sorts via Wowhead **Forever** (`nether.wowhead.com/forever/tooltip`,
  Classic en secours) → icônes des objets propres à Forever, infobulle complète (niveau d'objet, stats, effets ; HTML
  nettoyé `whTipHtml`), cache `items` / `spells` de data.json (anciennes entrées sans infobulle redemandées).
- 2026-10-09 : v2.0.3. Exe : objets en échec (`null` dans le cache, laissés par l'ancienne version Classic) redemandés ;
  équipement décalé d'un emplacement corrigé (`slotItem` : un tableau Lua écrit sans clés `{nil, nil, nil, 45, …}` arrive
  en liste indexée à 0). Recettes : relevé calqué sur ProfDB (pas de test IsDataSourceChanging / IsTradeSkillGuildMember,
  nom du métier aussi par `C_TradeSkillUI.GetTradeSkillLine` / `GetChildProfessionInfo`, relevé 0,5 s après le 1er
  événement sans le repousser) ; dernier essai noté dans `GuildToolDB.debugRecipes` et dans `/rp debug`.
- 2026-10-09 : v2.0.4. Objets à enchantement aléatoire : l'addon relève l'infobulle réelle de chaque objet porté
  (`C_TooltipInfo.GetInventoryItem`, sinon infobulle cachée `GuildToolScanTip`) → `chars[moi].gearTip[slot]` =
  { {l, c, r, rc} } (texte / couleur hex gauche et droite) ; pas envoyée par message de guilde (trop longue), partagée par
  le serveur de l'exe ; l'exe l'affiche en priorité (`gearTipHtml`), Wowhead sinon. Exe : écart sous le nom des
  infobulles Wowhead retiré, onglet Talents en premier et par défaut, cases de talents carrées (26 px), séparateur entre
  les arbres, colonne métiers (icône 18 px, niveau 13 px centré).

- 2026-10-09 : `Bridge/package_addon.py` → `Cloud/public/GuildTool.zip` (3,4 Mo) : addon seul pour CurseForge / partage
  (.toc, .lua, Import.lua vide, media de base + specs) ; sans Bridge/, Cloud/, résumé ni images de la guilde (cartes
  d'assigns, raids recadrés, fond de fenêtre : téléchargés par l'exe). CurseForge refuse les .exe : l'exe se distribue à part.
- 2026-10-09 : v2.1.0, **projet renommé « Raid Planner » → « Guild Tool »** (les noms de l'historique ci-dessus ont été
  remplacés aussi) : dossier `AddOns/GuildTool`, `GuildTool.toc`, `GuildToolDB`, `GuildToolImport`, préfixe de messages
  `GuildTool` (incompatible avec les anciennes versions en jeu), commandes `/gt`, `/guildtool` et `/rp` (ancien), exe
  `GuildTool.exe`, dossier `%APPDATA%\GuildTool` (variable de test `GUILDTOOL_HOME`), zip `GuildTool.zip`. Reprise au
  1er lancement de l'exe : ancien `%APPDATA%\RaidPlannerBridge` copié (gardé en sauvegarde), `RaidPlanner.lua` de chaque
  compte copié en `GuildTool.lua` (`OLD_ADDON` / `OLD_DB`, `_migrate_saved_variables`, si le nouveau n'existe pas encore).
  `version.json` : `file` = `GuildTool.exe` (les exes 2.0.x suivent ce nom pour leur mise à jour). Supabase inchangé.
  `build.bat` inclut maintenant `cloud.json`.
- 2026-10-09 : v2.2.0.
  - Liaison : l'exe envoie `charTags` (perso → pseudo Discord, liaison auto par compte connecté) ; l'addon les met dans le
    roster (prioritaires sur la note de guilde, `ApplyCharTags`, `ScanRoster`) : les inscrits liés s'affichent sous le nom du perso.
  - Officiers en jeu : `officers` (persos des membres admin / officier / droits temporaires, `_officer_chars`) ;
    `ns:MayEdit()` (liste présente : perso officier ; sinon `readOnly`), `ns:IsOfficer(name)`.
  - Envoi en direct (Comm.lua) : `ns:Touch(week)` et `SetAssignName` → `QueueShare` (« W:<semaine> », « A:<compo> »,
    envoyés 1 s après la dernière modif par `sendLong`) ; mise en texte `serialize` / `deserialize` (n…; s<len>: t f {…},
    lu sans exécuter de code, testé avec fengari) ; reçu seulement d'un officier (`fromOfficer` : nom annoncé dans la liste
    + 1er mot de l'expéditeur), appliqué si plus récent (t). Les onglets / outils d'assigns ne s'éditent que dans l'exe.
  - Commande : réglage de guilde (doc `settings` {slash}, admin, `set_slash`, `RESERVED_SLASH`), « /gt » par défaut,
    `Import.slash` lu au chargement de Core.lua (`SLASH_GUILDTOOL1`), « /guildtool » toujours ; `/rp` retiré ; `ns:Slash()`.
  - Serveur par défaut : `cloud.json` « defaultGuild » (Two - Forever) choisi à la connexion si l'utilisateur en est membre.
  - Jeu : case Scale (texte réécrit à l'affichage ; échelle autour du coin haut-droit) ; récap : rôle avant la spé ;
    nom de famille Forever discret (`ns.SetName` : 2e texte gris, normal, 1 pt plus petit ; exe `nameHtml` / `.sur`) dans
    récap, liste des compos, Members ; clic dans le vide des compos = désélection (jeu + exe) ; flèches = `media/tri.tga`
    (`ns.Triangle`, redémarrer le jeu) ; sélecteurs du titre (lockout, mois, compo d'Assigns) : ouverts au clic, fermés en
    quittant, molette sur le titre = précédent / suivant, menu d'Assigns à la largeur du texte (`OpenMenu(..., "fit")`).
  - Zoom Ctrl + molette de la carte d'Assigns (exe : transform sur #aMap ; jeu : `NewMapCanvas` = cadre fixe `mapClip` +
    carte agrandie), remis à 1 en changeant d'onglet / phase.
  - Mini-carte : `UI_Map.lua`, « <commande> map » : fenêtre indépendante (pas d'Échap), barre compo / onglet / phase
    (menus), « - » réduit, « x » ferme, « Push » (officier, en groupe) : message « M » en RAID / PARTY → `MapApplyPush`
    chez tous ; dessin commun `ns.DrawAssignMap` ; par défaut la prochaine compo à partir d'aujourd'hui (`ns.NextAssignComp`).
  - Exe : menu Login = icônes déconnexion / changement de serveur (gris, rouge / bleu au survol), bouton dossier WoW
    (`pick_wow_folder`, refuse un dossier sans WTF / Interface et propose les versions trouvées).
- 2026-10-09 : v2.2.1.
  - Bug : `ns.SetName` passait le sous-niveau de `GetDrawLayer()` comme modèle à `CreateFontString` (« inherited node 0 ») :
    l'erreur arrêtait le remplissage des listes (Members n'affichait qu'un perso).
  - Mini-carte : 1re commande qui ne l'ouvrait pas (fenêtre créée « visible » puis refermée) ; Push visible pour tout
    officier (hors groupe : message) ; ancrée par le coin haut-gauche (`PinMapTop`) : réduite, la barre ne bouge pas.
  - Carte zoomée : glisser pour se déplacer (exe : gauche hors Config, droit / molette partout, un vrai glisser n'ouvre pas
    le nom ; jeu : gauche ou droit sur le fond de la carte, `mapClip` OnMouseDown / OnUpdate).
  - Récap : groupes de 260 px max, colonne spé plus large que le nom.
  - Exe : sélecteurs du titre comme en jeu (clic = ouvre / ferme, fermés en quittant, molette = `navStep`, compos à la
    largeur du texte).
  - Phase de la guilde : réglage de guilde (doc `settings` : phase, phaseT ; `set_phase`, admin seulement) imposé à tous
    (exe : `ST.guildPhase`, jeu : `Import.phase/phaseT`) ; sélecteur au milieu de la barre de Raid Comps (exe et jeu) ;
    en jeu un admin (`admins` / `isAdmin` de l'exe, `ns:MayPhase`) la change → message « Q » à la guilde + `guildPhase/T`
    repris par l'exe (`_adopt_game_phase`).
  - « Load the server roles » : HTTP 401 de Discord = jeton du bot refusé (secret `DISCORD_BOT_TOKEN` de Supabase à refaire).
- 2026-10-09 : v2.2.2.
  - Bordure de la fenêtre Settings à la couleur Highlight (exe : `.fwin` var(--hl) ; jeu : `ns.HighlightBorder`, recolorée
    par `RepaintHighlight`, dégradé compris).
  - Fond d'Assigns : l'option `assignNoBg` devient « Assign's Thematic Background » : activée, l'image du raid remplace le
    fond général sur TOUTE la fenêtre (exe : `#aRaidImg` à côté de `#winBg`, `layoutRaidImage` sur `#app` ; jeu : `a.img`
    ancrée à la fenêtre, niveau de la fenêtre, sous la barre du haut ; `bar.glass` placé de la même façon) ; désactivée :
    fond général, pas d'image du raid. Réglage « Assigns image fade / Locate Fade » renommé « Assign background /
    Placement », placé sous l'interrupteur ; cadre bleu au format de la fenêtre entière (`assignPageRatio` = #app).
    Les cadrages (`raid.view`) faits avant au format de la page sont à refaire.
- 2026-10-09 : v2.2.3.
  - Curseur « Assigns image » retiré : « Background opacity » prend sa place et règle aussi l'image du raid du fond
    thématique (exe : --assign-alpha = bgAlpha ; jeu : `placeImage(..., ap.bgAlpha)`).
  - Nom de famille discret aussi dans les cases des compos (exe : `nameHtml` dans les slots ; jeu : `fillSlot` → `ns.SetName`,
    nom ancré à gauche seulement, largeur maxi selon les icônes de droite).
  - Listes du titre : lockouts de Raid Comps à partir de la semaine actuelle, compos d'Assigns à partir de la semaine
    actuelle ; 1re ligne « Show History » (icône parchemin + plume : SVG `HISTORY_SVG` dans l'exe, `media/history.tga`
    dessinée par Pillow en jeu ; survol : gras + bleu ciel 26, 209, 255) → affiche le passé en gris (`pickHistory`, remis
    à faux à chaque ouverture par le titre) ; la molette sur le titre ne va jamais avant la semaine actuelle. Menu générique
    du jeu : `item.icon`, `item.hover`, `item.keep`.
  - Calendrier : jour présent = fond bleu (comme la semaine actuelle de la liste des lockouts), texte normal.
- 2026-10-09 : v2.2.4.
  - Bug : `isAdmin` / `guildPhase` avaient été ajoutés aux données d'Import.lua au lieu de `get_state` : l'exe refusait
    le changement de phase même à un admin. Corrigé (Import garde `isAdmin`, `admins`, `phase`).
  - Calendrier continu (exe et jeu) : semaines à la suite d'octobre 2026 (`CAL_MIN`, jamais avant) à 12 mois après le mois
    actuel (`calMax`), 5 semaines visibles ; limite des mois en couleur Highlight (haut des 7 premiers jours + gauche du 1er
    = escalier ; exe : classes `m-top` / `m-left`, `.mtop` existait déjà pour Members) ; nom du mois au-dessus du 1er
    (+ année en janvier et au début) ; titre = mois du jeudi de la 2e ligne visible (`calVisible`) ; < > Today et le
    sélecteur font défiler (`calJump`) ; sélecteur à partir de 2026, mois hors calendrier grisés et inactifs.
    Jeu : 7 rangées recyclées (`FillCalendarRows` à chaque défilement, molette = une semaine), `ns.CalClamp`.
- 2026-10-10 : v2.2.5.
  - Calendrier : limite des mois et nom du mois au bleu du jour présent (accent) ; nom posé sur la ligne au-dessus du
    jeudi de la ligne de séparation (exe : `.m-thu` overflow visible, `.mname` absolu ; jeu : textes sur un cadre
    `cal.labels` au-dessus des rangées) : le numéro du jour ne bouge plus. Exe : traits dans la case (les cases floutées
    coupent ce qui dépasse) et cases à limite au premier plan.
  - Barre du haut (onglets de page) : List/Tab opacity + List/Tab Blurred (exe : `.top` ; jeu : `topBar.bg` + `BlurBehind`).
  - Members : colonne Character 190 px ; niveaux centrés sous « Level », alignés à droite entre eux (exe et jeu).
  - Tuile « New comp » : plus de surbrillance de toute la tuile, seulement le cadre du raid survolé (exe et jeu).
- 2026-10-10 : v2.3.0 (**fonction serveur à redéployer**).
  - Compo : le V devient un œil (`comp.valid`) : barré (défaut) = cachée, visible des officiers seulement (Raid Comps et
    Assigns, exe : `canEdit()`, jeu : `MayEdit()`) ; ouvert vert = validée (event vert) et visible de tous.
    Jeu : `media/eye.tga`, `media/eye_off.tga` (Pillow), `ns.MEDIA_PATH`.
  - Raid-Helper : les commandes slash ne peuvent pas être lancées par un bot ou un webhook → API v4 (documentation lue
    dans le site : chunk `api.<hash>.js`) via la fonction serveur, la clé reste côté serveur :
    `POST /api/v4/servers/{guild}/channels/{channel}/event` {leaderId, templateId, date, time (unix), title, description,
    advancedSettings {mentions: "Titulaire", opt_out: <event à copier>}} (`opt_out` = copie des inscriptions, comme
    /copy signups ; vérification : l'event est relu, sans inscriptions copiées → copie une à une) ;
    `POST /api/v4/events/{id}/signups` {userId, className, specName}. Routes : `note` (membre, doc `note_AAAAMMJJ`),
    `rhcreate` (main : officier ; commu : membre), `rhsign` (membre, lui-même : sign = ses classes de l'Event Class,
    late / tentative / absence). Réglages admin (doc `settings`, `set_rh_settings`, poussés tout de suite) : salons
    Main Raid / communautaire (id, liste des salons vus dans les events : `chId`), template (44), titre, mentions,
    « Copy sign-ups from » (1481759652965257367), « Event Class » (1481777223366086809).
  - Calendrier (exe) : plus d'ouverture du lockout au clic sur un jour ; au survol, boutons d'1/4 de case empilés et
    défilants (`dayMenu`) : Note (tous, partagée, sous le numéro du jour), +Event (officiers : description → heure),
    +Community (titre → description → heure), heure à la molette par 30 min (00:00 … 23:59, départ 20:30), puis un cadre
    par event du jour (Main Raid d'abord) avec 4 réactions (👍 / emojis Late, Tentative, Absence du template, téléchargés
    par l'exe : `statusEmotes`, `status_*.tga` pour le jeu).
  - Jeu : notes affichées sous le numéro du jour ; réactions sur les lignes d'event (survol) mises en file
    `GuildToolDB.rhQueue` {e, k, t} ; l'exe les exécute quand les SavedVariables changent (`poll` → `_process_queue`,
    déjà faites : `rhDone`).
- 2026-10-11 : v2.3.1. « Unknown route » = fonction serveur pas redéployée (vérifiable sans connexion : une route connue
  répond 401 « Not signed in », une inconnue 404). Bug Settings > Admin : le bloc n'était plus réécrit (sections
  « Raid-Helper events » empilées à chaque ouverture, Save lisait la 1re copie vide) → `box.innerHTML = h` une fois ;
  réglages Raid-Helper enregistrés aussi à chaque changement de champ (`saveRhSettings`). Œil barré en rouge.
  Mon inscription à un event (compte Discord connecté : `myStatus` exe, `ns:MyStatus` jeu, `myDiscord` dans Import.lua)
  affichée à droite de la ligne de l'event : 👍 / late / tentative / absence.
- 2026-10-11 : v2.4.0.
  - Fenêtres d'event (`web/events.js`) : « +Event » ouvre une fenêtre centrée (titre « Jour jj/mm » 150 %, type Main /
    Commu réservé aux officiers, salon combobox nom/ID — défauts Main 1481727247223226449, Commu 1558492094581051514,
    figé pour les non-officiers —, titre « Main Raid » par défaut en Main, description, heure 20:30 : molette/flèches
    ±15 min, saisie chiffre par chiffre avec « : » fixe, Ping = rôles → `mentions` (officiers), « Copy signups » (Main),
    Entrée = champ suivant). Clic sur un event existant = fenêtre de réaction (perso + spé par défaut depuis l'Event
    Class, note → `reason` car l'API n'a pas de champ note, Sign double largeur / late / tentative / absence — absence
    sans perso) ; officiers : Edit Event (même fenêtre en mode édition, PATCH) et Delete Event → « Confirm » grisé 1,5 s.
    `removeEvWin` (retire le DOM) ≠ `closeEvWin` (oublie aussi l'état).
  - Serveur : `rhcreate` {kind,start,title,description,channel,mentions,copy}, nouvelles routes `rhedit`, `rhdelete`,
    `rhsign` avec classe/spé/nom/note. La mention « Titulaire » ne vient plus des réglages : réglages Admin RH réduits à
    Template, Copy sign-ups from, Event Class.
  - « Signed » en petit vert au lieu du 👍 ; ligne des mois : mois précédent au-dessus, suivant en dessous (jeudi) ;
    « Last sync » aligné à gauche.
  - Onglet Craft (loupe, `web/craft.js`) : liste `web/crafts.json` générée par `Bridge/crafts_json.py` depuis
    `ProfDB/CRAFTS.md` (relancer après un nouvel export ProfDB puis recompiler). 4 barres comme ProfDB (RECHERCHE.md) :
    nom (bloc), Profession / Craft type (suggestions, type limité au métier choisi), Tooltip contains (tous les mots,
    0,3 s, seulement sur les lignes qui passent les 3 autres ; infobulles Wowhead chargées par paquets de 40 et mises en
    cache dans data.json, une seule tentative par id). Recherche = tout déplié ; métiers repliés au départ ; icônes
    chargées à l'affichage (IntersectionObserver) ; survol = infobulle objet / sort.
- 2026-10-11 : v2.5.0.
  - Heure (fenêtre event) : 4 chiffres max (les suivants ignorés, plus de remise à zéro), Retour arrière / Suppr = dernier
    chiffre. Menu du jour : Note | Event côte à côte (icône +), bouton « Raid Comps » (ouvre ce lockout). Liste des
    lockouts (Raid Comps) : seulement ceux qui ont des events (+ celui affiché), Show History inchangé. Delete Event rouge.
    Spé (réaction) : « spec » en placeholder. Nom du mois suivant écarté de la ligne. Titre d'event des compos +25 %.
  - Craft : `crafts.json` porte les composants (`r[5]` = [[objet, qté]], tirés de ProfDB/Data/Recipes.lua). Axe = bord
    droit de la barre Profession (`--axis`) : colonne « nombre de persos qui connaissent » à sa gauche, infobulle à sa
    droite (haut de la ligne, ou bas si elle dépasse). Clic = composants (retrait ~5 car.) + persos (couleur de classe,
    finissant à l'axe) et nom Discord en blanc à droite (`discordOf`). Connaisseurs : `ST.chars[n].recipes` par n° de sort,
    objet ou nom (`knowersOf`). Craft type dans l'ordre des catégories ; triangle « tout replier » ; « Reading the
    tooltips… » à l'aplomb de la barre Tooltip (`--tipx`).
  - Persos retirés de la base : route serveur `delchar` (ses persos / officier : tous) + doc « chardel » {nom: date}.
    Caché (Hide) -> envoyé une fois (`marks.hiddenSent`). Retiré par un officier -> caché chez son joueur si pas repartagé
    depuis (`marks.charPushT`). `ST.charGone` : retirés des Members / Craft chez les autres. Members : croix (officiers)
    -> « Confirm » -> `delete_char`.
  - Compos communautaires : docs « ccomp_<id> » écrits par la route `ccomp` (créateur de l'event = `leaderId`, `ev.lid`,
    ou officier ; jamais sur le salon Main). Exe `save_ccomp` (local tout de suite, envoi 1 s après). JS : `weekComps()`
    = compos des officiers + communautaires de la semaine, `canEditComp`, `canSeeComp` (œil : tous, sinon créateur +
    officiers), badge « Commu », pas d'Assigns pour elles, `commit()` n'enregistre que ce qui a changé (signatures).
  - Compos : clic gauche sur un perso = sa spé dans CETTE compo (`comp.sp[nom]`, suit le perso au glisser), clic droit =
    retirer ; case vide = place réservée (`comp.ph[case]` = {r} rôle ou {k} classe, puis spé {k, s}), pas comptée,
    clic droit = retirer ; autoPlace la saute, un perso posé dessus la remplace. sp/ph passent par Import.lua.
  - Calendrier : event vert (compo visible) -> ma spé dans la compo à la place de « Signed », sinon « Bench » rouge et
    vert à moitié (`myCompSpot`).
  - Pas encore en jeu : compos communautaires, places réservées et spé par compo ne s'affichent que dans l'exe.
- 2026-10-11 : v2.6.0.
  - Présence : event vert aussi dans le menu du jour (`.dbtn.devt.done`, plus léger si banc). Pris dans la compo visible
    -> clic = `openPresenceWin` (perso + spé de la compo non modifiables, note, Late / Tentative / Absence). `rh_sign(…,
    notify)` -> route `rhsign` avec `notify` : inscription mise à jour puis message du bot dans le salon officier
    (`rhOfficerChannel`, défaut 1481015325855187035, champ « Officer channel » des réglages Admin) :
    « <@&rôle officier> <@joueur> **Late** · titre <t:date> (perso) > note ».
  - Lockout affiché « 28 Oct - 3 Nov » (veille du suivant), exe (`weekLabel`) et jeu (`WeekParts`).
  - Rest (Raid Comps) : spé par défaut = inscription à l'Event Class (`classEventEntries`, après la spé choisie à la
    main) ; persos inscrits à l'Event Class montrés même sous le niveau mini ; inscriptions de l'Event Class sans perso
    du roster -> perso « ~nom Discord#CLASSE » avec sa classe / spé.
  - Craft : « Reading the tooltips… » bleu clair, lecture arrêtée si la barre Tooltip est vidée.
  - Assigns des compos communautaires : listées (`assignComps`), noms modifiables par le créateur de l'event
    (`canEditComp`, pas Config) ; non-officier -> route `cassign` (doc « assign_<id> », vérifie l'owner du ccomp).
  - Direct : `live()` toutes les 20 s (connecté) = docs changés reçus / envoyés (officier) + persos partagés ;
    `_sync_docs` commun avec le Sync, `marks.seen` évite de relire les mêmes docs. Rechargement de l'interface si reçu.
  - Jeu : case Scale, « SCALE », - et + réécrits (police) à chaque affichage comme le %.
- 2026-10-11 : v2.6.1.
  - « invalid className » : chaque template Raid-Helper range les spés sous ses propres classes (Shaman, ou
    Tank / Healer / Melee / Ranged selon l'event). `addSignup` : classe refusée -> `templateClass` (classes de l'event,
    celle qui contient la spé) puis nouvel essai. Un statut (Late…) n'envoie plus le nom du perso (le nom Discord reste).
  - Présence : fenêtre ouverte même absent / en retard ; statut actuel sélectionné, re-clic = réinscription avec la
    classe / spé de la compo (`rhSpecName`), officiers prévenus (« Signed again ») ; entrées de statut restantes
    supprimées (DELETE /events/{id}/signups/{signupId}).
  - Events « live » : après rhsign / rhcreate / rhedit / rhdelete, la fonction relit CET event et l'écrit en doc
    « rhev_<id> » (`liveEvent`, version allégée) ; `_sync_docs` -> `_apply_live_event` (remplace / ajoute / retire) +
    `_resolve_all`. JS : `liveNow()` après une action au lieu d'un Sync complet. Ce qui est fait dans Discord : au Sync.
  - Webhooks Raid-Helper (event.create / edit / delete, comp.update) : Raid-Helper Premium requis -> pas utilisés.
  - Menu de spé d'une compo : icône de spé devant le nom (menu à colonne, titre = classe), plus de « (rôle) ».
  - Bot officier : 403 « Missing Access » = bot pas invité sur le serveur / pas d'accès au salon.
- 2026-10-11 : v2.7.0.
  - Login : ordre de mes persos par glisser (poignée 6 points), local (`localStorage gt-charorder`, `orderedMyChars`) ;
    le 1er (non caché) pré-remplit perso + spé (Event Class) à l'inscription à un event communautaire.
  - Inscriptions : nom affiché = nom Discord du joueur (nick / nom / pseudo du membre), jamais le perso.
    Event pas validé et déjà inscrit : « Signed » en surbrillance, re-clic -> `rhsign` kind « unsign » (toutes ses
    entrées supprimées).
  - Présence : plus de message officier pour un retour (« sign ») ; rôle mentionné = rôle officier choisi, sinon le rôle
    du serveur dont le nom commence par « Offic » (Officier) via le bot.
  - Modifier un event : la PATCH Raid-Helper refuse l'unix -> date « JJ-MM-AAAA » + heure « HH:MM » envoyées par l'exe
    (repli : calcul à l'heure de Paris). Champ Date (jj/mm/aaaa, saisie chiffre par chiffre, jour/mois bornés, jour
    ramené au dernier du mois) à gauche de l'heure en mode édition.
  - Members : inscrits de l'Event Class sans perso lié -> ligne « Nom Discord Classe » + « Not linked » orange à gauche
    de la croix (clé « ~nom#CLASSE », la croix les retire comme les autres).
  - Compos : menu de l'event = tous les events du lockout (officier) ; changer de type Main <-> communautaire déplace la
    compo (`relinkComp`).
  - Template Raid-Helper : identifiants texte (wowforever = WoW: Forever, wowclassic, wowtbc…) ; « 44 » n'en est pas un.
    Défaut « wowforever », liste de choix dans les réglages Admin.
- 2026-10-11 : v2.7.1.
  - Création d'event : `advancedSettings.allow_duplicate = true` (plusieurs persos dans la même classe).
  - Absences partagées : mes jours (bouton Absence du calendrier, ou en jeu) envoyés quand ils changent (`_push_absences`,
    au Sync / direct / enregistrement) -> route `absences` -> doc « abs_<id Discord> » {days, name}. À la création d'un
    event, les joueurs absents ce jour (heure de Paris) sont inscrits « Absence » (`rhcreate` renvoie `absent`).
    Reçus dans `guildAbs` ; calendrier : noms en rouge sous les events (2 lignes), liste complète sous les boutons du menu
    du jour (`absentsByDay`).
  - Barre du calendrier : texte d'aide retiré.
  - Date (édition) : molette / ↑ ↓ = ±1 jour (mois et année suivent) ; date complète = le chiffre tapé remplace celui sous
    le curseur (« / » sautés, date remise d'aplomb) ; saisie d'un coup seulement champ vidé (Retour arrière ou tout
    sélectionné).
- 2026-10-11 : v2.7.2.
  - Members : persos partagés via l'appli absents du roster scanné en jeu (nouveau membre) ajoutés (`charOwners` :
    {perso: {id, name, c, l}} depuis cloudChars + cloudMembers + mes persos non cachés).
  - `classEventEntries` (mémo par état) : une inscription Event Class est liée au perso du même joueur et de la même
    classe (tag du roster, quel que soit le niveau, ou perso partagé du même compte Discord) -> plus de doublon
    « Badboi Paladin » quand « Sundance Pal » existe.
  - `unitFor` hors semaine affichée : spé / rôle / tag cherchés dans toutes les inscriptions (`signupFor`) et l'Event
    Class ; `compUnit(comp, nom)` applique la spé de la compo -> Assigns (récap, noms auto, noms à la main) identiques
    pour tous (avant : seulement les inscrits de la semaine ouverte dans Raid Comps, d'où spés / noms manquants).
  - Nouvelle compo (membre) : tous les events du lockout, ceux qu'il n'a pas créés grisés avec curseur interdit ;
    tuile en cours de choix plus vidée au survol (CSS readonly).
  - Liste des lockouts : jusqu'au dernier event connu (plus limitée à 40 semaines), exe et jeu ; jeu : seulement les
    lockouts avec events (+ celui affiché).
- 2026-10-11 : v2.8.0.
  - Premier lancement : fenêtre « Log in with Discord » obligatoire tant qu'on n'est pas connecté (`checkLoginGate`) ;
    serveur TWO - Forever choisi ensuite (cloud.json `defaultGuild` 1480977917092692131), sinon menu du compte ouvert.
  - Spé principale (`_main_specs`, exe -> `ST.mainSpecs` et `specs` d'Import.lua) : inscription de la même classe à
    l'Event Class (perso lié, sinon même tag / même compte Discord), sinon arbre le plus rempli de la spé de talents
    active (ordre des arbres du jeu, `TALENT_SPECS`). Priorité : spé choisie à la main > principale > relevées.
    JS : `charSpec(name)`.
  - Doublon « Buiz » / « Buiz Zar » : fiche rangée sous le prénom seul (ancien addon) fusionnée avec le nom complet
    (`_all_chars` : roster + mes persos ; `_char_owners`).
  - Jeu : compos communautaires dans Import.lua (visibles, les miennes, toutes pour un officier), marquées `commu` ;
    `_week_from_lua` ne les reprend jamais dans la semaine des officiers (lecture seule en jeu). `ns:CompUnit` applique
    la spé de la compo (Comps, récap et noms d'Assigns) ; `ns:UnitFor` cherche la spé d'un « ~nom#CLASSE » dans
    toutes les inscriptions.
  - Jeu, Assigns, fond thématique : les morceaux flous du fond général (`BlurBehind`) masqués sur la page Assigns.
  - Images des cartes : textures du jeu effacées par une mise à jour de l'addon (zip) -> refaites depuis le .jpg au
    Sync (`_game_textures_missing`) ; .jpg perdu -> retéléchargé. Nouveau fichier .tga : le jeu doit être relancé.
  - Direct : interrogation toutes les 8 s fenêtre active (30 s sinon) ; officier : envoi ~1 s après une modification
    de compo / d'assigns (`_kick_live`).
- 2026-10-11 : v2.9.0.
  - Événement COMMU = salon raid-commu (`rhCommuChannel`, 1558492094581051514) ; tous les autres = Main (exe
    `_is_commu`, JS `isCommuEvent`). Compo d'officiers liée à un event commu -> déplacée en compo communautaire
    (`_split_commu_weeks`, au Sync / direct / lecture des SavedVariables).
  - Jeu : events d'Import.lua avec `lid` et `commu` ; `ns:IsMyCommuEvent`, `ns:MayEditComp`, `ns:CanEditComp` : le
    créateur d'un event commu crée / modifie sa compo et ses noms d'assigns en jeu (comp.commu, comp.owner). L'exe
    reprend ces compos des SavedVariables (`_merge_sv_comps`, `svCommuT`) ; suppression en jeu -> `db.deletedCommu`.
  - Jeu, fond thématique d'Assigns : image du raid dessinée sur la fenêtre (texture BACKGROUND 2, juste au-dessus de
    sa couleur de fond, découpée par coordonnées : `placeTheme`) -> sous les bandeaux et les pages, comme dans l'exe.
    Page Assigns redessinée une 2e fois à l'ouverture (polices : noms / spés vides sinon).
  - Fond de fenêtre du jeu (bg_window.tga) et textures reçues refaites au lancement / au Sync si effacées.
  - Direct : 1 s sur Raid Comps / Assigns (fenêtre active), 8 s sinon, 30 s fenêtre inactive ; requête légère
    (`live(full=False)` : docs seulement), complète (absences, persos, présence) toutes les 30 s.
  - « X Online » (à gauche de Sync) : route `presence` -> doc « online_<id Discord> » {on, name} toutes les minutes,
    départ à la fermeture (`win_close`) ; arrivée d'un autre joueur -> mon signal renvoyé tout de suite. Liste au clic.
  - Mise à jour automatique : fenêtre « Update now » (au lancement et au Sync) -> `self_update` télécharge
    GuildTool.new.exe, un .bat attend la fermeture, remplace l'exe et le relance (dossier protégé : page de
    téléchargement). Effectif à partir de la 2.9.0 (la 2.9.0 elle-même s'installe à la main).
  - Jeu, Settings : boutons « Pending Updates » (modifs faites ici, écrites dans les SavedVariables au /reload ou à la
    déconnexion : compos, assigns, apparence, réactions) et « Addon Updates » (reçues par le chat addon : compos,
    assigns, phase, mini-carte) ; clic = liste (`ns.pendingLog`, `ns.addonLog`, `ns:ShowLogWindow`).
- 2026-10-11 : v2.10.0.
  - Exe : onglets « Calendar », « Compos », « Attribs », « Members », « Craft » avec icônes (couleur du texte) ; Sync et
    Settings en icônes blanc cassé (Sync tourne pendant la synchro) ; « X Online » = point vert + nombre.
  - Absences : jours ajoutés -> « Absence » envoyée aussi sur les events déjà créés ces jours (à venir, pas déjà
    absent) : `_absent_on_existing`.
  - Jeu : bouton Clear (infobulle `GameTooltip:SetText(t, r, g, b, a, wrap)`), échelle 100 % par défaut, textes de la
    case Scale réécrits jusqu'à 2 s après l'ouverture, polices du récap d'Assigns réappliquées (noms / spés tout de suite).
  - Jeu, `/tlc` (Loot.lua, préfixe « GuildToolLC », canal RAID / PARTY, messages découpés) : objets échangeables des
    sacs (ligne bleue BIND_TRADE_TIME_REMAINING, clé = GUID de l'objet) envoyés au raid (« L ») à chaque changement
    (BAG_UPDATE_DELAYED) + bouton Scan. Ligne : icône, nom, ×N (base des attributions), boutons Bis / Up+ / Up / O-Spec
    (spés de ma classe) / PvP / Mog + note (« R »), grisés si les officiers n'ont pas ouvert les réactions (« O »).
    Colonnes par réaction : noms (couleur de classe), note courte (< 7 car.) ou icône (survol). Officier : clic = suggestion
    (cadre à sa couleur, « S » ; couleurs distinctes, bouton « Off » palette -> « C »). Maître du butin : Ctrl + clic =
    sélection, clic droit = Attrib / Roll (popup + lecture des /roll, « RQ » / « RR » ; meilleur jet doré, attendu rouge)
    / Remove (« RM »). Attrib (« A ») : annonce au raid, enregistrement (infobulle complète, date, joueur, mêmes
    réactions) dans `GuildToolDB.lootHistory` chez les officiers, trade ouvert et objet déposé tout seul (TRADE_SHOW) ;
    ordre : attribués pas échangés, pas attribués, échangés. Arrivée (« UP », client prêt) : officiers / porteurs
    renvoient l'état (« ST », chuchotement) ; fusion sans jamais effacer.
  - Exe : `lootHistory` de tous les comptes -> `lootDB` sans doublons (objet, joueur, 2 min) ; docs « loot_… » (officiers)
    ; Import.lua `lootCounts` / `lootT` (×N en jeu = base + mes attributions plus récentes).
- 2026-10-12 : v2.11.0.
  - Connexion Discord : `cloud_login` ne lance plus la 1re synchro complète (fenêtre figée longtemps) ; l'interface la
    lance ensuite (doSync) avec son indicateur.
  - `/tlc` : fond recadré (proportions de la fenêtre principale, coin bas-droit gardé) ; « Add item » = liste des objets
    des sacs (qualité > niveau d'objet > niveau requis > nom), plusieurs choix, bouton verdâtre « Add N » (objets
    `manual`, gardés tant qu'ils sont dans les sacs) ; croix à droite de chaque ligne (`LootDrop` : porteur -> `removed`,
    officier -> « X » au raid) ; clic droit sur l'objet (maître du butin) : Disenchant (enchanteurs du raid d'après les
    métiers connus, « ‹ Back ») / Vendor (vendu au prochain marchand, MERCHANT_SHOW).
  - Base des loots : clé = GUID de l'objet (« g:… », mêmes entrées chez tous les officiers), versions (`at`) : changement
    de joueur / suppression (`deleted`) depuis l'exe (`loot_edit`) ou le jeu (`GuildToolDB.lootEdits`).
  - Onglet Loots (exe `loots.js`, jeu `UI_Loots.lua`, icône casque `media/helmet.tga`) : icône, objet (infobulle),
    joueur (+ intention), dés (mêmes intentions au survol), date, croix (officiers, Confirm) ; filtre par date dans la
    barre ; double-clic sur le joueur (officiers) = liste des persos filtrée à la frappe.
  - Exe : icônes des onglets alignées sur le texte.
- 2026-10-12 : addon (même exe 2.11.0).
  - Ce client n'a plus `GetItemInfo` / `GetItemIcon` globaux : `C_Item.GetItemInfo` / `C_Item.GetItemIconByID` (Loot.lua,
    UI_Loots.lua, `ns:ItemInfo` de Comm.lua — les noms / qualités d'objets n'étaient plus relevés).
  - Jeu : icônes devant tous les onglets (`media/tab_calendar`, `tab_comps`, `assign_icon`, `tab_members`, `helmet`),
    teintées comme le texte ; noms des onglets réécrits à chaque rafraîchissement (« Loots » vide à l'ouverture).
  - `/tlc` : survol Highlight sur Scan / interrupteur / Off ; interrupteur comme ceux des Settings (piste + bouton) ;
    case Scale propre (`ui.lootScale`, molette, coin haut-droit fixe).
- 2026-10-12 : v2.11.1.
  - `/tlc` : en-têtes des réponses une seule fois (barre sous l'indicateur, couleur par réponse `KIND_COLOR`) et bandes de
    colonnes colorées dans la zone défilante (derrière les cadres, devant le fond) ; triangle par objet et triangle du haut
    (tout replier, `lc.collapsed`) ; Off Spec (bouton 84 px, boutons de spé 24 px, icônes 18 px) et icône de spé devant le
    nom ; note calée à droite du nom (texte si ≤ 2 caractères, sinon icône) ; sélection Ctrl limitée à un objet ; barres
    comme la fenêtre principale (hauteur TABS_H) ; bouton Settings (roue `media/gear.tga`) -> apparence propre
    (`ui.lootAp` : image de fond, opacités fond / barres / colonnes) ; clic ailleurs dans la fenêtre = listes fermées
    (`f.catcher`). Zone du loot (`GetInstanceInfo`) gardée dans l'objet et l'attribution (`zone`, exe compris).
  - Onglet Loots du jeu : sélecteur de phase (même roue que Compos, `CreatePhaseWheel(parent, get, set, all)`, « All »
    après la dernière phase ; `ui.lootPhase`, loots dont la zone est un raid de la phase), sélecteur de vue (« All »
    seulement pour l'instant), colonne des objets à la largeur du plus long nom, filtre de date aligné sur les dates.
- 2026-10-12 : v2.12.0 (Supabase inchangé, pas de redéploiement).
  - `/tlc` : titre « <guilde> Loot Council » ; fond sur toute la fenêtre (barres transparentes sauf l'indicateur) ;
    Settings façon /TWO avec curseurs (`ui.lootAp` : bgAlpha, itemTone, itemAlpha, itemBlur, itemScale, nameSize,
    colAlpha) ; objets identiques (même lien `item:...`) groupés sur une ligne « X N », plusieurs attributions ; ×N à
    gauche de l'icône -> liste « jj/mm nom » des receveurs (`ns:LootHistory`, refermée à l'attribution) ; bouton PUSH
    (message `PUSH` -> popup « Loot Council has been pushed », See / X / Échap).
  - Jeu : onglet « Compos » ; boutons carrés `ns.IconBox` : Settings (`media/gear.tga`) et /reload (`media/sync.tga`),
    aussi dans /tlc. Nouvelles TGA : redémarrer le jeu.
  - Onglet Loots (jeu et appli) : phase propre à l'onglet (« All » après la dernière ; appli `UI.lootPhase`, jeu
    `ui.lootPhase`), lockout (flèches / Today / clic sur le titre, jamais dans le futur, « All » = défaut et après
    l'actuel ; session : `UI.lootWeek` / `ns.lootWeek`), loots sans zone gardés par le filtre de phase. Sous-onglets All /
    Role (`UI.lootTab` / `ns.lootTab`) : Role = boutons de rôle + priorité de tri (`lootOrder` : raids, loots, class,
    alpha ; `raids` = compos validées où le perso est placé, raids de la phase), une colonne par perso du rôle (nom
    Discord, icône de spé + nom, compteurs, loots du plus récent : date grise, icône, nom couleur de qualité tronqué).
    Appli : `showLootWeekList`, `lootFiltered`, `renderLootRoles` (loots.js) ; jeu : `ns:LootFiltered`,
    `ns:ShowLootWeekMenu`, `ns:RefreshLootsRoles` (UI_Loots.lua), CMP raids/loots (UI_List.lua).
- 2026-10-12 : v2.13.0 (Supabase inchangé ; build avec `--exclude-module numpy`, sinon l'exe passe de 21 à 31 Mo).
  - Échelle : plus de case Scale (/TWO et /tlc) ; Ctrl + molette sur le fond (`ns.WheelScale(f, get, set)`, les zones
    de défilement transmettent via `ns.WheelScaleFrom`).
  - `/tlc` : fond `media/bg_tlc(.tga, _blur)` (image 1643 x 957) ; plus de bouton /reload ; Settings déplaçable
    (barre de titre), taille des barres 50-150 %, couleur (ColorPickerFrame) + opacité des objets attribués pas
    échangés (`ui.lootAp.pendColor/pendAlpha`, barre dorée). ×N à gauche de « Bis », boss à sa gauche ; temps restant
    de la ligne bleue lu une fois (`it.tradeEnd`, envoyé en secondes `left`), décompte à gauche de l'icône, tri par
    temps restant. Réaction re-cliquée = retirée (`k = "none"`) ; spé Off Spec à droite du nom (note à sa gauche),
    spé du joueur pour ce raid à gauche (`raidSpecIcon` : compo de la semaine, sinon `db.specs`) ; clic sur la barre
    = replier ; barres repliées serrées ; Alt + clic sur un nom (maître du butin) = attribué.
  - Réactions d'un ancien loot qui revenaient : nouvel objet = réactions remises à zéro ; exemplaires « finis »
    (échangés, fenêtre passée, > 3 h sans durée) jamais regroupés (`stale`) ; l'attribution prend le dernier
    exemplaire libre (le 1er garde les réactions).
  - Attribués pas échangés : gardés (pas de purge) jusqu'à l'échange ; la croix les cache seulement (`it.hidden`) ;
    `/tlc trade` = fenêtre des objets pas encore échangés (Trade, × = oublier ; l'attribution reste dans la base).
  - Boss : Settings > Phases > « Bosses N » sur chaque raid (nom + icône ronde = `save_assign_image("boss")`,
    `raid.bosses` exporté vers l'addon avec `img = "assign\\<id>"`). En jeu : LOOT_OPENED sur une cible morte (ou
    ENCOUNTER_END < 5 min) qui est un boss connu -> `lootSrc` + `GuildToolDB.bossLoot[raid][boss][id]` ; épique
    échangeable sans boss = « Trash ». `it.boss/raid` dans l'attribution (exe : champs `boss`, `raid`).
    Exe : `_merge_boss_loot` (SV + doc cloud « bossloot », réunion), exporté en `bossLoot` (Import + état de l'appli).
  - Onglet Loots (jeu et appli) : sous-onglet Boss (raids 40 > 20 > 10, boss, objets ≤ 25 caractères, receveurs du
    plus ancien au plus récent, Discord + date au-dessus, lignes grises) ; vue Role : check all + rôles multiples,
    check all + classes (aucune = toutes), colonnes en ligne avec Maj + molette (jeu : `scroll2D`) ; lockouts : tous
    depuis l'actuel (6 mois mini) dans une liste qui défile ; jeu : plus de filtre de date, phase « All » par défaut
    (session : `ns.lootPhase`, `ns.lootWeek`). `media/checkall.tga`.
  - Jeu : `db.lootDB` n'était jamais importé (onglet Loots vide de la base) : corrigé dans MergeImport.
- 2026-10-12 : v2.13.1.
  - Appli, onglet Loots : roulette « View » (History / Role / Boss, `#viewWheel`, `LOOT_VIEWS`, à droite de la roulette
    des phases) à la place des sous-onglets ; « All » renommé « History ».
  - Appli et jeu : pas de bouton Today sur l'onglet Loots (sous-onglets du jeu ancrés après la flèche >).
  - Jeu : onglets de la barre du haut en blanc au survol (nom et icône), comme dans l'appli.
- 2026-10-12 : v2.13.2.
  - Onglet Loots, vue Role (appli et jeu) : les chasseurs comptent comme Melee pour le filtre de rôle (cette vue
    seulement) ; critère de tri « Discord » (nom Discord A-Z, sans nom à la fin), ajouté en fin de `lootOrder`.
  - Placement : roulette des phases entre le lockout et le centre (appli `.phwheel.loots`, jeu CENTER -260), sélecteur
    de vue au centre (appli : roulette View ; jeu : boutons All / Role / Boss).
- 2026-10-13 : v2.14.0 (Supabase inchangé).
  - Members (appli et jeu) : critère de tri « Discord » (ajouté en fin de `membersOrder`, en-tête « Sans nom Discord »).
  - Loots (appli et jeu) : retour aux boutons de vue History / Role / Boss précédés de « View by : », entre le lockout
    et la phase (centre de la section = centre de « Role ») ; phase au centre comme dans Compos.
  - Appli, calendrier : Note (officiers seulement) / Event / Raid Comps sur une ligne (`.dtrio`), icônes seules, le
    survolé s'élargit et montre son nom.
  - Compos (jeu), liste des lockouts : largeur ajustée aux textes, « Show History » commence sous la date de la 1re
    ligne, tiret toujours sous celui du titre.
  - `/tlc` : officier / GM = liste de l'exe, sinon rang de guilde ≤ 1 (avant : `MayEdit`, vrai pour tout le monde sans
    exe) ; joueurs : seulement leur réaction et pas les choix des officiers, sauf Settings > Admin « Show the reaction
    lists to everyone » (message `V`, `d.showAll`, désactivé par défaut). Settings en onglets Appearance / Admin,
    « Default settings », « Publish guild settings » (officiers, Confirm), taille de la fenêtre trade (`tradeScale`).
    Objet attribué : triangle = listes re-dépliées ; attribuer à un autre = l'attribution change (`lootHistory` + 
    `lootEdits` pour l'exe). `/tlc trade` : clic sur la ligne = échange, plus de bouton Trade, refermée quand plus rien à
    échanger. « Off colors » et « Received by » refermés par un clic ailleurs (dans la fenêtre ou en dehors : `lc.out`).
    `ns:LootHistory` de Loot.lua renommé `ns:LootReceivedBy` (écrasait celui de Comm.lua utilisé par Members).
  - `/two` : Settings « Default settings » (apparence de la guilde, sinon d'origine ; Undo) et « Publish guild settings ».
    Carte : Push demande Confirm pendant 2 s.
  - Publication en jeu : `GuildToolDB.publishReq = {two|tlc = t}` puis /reload ; l'exe (`_game_publish`, officier)
    met `guildAppearance` / `guildLootAp`, docs « appearance » / « tlcap » envoyés à la synchro, exportés dans Import
    (`guildAppearance`, `guildLootAp`) : réglages par défaut de tous.
- 2026-10-13 : v2.14.1. Mise à jour auto : « Failed to load Python DLL …\_MEIxxxx\python311.dll » au relancement (Windows
  11) : le script .bat et le nouvel exe héritaient des variables internes de PyInstaller (_MEIPASS2, _PYI_*) de l'ancien
  exe, dont le dossier temporaire est supprimé à sa fermeture. `self_update` lance le .bat avec un environnement sans
  _MEI / _PYI + `PYINSTALLER_RESET_ENVIRONMENT=1` (et le .bat les vide avant `start`). Le correctif agit pour les mises à
  jour faites DEPUIS 2.14.1 ; avant, l'exe est déjà remplacé quand l'erreur apparaît : il suffit de le relancer.
- 2026-10-13 : v2.14.2. Appli, Loots : section « View by : » décalée à droite (`left: max(calc(25% + 90px), 430px)`),
  elle chevauchait la flèche droite du lockout ; addon inchangé.
- 2026-10-13 : v2.14.3.
  - `/tlc` : popups (jet, PUSH) placés et dimensionnés au pixel près (`PixelUtil`) et bords d'1 pixel réel
    (`ns.PixelEdges`, UI.lua) : le bord du haut disparaissait selon l'échelle de l'interface.
  - « Off colors » et « Received by » refermés 1 s après que la souris a quitté le cadre (`hideWhenLeft`).
  - Listes de réactions : icône de la spé principale à gauche du nom (`db.mainSpecs`, exporté par l'exe =
    `_main_specs` : inscription à l'Event Class, sinon talents), sinon la spé de ce raid.
- 2026-10-13 : v2.15.0.
  - Loots, vue Role (appli et jeu) : le cadre du perso ne garde que les Bis (« Bis » à droite de la ligne des
    compteurs) ; dessous, un cadre par autre réaction qui a des loots (Up+, Up, Off Spec, PvP, Mog, Other = DE /
    Vendor / sans réaction), label coloré à droite (appli `.lcolw/.lsub`, jeu `newSub`, `KIND_ORDER`).
  - Jeu : `ns:TitlePicker(anchor, items)` (UI.lua) = liste sous le titre au rendu de l'appli (tirets alignés, ligne
    sans dates centrée sur les tirets, choisie dorée, actuel en Highlight, passé gris, « Show History », détail à
    droite, largeur ajustée) : lockouts de Loots et compos d'Assigns (remplace OpenMenu / l'ancienne liste).
  - Appli : liste des lockouts de Loots juste assez large, « All lockouts » centré (`.pl.pall`).
  - Molette sur le titre (appli `wheelWeek`, jeu `ns:WheelWeek`) : Compos saute les lockouts sans event, Loots ceux
    sans loot (jamais dans le futur, « All » après l'actuel).
- 2026-10-13 : v2.16.0 (Supabase inchangé).
  - Jeu : liste des compos d'Assigns triée de la plus proche d'aujourd'hui à la plus lointaine, « date - raid » aux
    tirets alignés sur celui du titre (`TitlePicker(anchor, items, titleFS)`, aussi pour les lockouts de Loots) ; liste
    des lockouts de Compos : hauteur ajustée ; sélecteur de mois : textes réécrits à l'ouverture (Fe, Ap, No vides).
  - Members (appli et jeu) : détail = talents seulement (plus d'historique RCLootCouncil ni de recettes), Spec 1 /
    Spec 2 (grisé + « No second spec detected. » si une seule spé).
  - Loots (appli et jeu) : vues renommées Player / Items ; recherche à droite de la phase (Player : « pseudo, pseudo »
    = ces persos, rôles / classes ignorés ; Items : nom + liste de types à cocher, barres dépliées pendant la recherche
    et repliables : `lootSClosed`). Types : appli = infobulle Wowhead (`<!--scstartC:S-->`, « Back » = cape), jeu =
    `C_Item.GetItemInfoInstant` (classe, sous-classe, INVTYPE_CLOAK).
  - History : colonne réaction alignée (double-clic = changer : `loot_edit(k, to, delete, kind)` / `lootEdits.kind`),
    icône de la spé Off Spec (champ `spec` gardé dans l'attribution et la base) ; « + » (officiers) = ligne à remplir :
    appli = objet (nom / n° / lien Wowhead, liste), perso (liste), réaction, date (saisie chiffres + calendrier, molette
    = jour) -> `loot_add` (k « m:… ») ; jeu (UI_LootsTools.lua, nouveau fichier) = Maj + clic sur un objet (hook
    `ChatEdit_InsertLink`), perso, réaction, date + calendrier -> `lootHistory` (`manual = true`, lu par l'exe).
  - Items : même perso plusieurs fois de suite = une case « N x Nom » (survol : dates, ×n par jour).
  - `/tlc` : triangle au-dessus de chaque colonne de réactions (maître du butin) = colonne sélectionnée (comme Ctrl +
    clic, cumulable) ; menus avec icônes (`media/menu_*.tga` : trophée Attrib, dés Roll, interdit Remove, désenchant,
    pièce Vendor) ; « Compare looting » = fenêtre principale, Loots, vue Player avec les persos choisis
    (`ns:LootCompare`) ; liste « Add item » refermée = choix oubliés ; PUSH : chaque joueur répond (`PA`), survol du
    bouton = qui ne l'a pas reçu (`lc.pushAck`).
- 2026-10-13 : v2.17.0. MIGRATION SUPABASE à exécuter : `Cloud/supabase/migrations/20261013000000_char_images.sql`
  (les membres peuvent envoyer / retirer les images de leurs persos dans `<serveur>/chars/`). Edge Function inchangée.
  - Appli, Loots : liste des types au-dessus des barres (`.sub` z-index 20) et plus refermée au clic (stopPropagation) ;
    recherche cachée hors de l'onglet Loots.
  - `/tlc` : icônes des menus = atlas du jeu en couleur (`item.atlas` dans `ns:OpenMenu`, repli sur les TGA) :
    plunderstorm-icon-trophy, lootroll-rollicon-yourolled-need, lootroll-toast-icon-pass-up / disenchant-up / greed-up.
    Bouton Type (Loots, jeu) : triangle dessiné (« ▾ » absent de la police).
  - Members (appli et jeu) : détail plus haut (392), talents dans un cadre, arbres en cartes (jeu : fonds
    `Interface\TalentFrame\<Classe><Arbre>-TopLeft/…` + teinte de classe ; appli : dégradé de la couleur de classe),
    cases 28, en-tête « 26 / 0 / 0 · active » sans « Spec 1 » ; réglages Settings > Appearance « Talent background »
    (`talentBg`) et « User custom image opacity » (`charImgA`) (appli, jeu, exe).
  - Image de fond par perso : le propriétaire la choisit dans l'appli (bouton Picture, recadrage 3,6:1, `save_char_image`
    / `remove_char_image`), fichier `chars/<uid Supabase sans tirets>_<nom en hexa>.jpg` envoyé au stockage, reçu par
    les autres exe (`_sync_files`, dossier chars, effacé quand retiré), texture `media/chars/<stem>.tga`, liste
    `charImages` (état de l'appli, Import) ; les autres joueurs peuvent la cacher (case « Hide picture », par perso).
  - Présence : raids 20 joueurs des compos validées (date de l'event) ; colonne ATTENDANCE (« n (total de tous ses
    persos) ») et cadre Attendance dans le détail (appli : mois du 1er raid au mois actuel, défilant ; jeu : un mois à la
    fois, flèches / molette), jours de raid dorés.
  - Appli, Craft : barre « Player » (noms Discord) = métiers de tous les persos du joueur (recettes relevées : seulement
    celles qu'ils connaissent), noms français des métiers ramenés à ceux de la liste.
  - Assigns (appli et jeu) : bouton plein écran en haut à droite de la carte (`media/fullscreen_in/out.tga`, SVG dans
    l'appli) : seuls restent les onglets de boss, les phases et la carte ; Échap (appli) / changement de page ou Récap
    (jeu) en sortent.
- 2026-10-13 : v2.18.0 (Supabase inchangé).
  - Appli : onglet « Attribs » renommé « Assigns » ; Settings : Undo réparé (assigns.js redéfinissait `pushUndo`
    global -> renommé `aPushUndo`), Redo + Ctrl+Z / Ctrl+Y quand la fenêtre est ouverte (`settingsUndo`) ; fond :
    bouton « Default » = fond de la guilde (`default_background`, `local = False`), annulable.
  - Members (appli et jeu) : onglets « SPEC 1 (active) » (titre +50 %, « (active) » / « (none) » 2 fois plus petit),
    plus de ligne des points ni de « No second spec » ; arbres = dégradé de la couleur de classe seulement (prêtre :
    blanc cassé), plus d'images du jeu ; sets dans l'ordre tête … pieds / anneaux | bijoux | armes ; cadres des talents
    et de la présence : Settings « Char details opac/blur » (`detAlpha`, `detBlur`, deux curseurs sur une ligne ;
    jeu : `miniSlider(..., x)`, `ns:MemberDetailFrames`).
  - Présence : cadre plus étroit, plus de sous-titre, mois aux couleurs des lockouts (lockA / lockB en alternance),
    petite roulette de phase (« All » en dernier) pour les compteurs seulement (colonne et cadre) ; une phase commence
    le vendredi du lockout de son premier raid enregistré (`attPhaseRange` / `ns:AttendancePhaseRange`). Les loots
    restent rangés par raid (zone).
  - Loots, vue Player : aucun rôle choisi = tous (comme les classes).
- 2026-10-13 : v2.18.1.
  - Members (appli et jeu) : phase des présences = un bouton par phase puis « All » (le choisi en blanc), plus de
    roulette ; Picture / × (appli) et « Hide picture » (jeu) en bas à gauche du détail.
  - Appli : icônes de l'équipement +25 % (32 px, colonnes à la même place), sets : icônes 22 px et nom 14 px ;
    colonnes du détail 238 / 220 / 1fr / 168 (présence : jours de 20 px) : plus de défilement des talents.
  - Jeu : cadre des talents à la taille de son contenu ; équipement et sets avec cadre de la couleur de la qualité
    (`qualityIcon` / `setQuality` : fond coloré sous l'icône rentrée d'un pixel).
- 2026-10-13 : v2.19.0.
  - `/tlc` : icônes trophée (Attrib) et dés (Roll) du menu en 24 px (`item.iconSize` dans `ns:OpenMenu`).
  - Appli, Members : talents à la taille des arbres (colonne `max-content`, plus de défilement), présence en colonne
    de 190 px (jours en largeur partagée, plus de défilement horizontal).
  - Jeu, Members : talents et présence au même niveau, présence plus loin du bord, cases de talents +10 % (31 px),
    cadre doré (complet) / vert des talents pris, rang « r/m » dans chaque case ; « Talent background » redessine le
    détail (`AppearanceChanged` -> `RefreshMembers`).
  - Appli et jeu : icône du rôle de l'arbre le plus rempli devant « SPEC 1 / SPEC 2 » (`TREE_ROLE`) ; Settings :
    « List/Tab opac/blur » sur une ligne, « Members Background opac/blur » (`membersAlpha`, `membersBlur` : fond de
    la liste de Members), « Members custom background » = interrupteur (`charImgOff`) à la place de l'opacité des images.
  - « Publish guild settings » (/two) : officiers / GM seulement (`ns:IsOfficerOrGM`, Core.lua). Exe : un réglage
    d'apparence changé en jeu marque aussi ce PC « local » : une apparence publiée par la guilde ne l'écrase plus
    (elle reste le défaut des joueurs qui n'ont rien changé et du bouton « Default settings »).
- 2026-10-13 : v2.19.1.
  - Members (appli et jeu) : cadre de présence à la hauteur du cadre des talents (appli : hauteur recopiée après le
    rendu ; jeu : `d.att:SetHeight(d.tpanel:GetHeight())`) ; rangs des talents pris avec un fin contour noir.
  - Appli : phases des présences = 5 boutons au plus, la choisie au milieu, molette au survol ; Picture / × plus bas
    (sous « Updated … »).
  - Assigns plein écran (appli et jeu) : la barre des onglets déplace la fenêtre (appli : classe
    `pywebview-drag-region` sur `#aTabs` et son espace vide ; jeu : glisser sur la barre quand `ns.assignFull`).
- 2026-10-13 : addon (même exe 2.19.1). Liste des compos d'Assigns : retour à l'ordre chronologique des events
  (`AssignComps`, date de l'event) ; le tri « par proximité d'aujourd'hui » ajouté en 2.16.0 mélangeait l'ordre.
- 2026-10-13 : v2.19.2. Appli, liste des lockouts de Compos : « Show History » commence où commence la date la plus à
  gauche des lignes (mesurée après l'affichage, `showLockoutList`).
- 2026-10-13 : v2.19.3 (publiée avec la 2.20.0).
  - `/tlc` : fenêtre d'échange de 4 h (pas 2 h) : sans durée lue sur la ligne bleue, estimée à l'heure du loot + 4 h
    (`tradeEst`, remplacée dès que la ligne est lue) ; temps restant en bleu (couleur de la ligne de l'infobulle) dans la
    fenêtre et dans /tlc trade ; /tlc trade plus étroite (456), objet et perso coupés à 26 caractères (`truncChars`).
  - Lockouts de Compos (appli et jeu) : année en petit gris à gauche si ce n'est pas l'année en cours (tirets toujours
    alignés) ; compos d'Assigns (appli et jeu) : année à droite, titre de l'event coupé au besoin (`item.year` dans
    `ns:TitlePicker`).
- 2026-10-14 : v2.20.0 (exe + zip publiés dans Cloud\public). Officiers temporaires modifiables en jeu.
  - Settings du jeu, section « Temporary officers » (officiers seulement, `ns:CreateGrants` / `ns:RefreshGrants`
    dans UI_Settings.lua) : liste des droits donnés (×), recherche d'un membre par nom Discord ou perso (+), états
    « Pending » / « Removal pending », bouton « Reload to send ».
  - File `GuildToolDB.grantQueue` {id, on, t (s)} : une demande par membre (la nouvelle remplace l'ancienne non
    envoyée), toujours ajoutée (l'état connu peut dater d'avant une demande déjà envoyée). Purgée à l'import avec
    `grantDone` (clés « id:on:t ») et après 30 jours (Core.lua).
  - Exe : `_sv_grants` lu dans les SV, `_process_grants` (au poll si SV changées, et à chaque Sync) envoie chaque
    demande une seule fois (`grantDone`), triée par date, `t` en ms ; puis relit les membres et réécrit l'Import.
    Export `guildMembers` (id, n, a, o = officier par rôle/admin, g, gt, chars ; vide si pas officier) et `grantDone`.
    `cloud_grant` (appli) envoie aussi `t = maintenant`.
  - Serveur : migration `20261014000000_grant_tombstones.sql` (colonne `revoked`) ; Edge `grant` : la demande la plus
    récente gagne (`t`, plafonné à maintenant), un retrait garde la ligne (revoked) au lieu de la supprimer ; demande
    plus ancienne que la ligne = ignorée (`stale`). `officerFlag` et `cloud.members()` ignorent les lignes revoked.
    -> une demande faite en jeu et envoyée en retard ne peut pas annuler un changement plus récent (pas de re-promotion).
  - Aucune info de droits ne passe par le chat addon : pas d'écho entre joueurs.

- 2026-10-14 : v2.21.0 (exe + zip publiés).
  - Salons (réglages Admin, admins) : Main raid / Raid commu / Main raid archive (1559968092774342706) / Raid commu
    archive (1559968122457563166) ; champ = nom du salon, id pendant la saisie (`data-chan`, `data-id`). Noms lus par le
    bot (route Edge `channels`, exe `_sync_channel_names` -> `channelNames`, fusionnés dans `_rh_channels`).
  - Création d'un raid commu (appli) : salon imposé (réglage Raid commu), même pour un officier.
  - Salon d'archive = même type que son salon d'origine : `isCommuEvent` / `isMainEvent` (app.js), `_is_commu`
    (exe), `chanKind` (Edge), tri du calendrier en jeu (`mainArchive` exporté).
  - Edge : `rhcreate` met « [Main] » / « [Commu] » en tête de la description ; `housekeep` (dans `rhevents`, au plus
    1 fois / min, verrou doc `hk_lock`) : events Main / Commu des lockouts passés (avant mercredi 5 h Paris,
    `lockoutStart`) déplacés dans leur salon d'archive (PATCH channelId), étiquette ajoutée aux events créés sur
    Discord ; events de référence (Event Class, copie des inscriptions) jamais touchés. `liveEvent` garde `softresId`.
  - Addon SoftRes.lua (avant Loot.lua) : CSV collé (`ns:SRParseCSV`, guillemets gérés ; `db.softres.csv` sans le texte),
    perso rattaché (nom, sinon tag Discord du roster, sinon inscription), `ns:SRItem` (un nom par réservation),
    `ns:SRCount`. (Le lien softres automatique par event Raid-Helper a été retiré en 2.21.1 : les raids softres ne
    seront pas liés aux events.)
  - /tlc : interrupteur « SoftRes » + case CSV (110 px, ne grandit pas, lue au collage) à gauche de « Reactions open »,
    source et heure en gris au-dessus ; colonne SR devant BIS (colonnes 128 px au lieu de 150, `columns()`/`colW()`) ;
    jets : un par réservation (RQ envoie `sr`, popup « Roll (n) », `lc.rollWait` compte les jets, meilleur jet gardé,
    chaque jet dans `d.rollAll` affiché sur sa ligne SR) ; RQ / RR renvoyés à soi-même ignorés.
  - Bouton mini-carte (Minimap.lua, media/minimap.tga = emblème fourni) : clic /two, Maj /tlc, Alt /tlc trade, glisser.
  - Calendrier en jeu : plus d'icônes de réaction au survol des events.
  - Appli : Ctrl+Z / Ctrl+Y des Settings marchent après un curseur / une couleur (seuls les champs texte gardent leur
    propre annulation, `typingIn`) ; curseur relâché = un seul pas d'annulation.

- 2026-10-14 : v2.21.1 (exe + zip publiés).
  - /tlc réparé : `f.stripes` n'était plus créé (erreurs Loot.lua:966 puis :927 dans OnUpdate). Test hors jeu ajouté :
    scratchpad `test_tlc.py` (lupa, faux environnement WoW : création, rafraîchissement, SR, jets).
  - Étiquette « [Main] » / « [Commu] » ajoutée par l'exe en tête de la description avant l'envoi (`_labeled`,
    `rh_create` ; `rh_edit` selon le salon, `_chan_label`) ; le serveur la remet aussi (sans doublon).
  - Fenêtre de création d'event : plus de « Titulaire » par défaut ; paramètres de la dernière ouverture repris
    (`UI.evLast` : type, salon Main, titre, description, heure, ping, copie ; gardés à la fermeture, créé ou non).
  - Retrait du lien softres automatique (exe `softres_raid`, `_sync_softres`, export `softres`, `sr` des events,
    `softresId` de `liveEvent`, addon `SRMatchEvent` / `softresDB`) : seul le CSV collé reste.
  - Archivage : déclenché par la lecture des events Raid-Helper sur le serveur (route `rhevents`, à chaque Sync d'un
    membre, bouton ou Sync automatique) ; il faut que la fonction Edge soit redéployée.

- 2026-10-14 : v2.22.0 (exe + zip publiés).
  - /tlc colonnes : `colLayout()` (après `lc`) = x de départ, largeur, échelle de police ; colonnes de 150 tant
    qu'elles tiennent, sinon marges réduites (5 px min) puis colonnes plus étroites et police des noms réduite
    d'autant (contenu des colonnes inchangé avec SR). En-têtes, bandes, noms et triangles suivent ce placement.
  - /tlc bandes des colonnes : pleines jusqu'au bas de la liste (dernier nom), puis fondu 90 px max (`setGradient`,
    `ns:LootPlaceStripes(yEnd)`), jamais sous le bas de la fenêtre.
  - /tlc triangle de colonne : plus grand (11), plus haut (noms 2 px plus haut) ; clic droit = menu des joueurs de la
    colonne (`ns:LootPlayersMenu`, partagé avec le clic droit sur un nom : Attrib si un seul joueur, Roll, Add rolls,
    Remove, Compare looting).
  - « Add rolls » (`ns:LootAddRolls`) : jets 1-100 tirés à la place des joueurs (un par réservation SR), envoyés en RR
    (`reset` au 1er jet) et annoncés dans le chat du raid.
  - Temps d'échange relu sur les objets des sacs à chaque connexion / /reload (`lc.rescanTrade`) ; le temps envoyé par
    le porteur (message L) remplace toujours celui connu.
  - Poignée en bas de /tlc (maintenir + glisser) : hauteur (300-1400, `ui.lootH`), haut fixe, fond recadré (`f.cropBg`).
    Ctrl + molette : échelle (déjà là, `ns.WheelScale`).
  - Onglet Loots en jeu : boutons de vue Player, Items, History (History en dernier) ; History : zone cliquable du
    nom = largeur du nom (ne déborde plus sur la réaction).
  - Appli, fenêtre d'un event : Sign avec coche ; Edit Event (crayon), Delete Event (poubelle), Compos (4 carrés,
    ouvre le lockout et sélectionne la compo de l'event) côte à côte ; icônes SVG en currentColor (`EV_ICO`).
  - Appli : infobulles des boutons d'un jour du calendrier au-dessus du jour (centrées), dessous s'il n'y a pas la place.
  - Test hors jeu de /tlc : scratchpad `test_tlc.py` (mock : seuls les noms de méthode en majuscule existent).

- 2026-10-14 : v2.22.1 (exe + zip publiés).
  - « Same intention » -> « Same roll » (le choix Bis / Up… d'un joueur, pas le /roll), appli et addon.
  - Appli Loots : vues Player, Items, History (History en dernier, comme l'addon).
  - Appli Craft, recherche Player : seulement les recettes connues de ses persos (un métier jamais ouvert en jeu ne
    montre plus tout le métier) ; métiers dont les recettes ne sont pas relues signalés à côté du compteur.
  - Appli, création d'event : changer de type place le curseur dans Title (à la fin du texte).
  - Appli, calendrier : events commu orangés (jaunâtres si compo visible), fond 20 % moins opaque que les Main ;
    Main archivés bleutés discrets (si pas de compo visible) ; commu archivés sans fond, ligne de gauche seule
    (classes `commu`, `march`, `carch`).
  - /tlc : colonnes centrées sur la largeur réelle de la liste (`colLayout` : même marge à gauche et à droite).

- 2026-10-14 : v2.22.2 (exe + zip publiés).
  - Calendrier (appli et jeu) : event archivé = salon d'archive OU lockout passé (sans attendre le déplacement par le
    serveur) ; Main archivé bleuté même compo visible (plus de vert) ; commu archivé sans fond, ligne orange / jaune.
  - Addon : mêmes couleurs que l'appli (`ns:EventColors` dans UI_Calendar.lua) ; `commuArchive` exporté par l'exe.
  - Constaté : le « Main Raid » du 6/10 (créé le 14/10 à 23:40) n'existait plus sur Raid-Helper (404, supprimé) :
    données locales pas encore resynchronisées. Le déplacement vers l'archive garde l'id de l'event (vérifié sur un
    raid commu archivé).

- 2026-10-15 : v2.22.3 (exe + zip publiés).
  - Calendrier (appli et jeu) : commu archivé dont la compo était visible = ligne de gauche jaune terne (opacité .5).
  - Compos (appli) : création d'une compo -> défilement seulement jusqu'à la nouvelle compo (rien si elle est visible),
    plus jusqu'à la tuile « New comp » repoussée dessous.
  - Craft (appli) : recettes décalées sous le titre de leur catégorie (début à 52 px au lieu de 36, fin sur l'axe).

- 2026-10-15 : `README.md` global (composants, fonctions, installation, droits, développement, publication, serveur,
  arborescence, secrets). Bilans pour le CODIR publiés en pages privées (dernières versions, puis projet entier).

- 2026-10-15 : v2.22.4 (exe + zip publiés). Talents des prêtres et chasseurs.
  - Cause : l'arbre de traits de Forever garde des nœuds fantômes hors de la grille (anciens talents remplacés,
    cachés par le jeu) : « Holy Specialization » en double chez le prêtre (le vrai est dans Holy, rangée 1),
    « Improved Serpent Sting » chez le chasseur (remplacé par « Improved Stings »). Relevés quand même : rangée 33 / 63
    (cadre du détail très haut) ; celui du prêtre rejoignait l'arbre Shadow et décalait toutes ses colonnes.
  - Relevé (Comm.lua `traitTabs`) : hauteurs distinctes triées, coupure quand un écart dépasse 4 fois l'écart médian,
    seul le plus gros groupe de nœuds est gardé.
  - Affichage (appli `TALENT_MAX_ROW`, jeu `MAX_ROW` dans UI_Members.lua) : talents au-delà de la rangée 9 ignorés
    (arbres de Forever : 7 rangées), pour les relevés déjà enregistrés. Les colonnes de Shadow d'un prêtre relevé
    avant la 2.22.4 restent décalées jusqu'à sa prochaine connexion avec le nouvel addon.
  - Référence : données de Wowhead Forever (nether.wowhead.com/forever/data/talents-classic) : 232 positions
    identiques à celles relevées en jeu ; Retribution s'y appelle « PaladinCombat ».

- 2026-10-15 : v2.23.0 (exe + zip publiés).
  - Members (appli et jeu) : critères de tri Spec, Discord, A-Z, Level, Attendance (Player = Discord et Class
    retirés, migration des ordres enregistrés) ; Spec = classe puis spé dans l'ordre de la classe (`MCMP` app.js /
    UI_Members.lua, `ns.SortUnits(list, order, over)`) ; Attendance = raids faits (phase choisie), du plus au moins.
    Clic sur le titre d'une colonne (Character = A-Z, Discord, Level, Specs, Attendance ; pas Professions) = critère
    en tête, titre en couleur Highlight. Raid Comps garde ses critères (Spec = rôle).
  - Craft : catégories en boutons dans la marge gauche de leur liste (`.cfblock` grille `--cfgut` 118 px + trait
    vertical), clic = liste repliée en une ligne (bouton + « N crafts ») ; plus de lignes de titre de catégorie.

- 2026-10-15 : v2.24.0 (exe + zip publiés).
  - Talents (appli et jeu) : référence Wowhead Forever générée par `Bridge/talents_ref.py` -> `web/talentref.js`
    (`TALENT_REF`) et `TalentRef.lua` (`ns.TALENT_REF`, dans le .toc après Data.lua) : par classe, les 3 arbres
    (nom, icône de spé moderne de Wowhead) et, par n° de sort (indépendant de la langue du jeu), arbre / rangée /
    colonne / prérequis. `placeTalents` (app.js, UI_Members.lua) place chaque talent relevé à sa vraie place, un seul
    par case (le plus avancé : supprime les doublons fantômes, ex. « Lightning Reflexes » du chasseur), talents inconnus
    à leur place relevée. Icône de la spé devant le nom de l'arbre ; flèches des prérequis (appli : SVG `talentArrows`
    sous les cases ; jeu : `drawArrows`, CreateLine + triangle), dorées une fois le talent pris. Relancer
    talents_ref.py après une mise à jour des talents de Forever.
  - Craft : clic droit sur un métier = toutes ses catégories repliées (si l'une est ouverte), sinon dépliées.
  - Apparence par onglet (appli et jeu) : engrenage à droite de la barre indicateur -> fenêtre des réglages de
    l'onglet (appli `#tabLookWin` / settings.js `renderTabLook` ; jeu `ns:CreateTabLook` / `ns:FillTabLook`).
    Fond (bgAlpha) et barre d'onglets / liste (tabsAlpha, listGlass) propres à l'onglet : `appearance.tabs[onglet]`
    (clés « t.<onglet>.<clé> » des curseurs ; app `aGet` / `aValues`, jeu `ns:AGet`, `ns:RawAppearance`, `ns:Look()`
    = apparence vue de l'onglet affiché ; exe `_clean_tabs`). Assigns : fond thématique + Placement (appli) ;
    Members : fonds, détails, talents, interrupteur image perso, « Custom Background opac/blur » (charImgA,
    charImgBlur ; jeu : version `_blur.tga` des images de persos écrite par l'exe) visible seulement interrupteur
    actif ; Loots : « List opac/blur » (lootAlpha, lootBlur : lignes History, barres Items, cadres Player) ;
    Calendar : couleurs des lockouts ; Compos : images de compo. Undo / Redo communs avec Settings.
  - Curseurs opac/blur (deux par ligne) plus étroits.
  - Couleur de base : seulement les barres (onglets, barre indicateur : `head`) et ce qui a exactement cette couleur
    (`bg`) ; panneaux, cases, bordures gardent les teintes de la couleur par défaut (app `applyPalette`, jeu
    `ns.ApplyPalette`).
  - Tests hors jeu : scratchpad `test_tablook.py` (fenêtre d'apparence d'onglet en jeu, mock).

- 2026-10-15 : v2.24.1 (exe + zip publiés).
  - Couleur de base (appli et jeu) : barres (`head`) et boutons (`input`, `hover`) ; le fond de la fenêtre (`bg`),
    les panneaux, cases et bordures gardent la couleur par défaut.
  - Talents pas encore relevés (perso vu par les autres) : arbres vides de la classe (tous à 0) tirés de la
    référence (appli `emptyTalents`, onglet « Spec 1 (not read yet) » ; jeu `emptySpec`, noms / icônes lus dans le
    jeu) : le cadre des talents et celui de la présence gardent leur taille. La référence porte le nombre de rangs
    (index 4 ; prérequis en 5-6 : `talents_ref.py` relancé).
  - Members (appli) : le fond du détail d'un perso suit le curseur d'opacité « Custom Background opac/blur »
    (`--char-img`), avec ou sans image perso.
  - Compos (appli) : date et heure de l'event en blanc, 25 % plus grandes (`.evdate`). Engrenage de la barre
    indicateur : icône plus grande.

- 2026-10-15 : v2.25.0 (exe + zip publiés ; FONCTION SERVEUR À REDÉPLOYER pour la route `post`).
  - Compos (appli) : icônes de présence (`presIcon`, `presOf`) : en retard (rouge) dans Signed, absent (rouge) /
    incertain (jaune) dans Rest (les incertains passent de Signed à Rest), et à droite de la case dans une compo
    (inscription du perso ou de son compte Discord à l'event de la compo).
  - Perso de la liste posé sur une case occupée (appli et jeu) : l'occupant n'est plus écrasé, il passe dans la
    1re case libre de la compo (entre deux cases, l'échange existait déjà).
  - Publier une compo sur Discord : choix parmi les salons du serveur (publiés par le bot du serveur, route Edge
    `post` : officiers ou créateur de l'event commu, PNG en multipart) ou les webhooks ; dernier choix gardé
    (`UI.postTarget`).
  - Noms des salons à chaque Sync : route `channels`, sinon token de bot de l'exe (lecture directe de Discord).
  - Engrenage de la barre indicateur : sans marge intérieure, icône à la taille de celle des Settings (17 px).

- 2026-10-15 : v2.25.1 (exe + zip dans Cloud\public ; build.bat exclut maintenant numpy, sinon exe de 31 Mo).
  - Members (appli et jeu) : la colonne Specs montre les spés relevées dans les talents (plus la spé Raid-Helper en
    plus de la spé jouée : persos à une seule spé affichés avec deux) ; la spé de référence (tri, rôle, loot) reste
    celle de l'Event Class. Druide farouche relevé = « Feral » (les talents ne distinguent pas Guardian).
  - Présence : le sélecteur de phase du détail d'un perso ne change plus la colonne Attendance ni le tri (toutes phases).
  - Equipment sets : le cou passe en tête de la 2e ligne, petit écart puis anneaux | bijoux | armes.

- 2026-10-16 : v2.25.3 (publiée : release GitHub v2.25.3 sur gechar/GuildTool-releases + dernier dépôt sur Supabase ;
  la 2.25.2 n'a jamais été publiée).
  - Boucle de mise à jour (« Update » -> l'appli redémarre et redemande la même version, vu avec la 2.25.1) : le .bat
    de `self_update` faisait un seul `move` dès la fin du processus Python, mais (1) `timeout.exe` échoue sans console
    (« la redirection de l'entrée n'est pas prise en charge ») -> aucune attente, (2) l'exe PyInstaller onefile a un
    2e processus (le lanceur, parent) qui garde l'exe verrouillé, (3) chemins écrits en ASCII (accent -> « ? »).
    Le move échouait sans message et l'ancien exe était relancé. Correctif : chemins par variables d'environnement
    (GT_NEW, GT_EXE, GT_PID, GT_PPID, GT_IMG), attente du processus ET du lanceur, pause = `PING.EXE -n 2`, outils
    de System32 en chemin complet (Git dans le PATH), move réessayé 30 s puis lancement du nouvel exe tel quel ;
    garde-fou `config.lastUpdate` : même version retentée < 10 min -> page de téléchargement au lieu de boucler.
    Test hors appli : scratchpad `test_update_bat.py` (dossier accentué, exe verrouillé 4 s, Git dans le PATH).
    Les exe <= 2.25.1 gardent l'ancien script : leurs joueurs peuvent devoir télécharger la 2.25.3 à la main.
  - Mises à jour de l'exe hébergées sur GitHub Releases (dépôt PUBLIC `gechar/GuildTool-releases`, créé le 2026-10-16 :
    exe + version.json seulement) au lieu du dossier `releases` de Supabase : les téléchargements (21 Mo par membre et
    par version) ne comptent plus dans la data du forfait gratuit. `cloud.py` : `GITHUB_RELEASES`
    (`.../releases/latest/download`), `releases_url(name, base)` (`conf.releases` peut le changer, « supabase » =
    l'ancien dossier), `latest_version` essaie GitHub puis Supabase et renvoie `_url` = lien de l'exe au même endroit.
    `Cloud/public/index.html` : bouton de téléchargement vers GitHub.
  - Transition : les exe <= 2.25.1 lisent Supabase -> y déposer une DERNIÈRE fois la 2.25.2 (exe + version.json +
    index.html) ; ensuite Supabase ne sert plus aux mises à jour.

- 2026-10-16 : v2.26.0 (publiée : release GitHub v2.26.0 avec exe, version.json et GuildTool.zip).
  - Mise à jour automatique de l'addon par l'exe : chaque release GitHub contient aussi `GuildTool.zip`, dont le .toc
    porte `## Version: <APP_VERSION>` (`package_addon.py` le lit dans app.py). Au lancement (`update_addon`, appelé
    par app.js après checkUpdate) : addon installé plus ancien ou absent -> zip de la release vAPP_VERSION
    (`ADDON_ZIP_URL`, même numéro que l'exe) extrait dans Interface/AddOns/GuildTool ; Import.lua existant et images
    écrites par l'exe gardés (pas dans le zip), fichiers écrits via « .gtnew » + os.replace, .toc en dernier.
    Ignoré : exe non compilé, dossier AddOns absent, dossier avec `.git` (développement). Toast « /reload en jeu ».
    Sert aussi d'installation de l'addon au premier lancement. Test : scratchpad `test_update_addon.py`.
  - Supabase `releases` : laissé en 2.25.3 (plus mis à jour) = passerelle des anciens exe vers GitHub.
  - Publier : `gh release create vX.Y.Z Cloud/public/GuildTool.exe Cloud/public/version.json Cloud/public/GuildTool.zip
    -R gechar/GuildTool-releases` (le zip est OBLIGATOIRE, sinon l'addon des joueurs n'est pas mis à jour).

- 2026-10-16 : v2.27.0 (publiée : release GitHub v2.27.0, exe + version.json + zip).
  - Compos (appli et jeu) : nouveaux buffs de raid / de groupe et ligne de debuffs (voir Règles métier > Buffs).
  - Loots (appli) : menu de modification d'une attribution (nom / roll) au premier plan (`.lootrow.editing`, z-index :
    chaque ligne floutée est un plan à part) ; « Reaction » -> « Roll » dans l'onglet Loot (appli et jeu).
  - Craft (appli) : lignes de métier et boutons de catégorie suivent « List/Tab opac/blur » de l'onglet
    (`--tabs-alpha`, `--list-glass`) ; listes des barres de recherche fermées par un clic n'importe où (sauf leur
    barre, `pointerdown` en capture), Échap, ou 1 s sans survol (sauf pendant la frappe) : `hideCraftSug`.
  - Compos (suite) : icônes en couleur + cadre vert / rouge ; debuffs serrés à droite de la dernière ligne de buffs ;
    Purge chaman > prêtre > familier ; icônes manquantes de l'appli ajoutées dans web/icons.
  - Craft (appli) : métiers d'armure (Blacksmithing, Leatherworking, Tailoring) : catégories regroupées
    (`crafts_json.py` : champ `g` = groupe) : « 1H Weapons » (Axe 1H, Mace 1H, Sword 1H, Dagger, Fist Weapon),
    « 2H Weapons » (Axe 2H, Mace 2H, Sword 2H, Polearm, Staff), emplacements d'armure découpés par type
    (Blacksmithing : Helm > Plate / Mail ; Leatherworking : Helm > Mail / Leather ; inconnu : Other). Type lu dans
    l'infobulle Wowhead, cache `Bridge/armor_types.json`. craft.js : catégories de même `g` à la suite = bloc parent +
    sous-blocs (`.cfblock.sub`, bouton argenté), clé de repli `c:<métier>:<groupe>:<sous-catégorie>` (`catKey`) ;
    Craft type cherche aussi le groupe. Sous-blocs : classe `cfsub` (PAS « sub » : classe de la barre indicateur,
    hauteur fixe 38 px -> blocs superposés) ; nom raccourci de 86 px pour garder le niveau aligné.
    Test hors appli : scratchpad viz/craft_make.js + Edge headless (--screenshot / --dump-dom).
  - Loots (appli et jeu) : vue « Items » renommée « Boss ».
  - Compos (suite 2) : marge des buffs réduite (2 px du bord ; jeu `BPAD`), appli : lignes de buffs découpées en JS
    (`flowRaidBuffs` après le rendu et au redimensionnement : fond par ligne ajusté, debuffs à droite de la dernière
    ligne s'ils tiennent) ; icônes Assigns / @ / Discord / croix en blanc ; icône « Late » orange (255, 117, 0).
  - Craft (suite) : clic droit sur une catégorie à sous-catégories = toutes ouvertes / fermées (`data-cfgrp`) ;
    sous-catégories ouvertes en doré comme les catégories.
  - Autofill réécrit + bouton « Autofill Buffs » (voir Règles métier > Autofill).
  - Mini-carte /two map (jeu) : « Force » (message « F » : ouvre la carte chez tout le raid sur cette vue) ; « Push »
    ne fait plus que changer la vue chez ceux qui ont la carte ouverte (sinon gardée pour la prochaine ouverture).
    Engrenage -> « Map settings » (`ui.mapLook`) : Opacity / Opacity no mouseover / Opacity combat (interrupteur +
    curseur ; survol = Opacity, combat prioritaire sur sans survol ; `ApplyMapAlpha` 10 fois / s), Scale (fenêtre,
    coin haut-gauche fixe), Assigns scale (`a.elemScale` dans `DrawAssignMap` : icônes, noms, textes ; positions,
    flèches, lignes et formes inchangées).

- 2026-10-16 : v2.27.1 (publiée : release GitHub v2.27.1, exe + version.json + zip).
  - Autofill / Autofill Buffs (appli et jeu) : phase buffs en choix global (meilleur gain sur toutes les compos, à
    égalité la moins buffée) au lieu du tour de rôle par compo, qui donnait 3 bénédictions de paladin à une compo et
    1 à l'autre. Test : 34 joueurs dont 4 paladins, 2 compos de 20 -> 2 / 2 paladins, 19/23 buffs chacune.

- 2026-10-16 : v2.27.2 (poussée sur GitHub, pas encore publiée en release).
  - Installation de l'addon par l'exe : au lancement `checkAddon()` (app.js) -> `addon_status()` ; dossier du jeu
    introuvable (`_is_wow_dir` : Interface ou WTF dedans, ou un exe « wow » = installation jamais lancée) -> fenêtre
    « Install the Guild Tool addon » (`#addonGate`, Choose the game folder / Later) -> `pick_wow_folder` (dossier
    parent World of Warcraft accepté : la version qui contient déjà Guild Tool, sinon la seule trouvée) -> addon
    installé (`update_addon`, crée Interface/AddOns au besoin). Changer de dossier dans le menu du compte installe
    aussi l'addon. Test : scratchpad (dossier neuf avec seulement WowClassic.exe -> addon 2.27.2 installé).
  - Autofill / Autofill Buffs réécrits selon les règles de l'utilisateur (étapes, groupes : voir Règles métier >
    Autofill). Buffs : Prayer of Shadow Protection retiré ; Prayer of Spirit = tout prêtre ; « Dark Inspiration »
    (sort 1326159, icône spell_warlock_demonsoul) = buff de groupe du prêtre Shadow : TALENT (+15 % d'Esprit pour
    le groupe 10 s après Mind Blast / Mind Flay complet, wowhead.com/forever/spell=1326159).
  - Compos (appli) : ordre d'affichage `sortedComps` = Main avant communautaires, puis raid 20 > 40 > 10, puis date
    de l'event ; grille `layoutComps` : nombre de colonnes (234 px max, 10 px d'écart, 4 minimum) recalculé à chaque
    rendu / redimensionnement (plein écran : 6 colonnes = 3 raids 20 par ligne), placement explicite ligne par ligne
    (une compo qui ne tient pas passe à la ligne, jamais reculée), tuile « New comp » en fin de la 1re ligne où elle
    tient (`data-span` sur compos et tuile).
  - Compos (appli et jeu) : noms « Prénom N. » dans les compos et la liste (`nameHtml(display, true)` /
    `ns.SetName(..., true)`, 1re lettre UTF-8) ; seuls les buffs / debuffs de raid et de groupe MANQUANTS sont
    affichés (un buff obtenu disparaît) ; jour en 3 lettres devant la date (« Wed 03/10 - 20:00 », jeu `ns.DayShort`).
  - Calendrier (appli) : barres d'event (case) et lignes du menu de survol identiques (couleurs `evBarCls` : rouge,
    vert, commu, archivé ; hauteur 1/5 de la case : 3 boutons + 4 events au survol) ; dans la case, la 1re barre
    commence à 1/5 (le numéro du jour occupe ce cinquième, comme les 3 boutons du menu) ; icônes 16 px. Infobulle du
    calendrier en bas à droite de la fenêtre (en bas à gauche si on survole le tiers droit). Fenêtre d'inscription :
    réaction actuelle surlignée ; compos de l'event sous Edit / Delete / Compos (`eventCompsHtml`, raid 20 > 10 > 40,
    raids 10 côte à côte, nom du raid, groupes simplifiés, cadre avec l'image thématique du raid comme dans Raid
    Comps, bouton « Assigns » en haut à droite -> page d'assigns de la compo, `data-evassign`), zone de 2 groupes de
    haut qui défile seule (`.evcomps`, `grid-auto-rows: max-content` : sans ça les compos étaient écrasées pour toutes
    tenir) ; fenêtre gardée à 360 px de large. Note du jour
    à droite du numéro sur une ligne (`fitDayNotes` : 1 px plus petite, puis bandeau défilant aller-retour). Inscrit :
    « V » vert (EV_ICO.check) à la place du texte « Signed » sur les barres d'event.
  - Members (appli et jeu) : colonne Professions de largeur fixe (220 px) juste après Attendance (appli : grille
    `.mhead, .mrow` ; jeu : `COL[6]`), elle était centrée sur tout le reste de la ligne, trop loin à droite.

- 2026-10-18 : v2.28.0 (compilée, PAS ENCORE PUBLIÉE ; nouveau fichier Grouping.lua : redémarrer le jeu).
  - Loots (appli) : sélecteur de lockouts à une seule barre de défilement (`.picker:has(> .lscroll)`).
  - Loots (appli et jeu) : vues renommées Compare (ex Player), Tables (ex Boss), History, + Wishlist.
  - Wishlist : par perso `{t, items: [{id, k (roll : bis, upp, up, os, pvp, mog), t}]}`. Appli : `data.json wishlist`
    (`wishlist_set`) ; jeu : `GuildToolDB.wishlist` ; l'exe fusionne (la plus récente gagne, `_wishlist`), joint la
    wishlist aux données du perso partagées (`data.wl` -> table chars : les officiers la reçoivent, aucune
    modification serveur), exporte `wishlists` (+ `wishlistT`, dates des miennes) dans Import.lua. Vue : un titre
    dépliable par perso (mes persos ; officier : nom Discord dans la recherche de la barre -> persos de ce joueur),
    ajout comme History (objet, perso, roll), roll modifiable, × ; objet obtenu (attribution à ce perso dans la base)
    = fond doré, en bas ; objet d'une phase passée (phase du raid dont la table le contient) rangé sous « Phase X »
    en bas, un sous-titre par perso. Appli : loots.js (`renderLootWish`, `wishSave`...) ; jeu : UI_Loots.lua
    (`RefreshLootsWish`) + UI_LootsTools.lua (`WishOf`, `WishSet`, `WishPopup`, `WishAddRow`).
  - Tables : étoile devant chaque loot (pleine si dans la wishlist d'un de mes persos) -> popup perso + roll +
    « Add to wishlist », entrées existantes retirables (appli `openWishPop`, jeu `WishPopup`).
  - /tlc : objets de ma wishlist (perso joué) en haut de la liste ; mon roll posé tout seul une fois par objet quand
    les réactions sont ouvertes (`myWish`, `autoWishReact` dans Loot.lua).
  - Boss / loots FACTICES de Mount Hyjal pour les tests (`TEST_BOSS_LOOT` d'app.py, ajoutés à la vue des tables
    `_boss_loot_view`, jamais enregistrés ni envoyés à la guilde) : à retirer quand les vraies tables seront remplies.
  - Grouping (jeu, Grouping.lua) : officiers en ligne : 1 h, 30 min, 15 min avant un raid Main (salon Main Raid) sans
    grouping commencé -> popup « Raid in X min » + « Start Grouping » (plusieurs compos : fenêtre qui les résume,
    clic sur la compo). Start : raid builder (le groupe passe en raid au 2e membre), invite une fois les persos prévus
    en ligne, message de guilde « U	<event>	<compo> » (Comm.lua, officier vérifié) -> chacun voit « Guild Raid up -
    type "inv" in guild » en vert (RaidNotice) ; les officiers chef / assistants du groupe invitent les persos prévus
    qui écrivent « inv » en guilde ou qui se connectent (CHAT_MSG_SYSTEM, texte ERR_FRIEND_ONLINE_SS). Bouton « Inv
    Raid » déplaçable (× ; /raidinv le rouvre) : invite les prévus en ligne pas encore groupés. Grouping actif 6 h,
    gardé au /reload (`GuildToolDB.grouping`).

- 2026-10-18 : v2.29.0 (compilée, PAS ENCORE PUBLIÉE).
  - Calendrier (appli) : icônes de présence à la hauteur de la ligne d'event (`calc(var(--rowh)/5 - 5px)`), « Bench »
    remplacé par l'icône du banc en rouge (`icons/bench.png` en masque, `.benchi` ; jeu : `media/bench.tga`).
  - History (appli) : listes déroulantes d'objet / perso au premier plan (`.lootrow.editing { z-index: 20 }`),
    navigation aux flèches du clavier (`kbsel`, Entrée = l'entrée surlignée).
  - Wishlist (appli et jeu) : roll figé une fois l'objet obtenu ; archivé = objet qui ne vient pas d'un raid de la phase
    la PLUS RÉCENTE (`PHASES.length - 1` / `#ns.PHASES`, plus la phase choisie) ; grand titre « Archives » sous les
    persos, puis une ligne par phase (décroissante), les persos décalés, leurs objets (roll figé). Seul un officier
    retire une archive, pour tout le monde : `guildSettings.wishArchHide {"perso|objet": 1}` (`wish_arch_hide` ; en
    jeu `GuildToolDB.wishArchHide`, repris par l'exe d'un officier, `_wish_arch_hide`), exporté `wishArchHide`.
  - Loots (appli et jeu) : vues affichées comme des onglets (plus de « View by : » ni de cadres, même surbrillance que
    les onglets de page : `.vbtns .ltab`, jeu `ns.Selection` dans UI_Loots.lua) ; appli : plus de liste des dates
    (`renderLootFilter` vide `#subInfo`), recherche calée à gauche de l'engrenage (230 px, Type à sa gauche dans la
    même largeur), sélecteur de phase à gauche de la recherche (`body.pg-loots`, `lnosearch` sans recherche), flèches
    du lockout resserrées.
  - Appli : icônes des onglets = images de l'addon (TGA convertis en `icons/tab_*.png`, masque teinté `.ptico.pimg`),
    plus nettes que les SVG à trait (Craft garde sa loupe SVG).
  - Réglages de la guilde (Settings > Admin > Loots, officiers) : cacher aux membres la vue Compare, la vue History,
    l'ordre de loot (persos qui ont reçu l'objet) des Tables : `guildSettings.lootHideCompare / lootHideHistory /
    lootHideOrder` (`set_guild_flags`), exportés `guildFlags` (jeu `db.guildFlags`, `ns:LootFlag`) ; vue cachée
    choisie -> Tables. Réglable seulement dans l'exe.
  - Calendrier (jeu) comme l'appli : note à droite du numéro sur une ligne (9,5 si trop longue, puis coupée), lignes
    d'event à 1/5 de la case (numéro = 1er cinquième, 4 events, 3 + « +N more » au-delà), police 11,5 ; icône à
    droite : ma spé dans la compo visible, banc rouge si je n'y suis pas (ligne moitié moins marquée), V vert inscrit,
    sinon la réaction (`myCompSpot`) ; clic sur un event = fenêtre des compos visibles de l'event en consultation
    (`ns:ShowEventComps` -> `ShowGroupSummary(comps, titre)`), sans inscription / note / édition.
  - /raidinv (jeu) : boutons « Sort » (déplace les membres du raid dans le groupe prévu par la compo, emplacement s ->
    groupe ceil(s/5), un déplacement toutes les 0,35 s : `SetRaidSubgroup` si place libre, sinon `SwapRaidSubgroup`
    avec un membre non prévu dans ce groupe ; chef / assistant, hors combat) et « Stop » (grouping effacé, rappels
    « Start Grouping » relancés pour les officiers ; message de guilde « V	<moi>	<event> » -> `GroupingStopped`).

- 2026-10-18 : v2.30.0 (compilée, PAS ENCORE PUBLIÉE ; nouveau fichier BisTip.lua : redémarrer le jeu).
  - History (appli et jeu) : recherche par joueur (nom Discord ou perso) + liste Type (comme Tables) ; barre : la
    recherche est visible sur toutes les vues sauf Bislist (et Wishlist pour un membre) ; classe `lnosearch` posée
    par `renderLootSearch`. Jeu : recherche à gauche de l'engrenage (230, Type à sa gauche dans la même largeur),
    sélecteur de phase à leur gauche (`LootSearchUpdate`), `ns.LootHistoryMatch`.
  - Assigns > Recap (appli et jeu) : plus de nom de spé ; icône de spé (18 px) à gauche du nom ; groupes de 180 de
    large au plus (260 avant).
  - Wishlist : seuls les objets OBTENUS d'une phase passée sont archivés ; non obtenus : restent sous le perso.
  - Officiers temporaires (droits donnés par un officier) : contenu de l'appli comme un officier, mais pas les
    réglages de la guilde. `cloud.full_officer` (admin du serveur, ou rôle officier du serveur dans `member.roles`),
    exe `can_admin()` -> état `canAdmin` ; refus côté exe : `set_guild_flags`, `cloud_rh_key`, `cloud_title`,
    `cloud_grant`, `publish_appearance`, `save_phases`, droits donnés en jeu (`_process_grants`), liste des membres
    du jeu (`_game_members`) ; appli : `isOfficer()` de settings.js = officier ET `canAdmin`, éditeur de phases en
    lecture seule.
  - « Publish as guild appearance » : 1er clic -> « Confirm » grisé 1,5 s, puis cliquable (annulé au bout de 8 s) ;
    la publication contient toute l'apparence, réglages propres à chaque onglet compris (`tabs`, copie profonde).
  - Loots > Bislist (appli, nouveau fichier web/bis.js) : spés en haut à gauche (par classe, + Shockadin = icône
    Holy Shock) ; à gauche les poids des stats (EP, noms de Pawn : Strength, Ap, HitRating, SpellDamage, Healing,
    MeleeDps…) saisis ou importés d'une chaîne Pawn (`parsePawn`) ; au milieu la liste des sets (Bis, Bis 2… ; + / ×)
    puis l'équipement disposé comme dans Members (EP de chaque objet en bas de sa case ; clic = sélecteur des objets
    connus de cet emplacement triés par EP, nom / n° / lien Wowhead ; clic droit = vider) avec au centre le récap des
    stats (objets + buffs de raid selon le rôle + talents passifs + conversions de la classe, sans stats de base ni
    bonus de set ; crit / toucher : mêlée ou sorts selon la spé, l'autre entre parenthèses) et l'EP total ; à droite le
    calculateur de talents (clic +1, clic droit -1 ; paliers de 5 points, prérequis, 51 points) : talents de la spé
    par défaut, un set peut avoir les siens (« Own talents for this set »). Stats lues dans l'infobulle Wowhead
    (`itemStats` ; même parseur en Python : `bis_item_stats`). Données de la guilde : officiers (modif), tous
    (lecture) ; exe `bis_save` -> `data.json bis["CLASSE:Spé"]`, doc cloud `bis_CLASSE_Spé`, état `bis`.
    Pas (encore) de vue Bislist dans l'addon.
  - Infobulle des objets de raid en jeu (BisTip.lua, `TooltipDataProcessor`) : EP de chaque spé de la classe jouée
    et meilleur set qui contient l'objet ; export `bisTip` (exe `_bis_tip` : objets des tables de loot et des sets).

- 2026-10-18 : v2.30.1 (compilée, PAS ENCORE PUBLIÉE).
  - Loots (appli) : la roulette de phase est remplacée par les boutons du détail des persos (Members, assiduité :
    « PHASE » + 5 boutons autour de la phase choisie, « All » après la dernière, molette) juste à droite du lockout
    (`#lootPhSel`, `renderLootPhSel`) ; la roulette ne sert plus qu'à Raid Comps ; onglets de vue décalés à droite
    (`body.pg-loots .sub .vbtns`).

- 2026-10-18 : icône de l'appli = `Bridge/Icon2.ico` (copiée sur `Bridge/icon.ico`, utilisé par toutes les commandes
  de compilation ; ancienne icône gardée dans `Bridge/icon_v1.ico`).
- 2026-10-18 : v2.30.1 PUBLIÉE (exe avec la nouvelle icône + zip dans Cloud\public, version.json 2.30.1) : publie aussi
  les 2.28.0 à 2.30.1 ; pas de changement serveur depuis la 2.25.0. Nouveaux fichiers de l'addon depuis la 2.27
  (Grouping.lua, BisTip.lua) : redémarrer le jeu.
- 2026-10-18 : v2.31.0 PUBLIÉE (release GitHub v2.31.0 sur gechar/GuildTool-releases : exe + version.json + zip ;
  publie aussi les 2.28.0 à 2.30.1). SERVEUR : redéployer l'Edge Function (nouvelle route `bis`).
  - Bislist : modifiable par les officiers / admins seulement, + les « éditeurs » de la spé. Sous l'équipement,
    « Allow Edit : » (officiers) = liste déroulante des utilisateurs de Guild Tool de la guilde (état `guildUsers`,
    depuis `cloudMembers`) avec une case chacun ; cochée = peut modifier cette spé (doc `bis_…`, champ `editors` =
    ids Discord ; un membre voit la liste en lecture). JS `bisIsOfficer` / `bisCanEdit` / `bisAllowHtml`.
    Exe `bis_save` : officier = envoi normal des docs ; éditeur (`_bis_editor`) = route serveur `bis` (RLS : un
    membre ne peut pas écrire les docs) qui vérifie officier ou éditeur et garde la liste des éditeurs (seul un
    officier la change).
  - Choix d'un objet : EP à gauche de l'icône (tri déjà par EP décroissant).
  - Case « import Pawn » : Entrée = bouton Import (Maj + Entrée : retour à la ligne).
- 2026-10-18 : icône de l'appli = `Bridge/Icon3.ico` (copiée sur `Bridge/icon.ico` ; Icon2.ico reste dans le dossier).
  Exe compilé dans Bridge/dist seulement (pas publié) : la nouvelle icône sortira avec la prochaine version.
- 2026-10-18 : v2.32.0 (compilée dans Cloud\public, PAS ENCORE PUBLIÉE sur gechar/GuildTool-releases ; exe avec l'icône
  Icon3). Serveur inchangé.
  - Compos (appli, `layoutComps`) : série = compos qui se suivent de même taille (même largeur). Elle commence à la
    ligne, sauf si mettre ses premières compos dans la place libre de la ligne d'avant lui économise une ligne ; alors
    juste le nombre qu'il faut (2 raids 20 + 6 raids 10, 5 par ligne : 1 remonte, 5 sur la ligne suivante ; 2 raids 20
    + 4 raids 10 : les 4 ensemble sur la ligne suivante).
  - Bislist : cadre des talents à la largeur de son contenu (`.bismain` : `auto auto`, plus de `1fr`) ; « Allow Edit » :
    deux noms au plus, sinon « X allowed ».
  - /tlc, Loot Dealer (menu dans la barre d'indicateur, `f.dealer`) : joueur du groupe choisi par un officier / admin /
    GM (`ns:LootSetDealer`, message « LD », `d.dealer/dealerT`, dans l'état « ST »), tenu pour maître du butin. Avec un
    Loot Dealer ou le maître du butin du jeu (`GetLootMethod` « master »), la liste de tous ne montre que leurs objets
    (`X.isPublic`, sauf objets déjà attribués). Les objets « timer bleu » des autres joueurs restent envoyés (« L ») et
    vont dans une liste fine en tête de /tlc, pour le Loot Dealer seul (`ns:LootHeldList` : temps restant, icône,
    objet, porteur, × = `d.heldHidden`). Clic = « G » chuchoté au porteur (`ns:LootAskGive`, `it.ask`) : chez lui
    `it.give`, message dans le chat, /tlc trade « → Dealer (Loot Dealer) » et objet déposé tout seul à l'échange
    (`fillTrade`) ; chez le Dealer, ligne « ← porteur » dans /tlc trade (clic = échange, `ns:LootTradeWith`).
    Compteur d'objets déplacé dans la barre du titre.
  - /tlc, réactions : chaque réaction emporte les objets équipés à la place du loot (`r.eq`, chaînes « item:… », deux
    pour bague / bijou / arme à une main ; `X.myEquipped`, `INV_SLOTS`). À gauche du nom : différence d'EP (« +12 »
    vert / « -3 » rouge) puis icône(s) de ces objets (infobulle au survol). EP calculé chez celui qui regarde : poids
    de la Bislist (exe → Import `bisEP`, `db.bisEP`) de la spé du joueur (compo de la semaine, sinon principale, sinon
    connue ; spé Off Spec choisie) ; stats lues dans l'infobulle comme l'exe (`X.stats`, client anglais). Bague /
    bijou / arme à une main : comparé au plus faible des deux ; deux mains : aux deux. Settings > Appearance : cases
    « Equipped items next to the names » (`showEq`) et « EP difference next to the names » (`showEP`).
  - Test hors jeu : scratchpad `test_tlc2.py` (Loot Dealer, liste, demande, EP).
  - Compos, liste des persos (Signed et Rest) : pseudo Discord du serveur (nom de la dernière inscription Raid-Helper,
    `discordName`, sinon @tag) à la place du tag, tous alignés à gauche juste après le nom de perso le plus long
    (largeur mesurée après l'affichage). Tri par rôle : groupes `.lgrp.rline`, ligne verticale de la couleur du rôle
    (`ROLE_COLOR`) du bas de son icône (22,5 px) jusqu'en bas du dernier perso, persos décalés à droite ; en-tête du
    rôle plus à gauche, nom du rôle 14 px de sa couleur.
  - Fenêtre de login Discord : bande du haut (`gateBar`, classe pywebview-drag-region) pour déplacer la fenêtre, avec
    réduire / agrandir / fermer relayés aux vrais boutons (la barre du haut est sous le voile). Après le login :
    fenêtre de premier réglage (`openSetupGate`, `#setupGate`) : dossier de la version du jeu (explication comme
    l'infobulle), comptes WoW (mêmes lignes que le menu du compte : « All licences », + autre compte Battle.net) et,
    dessous, serveurs et persos de chaque dossier de compte lu (exe `wow_account_tree` : WTF/Account/<compte>/
    <serveur>/<perso>) ; « Done » la ferme (puis choix du serveur Discord si besoin). Gestionnaires du menu du compte
    passés au niveau du document (`#userMenu, #setupGate`), `rerenderWow` redessine les deux.
  - Calendrier : compté dans plusieurs compos du même event = icônes de spé de tous mes persos comptés
    (`myCompSpots`) ; plus de trois : icône du premier (première compo) et « +X ».
  - Wishlist : chaque option du choix du roll a sa couleur (`wishKindOpts`), plus celle du roll choisi pour toutes.
  - Jeu, Loots > Tables : nom des raids en couleur de classe (barres réutilisées par la vue par perso) : couleur du
    texte remise à chaque barre (`RefreshLootsBoss`).
- 2026-10-19 : v2.32.0 (suite, toujours pas publiée).
  - Loots > Wishlist, recherche (appli `#lootSug` / `fillLootSug`, jeu `ns:LootSugFill`) : liste des noms Discord
    (inscriptions Raid-Helper : `tagNames()` / `ns.DiscordNames`) sous la case, affinée par le texte (ceux qui commencent
    par le texte d'abord), 1re en surbrillance, flèches haut / bas, Entrée ou clic = choisi. Échap dans la case : texte
    effacé (tous les onglets).
  - /tlc : double-clic sur la barre du titre = plein écran (`ns:LootFullscreen`, `lc.full`) : taille de l'écran à la
    même échelle (textes et icônes inchangés, colonnes de 150 centrées), pas de déplacement ni de poignée de hauteur ;
    à nouveau = taille et place d'avant.
  - /tlc, wishlists : « Reactions open » aussi pour le Loot Dealer (message « O » accepté de lui). À l'ouverture, le
    Loot Dealer (sinon un officier s'il n'y en a pas) pose la réaction de chaque joueur du groupe tirée de sa wishlist
    (`X.dealerWishFill`, base `wishlistsImp`, message « WR », réaction marquée `w`). Chaque joueur (fenêtre ouverte ou
    non : `X.autoWish` sur « O » / « WR » / « ST ») remplace une réaction `w` par son roll de wishlist (ou « none » si
    l'objet n'y est plus) : corrige une base pas synchronisée.
  - /tlc trade : strate DIALOG (devant /tlc, HIGH), ouverte toute seule à chaque attribution (`LootTradeShow`).
  - /tlc : noms des persos en « Prénom I. » (initiale du 2e nom : `shortName`, `ns.SetName(..., true)`) dans les
    réactions, porteur, gagnants, liste du Loot Dealer et /tlc trade (annonces du chat et historique : nom complet).
- 2026-10-19 : v2.32.0 (suite, toujours pas publiée ; nouvelle TGA media/transfer.tga : redémarrer le jeu).
  - Jeu, Loots > Tables, modifications à la main (officiers, `MayEdit`) : « + » à droite de la barre d'un boss = case
    d'ajout en haut de sa liste (`ns:BossAddOpen`, `ns:BossAddRow` : Maj + clic sur un objet, son ID + Entrée, ou
    « Bags » = menu des objets verts et mieux des sacs). Sur chaque objet, tout à droite : × = suppression (devient
    « Confirm », cliquable après 1,5 s, redevient × au bout de 6 s : `ns:BossLootArm`) ; à sa gauche, double flèche
    blanc cassé (media/transfer.tga) = transfert : la ligne s'allume, les barres des boss deviennent des cibles, clic sur
    une barre = objet transféré (`ns.bossMove`, `ns:BossLootMoveTo` = suppression + ajout).
  - Modifications notées `GuildToolDB.bossLootEdits` {"raid|boss|objet": {op = add|del, t}} (`ns:BossLootEdit`), une
    suppression retire aussi l'objet de mes relevés (`db.bossLoot`). Exe : `_merge_boss_ed` (la plus récente par clé)
    les applique à `bossLoot` (`bossLootEd`) ; `_merge_boss_loot` ne remet jamais un objet supprimé ; doc « bossloot » +
    clé « ~ed » (ignorée par les anciens exe). Exporté `bossLootEd` (jeu `db.bossLootEd`, mes modifications reçues
    oubliées ; appli `bossLootData` filtrée aussi : attributions d'un boss supprimé / transféré).
  - Retouches : menu « Bags » avec les icônes d'objets en couleurs d'origine (`item.noTint` dans `ns:OpenMenu`) ;
    pendant « Confirm », la double flèche recule à sa gauche (`ns.BossMovePlace`) ; double flèche plus fine.
- 2026-10-19 : v2.32.0 (suite, toujours pas publiée).
  - Appli, Loots > Tables, style de Craft (`renderLootBoss`) : barre du raid = barre de métier (`.cfprof.lraidb`) avec
    l'image du raid en fond (`raidBgUrl`, recadrée : `raid.bar`) ; clic droit = tous ses boss dépliés / repliés
    (`lootRaidBosses`). Boss = bouton dans la marge (`.lbblock` / `.lbbtn`, 190 x 44 fermé) aussi haut que sa liste de
    loots, sa bannière en fond ; replié : une ligne « N items ».
  - Cadrage automatique (`placeCrop` / `placeCrops`, app.js ; data-cimg + data-crop « x,y,w,h ») : le cadrage choisi
    (au format du bouton fermé) garde sa largeur et son centre ; cadre plus haut = plus d'image autant en haut qu'en bas
    (décalé au bord de l'image), image pas assez haute = largeur resserrée ; recalculé au redimensionnement.
  - Settings > Phases & Raids : par raid, ⛶ = cadrage de son image sur la barre (format de la barre affichée, sinon
    36:1) ; par boss, aperçu de la bannière, 🖼 = choisir (exe `save_boss_banner` : image entière 1600 px max dans
    assign/<Phase…>_BannerN.jpg, partagée comme les autres images d'assigns, pas de texture de jeu) puis cadrer, ⛶ =
    recadrer (`cropOn`, `openCrop(..., init)` repart du cadrage enregistré). `save_phases` garde `bar` (raid),
    `banner` / `bcrop` (boss) (`_crop_rect`). Le même éditeur est repris dans l'engrenage de l'onglet Loots
    (déplacé dans `#tlPhaseSlot`, rendu à Settings par `phaseEdHome`).
  - Retouches (appli) : barres des raids repliés 4 fois plus hautes (136 px ; cadrage de la barre fait à ce format,
    `RAID_BAR_H`) ; dépliés : bande du milieu de ce cadrage. Liste longue : barres plus aplaties (`.lbosses > *` :
    flex none). Défilement gardé au dépliage / repliage. Étoiles de la wishlist à droite du bouton du boss. Triangle
    de la barre de raid (« petit bouton » du survol) en blanc, plus visible.
  - Jeu, Loots > Tables au même style (`RefreshLootsBoss`) : barre du raid avec son image recadrée (`ns.CropCoords`,
    même calcul que `placeCrop`), 4 fois plus haute repliée ; clic droit = tous ses boss (`ns:LootRaidToggleAll`) ;
    boss = bouton 190 px dans la marge (`newBossBtn`, `self.lootsBossBtns`) aussi haut que sa liste, bannière recadrée,
    « + » en haut à droite ; replié : « N items ». Lignes d'objets à droite (`ROWS_X`). Exe : `_lua_phases` exporte
    `bar` et `bgAspect` (`_img_aspect` de l'image du raid) des raids, `banner` (texture assign\<id>, 1024 x 512 :
    `_banner_tex`, faite à l'enregistrement et à la réception), `bAspect` et `bcrop` des boss.
  - Appli, Tables : boutons des boss 33 % plus petits (127 x 29,4, même format donc mêmes cadrages ; marge 151 px).
    Raid déplié : nom en grandes lettres « verre » comme la tuile « New raid » des compos (`.lrn2.glass`, image floutée
    `raidBlurUrl` alignée sur le fond par `placeCrop`). Dépliage / repliage animé (`animateRaidBars` : hauteur et
    cadrage de départ puis d'arrivée, transition CSS .28 s ; boss du raid ouvert en fondu `.lbcats.lbin`). Image dans un
    calque `.cimgbg`. Outil de recadrage (barres de raid, bannières : `openCrop(..., fx)`) : curseurs Opacity et
    Blurred (aperçu sur l'image), gardés dans le cadrage (`a`, `b` ; `_crop_rect`), appliqués au calque (flou 0-10 px).
    Jeu : repris le 2026-10-20 (voir dessous).
- 2026-10-20 : v2.32.0 (suite, toujours pas publiée).
  - Appli, Tables, corrections : `placeCrops` passait l'index et la liste de `forEach` comme largeur / hauteur à
    `placeCrop` (barres des raids suivants floues / mal cadrées, carré minuscule à gauche = le « petit bouton » du
    survol, bannières des boss absentes) ; hauteurs d'arrivée de l'animation d'après l'état (un 2e rendu en pleine
    animation mesurait une hauteur intermédiaire) ; cadrages refaits quand la largeur de la liste change
    (ResizeObserver : barre de défilement). Nom ET taille du raid en lettres « verre » (dépliée 26 / 20 px, repliée
    deux fois plus : 52 / 40, taille animée), lettres plus claires (voile blanc .3).
  - Jeu, Tables : boutons des boss 127 x 29 ; nom et taille du raid en grandes lettres blanches translucides ombrées
    (26 / 20, deux fois plus repliée) ; dépliage / repliage animé (`ns:LootAnimStart`, `ns:LootRaidBarH` : hauteur
    et taille du texte, page redessinée à chaque image pendant 0,28 s) ; opacité (`a`) et flou (`b`) du recadrage :
    image nette à a x (1 - b) + version floutée (`<bg>_blur`, bannières : `<id>_blur.tga` faite par l'exe) à a x b.
  - Appli : transitions de l'image / des lettres posées seulement pendant l'animation d'un raid (`animateRaidBars`),
    sinon chaque nouveau rendu faisait glisser l'image (aller-retour haut-bas à chaque clic). Taille du raid (10 / 20
    / 40) à la taille du nom (26 / 52 px), centrée. Appli et jeu : écart entre les boss et fine ligne qui s'efface sur
    les bords (`.lbblock + .lbblock::before` ; jeu : `self.lootsSeps`, deux dégradés).
  - Appli : phase choisie (« Phase 1 », « All Raids ») en grand (40 px) en bas à droite de la fenêtre, onglet Loots,
    lettres « verre » remplies de l'image de fond de la fenêtre alignée dessus (`#phaseMark`, `renderPhaseMark`, au-dessus
    de `#winBg`, sous le reste). Triangles des raids en caractères ▶ / ▼ au même style (`.lcar.glass`, 14 / 28 px).
    Image floutée d'une barre / bannière : le calque déborde de 2 x le flou (`inset` négatif, position compensée) : ses
    bords transparents laissaient voir la couleur de survol de la barre (forme à gauche au survol).
  - Appli : infobulles (showTip) jamais hors de la fenêtre : élément trop large pour les mettre à droite ou à gauche
    (barre d'un raid) : sous l'élément ; avant, elle partait à gauche hors écran et seul son bout dépassait (le
    « petit rectangle » au survol des barres de raid).
  - Infobulles ancrées en bas à droite de la fenêtre ; élément survolé surtout dans la moitié droite : en bas à gauche.
    Appli : `showTip`. Jeu : `ns.TipOwner(owner)` (UI.lua) à la place de tous les `GameTooltip:SetOwner(…, ANCHOR_…)`
    (46) : fenêtre = ancêtre posé sur UIParent (/two, /tlc, /tlc trade…), mini-carte : ancrage habituel.
  - Appli, Tables : lettres « verre » réalignées une fois l'animation d'un raid finie (`placeCrop` au transitionend).
  - Jeu, Tables : phase choisie (« Phase 1 » / « All Raids ») en grand (40) en bas à droite de la fenêtre, sur la page
    Loots (`self.lootPhaseMark`) ; triangle des raids blanc translucide, taille suivant le texte.
  - Jeu, Tables : nom / taille / triangle des raids en blanc très translucide (alpha .42, ombre fine) pour approcher les
    lettres « verre » de l'appli (le jeu ne peut pas remplir un texte d'une image) ; nom accroché au triangle, écart qui
    grandit avec lui (raid replié : texte plus collé au triangle).
- 2026-10-20 : v2.32.0 PUBLIÉE (release GitHub v2.32.0 sur gechar/GuildTool-releases : exe + version.json + zip ; icône
  Icon3). SERVEUR : rien à redéployer depuis la 2.31.0. Nouvelles textures (transfer.tga, bannières) : redémarrer le jeu.
- 2026-10-21 : addon (v2.32.1, pas publiée). Bouton de la mini-carte : icône de l'exe (media/minimap.tga refaite
  depuis Bridge/icon.ico, 64 x 64) sur le fond rond sombre des boutons de mini-carte (UI-Minimap-Background).
- 2026-10-22 : v2.32.1 (compilée dans Cloud\public, PAS ENCORE PUBLIÉE ; version.json encore en 2.32.0).
  - Appli, Loots > Tables : bouton d'un boss replié 50 % plus large (190,5 x 29,4 ; `BOSS_BTN_SHUT_W`, `.lbblock.shut`),
    déplié 127 de large ; outil de recadrage des bannières au format du bouton replié (anciens cadrages gardés : largeur
    et centre). Dépliage / repliage d'un boss animé (`animateBossBlocks` : hauteur du bloc, largeur de la marge et du
    bouton, cadrage de la bannière aux deux tailles, 0,28 s).
  - Jeu, Tables : mêmes changements (bouton d'un boss replié 190 de large, déplié 127 ; dépliage / repliage animé :
    `ns:LootAnimStart(clé, from, to, w0)`, plusieurs animations à la fois `self.lootAnims`, `ns:LootAnimP` ; lignes
    d'objets au-delà de la hauteur animée cachées). Encadré du survol gardé après le redessin si la souris est encore
    sur la barre du raid / le bouton du boss (`IsMouseOver`).
  - Appli : barre d'un raid au survol encadrée en doré comme les boutons des boss.
  - Jeu, Loots : sélecteur de phase comme l'appli à la place de la roulette (`self.lootsWheel` = « PHASE » + 5 boutons
    autour de la phase choisie, « All » après la dernière, cases vides aux bouts, molette ; choisie : fond blanc ;
    juste à droite du lockout, `sub.next`).
  - Jeu, zoom Ctrl + molette (`ns.WheelScale`, fenêtre principale et /tlc) : plus de plafond à 150 %, le plus grand zoom
    = la largeur de l'écran ; la hauteur est alors capée à celle de l'écran (`f.capToScreen`, hauteur normale
    `f.baseH` rendue en dézoomant ; /tlc : hauteur de la poignée = `baseH`, plein écran `f.noCap`) ; mise en page
    refaite (`f.onCap`). À l'affichage, échelle enregistrée trop grande pour l'écran ramenée au maximum.

- 2026-10-24 : v2.32.1 (suite, exe seulement : l'addon n'est pas touché, impossible de le tester en jeu avant la sortie
  de WoW Forever ; serveur : rien à redéployer).
  - Perso supprimé dans Members (officier) : plus considéré nulle part dans l'appli. Raid Comps (`buildUnits` : ni dans
    Rest, ni lié à une inscription, qui reste mais sans lien ; ni perso « Nom Discord Classe » de l'Event Class :
    `classEventEntries`), nom à la main d'Assigns (`fillNamePick`), en plus de Members / Craft (`charGone`). Les compos
    déjà faites ne sont pas modifiées.
  - **Corbeille** 7 jours (`TRASH_DAYS`) : doc « chartrash » {nom: {t, by, c}} écrit par l'exe de l'officier
    (`delete_char(name, cls)` → `_edit_trash` : relu sur le serveur, purgé de ce qui a plus de 7 jours, renvoyé).
    Members : bouton « Trash (n) » (officiers, s'il y a des persos) → liste nom / retiré par / jours restants /
    **Restore** (`restore_char` : chardel relu sur le serveur, nom retiré, renvoyé ; entrée retirée de chartrash).
    Après 7 jours : plus dans la corbeille, le perso reste retiré (tombstone chardel gardé).
  - Doc « chardel » reçu = REMPLACE `charDel` (avant : fusion par max, un perso ne pouvait jamais revenir). Les
    exe plus anciens fusionnent toujours : un perso restauré y reste caché jusqu'à leur mise à jour.
  - Propriétaire : perso caché automatiquement par un retrait d'officier noté dans `marks.autoHid` ; s'il sort de
    chardel (restauré), remontré et repartagé au Sync suivant. Un perso caché par son joueur (Hide) : inchangé,
    retiré du serveur (delchar, pas dans la corbeille) mais gardé et visible chez lui.

- 2026-10-24 : v2.32.1 recompilée (corbeille incluse) directement dans `Cloud\public\GuildTool.exe` ; l'exe précédent
  copié dans `Cloud\public\versions\GuildTool_2.32.1_2026-10-22_1910.exe`. Zip refait, version.json = 2.32.1
  (2026-10-24). PAS ENCORE PUBLIÉE (release GitHub à faire).

- 2026-10-25 : v2.32.1 (suite, exe + SERVEUR : REDÉPLOYER la fonction Edge `api`). Erreur constatée : « HTTP 429 Rate
  limit encountered: 20 / 5s » avec 21 events (un appel de détail par event à chaque Sync).
  - Quotas Raid-Helper mesurés (en-tête `ratelimit-limits`, par clé donc pour toute la guilde) : liste `events` 10 / 5 s,
    50 / min ; liste avec `IncludeSignUps` (`fullevents`) 2 / 5 s, 10 / min ; détail `event1` 20 / 5 s, 100 / min,
    400 / 10 min, 2000 / h. Filtres de la liste en en-têtes : `StartTimeFilter`, `EndTimeFilter` (pas stricts), `IncludeSignUps`
    (inscriptions sans position ni emotes : pas utilisé). Chaque event de la liste a `lastUpdated`.
  - Sync incrémental : l'exe envoie `known` {id: lastUpdated} (`lu` gardé dans chaque event) ; `rhevents` (Edge) /
    `_rh_events_local` (clé locale) lisent la liste puis relisent seulement les events nouveaux ou changés, les plus récents
    d'abord, au plus 15 / 5 s et 30 par Sync (`rhEventsPaced` / `remote.rh_events_paced` : 429 = une attente courte et un
    nouvel essai, 404 ignoré) ; le reste au Sync suivant (« X to refresh at next Sync »).
  - Archives : event commencé il y a plus de 7 jours (`ARCHIVE_AGE`) déjà en cache = plus jamais relu (sauf events de
    référence Event Class / copie) ; disparu de la liste Raid-Helper = gardé (`_merge_events`), récent = retiré (supprimé).
  - `housekeep` travaille sur la liste (salon, description, date) ; events déplacés en archive relus une fois.
  - Ancien exe (sans `known`) : tous les events relus, au même rythme (90 max) : compatible.
  - Test réel (clé locale) : 1er Sync 13 relus / 21, 2e Sync 0 relu. Exe recompilé dans Cloud\public (précédent dans
    versions\GuildTool_2.32.1_2026-10-24_1931.exe), zip refait, version.json 2.32.1 (2026-10-25). Pas publiée.

- 2026-10-26 : v2.33.0 (exe + SERVEUR : exécuter la migration `20261026000000_social.sql` dans le SQL Editor, PUIS
  redéployer la fonction Edge `api`). Addon pas touché.
  - Premier réglage (après le login Discord) : choix du serveur Discord OBLIGATOIRE en tête de la fenêtre (TWO
    1480977917092692131 présélectionné s'il est dans la liste, ↻ relit la liste), avec le dossier du jeu et le compte WoW ;
    « Done » grisé tant qu'il manque quelque chose (compte WoW exigé seulement s'il y a des dossiers WTF). Autre serveur
    choisi : `cloud_guild` (rejoint + synchro) avant de fermer. Le menu du compte ne s'ouvre plus après pour le serveur.
    Textes d'aide : `_classic_beta_` -> `_forever_`.
  - Settings > Social (social.js) : rubrique dépliable « Preference Score » : tous les joueurs (membres du serveur via le
    bot si l'intent « Server Members » est actif, + utilisateurs de Guild Tool, inscrits Raid-Helper, propriétaires de
    persos), recherche par nom / pseudo Discord, tri Discord A-Z ou nombre de persos identifiés, 5 étoiles (survol =
    blanc translucide, note = jaune, re-clic sur la note = retirée). Légende en infobulle (1 Hate … 5 BFF).
  - Notes privées : table `social` (RLS sans aucune règle : seule la fonction Edge y accède), route `social` : `get` (ses
    notes), `set`, `players` (bot), `pairs` (officier : somme des poids des DEUX notes par paire, jamais qui a noté quoi).
    Poids : 1 -2, 2 -1, 3 ou pas de note 0, 4 +1, 5 +2. Paires gardées en mémoire seulement (`_social_pairs`, relues au
    Sync et après une note), exportées dans get_state pour les officiers seulement.
  - Raid Comps : score social de chaque compo (somme des paires de joueurs différents) à gauche de l'icône des assigns,
    officiers seulement, ignoré par l'image envoyée (html2canvas) ; jamais dans les récaps ni les messages. Bouton « @ »
    (copier les mentions) retiré des compos.
  - Autofill (exe seulement, `afSocial`) : après le plan, échanges de nouveaux venus de même rôle entre compos du même
    event qui augmentent le score social ; refusés si une compo perd tank / heal / étape de buffs, ou si l'écart d'une classe
    entre les deux compos grandit au-delà de 1. Test : 2 compos de 10, score total -1 -> +7.
  - Exe recompilé dans Cloud\public (précédent : versions\GuildTool_2.32.1_2026-10-26_2251.exe), zip refait,
    version.json 2.33.0 (2026-10-26). Pas publiée.
  - Suite (même version, recompilée ; précédent : versions\GuildTool_2.33.0_2026-10-26_2324.exe). La liste des membres
    ne se chargeait pas : fonction Edge pas encore redéployée (« Unknown route »).
    - Membres du serveur Discord gardés par l'exe (`_data["discordMembers"]` : players {id, name, username, roles},
      roles {id, name, color}, ownerId, error), relus au Sync au plus toutes les 30 min (`DISCORD_MEMBERS_TTL`) ou par ↻
      (Settings > Social, `discord_members_refresh`). Échec : liste précédente gardée, erreur affichée dans Social
      (la lecture des membres demande l'intent « Server Members » du bot, Developer Portal > Bot).
    - Members : colonne « Role » à droite des métiers (Officier, Titulaire, La Relève : le premier que le joueur a,
      couleur du rôle Discord ; couronne = propriétaire du serveur), critère de tri « Role » (propriétaire, Officier,
      Titulaire, La Relève, autres). Rôles du bot, sinon ceux gardés pour les utilisateurs de Guild Tool (`guildUsers.r/rd`).
    - Members : rubrique dépliable en bas « Discord members without character » (nom Discord + rôle, pas de détail).

- 2026-10-27 : v2.33.0 recompilée (précédent : versions\GuildTool_2.33.0_2026-10-27_1748.exe ; Edge à REDÉPLOYER).
  Notes Social perdues au relancement et score des compos à 0 : la table `social` n'existait pas (migration pas
  exécutée) et la route `social` ignorait l'erreur de la base (réponse « ok » sans rien écrire). Maintenant : erreur de la
  base renvoyée (« Preference Score storage: … run the SQL migration »). Clics rapides : seule la dernière réponse d'un
  joueur compte (`socSeq`), les réponses en retard n'effacent plus les notes affichées. Liste des membres : Discord
  répond 403 « Missing Access » (50001) : l'intent « Server Members » du bot n'est pas activé.

- 2026-10-28 : VERSION WEB (même appli, au choix de chaque joueur avec l'exe ; voir « Version web » plus bas). Exe
  2.33.0 recompilé (précédent : versions\GuildTool_2.33.0_2026-10-28_0023.exe), Edge inchangée.
  - Bug de l'exe 2.33.0 trouvé par les tests : `social.js` redéclarait `STAR_SVG` (déjà dans `loots.js`) -> loots.js
    entier refusé par le navigateur, onglet Loots cassé. Renommé `SOC_STAR_SVG`.
  - `cloud.py` : connexion en deux temps (`login_url` -> adresse + vérificateur PKCE, `finish_login(code, vérificateur)`) ;
    `login()` de l'exe les enchaîne comme avant (petit serveur 127.0.0.1:53134).
  - `user.js` : champ du dossier du jeu en lecture seule dans la version web (`window.GT_WEB`).
  - Testé dans Edge et Firefox (sans compte Discord) : démarrage ~5 s, copie importée, comptes, roster, Import.lua
    téléchargé, image recadrée (Pillow) et textures, dossier lié (OPFS : écriture, addon installé 1.0 -> 2.33.0, relu à la
    visite suivante), appel réel à Supabase. Connexion Discord à tester une fois le site publié.

- 2026-10-28 (suite) : Social. Exe recompilé (précédent : versions\GuildTool_2.33.0_2026-10-28_0054.exe), site refait,
  fonction Edge à REDÉPLOYER. Les notes étaient bien enregistrées (table `social` créée) ; le score des compos restait à 0
  au lancement parce que les sommes par paire n'étaient relues qu'au Sync.
  - Paires relues aussi par le direct (`live`, toutes les 30 s, officiers) : notes des autres prises en compte sans Sync.
  - Mes notes copiées localement (`_data["socialScores"]`, par serveur ; effacées à la déconnexion), exportées
    (`ST.socialScores`) : Settings > Social les montre tout de suite, relues sur le serveur à l'ouverture (au plus toutes
    les 15 s) sans vider la liste ; une note en cours d'envoi garde sa valeur.
  - Liste des membres Discord GARDÉE PAR LE SERVEUR : doc `discordmembers` écrit par la route `social` op `players`
    (relue chez Discord au plus toutes les 10 min, `force` = ↻ ; échec : liste gardée + erreur ; membres partis retirés ;
    doc réécrit seulement s'il change), reçue par toutes les applis avec les docs (`_sync_docs`, direct). Settings > Social
    = seulement cette liste (les autres joueurs connus seulement tant qu'elle n'existe pas).

- 2026-10-28 : v2.34.0, GUILDTOOL SYNC (voir la section plus bas). Exe recompilé (précédent :
  versions\GuildTool_2.33.0_2026-10-28_2324.exe), nouvel exe `Cloud\public\GuildToolSync.exe` (15 Mo), site refait,
  Edge inchangée, MIGRATION `20261028000000_personal.sql` à exécuter (stockage `personal`). Addon inchangé (zip 2.34.0).
  - app.py : verrou Windows `Local\GuildToolApp` tant que l'exe est ouvert (GuildTool Sync se met en pause) ;
    `self_update` nomme ses fichiers d'après l'exe qui tourne (`<nom>.new.exe`, `<nom>_update.bat`) et garde sa
    tentative sous `UPDATE_KEY` (`lastUpdate`, `lastSyncUpdate` pour GuildTool Sync).
  - cloud.py : `personal_upload` / `personal_download` (stockage « personal/<id Supabase>/... »).
  - Testé : envoi / relecture (gamesync, faux serveur : 7 fichiers + 14 dossiers, ~100 Ko compressés, puis seulement
    les changements, persos disparus retirés, appli qui relit la copie), exe compagnon (dossier trouvé seul, menu,
    une seule instance, pas d'entrée de démarrage en test), fenêtre du site (Edge). PAS encore testé avec le vrai
    stockage (migration à faire) ni la connexion Discord depuis GuildTool Sync.
- 2026-10-29 : v2.34.0 (pas encore publiée) recompilée (précédent : versions\GuildTool_2.34.0_2026-10-29_0007.exe),
  site refait. Version web, Sync : « x1 must be greater than or equal to x0 ». Pillow 10.2 (celui de Pyodide) refuse
  les petits rectangles arrondis aux coordonnées décimales (les dernières formes du fondu des images de raid,
  `_write_fade_masks`) ; Pillow 12 (exe) les accepte. Formes et rayon arrondis au pixel : testé sur 9000 formes au
  hasard (Pillow 10.2 et 12.3) et sur les fondus de la guilde.
- 2026-10-29 : GuildTool Sync avec FENÊTRE (même style que l'exe), GuildToolSync.exe recompilé (20 Mo : pywebview),
  site refait (gamesync). Exe principal inchangé. « Bucket not found » = migration `personal` pas encore exécutée.
  - Fenêtre (`sync.html` à la racine de Bridge pour voir `web/style.css`, + `syncui/sync.css|js`) : compte Discord,
    guilde (liste déroulante, TWO déjà choisi par `defaultGuild`), dossier du jeu (Parcourir… = dialogue Windows),
    Push Sync / Get Sync, Lancer avec Windows. Fermer = cacher (icône près de l'horloge : ouvrir / site / quitter).
  - SavedVariables surveillées (FindFirstChangeNotification sur chaque WTF/Account/*/SavedVariables) : 1,5 s après le
    dernier avis, Push puis Get (au plus 1 Get/min). gamesync compare le CONTENU (sha1) : un /reload qui réécrit à
    l'identique n'envoie rien ; manifest avec `h`, relu par la version web d'après le sha1.
  - Testé : envoi (réécriture identique = 0 fichier, changement = 1 fichier), avis de Windows immédiat, fenêtre
    (déconnecté, connecté simulé), exe compilé.
- 2026-11-01 : exe + GuildTool Sync recompilés (précédent : versions\GuildTool_2.34.0_2026-11-01_0120.exe), site refait.
  Version web : events archivés affichés DEUX fois. Raid-Helper archive un event en le RECRÉANT sous un autre id dans
  le salon d'archive ; les docs `rhev_<id>` (event changé par Guild Tool) gardent l'ancien id et ne sont jamais
  effacés. Une appli jamais synchronisée (lastSync 0 : version web, nouveau PC) les appliquait TOUS au 1er Sync
  -> ancien event rajouté, puis gardé comme archive (> 7 jours, absent de la liste). Correctifs : docs `rhev_` ignorés
  tant que l'appli n'a jamais synchronisé ; `_merge_events` ne garde une archive hors liste que si aucun event listé
  n'a la même date et le même titre (nettoie les doublons déjà présents au prochain Sync).
- 2026-11-01 : LOGS (Warcraft Logs). Exe + GuildTool Sync recompilés (précédent :
  versions\GuildTool_2.34.0_2026-11-01_0205.exe), site refait, fonction Edge à REDÉPLOYER + secrets WCL à créer.
  - La page de la guilde sur Warcraft Logs est derrière Cloudflare (défi « Just a moment… » pour tout ce qui n'est pas
    un navigateur) : liste lue avec l'API v2 (GraphQL) par la fonction serveur, route `wcl` : jeton client
    (`WCL_CLIENT_ID` / `WCL_CLIENT_SECRET`, secrets Supabase ; client créé sur warcraftlogs.com/api/clients),
    `reportData.reports(guildID)` sur `https://<site>/api/v2/client` (site et id lus dans l'adresse réglée). Doc
    `wcllogs` {source, site, reports [{code, title, start, end, vis, owner, zone}], checked, error} : relu au plus
    toutes les 10 min (force / ↻ : 1 min), seulement la 1re page sauf au 1er passage / adresse changée (20 pages max).
  - Réglage admin `wclUrl` (Settings > Admin, avec les réglages Raid-Helper ; défaut
    https://sod.warcraftlogs.com/guild/reports-list/733861) ; changé -> liste relue tout de suite.
  - app.py : `wcl_refresh` (aussi à chaque Sync), `wcl_pick` (officier : report d'un event, doc `wcl_<event>`,
    code vide = automatique), `ST.wcl` {reports, site, error, checked, source, picks}.
  - Interface (`web/logs.js`, exe et web) : onglet Logs (description + zone, date « Ddd. JJ/MM/AA - hh:mm » alignée
    sur le « - », durée, visibilité ; clic = report). Calendrier : events passés -> icône du report le plus proche
    (début du report = startTime de l'API, à 12 h au plus) ; officier : icône grise sans report, clic droit = reports
    à moins de 7 jours (+ « Automatique »), choix partagé avec la guilde.
- 2026-11-01 : RÔLES DISCORD AUTOMATIQUES. Exe + GuildTool Sync recompilés, site refait, fonction Edge à REDÉPLOYER.
  - Fonction serveur : clés `class:<CLASSE>`, `role:Tank|Healer|Melee|Ranged` (chasseur Survie = Melee ; « DPS Range » = Ranged), `prof:<métier>`
    (12 métiers, noms EN/FR des persos et des rôles reconnus : `DC_KEYS`, `dcNorm` sans accents/emojis/ponctuation/« s »
    final). Persos = table chars (persos partagés) ; rôle de raid = arbre le plus rempli de la spé de talents active
    (`TALENT_SPECS` / `SPEC_ROLE` = app.py / data.js) ; classe et rôle à partir du niveau min (défaut 60, niveau
    inconnu compté), métiers à tout niveau. Seuls les membres Discord avec au moins un perso partagé sont touchés, et
    seulement les rôles de la liste (ajout des voulus, retrait des gérés plus voulus). Rôle d'une clé : choix de l'admin
    (`settings.dcRoles.map`, « - » = aucun), sinon le rôle du serveur qui porte un de ses noms. Rôle au-dessus du rôle
    du bot / géré par une intégration : ignoré (signalé). Bot : permission « Gérer les rôles » nécessaire.
  - Automatique (`settings.dcRoles.on`) : appliqué à chaque relecture des membres (social « players », au plus toutes
    les 10 min, à chaque Sync d'un membre), 40 changements par passage ; résultat `roleSync` {t, done, left, error} dans
    le doc `discordmembers`. Route `dcroles` : « plan » (officier), « apply » (admin, 150 max, ~90 s), « create »
    (admin : crée les rôles manquants, nom traduit, couleur de classe).
  - app.py : `_dc_roles_cfg`, `set_dc_roles` (admin, doc settings), `dc_roles(op, names)` ; `ST.dcRoles`.
  - Interface : `web/dcroles.js`, Settings > Admin > « Discord roles » (marche/arrêt, niveau min, rôle par clé avec
    « Auto : <rôle trouvé> », créer les rôles manquants, appliquer maintenant + liste des changements).
- 2026-11-01 : CORRECTIFS + LOGS / PHASES / INFOBULLES. Exe + GuildTool Sync recompilés, fonction Edge à REDÉPLOYER.
  - Exe « 404 index.html » : avec `private_mode=False` pywebview prend toujours le port 42001 ; GuildTool Sync l'avait
    aussi, et sous Windows le 2e serveur s'y lie quand même sans rien recevoir (l'exe recevait les pages de Sync).
    Sync passe sur 42011 ; l'exe garde 42001 (préférences du stockage liées à l'adresse) mais prend un port libre si
    42001 est déjà écouté (`free_port`, aussi utilisé par sync.py).
  - Sélecteurs de phase (Loots, assiduité Members, Logs : `phaseBtns`) : « P1 », « P2 »… « ALL », plus de « PHASE »
    devant ; 5 cases au plus, la 2e de chaque côté estompée (`.aphb.far`, opacité .75).
  - Logs : colonne Raid (zone du report) en premier ; sélecteur de phase (dates de début des phases = assiduité,
    `attPhaseRange`) ; tri par colonne (clic sur le titre = critère en tête, priorité déplaçable `UI.logsOrder`).
  - Rôles Discord : clé « DPS » retirée ; « DPS Range » / « Range » = Ranged ; chasseur Survie = Melee (BM / MM =
    Ranged), Loots garde tous les chasseurs en Melee.
  - Infobulles (`.tip`) : lueur néon de la couleur de surbrillance derrière le cadre (box-shadow en couches).
- 2026-12-30 : 2.37.30 :
  - /tlc, file d'envoi (partie 1 du correctif des popups de jet reçues avec des heures de retard en raid 20) : 3
    étages `SQ.ur` / `SQ.hi` / `SQ.lo`. Urgent (`URGENT`) : RQ, RR, RY, RM, A, UA, O, LD, X, CL, T, G, WN, R ; jamais
    derrière les accusés RK, PUSH, L, PA, V… (hi) ni l'état ST (lo). Format des messages inchangé (anciennes versions
    compatibles). Cause probable du retard : accusés RK sans dédoublonnage + renvois des réactions toutes les 6 s
    (8 fois) tant que l'accusé n'arrive pas → file du Loot Dealer qui s'emballe. Partie 2 (à faire, sur demande) :
    accusés dédoublonnés / groupés, renvois espacés, file nettoyée, ST allégé, tailles des files dans /tlc status.
- 2026-12-26 : 2.37.29 :
  - Grouping (jeu) : invitations automatiques (« inv » en guilde, connexion) et passage en raid du builder arrêtés
    (`autoOn`, `grouping[ev].autoOff`) 1 h après le lancement, 10 min après l'heure de l'event, ou raid complet
    (taille du raid). Et seulement dans le raid du grouping : le builder (seul tant que personne ne l'a rejoint), ou
    un officier chef / assistant d'un raid où est le builder. Avant : 6 h, tout groupe dont l'officier était chef
    (spam d'invitations après le raid). Inv Raid / Sort / Stop (manuels) inchangés.
- 2026-12-23 : 2.37.28 :
  - Compos : pastille transparente (`.mdot.none`) pour les persos ni Main ni Main² (noms alignés) ; pastilles retirées
    de l'image postée sur Discord (`mdot` dans `POST_HIDE`).
- 2026-12-23 : 2.37.27 :
  - Compos : tous les persos 60 d'un joueur inscrit (même tag Discord, ou perso partagé par son compte) sont dans les
    colonnes de rôle avec lui (`alt`, events de tous ses persos inscrits) ; compo sélectionnée = seulement les inscrits
    à son event dans la liste de sa rangée (les autres en réserve).
  - Pastille dorée (Main) / argentée (Main²) entre l'icône de spé et le nom, dans les listes et les compos (`mainDot`).
  - Noms courts : prénom de moins de 4 lettres = 5 premières lettres du nom de famille (+ « . »), pas grisé.
- 2026-12-20 : 2.37.26 :
  - /tlc : deux joueurs au même prénom (« Badboi ») ne sont plus confondus (Loot Dealer, attribution, couleur de
    classe, échange, spé). `X.unitName(unit)` = nom complet d'un membre du groupe : GUID joint à chaque message
    (`g`, `lc.guidName`), sinon seul membre connecté de la guilde avec ce prénom et cette classe (cache 30 s), sinon
    le prénom. `X.same(a, b)` : noms complets comparés en entier, prénom seulement si l'un des deux est un prénom
    seul. Menu du Loot Dealer et valeur affichée en « Prénom I. ». Jets de dés : toujours par prénom (message système).
- 2026-12-20 : 2.37.25 :
  - /tlc : réactions d'un ancien passage revenues sur un objet remis à la main (même objet du sac = même clé, son
    GUID) : `LootAddPicked` repart de zéro comme un loot détecté ; la croix (`LootDrop`) et « X » effacent aussi
    réactions / suggestions / jets ; à la connexion, ceux des objets qui ne sont plus dans la liste sont oubliés.
  - /tlc : le bouton Detail déplie / replie aussi les objets attribués (`lc.reopen`).
- 2026-12-19 : 2.37.24 :
  - Loots > tables : un objet lâché par un boss du raid n'est plus montré en double dans « Trash » (loots enregistrés
    sans boss) ; filtre d'affichage seulement (`bossLootData`), rien de supprimé dans les données.
- 2026-12-19 : 2.37.23 :
  - Objets inconnus (« Item 123 » sans icône ni infobulle, ex. les tables de loot ajoutées en 2.37.22) : l'onglet
    Loots ne demandait à Wowhead que les 40 mêmes premiers objets (`ids.slice(0, 40)`) ; il passe maintenant tous
    les objets (ceux des boss dépliés d'abord) et `ensureWowhead` enchaîne les lots de 40. Idem recettes (Members).
    `_wowhead_cache` fait ses requêtes en parallèle (8 à la fois). Échec de la requête : plus de blocage.
- 2026-12-19 : 2.37.22 :
  - Loots : le sélecteur de lockout revient à « All lockouts » à chaque retour sur l'onglet Loots et à chaque
    ouverture de l'appli (un lockout resté choisi cachait tout l'historique).
  - Tables de loot des raids actuels ajoutées une fois (`Bridge/boss_seed.py`, généré depuis FojjiCore
    `FojjiCore_DungeonJournal/Data/Raids.lua`, Onyxia d'après AtlasLoot ; sans les « Corrupted … Shard » ni les
    recettes des trashs) : `_seed_boss_loot` (lecture des SV) les ajoute comme des ajouts d'officier datés `SEED_T`
    (clés déjà modifiées pas touchées, `bossSeedV` = 1) ; raids / boss retrouvés par nom dans les phases (Chillhowl =
    Deepscar Matriarch, faute « Nythus the Dreadmbound » rattrapée par proximité), Umbrinoth (boss secret) en plus.
    Pour une nouvelle version des tables : regénérer boss_seed.py et monter SEED_V / SEED_T.
- 2026-12-19 : 2.37.21, /tlc :
  - Gagnant(s) d'un objet dans ses listes de réactions (objet attribué rouvert par son triangle) : fond doré et coupe
    (`media/loot_cup.tga`, dorée contour noir, aussi dans GuildTool_LC/media) devant le nom.
  - Maj + clic sur l'objet (icône ou barre) : lien dans le chat (`X.linkItem`, ChatEdit_InsertLink).
  - Detail : replié par défaut à la 1re ouverture de la session, puis état de la dernière utilisation (`lc.detailOpen`,
    choix par objet `lc.collapsed[key]` = true/false, `X.collapsed` / `X.toggleCollapsed`).
  - Clic droit sur l'objet : fenêtre au look des listes de réactions (`X.listWin`, `lc.imWin`) ; Disenchant › ouvre
    la liste des enchanteurs à droite, au niveau de la ligne (`lc.deWin`) ; fermées au clic ailleurs / en combat.
  - Objets attribués gardés dans la liste (échangés compris) : plus de retrait automatique. `liveItems` / PUSH / ST
    envoient les attribués échangés (`traded`), la liste L du Loot Dealer fait foi (attribués absents retirés chez
    les autres) ; nettoyage à la connexion : attribués gardés (copies d'un autre : 7 jours au plus).
  - Bouton « Save & Clean » (Loot Dealer, à droite du Loot Dealer) : attributions assurées dans lootHistory, objets
    attribués retirés (échangés supprimés, pas encore échangés cachés `hidden` mais gardés pour l'échange), message
    `CL` {keys} au raid ; non attribués gardés.
- 2026-12-17 : 2.37.20, liaison inscription → joueur (`_tag_for`) : utilise aussi la liste des membres Discord
  (`discordMembers.players`, id → pseudo) avant le cache `usernames`, et compare les noms sans accents (`_fold`,
  « Nithaël » ~ « Nithael ») ; `_char_for` aussi. Avant : un perso relié à la main dans Members n'était pas raccordé
  aux inscriptions d'un joueur au nom accentué (doublon « Unlinked » dans l'outil de comp).
- 2026-12-17 : 2.37.19, outil de comp : un perso inscrit à un event de la semaine n'apparaissait que dans les rangées
  de ses events (ex. inscrit dimanche → absent de la rangée de mercredi, ni rôle ni réserve). `buildUnits` donne
  `U.restOf` (version « Rest » de chaque inscrit) ; `renderList` met dans la réserve de chaque rangée les inscrits
  d'autres events de la semaine.
- 2026-12-16 : RELEASE 2.37.18, croix de fermeture 25 % plus grandes (ns.IconButton « × » 15 au lieu de 12, fenêtre
  principale 17,5, carte 17,5, Settings 19). Popup Warning de /tlc : fond de la fenêtre /tlc (C.bg + media/bg_tlc de
  GuildTool_LC, découpée aux proportions du popup, image / opacité des Settings de /tlc) au lieu du fond flouté de
  Guild Tool (absent sans lui).
- 2026-12-16 : RELEASE 2.37.17, /tlc : chuchotements jetés depuis 2.37.6 (`X.whisperOk` comparait le nom complet de
  l'expéditeur « Badboi Axxx-Royaume » à UnitName, qui ne rend que le prénom) -> plus d'accusé des réactions (sablier
  resté), du PUSH (« did not receive it »), de réponse aux versions, ni d'état envoyé aux arrivants (UP -> ST). Comparé
  au prénom maintenant. En-tête des colonnes plus haut (HEAD_H 30 : « Detail » plus collé à la barre). Libellé Scan vidé
  puis remis (restait invisible). Test wowsim (27 OK).
- 2026-12-15 : RELEASE 2.37.16, salons Main Raid 10 / 20 / 40 : Settings > Admin, « Main raid 10 channel »
  (rhMain10Channel), « Main raid 20 channel » (rhMainChannel, l'ancien), « Main raid 40 channel » (rhMain40Channel) ;
  10 / 40 vides = pas utilisés ; une seule archive Main. Création / modification d'un event Main : boutons « Raid size »
  10 / 20 / 40 (salons réglés) au-dessus du champ Channel. Appli : `mainChans()`, isMainEvent sur les trois. Exe :
  RH_FIELDS, `_chan_label`, Import `mainChannels`. Addon : `ns:IsMainChan(ch, live)` (calendrier, rangées des compos,
  rappels de grouping). Fonction Edge : `mainLive` (étiquette [Main], archivage au changement de lockout) -> à
  redéployer. Test wowsim remind (5 OK).
- 2026-12-15 : RELEASE 2.37.15, /tlc : une ligne (et ses réactions) par exemplaire (groupKey = clé de l'objet ;
  `X.itemSig` compte les exemplaires du même objet : « (x2) » sur chaque ligne, lignes voisines). J'ai passé : réactions
  repliées, dépliées seulement par le triangle (`lc.passOpen`, clic sur la barre sans effet). Objet attribué pas encore
  échangé (barre dorée, mon objet) : bouton Cancel -> « Confirm » grisé 1 s (retour à Cancel après 6 s) ->
  `ns:LootUnattrib` : objet libre, annonce au raid, message UA, `it.unT` (listes L / PUSH / ST : attribution effacée chez
  les autres si unT plus récent ; A plus ancien qu'unT ignoré), `X.dropHistory` (retirée de lootHistory, lootEdits
  g:clé deleted). Réattribution : lootEdits deleted = false (exe : `deleted` retiré). Addon : ns:OpenMenu défile au-delà
  de 16 lignes (molette, barre fine ; m.buttons = lignes visibles) ; Loot History / outils : liste des persos complète
  (plus de limite à 25). Test wowsim (26 OK).
- 2026-12-14 : RELEASE 2.37.14, /tlc : barre des boutons resserrée (le menu Loot Dealer chevauchait SoftRes depuis
  l'ajout de Warning) : Scan 60, PUSH 60, Warning 70, Add item 92, Loot Dealer 150, écarts 6 ; à droite SoftRes 90,
  CSV 90, Reactions open 140, couleurs 70. Gauche ≈ 484 px, droite ≈ 418 px sur 1000.
- 2026-12-14 : RELEASE 2.37.13, /tlc : accusé du PUSH (PA) aussi envoyé à la réception de l'état (ST) du Loot Dealer
  (une fois / 20 s) : un PUSH dont un morceau s'est perdu (objets arrivés par l'état) ne compte plus comme « pas reçu » ;
  infobulle de PUSH : « (pas de réponse de TLC) » pour les joueurs jamais entendus (addon absent / pas chargé).
  Bouton « Warning » à droite de PUSH (Loot Dealer, hors combat, 1 / 5 s) : message WN, popup (ancien LootPushPopup,
  titre / texte / bouton paramétrables, clic sur le cadre = ouvrir, croix, Échap) chez ceux qui n'ont pas /tlc ouvert.
  Bouton « Version : X » à gauche de Settings : liste des joueurs du groupe et version de l'addon (VQ au groupe, réponses
  V chuchotées ; versions notées aussi depuis PA / WN ; plus ancienne en orange, sans réponse en gris), molette au-delà
  de 16. Test wowsim (25 OK).
- 2026-12-14 : RELEASE 2.37.12, /tlc : listes « X no react » et réactions sans capteur de clics (la fenêtre reste
  utilisable) ; refermées au prochain clic ailleurs (`X.closeOnClickAway`, GLOBAL_MOUSE_DOWN, le clic fait son effet) ;
  liste des joueurs fermée = liste des réactions fermée. Menu clic droit d'un nom : « Change » en dernière ligne, icône
  menu_swap.tga ; « Compare looting » : icône menu_scale.tga (balance) ; deux images ajoutées à MEDIA / LC_MEDIA de
  package_addon. Test wowsim (24 OK).
- 2026-12-14 : RELEASE 2.37.11, /tlc : « Pass » a sa colonne (dernière de KINDS, tout à droite, bande rouge) ; boutons
  de réaction = colonnes (BTN_KINDS = KINDS). Test wowsim (24 OK).
- 2026-12-14 : RELEASE 2.37.10, /tlc : bouton de réaction « Pass » (rouge, sans colonne ; compte comme une réaction).
  Bouton « X no react » à gauche de Bis (Loot Dealer / officiers, objet pas attribué) : liste des joueurs du groupe sans
  réaction (8 lignes, molette, tenue à jour) ; clic sur un joueur = liste des réactions à droite, alignée sur sa ligne
  (`X.noReactList`, `X.reactList`, `X.noReactPlayers`) ; la liste reste ouverte pour enchaîner. Colonnes de noms sous un
  objet : 8 lignes au plus, molette sur la colonne (`lc.colOff`, barre fine ; en butée la liste entière défile).
  Clic droit sur un nom : ligne « Change » (même liste des réactions, à droite du nom). Test wowsim (24 OK).
- 2026-12-13 : RELEASE 2.37.9 : erreur Lua « attempt to index local 'msg' (a secret string value) » (LC Loot.lua,
  onSystem : jet lu dans CHAT_MSG_SYSTEM). Le jeu rend « secrets » certains textes du chat (instance / combat) :
  `X.readable` (canaccessvalue) avant toute lecture dans /tlc (onSystem, filtre « No player named », CHAT_MSG_ADDON) ;
  même garde dans Comm.lua (CHAT_MSG_ADDON) et Grouping.lua (CHAT_MSG_GUILD / SYSTEM). Test wowsim (23 OK).
- 2026-12-11 : RELEASE 2.37.8 (publiée le 2026-12-13), Loots > Tables : plusieurs objets d'un coup (« id, id, id », séparateurs libres, liens
  acceptés). Addon : `ns.BossParseIds` (liens puis n° seuls, sans doublon), case d'ajout sans limite de longueur, page
  redessinée une fois. Appli (loots.js) : n° / liens Wowhead ajoutés l'un après l'autre (`boss_loot_edit` inchangé) ;
  ceux refusés restent dans la case. Test wowsim test_tables (8 OK).
- 2026-12-11 : RELEASE 2.37.7, addon Loots > Tables : objet ajouté par son ID resté « ? » (icône point
  d'interrogation). Cause : objet pas en cache du jeu, `itemLook` (UI_Loots.lua) ne le demandait pas au serveur et la
  page n'était jamais redessinée. Corrigé : `askItem` (C_Item.RequestLoadItemDataByID, une fois par objet) + cadre
  `itemWait` (GET_ITEM_INFO_RECEIVED / ITEM_DATA_LOAD_RESULT, 0,3 s) qui redessine la page Loots si elle est visible ;
  sans infos : « Item #ID » au lieu de « ? ». Test wowsim test_tables (6 OK).
- 2026-12-11 : RELEASE 2.37.6 :
  - /tlc : spam « No player named 'X' is currently playing. » chez les officiers / Loot Dealer. Cause : chaque « UP »
    (envoyé à CHAQUE écran de chargement) faisait chuchoter tout l'état (ST, des centaines de morceaux, file lente) par
    chaque officier ; le joueur déconnecté (passé sur son reroll), chaque morceau restant donnait ce message. Corrigé :
    `pump` abandonne les morceaux d'un destinataire plus dans le groupe / déconnecté (`X.whisperOk`, nom complet sans
    royaume `X.bareName`, `X.dropTarget`) ; filtre CHAT_MSG_SYSTEM (ERR_CHAT_PLAYER_NOT_FOUND_S) : message caché et
    envois abandonnés si /tlc a chuchoté ce joueur dans la minute ; UP seulement à la connexion / au /reload ; seul le
    Loot Dealer répond à UP, une fois par 2 min et par joueur (`lc.stTo`). Test wowsim ajouté (22 OK).
  - Appli, post Discord d'une compo : l'image n'a plus aucune icône d'avertissement (`POST_HIDE` : warnsig, warndup,
    lockbtn, pres = absent / incertain / en retard, en plus des boutons).
- 2026-12-11 : RELEASE 2.37.5, appli (web/app.js, onglet compos) :
  - Bouton « Duplicate this comp » (icône copie `DUP_SVG`, `data-dupcomp`, éditeurs seulement) : `duplicateComp`
    copie joueurs, spés, cases réservées ; copie cachée, insérée juste après l'originale (communautaire : ST.ccomps).
  - Doublons permis : les persos placés restent dans la liste des inscrits de la rangée (grisés, « in MR #1 ») ; dans
    une compo, triangle orange `.warndup` (« Already picked in X » au survol) si le perso est aussi dans une autre compo
    visible du même raid et du même event (`dupOf`). `lockoutOf` ignore désormais les compos du même event (cadenas
    réservé aux autres events de la semaine). Glisser depuis la liste un perso déjà dans cette compo = déplacement.
  - Image du post Discord : sans les triangles (`warnsig`, `warndup` dans ignoreElements de html2canvas).
- 2026-12-11 : RELEASE 2.37.4, /tlc (Loot.lua) :
  - Loot Dealer : choisi SEULEMENT par le chef du raid / groupe ou le maître du butin du jeu (`X.canSetDealer`, aussi
    vérifié à la réception de « LD »). Accusé de réception : chaque joueur répond « LDK » {t} en chuchotement ;
    `X.sendLD` renvoie LD au groupe toutes les 5 s (8 fois au plus) tant qu'un joueur ayant l'addon (`lc.heard`) n'a
    pas confirmé (`X.ldMissing`) ; sablier à droite du menu Loot Dealer, joueurs manquants dans l'infobulle. Le
    Loot Dealer d'un PUSH / ST n'est repris que de quelqu'un qui peut le choisir ou du Loot Dealer lui-même
    (`X.dealerFrom`).
  - Scan, PUSH, Add item, SoftRes (interrupteur + CSV), Reactions open : Loot Dealer seulement ; visibles pour tous
    mais grisés (`f.dealerOnly`, `b.locked` = "dealer" / "combat", raison au survol). « O » accepté du Loot Dealer
    seulement (plus des officiers).
  - Combat (`X.inCombat` / `X.combatBlock`) : plus aucune action (réaction, note, « + », PUSH, scan, ajout, jets,
    attribution, retrait, suggestion, choix du Loot Dealer, bouton Roll du popup) ; wishlist auto et renvois des
    réactions en pause (repris à PLAYER_REGEN_ENABLED) ; « Combat » en rouge au milieu de la barre du titre.
  - Triangle du haut de la liste remplacé par un bouton « Detail » (flèche gardée devant).
  - Tests wowsim (test_lc) : 21 OK (chef / LD / LDK / renvoi, combat, boutons grisés, Detail).
- 2026-12-11 : RELEASE 2.37.3, /tlc (Loot.lua) :
  - Objets : UNIQUEMENT ceux du Loot Dealer (`X.dealerName()` = Loot Dealer choisi, même hors groupe, sinon maître du
    butin du jeu ; `X.isPublic(owner)` = c'est lui). Scan des sacs et « Add item » : Loot Dealer seulement (boutons
    cachés aux autres) ; « L » / PUSH / ST : objets des autres joueurs ignorés ; liste et regroupement (`groupOf`) :
    ses objets seulement ; à la connexion, objets d'autres joueurs effacés (bug : loots distribués listés chez leurs
    receveurs). Retirés : demande « SCAN » au raid, liste « détenus par le raid » (LootHeldList / LootAskGive).
    UP : réponse du Loot Dealer (sans lui dans le groupe : officiers).
  - « + » sous la colonne survolée (Loot Dealer / officiers, objet pas attribué ; une ligne de plus) : `LootPlayerPicker`
    (saisie, joueurs du groupe en couleur de classe, tri début du nom > début du 2e nom > reste, 8 lignes, molette /
    flèches / Entrée / Échap) -> `LootAddReactionFor` (réaction posée, « WR » au raid). Survol : OnUpdate de la
    fenêtre (20/s, zones `r.area` testées par IsMouseOver).
  - Accusé de réception : `X.sendR` (toutes les réactions) ; le Loot Dealer (sinon les officiers, `X.iAck`) répond
    « RK » en chuchotement ; sans accusé : sablier (media/hourglass.tga, « Pending » au survol) et renvoi toutes les
    6 s (8 fois).
  - Jets (raid 20 : résultats manquants) : une seule demande retenue (`lc.rollKey`) -> une nouvelle demande effaçait les
    jets attendus de la précédente. Maintenant `lc.rollWait[key]` (plusieurs demandes), le joueur annonce l'objet de son
    jet (« RY », popup) ; jet système avec un seul objet attendu : rangé tout de suite, sinon objet annoncé, sinon au
    bout de 4 s le dernier demandé (`X.gotRoll` / `X.recordRoll`) ; nom du chat système sans royaume (`short`).
  - Icônes de spé absentes chez les joueurs : /tlc seul renvoyait nil, et Guild Tool ne montrait que les images listées
    par l'Import de l'appli. Liste `ns.SPEC_FILES` (Data.lua) + images media/specs copiées dans GuildTool_LC
    (package_addon) ; SpecIcon de LCCore et de Core.lua s'en servent.
  - Tests : test_lc (Loot Dealer seul, partage, accusés, « + », jets) ; wow.lua : RANDOM_ROLL_RESULT.
- 2026-12-10 (13) : RELEASE 2.37.2. /tlc PUSH discret : plus de popup chez les joueurs (`LootPushPopup` n'est plus
  appelé ; accusé « PA » gardé pour l'infobulle du bouton). Seuls les objets des sacs du Loot Dealer comptent : le PUSH
  (et son ST) ne porte que ses objets (`X.liveItems(owner)`, `src` = Loot Dealer du groupe, sinon l'expéditeur) ; à la
  réception, seuls les objets de `src` sont pris, et ses objets absents de la liste (non attribués) sont retirés.
- 2026-12-10 (12) : /tlc, bouton PUSH qui n'arrivait pas aux joueurs. Cause : le PUSH envoyait TOUT l'état (objets,
  réactions avec l'équipement de chacun, jets…) : des centaines de morceaux à 0,25 s d'écart, alors que le jeu limite
  les messages d'addon par préfixe (~10 d'un coup, puis 1/s) ; chaque morceau était abandonné après 6 essais -> message
  incomplet, jamais reçu. Correctif (Loot.lua) :
  - file d'envoi (`SQ`, `pump`) : seau de jetons calqué sur la limite (9, +1 / 1,05 s), petits messages d'abord (file
    haute), état complet ST en file basse, morceau refusé remis en tête et réessayé (40 fois ; pas « pas en groupe »),
    morceaux de 230 caractères ;
  - PUSH compact : porte lui-même la liste des objets en cours (`X.liveItems` : pas échangés, attribués ou encore
    échangeables) + ouverture / Loot Dealer ; reçu = objets ajoutés (`X.mergeItems`) puis popup ; bouton « Sending… »
    jusqu'au dernier morceau ; réactions / suggestions / jets suivent en tâche de fond (ST) ;
  - ST (PUSH et réponse à « UP ») limité aux objets en cours et à leurs réactions (les vieux objets restaient 12 h) ;
  - équipement des réactions : « : » de fin retirés.
  Test (test_lc, limite du jeu simulée, 20 objets × 25 réactions) : PUSH en ~11 s, état complet en ~5 min, rien perdu.
  Addon seulement (exe inchangé), pas de redéploiement Edge.
- 2026-12-10 (11) : RELEASE 2.37.1 (sécurité + release signée, rappel raid si compo, icône mini-carte 25 px,
  liste des pseudos Discord défilante). Première release dont version.json contient les signatures Ed25519.
- 2026-12-10 (10) : APPLI, onglet Members, sélecteur de pseudo Discord (`openTagEdit`) : liste limitée à 8 noms
  -> tous les membres du serveur (500 max), liste qui défile (`.tagsugg` max-height 300 px, overflow auto), le choix
  au clavier reste visible (scrollIntoView). Exe recompilé + signé (pas de redéploiement Edge pour ce point).
- 2026-12-10 (9) : SÉCURITÉ (rapport du 10/12/2026, points 1 à 5 et suivants). Déploiement : Cloud/SETUP.md
  « Mise à jour de sécurité » (fonction, puis exe, puis SQL).
  - Serveur (index.ts) : `discordIdOf` = identité Discord (identities), jamais user_metadata ; `member()` revérifie
    chez Discord (bot) toutes les 6 h (`recheck` : parti = supprimé avec ses grants ; rôles / admin / officier
    recalculés ; bot indisponible : officier non revérifié depuis 7 j expiré) ; route `gsettings` (doc settings,
    chaque clé vérifiée : officier = lootHide*, wishArchHide, help, officerRanks ; le reste admin) ; rôles Discord
    automatiques : rôle avec une permission sensible refusé (« dangerous »), rôles créés sans permission ; `grant` et
    `rhkey` : officiers permanents seulement (`permOfficer` : admin ou rôle officier) ; Social « pairs » : jamais les
    paires de l'officier qui demande ; `relay` : valeurs contrôlées (`cleanValue`).
  - SQL 20261210000000_security.sql : `doc_writable` (settings, discordmembers, wcllogs, hk_lock, rhev_, online_, abs_,
    ccomp_, rc_, note_ : plus d'écriture directe), taille des docs 500 Ko ; chars : discord_id = `my_discord_id`,
    is_member aussi en modification, 200 Ko ; fichiers 8 Mo (guild) / 20 Mo (personal).
  - Exe : réglages de la guilde par `_push_settings` (route) ; `RELEASE_PUBKEY` + ed25519.py (RFC 8032, Python pur) :
    exe (`self_update`) et zip de l'addon (`_install_addon`, version.json de la release) installés seulement si signés
    (`_signed`) ; plus de repli Supabase pour les mises à jour ; `sign_release.py` (clé privée
    %USERPROFILE%\.guildtool\release_signing.key) ; clé Raid-Helper / token du bot chiffrés DPAPI dans config.json
    (`apiKeyDpapi`), jamais envoyés à l'interface (`apiKeySet`) ; données de persos nettoyées (`_clean_char` : pas de
    < > " `, objets = nombres) ; nom de texture `tex` = nom simple.
  - Interface : CSP stricte (index.html, script-src 'self') ; `itemNum` / icônes contrôlées (fiche d'un perso, sets) ;
    Assigns `aSafe` (id, couleurs, tailles) ; synchro directe 3 s (au lieu de 1 s) sur Compos / Assigns ; dégradé
    4 pas / s (au lieu de 16), arrêté fenêtre cachée.
- 2026-12-10 (8) : rappel « Raid in X » des officiers (Grouping.lua) : seulement pour un event Main qui a au moins
  une compo (`compsOf`) ; bouton « Don't remind again » (FR « Ne plus rappeler ») -> `db.groupingMute[event] = t`
  (gardé après /reload, oublié après 2 jours). Test test_remind.lua.
- 2026-12-10 (7) : ADDON, bouton de la mini-carte réduit de 25 % (33 -> 25 px).
- 2026-12-10 (6) : MISE À JOUR À LA DEMANDE (pas de lag) : fenêtre de l'addon redessinée et roster relu seulement à
  l'ouverture (`Toggle` : roster 60 s au plus souvent) puis toutes les 60 s fenêtre ouverte (`TimedRefresh`, hors
  combat) ; `RefreshSoon` = simple marque `dataDirty` (redessin au prochain tick) ; GUILD_ROSTER_UPDATE ignoré sauf
  réponse à `RequestRoster` (`rosterWanted`). /tlc : sacs relevés au bouton Scan seulement (plus de BAG_UPDATE_DELAYED,
  ni à l'entrée en jeu, ni à l'arrivée d'un joueur, ni à l'ouverture) ; Loot Dealer : Scan envoie « SCAN » au raid,
  chaque joueur relève ses sacs (10 s au plus souvent) ; restent les relevés après une action (attribution, échange,
  vente). GuildTool_Data : roster relu au plus une fois par minute. PUBLIÉE : v2.37.0 (release GitHub).
- 2026-12-10 (5) : fenêtres de mise à jour élargies (pas de lag) : `RefreshSoon` 1,5 s par défaut, 5 s pour les
  messages de données reçus, JAMAIS en combat (reporté à PLAYER_REGEN_ENABLED) ; relevé du roster 15 s (30 s en
  combat ; /tlc seul 15 s) ; Members relit le roster toutes les 60 s (hors combat) ; /tlc LootScan 2 s après le
  dernier changement de sac (jamais en combat).
- 2026-12-10 (4) : MÉMOIRE TROUVÉE (mesure /gtperf en jeu) : `RefreshMembers` appelé 298 fois en 138 s (Members
  ouvert), 185 Mo de déchets ; /gt mem : 48,9 Mo -> 9,6 Mo après ramassage (pas de fuite). Cause : Comm.lua redessinait
  Members à CHAQUE message de données reçu (équipement / talents par morceaux, toute la guilde) et après chaque
  relevé de mes infos -> `RefreshSoon(2)` (un redessin toutes les 2 s au plus). Members : noms Discord et spés des
  inscriptions mis en cache (`membersCacheKey` = `dataVer` (Invalidate) + table des events) au lieu de ResolveTag sur
  toutes les inscriptions à chaque redessin.
- 2026-12-10 (3) :
  - Pseudo Discord AJOUTÉ à un perso qui n'en a pas (officiers) : appli, case vide maintenant cliquable (« + Discord »
    au survol de la ligne, `.tagadd`) ; addon, « + Discord » au survol du bouton de la colonne.
  - MÉMOIRE (« 160 Mo » en jeu) : pas de fuite d'interface (test_leak.lua : 0 objet créé par rafraîchissement, toutes
    les pages) ; données gardées ~1 Mo de texte (chars 335 Ko, recipeCats 82 Ko…). Probable : déchets temporaires
    comptés tant que le jeu ne les a pas ramassés. Réduit : le relevé du roster (toutes les 5 s) ne redessine plus la
    fenêtre que sur Members / Compos (`RefreshSoon`). `/gt mem` (`ns:MemReport`) : mémoire avant / après un
    ramassage complet, plus grosses parties de la base.
  - ADDON GuildTool_Perf (source : GuildTool/PerfAddon, installé dans AddOns/GuildTool_Perf ; pas dans les zips) :
    `/gtperf` = fenêtre ; Start enveloppe toutes les fonctions de GuildToolNS / GuildToolLC (appels, ms total /
    moyen / max, Ko créés, ms/s), Stop les remet ; mémoire de Guild Tool et de /tlc + croissance Ko/s toutes les 2 s ;
    Sort (temps / mémoire / appels), Reset, GC. Test test_perf.lua (wow.lua : debugprofilestop).
- 2026-12-10 (2) : ADDON, Members : (officiers / admins, `IsOfficerOrGM`) clic sur le nom Discord d'un perso ->
  `TagPickerOpen` : liste des membres du serveur Discord (annuaire db.dir, filtrée à la frappe, « No Discord account »
  = retiré) ; `SetCharTagEdit` -> db.charTagEdits (appliqué tout de suite, prioritaire dans MembersUnits) +
  GuildToolDB.tagEditQueue ; exe `_tag_edits` prend les choix du jeu plus récents (tagEdits -> doc « tag_<perso> »,
  partagé comme ceux de l'appli) ; oubliés en jeu quand l'Import les renvoie. Test test_tagpick.lua. APP_VERSION
  2.36.9. PUBLIÉE : v2.36.9 (release GitHub ; web pas republié).
- 2026-12-10 : CPU EN JEU réduit.
  - /tlc `LootScan` (à chaque BAG_UPDATE_DELAYED) lisait l'infobulle de CHAQUE objet des sacs : maintenant seulement
    les objets qui peuvent porter la ligne d'échange (`mayTrade` : lié quand ramassé, pas empilable, peu commun ou
    mieux ; infos pas chargées = lu) ou déjà suivis ; un objet lu « pas échangeable » n'est plus relu (`noTrade`,
    par GUID). Jamais en combat (`lc.scanAfterCombat`, relevé à PLAYER_REGEN_ENABLED) ; délai 0,5 -> 1 s.
  - GUILD_ROSTER_UPDATE : relevé du roster regroupé sur 5 s (15 s en combat) au lieu de 1 s (addon et /tlc seul).
  - Messages reçus (pseudos, spés, compos) : `ns:RefreshSoon` (un rafraîchissement de la fenêtre par 0,5 s) au lieu
    d'un `Refresh` / `RefreshMembers` complet par message.
- 2026-12-09 (10) : pseudo Discord d'officier / admin TAPÉ EN JEU accepté (fenêtre du pseudo : plus de refus « only a
  character with an officer guild rank ») et gardé (plus effacé au démarrage, ni retiré de mes persos quand
  `discordTagOwn`) ; exe `_game_tags` : accepté pour mes persos (myChars). Les messages des AUTRES joueurs qui
  l'annoncent restent refusés sans grade d'officier (pas d'usurpation). test_datatag.lua 6/6.
- 2026-12-09 (9) : ADDON (complet et Data), pseudo Discord redemandé à chaque connexion sans l'appli : un pseudo venu
  un jour de l'appli laissait `discordTagApp` ; retapé en jeu, le drapeau restait -> `MergeIdentity` le prenait pour un
  pseudo d'un autre PC et l'effaçait. `SetDiscordTag` : `discordTagOwn = true`, `discordTagApp = nil` ; l'effacement
  « Import d'un autre PC » ne touche plus un pseudo tapé en jeu. Test test_datatag.lua (+ test_ident copy / own OK).
- 2026-12-09 (8) : PUBLIÉE : v2.36.8 (release GitHub). Web pas republié (2.36.6 en ligne).
- 2026-12-09 (7) : MEMBERS (appli et addon) : mes persos cachés (menu du compte, « Hide ») ne sont plus montrés (avant :
  « je les vois toujours ») ; addon : aussi ceux retirés de la base partagée (Import « charGone » = `_char_gone`,
  db.charGone) comme l'appli. Test test_memhidden.lua.
- 2026-12-09 (6) : PUBLIÉE : v2.36.7 (release GitHub : exe, GuildToolSync, GuildTool_ADDON.zip, version.json). Web
  pas republié (toujours 2.36.6 en ligne).
- 2026-12-09 (5) : BUG MÉTIERS / ÉQUIPEMENT / TALENTS DE MES PERSOS PERDUS (exe) : `_merge_svs` fusionne GuildToolDB,
  GuildToolDataDB et GuildToolLCDB ; GuildToolLCDB.chars = {} est lu comme une LISTE vide (luaio) et, fichier le plus
  récent (même mtime que GuildToolDB), remplaçait tous les persos -> plus rien côté exe, et les persos renvoyés au
  serveur sans équipement / métiers / talents (doc cloud réduit à c, l, sp, wl). Correctif : table vide (liste vide)
  n'efface plus rien ; « chars » fusionné par perso, la fiche aux dates (…T) les plus récentes gagne. Les persos
  repartent complets au serveur à la synchro suivante (signature changée). Les autres joueurs : corrigé par la mise à
  jour de leur exe.
- 2026-12-09 (4) : ADDON, SETTINGS : contenu calé à gauche ; sous-onglets Appearance (réglages d'apparence, défaut,
  publication) / Admin (mises à jour en attente, grades d'officier, officiers temporaires) dans la barre indicateur
  (`SettingsTab`, `db.ui.setTab`). GRADES D'OFFICIER / ADMIN choisis en jeu (Admin : un bouton par grade, en ligne,
  allumé = officier ; `FillOfficerRanks`, `ToggleOfficerRank`, officiers / GM seulement) -> `db.officerRanks = {r =
  [n° de grade], t}`. `ns.OfficerRank` (addon, Data, /tlc) = ces grades ; jamais réglés : 3 plus hauts ; les 2
  PREMIERS grades toujours officiers (allumés, grisés, pas cliquables). Plus de détection par le nom du grade. Exe :
  `_officer_ranks` (GuildToolDB.officerRanks plus récent -> guildSettings.officerRanks, partagé) -> Import
  « officerRanks » (GuildTool, _LC, _Data) ; `ns.MergeOfficerRanks` garde le plus récent. Tests test_ranksui.lua,
  test_rankoff.lua (wow.lua : GuildControlGetNumRanks / GetRankName).
- 2026-12-09 (3) : ADDON /tlc : boutons de réaction (Bis, Up+, Up, Off Spec, PvP, Mog) de la couleur de leur colonne
  (KIND_COLOR : texte, bord à 50 %) ; un choix fait : lui seul reste coloré (fond teinté, bord plein), les autres gris.
  `flatButton` : bordure propre gardée au survol (bcol / balpha).
- 2026-12-09 (2) : PUBLIÉE : v2.36.6 (gechar/GuildTool-releases : exe, GuildToolSync, GuildTool_ADDON.zip,
  version.json) ; web publié en 2.36.6 (deploy_web). APP_VERSION 2.36.6.
- 2026-12-09 : post comp, curseur « Comp background » sans effet sur l'image : html2canvas recopie le calque ::before
  (image du raid) de la page AVANT onclone (élément `html2canvaspseudoelement`), changer --comp-alpha dans le clone
  ne servait à rien -> `postClone` règle l'opacité de cet élément ; fond des compos = couleur de base des Settings.
- 2026-12-08 : POST COMP (Discord) : liste déroulante « Players to ping » (`postPeople`, `postPeopleBuild`) = inscrits
  aux events de la compo (ou de la rangée, case « une image ») + joueurs placés sans inscription ; nom Discord, case à
  cocher à gauche (mentionné), « in » / « bench » à droite (pour info : un de ses persos est dans la compo / la rangée) ;
  cochés par défaut : les « in ». Message et uids du post = les cochés (`postRowMentions`). Curseur « Comp background »
  : fond gris opaque des compos + image du raid à k (0 = gris seul, 100 = image en pleines couleurs ; défaut = Comp
  images de l'appli ; `UI.postAlpha2`).
- 2026-12-07 (2) : rangées : toutes les compos sur UNE ligne si elles tiennent (largeur moins le tableau, 700 px appli /
  520 px addon) ; sinon lignes équilibrées : per = ceil(n / ceil(n / places)) (4 pour 3 places : 2 + 2, 5 : 3 + 2).
- 2026-12-07 : RAID COMPS, rangées (appli et addon) : compos du même raid liées à un event du salon Main Raid (ou de son
  archive), QUEL QUE SOIT LE JOUR (`isMainEvent` / `ns:IsMainEvent`, clé « main|raid ») ; les autres seules. Rangée
  « carrée » : ceil(√n) compos par ligne au plus (4 : 2 x 2, 5 : 3 + 2 ; appli : largeur de .crow-comps, addon :
  `per` dans RefreshComps), moins si la largeur manque. Aide de Raid Comps mise à jour. test_comprows.lua : 2 events
  Main de jours différents = une rangée.
- 2026-12-06 (17) : ADDON, bulle d'aide : texte sur plusieurs lignes (ns.Text met SetWordWrap(false) : remis à true,
  SetMaxLines(0)) -> la bulle grandit vers le bas (hauteur remesurée une image plus tard) ; grand « ? » de fond à la
  taille de la bulle (110 px au plus, coin bas-droit, SetClipsChildren).
- 2026-12-06 (16) : ADDON, port de l'appli (suite) :
  - RAID COMPS EN RANGÉES (= appli) : `ns:SortedComps` (Main avant commu, 20 > 40 > 10, date), `ns:CompRows`
    (raid|jour), compos d'une rangée côte à côte (à la ligne au-delà de largeur - 520), tableau des inscrits à droite
    (`NewRowList` / `FillRowList`, UI_List.lua) : Tank | Heal | Melee | Ranged (inscrits aux events de la rangée,
    trait de couleur du rôle) | Reserve (sans spé + reste de la guilde, en-têtes du tri), chaque colonne défile seule
    (molette passée aux compos si elle ne défile pas) ; placé dans la rangée = retiré ; autre rangée du même raid =
    « locked » (`LockOutside`) ; clic = `AutoPlaceIn` (compo sélectionnée de la rangée, sinon la 1re avec une case).
    `GetUnits` = inscrits de tous les events de la semaine. Panneau de droite -> barre du bas (`CreateSide` : tri +
    Autofill Buffs / Autofill / Scan guild / Clear, self.side). Test test_comprows.lua.
  - ONGLET SETTINGS : `SettingsAsPage` (la fenêtre devient la page : sans cadre ni barre, contenu centré 720 px,
    Undo / Redo dans la barre indicateur à gauche du « ? »), engrenage du haut retiré, `ShowSettings` = aller /
    revenir ; nom de guilde à gauche des onglets caché. Test test_settab.lua.
  - Wishlist / History, ajout à la main : déroulant en arbre raid > boss > objets (`ItemTreeOpen` / `ItemTreeHook`,
    données `ns.LootBossData` / `LootBossNames`), filtre nom / n°, « Item #n ». Test test_itemtree.lua.
  - Aide de Raid Comps (appli et addon) : « tableau à droite de chaque rangée ».
- 2026-12-06 (15) : WEB PUBLIÉ (deploy_web, build 20261206220222, étiquette 2.36.5) avec tous les changements de l'appli.
  - Appli : Loots, libellé du lockout à largeur fixe (`lootWeekLabelW` : plus long libellé de l'année ou « All
    lockouts ») -> le sélecteur de phase ne bouge plus. Version web : déplacement / échelle de la fenêtre de l'exe
    (win_drag, win_zoom) neutralisés (`GT_WEB` ; webrt.py) -> Ctrl + molette = zoom du navigateur.
  - ADDON (port de l'appli) : aide « ? » (media/help.tga, bulle orange avec grand « ? » en fond, × / Échap, textes de
    la guilde via l'import `helpTexts`, défauts `ns.HELP_DEFAULT` + FR, première visite `db.ui.helpSeen`, `SyncHelp`
    dans Refresh) ; palette (media/tablook.tga) à la place de l'engrenage de la barre ; recherche / lockout décalés
    de 32 px ; lockout à largeur fixe (`LootWeekLabelW`) ; Tables : barre d'un raid à 85 % repliée / 95 % dépliée,
    centrée, côtés en fondu (masques media/fade_h, fade_h7 : `ns.LootBarFade`). Pas porté : onglet Settings (l'addon
    garde sa fenêtre), éditeur Phases & Raids (exe seulement), image du post Discord (exe).
- 2026-12-06 (14) : aide « ? » : icône de l'utilisateur redessinée (point d'interrogation en dégradé jaune -> orange,
  SVG `.qico`), en grand dans le fond de la bulle (`.hpbg`, 18 %) ; bulle encadrée orange (#ffa31f, lueur), titre doré.
- 2026-12-06 (13) :
  - AIDE « ? » (appli) : bouton à gauche de la palette (`#tabHelpBtn`), bulle `#helpPop` (× et Échap) : à quoi sert la
    page ; une par onglet et par sous-onglet (`helpKey` : « loots:wish », « settings:phases »…). Texte par défaut
    `HELP_DEFAULT` (settings.js, FR dans i18n.js) ; texte des officiers pour toute la guilde (« Edit », « Default »
    = retour au défaut) : `set_help_text` -> guildSettings.help (doc « settings » partagé), `ST.helpTexts`.
    Montrée d'office à la première visite de chaque page (`UI.helpSeen`, `syncHelp` en fin de render et de
    showSetTab). Éléments calés à droite de la sous-barre décalés de 32 px.
  - ADDON /tlc : infobulle d'un objet sans les objets équipés du même emplacement ; comparaison seulement Maj
    maintenue (`itemTip` : GameTooltip_SuppressAutomaticCompareItem, MODIFIER_STATE_CHANGED).
  - ADDON, bouton de la mini-carte : plus de contour doré (MiniMap-TrackingBorder), icône 33 px (+50 %).
- 2026-12-06 (12) :
  - ADDON /tlc, Officer colors (`LootColorsWindow`) : une ligne par officier de GRADE (roster `rk`, moi : iAmOfficer)
    présent dans le groupe / raid, moi compris ; plus la liste de l'appli (gardait d'anciens noms) ni toutes les
    couleurs connues ; couleurs des non-officiers effacées (si le roster est lu). Test tools/wowsim/test_lccolors.lua.
  - Settings > Phases & Raids : nom de boss au rendu des boutons REPLIÉS de Loots > Tables (gris, cadre neutre),
    doré au survol / à la saisie.
- 2026-12-06 (11) : onglet Settings : Frames opac/blur = lignes de réglages (`.srow`, chacune son flou) ; plus de flou
  sur toute la page (`.fwbody`) : un parent avec backdrop-filter empêchait le flou des cadres de raids / boss (Raid /
  Boss Frames blur sans effet). Nom de boss : rendu des boutons de boss de Loots > Tables (dégradé sombre en haut,
  doré, 11,5 px, 30 px de haut).
- 2026-12-06 (10) : Raid / Boss Frames opac/blur (Settings) : refusés par l'exe (clés absentes de la liste de
  save_appearance et de la fusion) -> phRaidA/B, phBossA/B ajoutés. Fenêtre d'apparence de Loots : écart au-dessus et
  au-dessous du sélecteur de phase.
- 2026-12-06 (9) :
  - Image du post Discord (`postClone`, onclone de html2canvas, image seulement) : fond transparent
    (backgroundColor null), opacité du fond des compos réglable dans la fenêtre (`#postAlpha`, `UI.postAlpha` : fond
    et image du raid), titre = date de l'event (2e ligne de date cachée, triangle caché), cadre rouge / vert des
    icônes de buffs redessiné en bordure (html2canvas ignore outline). Aperçu sur damier.
  - Totems de raid : Windfury dès 1 chaman, Grace of Air avec un 2e chaman (`shamans` dans RAID_BUFFS, data.js et
    Data.lua, raidBuffs / ns.RaidBuffs).
  - Apparence propre à l'onglet Settings : refusée par l'exe (TAB_PAGES sans « settings », les valeurs étaient
    nettoyées à l'enregistrement) -> ajouté.
- 2026-12-06 (8) : Phases & Raids (Settings ET apparence de Loots, même éditeur `#phaseEd`) :
  - Boss : icône ronde cliquable (`data-bimg` : import + cadrage rond) ; bannière cliquable (`data-bbanner` :
    recadrage, « Change picture… » dans la même fenêtre ; sans bannière : choix direct) ; plus de boutons ▣ 🖼 ⛶.
    Rendu commun `.pick` (pointillés, assombri, icône photo). Nom du boss : cadre doré des boutons de boss de Loots
    (`input.bname`), 20 % plus court. ↑ et × plus grands (`.ib.big`, croix des raids aussi).
  - Sélecteur de phase P1 / P2 (`phaseBtns(..., "data-edph")`, molette, `setEdPhase`) à la place de la liste.
  - Fenêtre d'apparence étroite : « N Boss » à droite du nom.
  - Apparence de l'onglet Settings (palette, comme les autres onglets) : Raid Frames opac/blur (`phRaidA/B`,
    --ph-raid-a/b : cadres des raids) et Boss Frames opac/blur (`phBossA/B` : cadres des noms de boss). Undo / Redo
    décalés à gauche de la palette.
- 2026-12-06 (7) : « Change picture… » pour TOUS les raids (plus seulement les raids ajoutés) ; `raidBgUrl` /
  `raidBlurUrl` : image choisie dans Settings d'abord (`ST.raidImages[key]`), sinon celle d'origine.
- 2026-12-06 (6) : Settings > Phases & Raids : barre d'un raid « 10 - Barrow Deeps », « N Boss » au milieu, clic sur la
  barre (hors boutons / poignée) = liste des boss (plus de bouton « Bosses N ») ; plus d'icônes ⛶ / ▣ : clic sur la
  vignette (survol : pointillés, assombrie, icône photo) = `editRaidPic(i)` : recadrage sur la barre de Loots, et pour
  un raid ajouté, bouton « Change picture… » dans la même fenêtre (`cropOn(..., alt)`, `#cropAlt`), puis retour au
  recadrage. Barres de 66 px, vignettes 104 x 52 avec le cadre des barres.
- 2026-12-06 (5) : Loots > Tables : raid replié à 85 % de la largeur (recadrage x 0,85), déplié à 95 % (boss aussi).
- 2026-12-06 (4) : APPLI, Loots > Tables : barre d'un raid replié à 70 % de la largeur (au lieu de 50 % ; recadrage
  `raidBarRatio` = largeur x 0,7 / 136) ; côtés en fondu (mask-image, 16 % replié / 7 % déplié, bords gauche / droit
  transparents), contenu décalé du fondu (marges 11 % / 6 %).
- 2026-12-06 (3) : APPLI. Onglets : icône + nom comme avant (abandon des icônes seules) ; nom de la guilde à gauche
  caché (`#appTitle`). Onglet Settings : plus de cadre, contenu à même la page en colonnes (440 px), lignes teintées
  comme Members sous UN flou (`.fwbody`) ; Undo / Redo (et « Undo: … ») à droite de la sous-barre (`#setUndoBar`).
  Phases & Raids en grand (barres de raid 52 px, vignettes 84 px, boss en 32 px). History : nom de famille juste
  après le prénom dans les listes de persos (`#lnToList`, `#lootToList`).
- 2026-12-06 (2) : APPLI seulement (web en ligne et addon pas encore mis à jour).
  - Members : UN flou pour toute la liste (`#page-members .mlist`), les lignes ne font que teinter (plus de
    backdrop-filter par ligne : bandes nettes, aspect rigide / vitreux depuis les réglages par onglet).
  - Onglet SETTINGS (ancienne fenêtre flottante `#settingsWin`, devenue `.setpanel` dans `#page-settings`, cadre
    centré de 640 px) : sous-onglets Social / Appearance / Phases & Raids / Admin dans la sous-barre (`#setTabs`,
    style des vues de Loots). `toggleSettings(show)` va sur l'onglet / revient à l'onglet d'avant (`UI.setFrom`) ;
    `syncSettingsPage()` (fin de render) remplit la page quand elle s'ouvre. Plus de bouton engrenage dans la
    barre du haut, plus d'Échap pour fermer. Icône : roue dentée symétrique à 8 dents, rond au centre exact.
  - Onglets : icônes seules en 28 px ; survol = icône 14 px + nom (`.ptn`, agrandi de 30 % comme avant).
  - Apparence de l'onglet : icône palette (à la place de l'engrenage) ; cachée sur l'onglet Settings.
  - Loots > History, ajout à la main : même déroulant en arbre raid > boss > objets que la Wishlist
    (`fillItemTree(inp, list, attr)` commun ; `lootNew.listOpen` gardé d'un rendu à l'autre).
- 2026-12-06 (1) : Grace of Air REVIENT dans les buffs de raid (appli et addon) : le totem touche tout le raid, pas le
  groupe. Seul Tranquil Air reste un totem de groupe (groupe de casters, chaman autre que celui du Windfury) ;
  `groupBuffs` / `ns.GroupBuffs` ne gèrent plus que TA. test_totems.lua mis à jour.
- 2026-12-05 (7) : image du post Discord en erreur (« unsupported color function "color" ») avec une case réservée
  (rôle / classe sans perso) : sa bordure était en `color-mix()` (calculée en « color(srgb …) », que html2canvas ne lit
  pas) -> rgba calculé en JS (`--cb` dans phSlotHtml). Éviter color-mix / color() dans tout ce qui part en image.
- 2026-12-05 (6) : CACHE DE WEBVIEW2 : l'appli gardait l'ancien app.js d'un exe à l'autre (le serveur de pywebview,
  bottle, n'envoyait pas d'en-tête de cache -> fraîcheur « heuristique ») : les changements du post Discord n'étaient
  pas visibles. sync.py `no_web_cache()` : `bottle.static_file` enveloppé -> « Cache-Control: no-cache » (revalidé par
  ETag) ; exe différent du dernier lancement (taille:date dans %APPDATA%\GuildTool\webbuild.txt) : dossiers Cache et
  Code Cache de WebView2 supprimés avant webview.start.
- 2026-12-05 (5) : Post Discord : case « toutes les compos de la rangée » COCHÉE par défaut (image et mentions de
  toutes) ; aperçu de l'image dans la fenêtre (`postShot` -> `postCanvas`, refait à chaque changement des cases, la
  dernière demande gagne), c'est cette image qui part ; fenêtre élargie (760 px).
- 2026-12-05 (4) : Post Discord d'une compo : rangée de plusieurs compos (même raid Main, même jour) -> case « One
  image with all the comps of this row, side by side » (`postRowComps`) : image = html2canvas de `.crow-comps` ; message
  proposé et mentions = toutes les compos de la rangée sans doublon (`postRowMentions`), message mis à jour au cochage
  tant qu'il n'a pas été modifié à la main (`postGenText`).
- 2026-12-05 (3) : Loots > Tables : barre repliée = 50 % de la largeur, dépliée = 90 % (avant : la largeur dépliée
  ne changeait pas), centrées ; boss du raid déplié (`.lbcats`) sur les mêmes 90 % ; recadrage : (largeur / 2) / 136.
- 2026-12-05 (2) : Loots > Tables : barre d'un raid REPLIÉ = un tiers de la largeur, centrée (136 px de haut, lettres
  « verre » 34 px) ; dépliée : toute la largeur, comme avant. `animateRaidBars` anime aussi la largeur (centrée :
  marges auto), cadrage calculé aux deux tailles. Outil de recadrage (Settings > Phases, ⛶) au format de la barre
  repliée : `raidBarRatio()` = (largeur de la page / 3) / 136 (≈ 3,1 ; avant ≈ 9) ; les anciens cadrages restent
  utilisables (même largeur et centre, plus d'image en hauteur) mais peuvent être refaits.
- 2026-12-05 : Loots > Wishlist, ajout à la main : le champ objet ouvre un déroulant en ARBRE raid > boss > objets
  (`wishItemTree` : bossLootData = tables + objets vus + ajouts des officiers ; phase la plus récente d'abord, ordre des
  boss de Settings > Phases puis Trash), traits verticaux par niveau ; frappe = filtre par nom ou n° (lien Wowhead :
  son n°) ; n° hors tables = « Item #n » ; objets connus hors tables qui correspondent : « Other items ». Ouvert au
  focus, gardé ouvert d'un rendu à l'autre (`wishNew.listOpen`, noms chargés de Wowhead), fermé au clic ailleurs.
- 2026-12-04 (5) : Raid Comps : zone des compos ramenée à leur largeur réelle (compos passées à la ligne), le tableau
  prend toute la place restante. PUBLIÉE : v2.36.5 (gechar/GuildTool-releases).
- 2026-12-04 (4) : Raid Comps en rangées : redimensionnement de la fenêtre = renderComps ET renderList (les tableaux
  se vidaient) ; tableau 700 px au moins (colonnes de rôle 125 px, Reserve 190 px : ~8 lettres de nom), compos
  limitées à la largeur restante (à la ligne au besoin) ; `.crow-list` en `contain: size` (ne grandit jamais la
  rangée) ; `pinLists` (défilement de #comps, chaque rendu) : tableau = partie visible de la rangée, en-têtes et noms
  toujours en vue le long d'une rangée haute (140 px au moins).
- 2026-12-04 (3) : RAID COMPS DE L'APPLI EN RANGÉES : `compRows` = compos Main du même raid le même jour côte à côte
  (clé raid|jour de l'event), les autres (communautaires, sans event) seules ; `.crow` = compos (largeur fixe
  `--span` × 234 px) + `.crow-list` à droite, en tableau Tank | Heal | Melee | Ranged | Reserve (`renderList`, une
  liste par rangée, chaque colonne défile seule, hauteur = celle des compos) : inscrits aux events de la rangée, moins
  les persos placés dans une compo de la rangée ; Reserve = inscrits sans spé + le reste de la guilde (en-têtes du
  critère de tri). Perso placé dans une autre rangée du même raid : montré, « locked » (doublon permis, signalé,
  `lockOutside`). `buildUnits` prend toujours tous les events de la semaine ; `LISTU` remplace #list._visible ; clic =
  `autoPlaceIn` (compo sélectionnée de la rangée, sinon la 1re avec une case libre). Panneau de droite -> barre du
  bas (tri + Autofill Buffs / Autofill / Clear). Autofill inchangé (jamais deux fois le même perso dans un raid).
  Rendu vérifié par capture Edge headless (scratchpad mkharness.py : faux pont pywebview + état réel).
  Addon, Craft : champ Player = tous les pseudos, ceux qui correspondent au texte d'abord (couleur), un trait, les
  autres (30 lignes au plus). Appli : déplacement de la fenêtre par la barre du haut suivi par l'exe (`win_drag` :
  GetCursorPos / SetWindowPos tant que le bouton est enfoncé) : celui de pywebview décalait la fenêtre quand l'échelle
  (zoom) n'était pas 1 (coordonnées de la page zoomées mélangées à celles de l'écran).
- 2026-12-04 (2) : (1) Greater Blessing of Light retirée (n'existe plus sur Forever) : RAID_BUFFS + étape d'Autofill
  « paladin < 4 ». (2) ÉCHELLE DE L'APPLI : Ctrl + molette (0,8 à 1,6 par 0,05) = `win_zoom` (exe) : ZoomFactor de
  WebView2 ET taille de la fenêtre dans la même proportion (MinimumSize = 1200×760 × échelle, bornée à l'écran),
  enregistrée (config « uiScale »), remise à l'ouverture (`win_zoom(null)`) ; version web : zoom du navigateur.
  (3) GRADE D'OFFICIER (addon, Data, /tlc) : `ns.OfficerRank(nom, index)` = 3 plus hauts grades (0..2) ou nom avec
  officier / officer / guild master ; roster `rk` ; `IsOfficer` = liste de l'appli OU rk ; fallback sans liste idem.
  (4) Pseudo Discord d'un officier / admin : accepté dans la fenêtre du pseudo et des messages E seulement pour un
  perso au grade d'officier (`ns:RankOfficer`) ; exe `_game_tags` idem (roster rk). Cause du « Nasty pas identifié » :
  nty953 est officier + admin sur Discord, son pseudo était refusé partout. (5) (officier) Members de l'appli : clic sur
  la colonne Discord = champ + suggestions (membres du serveur : pseudo / nom) ; `set_char_tag` -> data « tagEdits »,
  doc « tag_<perso> » {u} ("" = retiré) ; priorité : en jeu < perso partagé < officier (`_all_tags` : roster(),
  charTags de l'Import, `_char_owners`). Tests : tools/wowsim/test_rankoff.lua (wow.lua : grades, SIM.rank).
- 2026-12-04 : AUTOFILL, groupes (autofill.js = Autofill.lua) : paladins Ret (Shockadin compris) dispersés au maximum
  (`afRet` / `isRet` dans freeSlot : groupe avec le moins de Ret, à égalité celui d'un paladin tank, puis l'ordre voulu)
  et placés avant les autres mêlées ; Feral placés après (pas de Windfury : premiers à déborder dans un groupe de
  casters) ; placeRank mêlée = Ret 4, autres 4.2, druide 4.4. Test tools/wowsim/test_retspread.lua.
- 2026-12-03 (8) : RAID COMPS, totems d'air par GROUPE (appli et addon) : Grace of Air quitte les buffs de raid.
  `wfGroup` / `ns.WFGroup` : groupe du chaman qui pose Windfury (un groupe à 2+ chamans, le dernier ; sinon le groupe du
  dernier chaman de la compo). `groupBuffs(members, wf)` / `ns.GroupBuffs` -> on, hide : chaque AUTRE chaman du groupe
  pose Grace of Air si le groupe a au moins un rôle Melee, Tranquil Air si groupe de casters (Ranged / Healer, aucun
  Melee) ; le totem qui ne concerne pas le groupe est caché. 1 seul chaman = Windfury, aucun totem d'air. Test
  tools/wowsim/test_totems.lua. Addon : colonnes des compos de 234 px au plus (`unitW`), comme l'appli.
- 2026-12-03 (7) : Calendar appli, mode absence : la position de défilement est gardée en SEMAINES (plus en pixels)
  au re-rendu, la hauteur des semaines changeant quand l'en-tête grandit (la 1re ligne n'est plus à moitié cachée) ;
  en-tête réduit de la largeur de la barre de défilement (`--sbw`, calFit) : colonnes alignées sur celles des semaines.
- 2026-12-03 (6) : boss de test d'Hyjal (« … (test) ») retirés : TEST_BOSS_LOOT supprimé ; `_test_boss` ignore ces boss dans
  _merge_boss_loot / _merge_boss_ed et `_purge_test_bosses` (appelé par _boss_loot_view) les retire des loots vus et
  des modifications (bossLootEd, partagées avec la guilde : la table nettoyée repart avec une date plus récente) ;
  bossLootEd envoyé à l'appli / au jeu sans eux. Calendar, mode absence : nom de chaque jour dans un cadre (teinte
  lockB × Frames, bordure et survol des cases, halo Highlight dans l'appli), flèche vers le bas dessous ; en-tête plus
  haut pendant ce mode (appli 44 px ; addon : cadres sur PAD + HEAD_H, noms reparentés dans leur cadre).
- 2026-12-03 (5) : CALENDAR, ABSENCE PAR JOUR DE LA SEMAINE (appli et addon). Mode absence : clic sur l'en-tête d'une
  colonne = ce jour de la semaine absent par défaut : tous ses jours d'aujourd'hui à la fin du calendrier ajoutés (même
  ceux retirés avant = « refresh ») ; à nouveau = retirés. Un jour se retire seul sans toucher la colonne. En-tête
  en rouge (#e98a8a, rouge des cases absentes). Stockage : jours concrets dans absences (partagés comme avant) +
  absWeekdays (lundi = 0) + absWdUntil (dernier jour ajouté) ; exe `_extend_weekdays` (dans _absences) ajoute les
  jours suivants jusqu'à 400 jours devant, jamais avant absWdUntil (un jour retiré n'est pas remis) ; save_absences
  (days, weekdays, until) ; SV absWeekdays / absWdUntil repris avec absT ; Import absWeekdays. Appli : data-absdow,
  .wdpick / .wdabs. Addon : ToggleAbsenceWeekday, cal.headBtns. test_absdow 8 OK.
- 2026-12-03 (4) : curseur « Frames opac » = opacité RÉELLE (100 % = opaque) : plus de coefficient (0,6 / 0,8 / 0,85)
  sur les cadres (appli : calc(.x * var(--tabs-alpha)) -> var(--tabs-alpha) ; addon : DressFrame base 1, cases du
  calendrier) ; Loots : lootAlpha tel quel pour tous ses cadres (boss, Bislist, intention de loot).
- 2026-12-03 (3) : MEMBERS (appli et addon) : lignes en alternance de 2 couleurs (memRowA / memRowB, par défaut lockA /
  lockB du calendrier) × 0,6 × Frames opac ; barre d'en-tête : couleur memHead (défaut : couleur des barres) × 0,8 ×
  Frames ; sélecteurs dans la fenêtre de Members (« Line colors », « Header bar color »). « Members Background
  opac/blur » = fond du DÉTAIL d'un perso (ligne ouverte) seulement (appli : #page-members .mdetail ; addon :
  ns:MemberDetailBg, recalé au défilement), plus sur la liste. Exe : couleurs memRowA / memRowB / memHead enregistrées
  (listes de save_appearance et de la fusion du jeu). Addon : ns:AppearanceColor (couleur affichée par défaut).
  Settings de l'appli : onglets Social > Appearance > Phases & Raids > Admin ; Phases & Raids et Admin grisés (non
  cliquables) pour qui n'est ni officier ni admin (setTabAllowed / gateSetTabs). « Publish as guild appearance »
  publiait déjà les réglages par onglet (« tabs ») : publish_appearance copie toute l'apparence.
- 2026-12-03 (2) : Header et Frames « liés » dans la fenêtre d'un onglet (appli). Cause : app.py `_clean_tabs` ne gardait
  que bgAlpha / tabsAlpha / listGlass (TAB_KEYS) -> hdrAlpha / hdrGlass / bgBlur effacés à l'enregistrement, Header
  retombait sur Frames (repli) ; listes des clés générales sans hdrAlpha / hdrGlass / bgBlur ; onglet logs absent de
  TAB_PAGES. Correctifs : TAB_KEYS + clés générales, TAB_PAGES + logs ; migration unique (`hdrMig`) dans _appearance
  (exe) et InitDB (addon) : hdrAlpha / hdrGlass = tabsAlpha / listGlass (général et par onglet) ; replis Header ->
  Frames SUPPRIMÉS (settings.js aGet, app.js --hdr-*, Core.lua AGet, UI_Settings HeadLook). test_blur 20 OK.
- 2026-12-03 : APPARENCE PAR ONGLET : « Header opac/blur » + « Frames opac/blur » + « Background opac/blur » (appli et addon).
  - Header (nouveau, t.<onglet>.hdrAlpha / hdrGlass) : barre du haut (et sous-onglets d'Assigns) ; sans valeur propre =
    ancien tabsAlpha / listGlass de l'onglet (rien ne bouge). Appli : --hdr-alpha / --hdr-glass (.top, .atabs) ;
    settings.js HEAD_FALLBACK dans aGet. Addon : ns:HeadLook, ns:AGet (HEAD_FALLBACK).
  - Frames (ex « List/Tab », mêmes clés tabsAlpha / listGlass) : cadres de l'onglet. Calendar : cases (lockouts
    --lock-a-rgb × 0,6, flou des cases) ; Assigns : groupes du récap (.rgrp) ; Logs : .logswrap ; Members : lignes et
    en-tête (.mrow / .mhead) ; Craft : barres et catégories ; Compos : liste de droite ; Loots : clés lootAlpha /
    lootBlur (ancienne ligne « List opac/blur » retirée) + Bislist, liste de l'intention de loot, boss de Tables.
    Addon : ns:FrameLook, ns:DressFrame(f, tex, couleur, base) = fond × opacité + BlurBehind × flou (t.glass, t.off
    respectés par ApplyAppearance) ; Members recalé au défilement ; Loots : flou SOUS CHAQUE CADRE (plus derrière la
    zone, qui floutait l'arrière-plan), recalé au défilement, lookFill(f, couleur, base) exporté (ns.LootLookFill).
    Craft (addon) : image floutée sous les barres de métier, survol Highlight (barHov + bordure).
  - Background opac/blur : t.<onglet>.bgBlur (et général) : appli = filter blur sur .winbg ; addon = winBgBlur
    (bg_window_blur) mêlée à l'image nette.
  - Addon : Undo + Redo (pile REDO, ns:RedoSetting, ns:UndoButtons) dans Settings et la fenêtre de l'onglet.
  - Libellé général « Frames opac/blur » (valeur par défaut des cadres). FR : i18n.js et Locale.lua. test_blur 19 OK.
- 2026-12-02 (14) : « VOILE BLANC » dans l'addon (Craft, Compos, Calendar plus clairs que l'appli ; Loots fidèle). Cause :
  `BlurBehind` ajoutait l'image floutée PAR-DESSUS l'image nette déjà dessinée sur toute la fenêtre (même opacité) ->
  image dessinée 2 fois sous les cases du calendrier, la tuile New comp, la barre du haut, la liste de droite,
  Members ; Craft : voile C.bg 55 % sur toute la page (ajouté par moi). Correctif UI_Settings.lua : fond plein C.bg
  (sublevel s) sous l'image floutée (s + 1) ; son alpha = alpha de l'image floutée / bgAlpha (intensité du flou : 0 =
  image nette seule, 1 = floutée seule, comme le backdrop-filter de l'appli) ; Show / Hide / SetShown suivent.
  Tuile New comp : voile à -6. Craft : plus de voile de page. tools/wowsim/test_blur.lua (5 OK). Pas publié.
- 2026-12-02 (13) : 2.36.5 (compilée, PAS PUBLIÉE ; version.json local en 2.36.5). « L'appli ne prend pas les données des
  joueurs Data » : rejoué sur les vraies données -> l'appli les a (craftKnow : Zéphirion Lionheart 199 recettes, Macki
  Ashenborn 26), mais : (1) la recherche Player de Craft ne cherchait que par pseudo Discord ; (2) Macki n'a plus de
  pseudo (ancien pseudo copié effacé par la 2.36.3 ; à lui de le donner : /gtdata discord) ; (3) Zéphirion Lionheart
  est un perso « possédé » (cloudChars, il a l'appli) -> jamais relayé par les autres (serveur et exe) : c'est son
  appli qui l'envoie, or ses persos y sont cachés depuis la corbeille du 28/11 (œil du menu utilisateur). Correctifs :
  Player cherche aussi par nom de perso (+ tous les persos du même pseudo), appli (craft.js) et addon (UI_Craft.lua) ;
  app.py `host_log` : relais écrit dans host.log (« relay: saved … · refused by the server: … », erreurs).
  test_craft 22 OK.
- 2026-12-02 (12) : RELEASE v2.36.4 publiée. ENVOIS À LA MANIÈRE DE ChatThrottleLib + RECETTES À LA DEMANDE.
  - Comm.lua : file d'envoi unique pour tout le préfixe « GuildTool » : 3 priorités (ALERT : identité, demandes ;
    NORMAL : infos du perso, partages W:/A:, annuaire ; BULK : recettes), seau de messages (8 d'avance, 0,95 / s),
    résultat de SendAddonMessage vérifié (refus : renvoi 2 s plus tard, 6 essais), clé déjà en file remplacée.
    `ns:CommSend(msg, prio)` / `ns:CommSendLong(me, key, text, prio, done)` : Identity.lua (E, K, r, R, Y, annuaire)
    et UI_Frame.lua (Q) passent par elle (UI_Map garde son canal raid / groupe).
  - Recettes : envoyées SEULEMENT quand la liste d'un métier change (dernier envoi gardé par perso :
    db.recipeSent[perso][métier]) ; plus dans SendMyInfo (bouton sync de Members = métiers / équipement / sets /
    talents seulement).
  - « Sync full professions » (fenêtre /gt data debug) : joueurs connectés qui utilisent l'addon sans l'appli
    (addonLive et pas exeLive), UN À LA FOIS : « j	<perso> » -> le perso répond s'il a l'addon Data sans l'appli
    (toutes ses recettes en BULK puis « J	<perso>	<n métiers> »), sinon « J …	0 » ; suivant à la réponse ou au
    bout de 120 s.
  - Tests : test_recipes 20 OK (complet / Data), tests adaptés à la file (SIM.run avant de compter les envois).
- 2026-12-02 (11) : 2.36.4 (compilée, PAS PUBLIÉE). Recettes de Zéphirion jamais reconstituées : debug « all messages » =
  morceaux manquants (C:Alchemy 1,3,4,6 sur 6…) et ~1 reçu par seconde après une rafale -> le jeu JETTE les messages
  d'addon au-delà de sa limite (quelques-uns d'un coup puis ~1/s) ; la file envoyait à 0,3 s. Comm.lua `pump` : un
  morceau toutes les 1,05 s, résultat de SendAddonMessage vérifié (refusé : même morceau renvoyé 2 s plus tard, 6
  essais, `DBG.refused`), `sendLong` remplace les morceaux en attente d'une même clé (S, T1, T2… envoyés 2 fois au
  login + « R »). test_recipes : 1 message sur 3 refusé -> 200 recettes reçues entières (16 OK).
- 2026-12-02 (10) : RELEASE v2.36.3 publiée (GuildTool.exe, GuildToolSync.exe, GuildTool_ADDON.zip, version.json) :
  recettes partagées par le chat de guilde, /gt data debug, Import.lua d'un autre PC ignoré + pseudos d'officier /
  admin protégés, /gt toujours disponible, texte d'aide de la barre d'indicateur retiré.
- 2026-12-02 (9) : MACKI ANNONÇAIT LE PSEUDO DE BADBOI (« E	Macki Ashenborn	1	badboi. ») : son Import.lua venait du
  PC de Badboi (dossier d'addon copié : app.on récent + myTag) -> AppOn vrai, MyTag = badboi., recopié dans son
  discordTag (MergeIdentity), et les autres l'acceptaient (flag « 1 » passait outre ProtectedTag). Correctifs :
  - app.py : Import (complet et Data) `mine` = persos de CE PC (`_my_chars`).
  - Identity.lua : `ns:ImportMine()` (perso joué ou un de mes persos dans imp.mine ; pas de liste = ancienne appli :
    cru) ; AppOn exige ImportMine ; MergeIdentity : pseudo de l'Import pris seulement si AppOn (`discordTagApp`),
    sinon pseudo venu d'un Import étranger effacé (+ tags de mes persos) ; tags d'officier / admin pris en jeu pour
    un perso qui n'est pas le leur (charTags) retirés au chargement ; onIdentity : pseudo réservé JAMAIS pris d'un
    message du jeu (même flag 1).
  - tools/wowsim/test_ident.lua (MODE=copy 6 OK, MODE=own 4 OK).
  Craft de Macki absent : il n'a pas l'envoi des recettes (2.36.3 pas publiée) ; ses messages n'ont pas de « C: ».
- 2026-12-02 (8) : /gt data debug n'ouvrait rien : (1) la fenêtre, visible dès sa création, était refermée aussitôt par
  le « déjà ouverte -> fermer » du 1er appel (`w:Hide()` à la création) ; (2) chez TWO la commande de l'addon complet
  est « /two » (Import.slash) : « /gt » n'existait pas et « /gtdata » (addon Data, inactif avec l'addon complet)
  répondait seulement « the full addon is loaded ». Core.lua : « /gt » toujours ajouté (SLASH_GUILDTOOL3) quand une
  autre commande est choisie ; DataCore : « /gtdata debug » ouvre la fenêtre de l'addon complet (`_G.GuildToolNS`).
  tools/wowsim/test_slash.lua (5 OK).
- 2026-12-02 (7) : 2.36.3 (local, PAS PUBLIÉE ; version.json reste 2.36.2). Fenêtre /gt data debug : vue « données »
  par défaut (`DBG.data` : une ligne par donnée complète, < reçue / > envoyée : métiers et rangs, équipement, sets,
  talents par spé, recettes par métier ou « none read yet », identité Discord, choix de spé, demandes de synchro) ;
  bouton « View: data / all messages » (messages bruts). Texte d'aide à droite de la barre d'indicateur retiré
  (appli : `.subinfo` vide mais garde sa place pour l'engrenage ; addon : `sub.info:Hide()`).
  RECETTES TOUJOURS ABSENTES chez le joueur Data : l'envoi des recettes n'existe que depuis 2.36.2-local (jamais
  publié) -> il faut la release 2.36.3. test_recipes : 14 OK (complet et Data).
- 2026-12-02 (6) : FENÊTRE DE DIAGNOSTIC DES DONNÉES : `/gt data debug` (addon complet) et `/gtdata debug` (addon Data).
  Comm.lua : journal `DBG` (400 lignes) : envois (hooksecurefunc sur C_ChatInfo.SendAddonMessage, préfixe
  « GuildTool » : Comm et Identity), réceptions (CHAT_MSG_ADDON), données reconstituées (« complete <clé> »,
  « stored N recipe(s) »), résumé par joueur de ce qui a été reçu dans la session ; en tête : mon perso, mes données
  (métiers, équipement, sets, talents, recettes, Discord), caché dans l'appli ou non, messages envoyés / reçus, file
  d'envoi. Boutons : Send my info, Ask everyone (sync), Clear the log, Select all (copier). test_recipes : 10 OK.
- 2026-12-02 (5) : RECETTES PARTAGÉES PAR LE CHAT DE GUILDE (signalé : l'addon Data n'envoie pas les métiers). Les métiers
  (nom, rang : message « P ») passaient déjà ; les recettes jamais (seul l'exe du joueur les envoyait au serveur) ->
  onglet Craft vide pour les joueurs sans l'appli. Comm.lua (addon complet ET GuildTool_Data) : `sendLong(me,
  "C:<métier>", "s<recette>[:<objet>];…;n<nom>")` (`encodeRecipes` / `decodeRecipes`) à l'ouverture d'une fenêtre de
  métier (2 s après `StoreRecipes`, si changé) et dans `SendMyInfo` (forcé sur demande « R » = icône sync de Members) ;
  réception -> chars[nom].recipes[métier] + recipesT ; l'exe d'un autre les relaie (relayChars : fiche entière).
  `sendLong` : file d'envoi, un morceau toutes les 0,3 s (les envois successifs ne se chevauchent plus).
  tools/wowsim/test_recipes.lua (7 OK, addon complet et Data).
- 2026-12-02 (4) : v2.36.2 : RELEASE PUBLIQUE = GuildTool.exe, GuildToolSync.exe, GuildTool_ADDON.zip, version.json SEULEMENT.
  - L'exe installe / met à jour les addons depuis GuildTool_ADDON.zip (`ADDON_ZIP`, téléchargé une fois pour les 3,
    dossier de chaque addon extrait) de la release vAPP_VERSION. Les zips séparés ne sont plus publiés (toujours
    fabriqués par package_addon.py : build_web.py utilise GuildTool.zip).
  - version.json DOIT rester sur chaque release : tous les exe y lisent la dernière version (releases/latest).
  - Anciennes releases (≤ 2.36.1) gardent leurs zips séparés : un exe y prend les addons de SA version.
  - Auteur des 3 addons : « Badboi » (.toc).
- 2026-12-02 (3) : release : GuildTool_ADDON.zip (les 3 addons dans un seul zip, installation à la main ; package_addon.py
  `build_all`), ajouté à la v2.36.1. Les 3 zips séparés RESTENT à chaque release (mise à jour des addons par l'exe,
  `ADDON_ZIP_URL` par nom d'addon).
- 2026-12-02 (2) : RELEASE v2.36.1 publiée (exe, Sync, version.json, GuildTool.zip, GuildTool_Data.zip, GuildTool_LC.zip) :
  partage de /tlc (Loot Dealer absent ignoré, maître du butin, envois vérifiés, /tlc status), barre des métiers de
  l'onglet Craft en jeu, barre du haut de l'appli (onglets, état de la synchro, « Two »).
- 2026-12-02 : barre du haut de l'appli : onglets à 6 px du nom de la guilde, marge des onglets clamp(9px, 1.15vw, 18px)
  (se resserrent avec la fenêtre), état de la synchro jamais rétréci (flex-shrink 0, 18 px d'écart) ; texte et pastille
  de l'état sans pointer-events (le clic va à la zone pywebview-drag-region : déplacement), infobulle d'erreur sur la
  zone `.status`. Nom de la guilde tout en majuscules affiché « Two » (`niceTitle`, et UI_Frame.lua dans l'addon).
- 2026-12-01 (10) : /tlc : LISTE NON PARTAGÉE (signalé : mes objets absents chez les autres, ML / RL ou non). Cause
  trouvée (simulateur) : Loot Dealer gardé dans les SavedVariables de chacun (`loot.dealer`, sans fin) -> chez eux,
  seuls les objets de ce Loot Dealer (absent) s'affichaient ; maître du butin jamais détecté (GetLootMethod absent du
  client : C_PartyInfo.GetLootMethod, nombre). Correctifs LCAddon/Loot.lua : `X.dealer()` seulement s'il est dans mon
  groupe (`X.inGroup`) ; `X.gameML()` ancien / nouveau client ; préfixe enregistré au chargement ; envois vérifiés
  (résultat de SendAddonMessage, 6 nouveaux essais à 1,5 s si refusé, 0,25 s entre morceaux) ; fenêtre ouverte = « UP »
  (les autres renvoient leur liste, au plus toutes les 15 s) ; `/tlc status` (canal, préfixe, Loot Dealer, maître du
  butin, objets par porteur et cachés, messages reçus par joueur, envois refusés, dernier message rejeté).
  test_lc : liste d'un autre joueur reçue + Loot Dealer absent / présent (l'ancien code échoue).
- 2026-12-01 (9) : addon, onglet Craft : la barre des métiers était un cadre AU-DESSUS de la ligne (fond 85 % sur
  l'icône et le nom : effet de voile) -> textures de la ligne (BACKGROUND / BORDER, sous le contenu), opacité = 0,85 ×
  tabsAlpha comme l'appli ; lignes dans la marge des barres de recherche (x = 12, place de la barre de défilement) ;
  survol des lignes visible (texture blanche + SetAlpha). Pas dans la release 2.36.0.
- 2026-12-01 (8) : RELEASE v2.36.0 publiée (exe, Sync, version.json, GuildTool.zip, GuildTool_Data.zip, GuildTool_LC.zip) :
  Bislist en jeu, onglet Craft dans l'addon, /tlc (mes objets toujours visibles). Icône d'onglet Craft (marteau + pioche
  croisés, silhouette blanche 64 px : web/icons/tab_craft.png, media/tab_craft.tga, dans MEDIA de package_addon.py et
  le .gitignore). Addon, onglet Craft : métier dans une barre pleine (fond head 85 %, bordure, nombre à droite, survol)
  comme `.cfprof` de l'appli ; catégories repliées en gris (`SetShut`) comme `.cfblock.shut`.
- 2026-12-01 (7) : ONGLET CRAFT DANS L'ADDON (comme l'appli, web/craft.js).
  - CraftData.lua (ns.CRAFTS) écrit par Bridge/craft_lua.py depuis web/crafts.json (ProfDB), refait par package_addon.py.
    Recette = { niveau, nom, qualité (-1 = sort), n° de sort, n° d'objet (0), { objet, nombre, … } }.
  - app.py `_write_import` : `craftKnow` (`_craft_know` : {n° de sort : [persos qui la connaissent]}, comme knowersOf)
    et `recipeCats` ; Core.lua les garde (recipeCats : la plus récente par métier).
  - UI_Craft.lua (page « craft » de UI_Frame, sans icône d'onglet) : barres Player / Search craft / Profession / Craft
    type / Tooltip contains (largeurs de l'appli, propositions dans le menu de l'addon, infobulles lues dans une
    infobulle cachée, 20 par image), métiers repliés au départ, catégories en boutons dans la marge + trait, groupes
    (clic droit : sous-catégories), Cooking en catégories du jeu, clic = composants + persos + pseudo Discord, Maj + clic
    = lien dans le chat. Liste virtuelle (seules les lignes visibles ont un cadre).
  - tools/wowsim/test_craft.lua (21 OK). À vérifier en jeu (polices, infobulles, place des colonnes).
- 2026-12-01 (6) : v2.36.0 (exe compilé + zips + version.json, PAS ENCORE PUBLIÉE ; nouveau fichier UI_LootsBis.lua :
  REDÉMARRER le jeu). LOOTS > BISLIST EN JEU (lecture seule) + sous-onglets dans l'ordre de l'appli.
  - Sous-onglets de Loots en jeu : Tables > Wishlist > Bislist > Compare > History (= `LOOT_VIEWS` de l'appli ;
    `TAB_ORDER` / `TAB_LABEL` d'UI_Loots.lua). Pas de recherche sur Bislist (`LootSearchUpdate`).
  - UI_LootsBis.lua (`ns:CreateLootsBis`, `ns:RefreshLootsBis`, `ns:LootsBisCur`, `ns:LootsBisSetMenu`) : spés en haut
    (par classe, + Shockadin ; `ui.bisSpec`), poids EP non nuls à gauche, au milieu le set (menu « Set », `ui.bisSet`)
    avec l'EP de chaque objet + récap des stats (port de `bisRecap` / `bisBuffs` / `BIS_TALENT_FX`) + EP total, talents
    du set à droite. Phase = sélecteur de Loots (« All » = phase de la guilde), repli sur la phase précédente qui a des
    sets (= `bisPhaseSets`). Modification seulement dans l'appli (note sous l'équipement).
  - Talents : dessin des arbres sorti de `fillTalents` (UI_Members.lua) en `ns.DrawTalentTrees(t, cls, tabs, top)`
    (-> largeur, hauteur, cases) + `ns.TalentTabsFrom(cls, {sort: rang})` ; Members l'utilise aussi.
  - Exe : `_bis_game()` -> Import.lua `bisList` = {specs {"CLASSE:Spé": {ep, talents, sets, ph}}, stats {objet: stats
    Pawn (bis_item_stats)}, items {objet: {n, q, ic}}} (objets de tous les sets) ; jeu : `db.bisList` (MergeImport).
  - Tests : tools/wowsim/test_bis.lua (données réelles : Retribution 14 objets, EP 1141.8 = même calcul que l'exe),
    test_ui.lua passe aussi par la vue bis.
- 2026-12-01 (6) : /tlc : objet ajouté des sacs absent de la liste (signalé en jeu). Cause : avec un Loot Dealer choisi
  (resté d'un ancien raid) ou un maître du butin du jeu, seuls leurs objets étaient affichés, y compris pour le porteur
  des autres objets. `sortedItems` : mes propres objets restent toujours dans ma liste (test_lc : ajout des sacs avec /
  sans Loot Dealer ; l'ancien code échoue avec Loot Dealer). Popup PUSH : fond flouté de Guild Tool seulement s'il est
  chargé (`ns.base`), sinon texture manquante (vert). Joueur sans métiers (Zéphirion) : ses persos mis à la corbeille
  le 28/11 ont été cachés automatiquement par son appli (rien n'est plus envoyé) : « œil » du menu utilisateur.
  ATTENTION : correctifs pas dans la release 2.35.0 (même version : l'exe ne remet pas l'addon à jour) -> 2.35.1.
- 2026-12-01 (5) : RELEASE v2.35.0 publiée (gechar/GuildTool-releases) : GuildTool.exe, GuildToolSync.exe (copie),
  version.json (2.35.0), GuildTool.zip, GuildTool_Data.zip, GuildTool_LC.zip.
- 2026-12-01 (4) : appli : onglets de page décalés vers la gauche (style.css : `.ptab` padding 20 → 18 px, `.pagetabs`
  margin-left 2 px au lieu de 10) : « Craft » ne recouvre plus l'état de la synchro (≈ 36 px gagnés).
- 2026-12-01 (3) : /tlc IMMOBILE (signalé en jeu). Cause probable : un double-clic sur la barre du titre (fréquent en
  essayant de la déplacer) met /tlc en plein écran, où le glisser était ignoré ; Ctrl + molette la rapetissait sans
  quitter le plein écran, d'où une petite fenêtre immobile (état gardé jusqu'au /reload, même fermée).
  - LCAddon/Loot.lua : glisser la barre du titre en plein écran = taille d'avant, barre sous le curseur, puis
    déplacement (`LootFullscreen(atCursor)`) ; le clic du glisser ne compte plus pour un double-clic ; fermée en
    plein écran = taille d'avant ; Ctrl + molette en plein écran : reste plein écran (refaite à la taille de
    l'écran) sans écraser la place enregistrée ; place enregistrée en TOPLEFT calculée (GetLeft / GetTop).
  - UI.lua `WheelScale` : zoom max 2 en plein écran (`f.noCap`) au lieu de largeur de l'écran / largeur de la fenêtre.
  - tools/wowsim : `GetCursorPosition`, `IsMouseButtonDown` ; test_lc : plein écran + molette, glisser, fermeture
    (seul 16, avec Guild Tool 15).
- 2026-12-01 (2) : /tlc DANS SON PROPRE ADDON GuildTool_LC + « + » des tables sous le dernier loot.
  - Tables (appli, site, jeu) : « + » sous le dernier objet du boss déplié, au niveau du début des noms (appli : ligne
    `.lbplus` avec la place de l'étoile et de l'icône, `.lbpad` ; jeu : `bossPlusBtns`, x0 + 26), la case d'ajout
    prend sa place ; « + » et « × » seulement pour les officiers / admins (appli : `isOfficerUser()`, exe :
    `boss_loot_edit` exige officier ou admin connecté ; jeu : `IsOfficer` / `IsAdmin` / `db.isAdmin`, plus `MayEdit`).
  - GuildTool_LC (sources `LCAddon/` : `GuildTool_LC.toc` (OptionalDeps GuildTool), `LCCore.lua`, `Loot.lua` et
    `SoftRes.lua` déplacés de l'addon complet ; `Data.lua`, `Locale.lua`, `UI.lua` copiés par `package_addon.py` avec
    les chemins d'images vers `GuildTool_LC\media` (polices, tri, history, bg_tlc, menus, rôles copiés)) :
    - avec Guild Tool chargé : `_G.GuildToolNS` (exporté par Core.lua) ; l'espace de noms de /tlc hérite du sien
      (métatable : db = GuildToolDB, phases, wishlists, Bislist, compos…) et ses fonctions (MyName, IsOfficer,
      WeekStart, CompUnit, SpecIcon, LootRecords, LootCompare, WishOf, Refresh…) sont appelées avec SON état ;
    - seul : `GuildToolLCDB` (mêmes clés), `GuildToolLCImport` (Import.lua écrit par l'exe : officiers, attributions,
      wishlists, EP, spés, compos, events, phases, apparence), roster lu ici, « Compare looting » absent.
    - `_G.GuildToolLC` : bouton de la mini-carte de Guild Tool (Maj : /tlc, Alt : /tlc trade) s'il est installé ;
      `ns.LootZoneRaid` recopié dans UI_Loots.lua (onglet Loots).
    - Exe : lit `GuildTool_LC.lua` (GuildToolLCDB), écrit son Import.lua (`_write_lc_import`), l'installe / le met à
      jour (`update_addon` : s'il est installé ou avec l'addon complet, /tlc en faisait partie), Sync l'envoie pour le
      site. Release : joindre aussi GuildTool_LC.zip. Nouveau dossier d'addon : redémarrer le jeu (pas seulement /reload).
  - Banc de test : plusieurs addons dans un même run (`@NomAddon` dans la liste des fichiers, `NS[nom]`) ;
    `test_lc.lua` (seul / avec Guild Tool), `test_tables.lua`.
- 2026-12-01 : TABLES DE LOOT modifiables dans l'appli / le site + ADDON LÉGER GuildTool_Data.
  - Loots > Tables (appli, site ; officiers) : « + » en bas à droite de l'image du boss déplié (`.lbadd`) -> ligne
    d'ajout (`lootAddKey`, `.lbidin`) : n° de l'objet ou lien Wowhead, Entrée -> `Bridge.boss_loot_edit(raid, boss,
    objet, "add")` (objet vérifié sur Wowhead Forever puis Classic, infobulle gardée ; inconnu = refusé) ; « × » à droite
    du nom des objets JAMAIS lootés (`.lbdel`, op « del »). Même modification que celles du jeu (`bossLootEd`, date
    toujours plus récente que la précédente du même objet), partagée par le doc `bossloot`.
  - Addon (Tables, officiers) : « + » en bas à droite de l'image du boss déplié (avant : en haut, toujours) ; « × » juste
    à droite du nom et seulement sur les objets jamais lootés ; transfert (flèches) tout à droite.
  - Ajout automatique des loots (rappel, Loot.lua) : LOOT_OPENED dans une zone de raid (nom du raid dans la zone) sur
    une cible morte non joueur dont le nom est un boss du raid (Settings > Phases & Raids), ou dans les 5 min après
    ENCOUNTER_END réussi d'un boss connu -> objets verts et mieux dans `bossLoot[raid][boss]` ; objet échangeable
    arrivé dans les sacs : boss de l'ouverture (2 h), sinon « Trash » s'il est épique ; lu par l'exe, partagé (doc
    `bossloot`, officiers). Boss absent de la liste du raid : rien. Proposé (pas fait) : fenêtre en jeu pour un épique
    sans boss connu / encore dans aucune table (boss du raid à cocher, plusieurs possibles, Trash, Ignorer).
  - GuildTool_Data (nouveau, `DataAddon/` : `GuildTool_Data.toc`, `DataCore.lua` ; `Locale.lua`, `Comm.lua`,
    `Identity.lua` copiés de l'addon complet par `package_addon.py`, qui écrit aussi `AddOns/GuildTool_Data` en
    développement et `Cloud/public/GuildTool_Data.zip`) : sans fenêtre, relève et envoie les infos de ses persos (mêmes
    messages que l'addon complet), pseudo Discord demandé (sans l'appli), répond aux demandes ; SavedVariables
    `GuildToolDataDB` (mêmes clés que GuildToolDB) ; `/gtdata` (relevé + envoi), `/gtdata discord`, `/gtdata talents`.
    Addon complet chargé : ne fait rien. Exe : lit aussi `GuildTool_Data.lua` (`_read_sv`), écrit
    `GuildTool_Data/Import.lua` (`GuildToolDataImport` : appli, pseudo, annuaire, spés, cachés, officiers, langue),
    le met à jour (`update_addon` -> `_install_addon`, zip `<nom>.zip` de la release ; addon léger seul : l'addon
    complet n'est pas installé), Sync l'envoie pour le site (`gamesync.SV_FILES`). Release : joindre aussi
    GuildTool_Data.zip. Test : `ADDON_NAME=GuildTool_Data node run.js test_data.lua ../GuildTool_Data/...`.
- 2026-11-28 : « Invalid Refresh Token: Already Used » (plus de synchro depuis le 26/11) : l'exe unique a deux Cloud dans le
  même processus (appli + synchro de fond, chargés du même session.bin) ; le jeton de renouvellement Supabase est à usage
  unique : l'un renouvelait, l'autre présentait l'ancien jeton -> refusé, et le serveur a annulé TOUTE la session.
  `Cloud.access` : renouvellements un par un (`_REFRESH_LOCK`), jetons du fichier repris s'ils sont plus récents
  (`_adopt_disk`) avant de renouveler et après un refus (un essai) ; jeton refusé pour de bon -> déconnecté
  (« Discord session expired: log in again. ») au lieu d'une erreur à chaque synchro. Reconnexion Discord nécessaire
  une fois (session du 26/11 annulée par le serveur).
- 2026-11-25 : Members (jeu) : pastille orange = addon sans l'appli (`ns:AddonLive` : message `E`, ou `P` / `G` / `X`
  reçu de ce perso dans la session -> `ns.addonLive`), verte = appli, rouge = pas d'addon vu ; bouton de synchro des
  lignes retiré (seul celui de l'en-tête reste : tous les connectés sans l'appli). Fonction Edge `relay` vérifiée en
  ligne (appel de test : ok).
- 2026-11-25 : ICÔNE morte après une réouverture par double clic (host.log : deux `show_app` de suite dans le fil de
  l'icône, le 2e bloqué -> clic droit / double clic sans effet). Actions de l'icône dans leur propre fil
  (`Sync.bg`), une seule ouverture à la fois (`showing`, nouvel essai si bloquée depuis plus de 10 s), fenêtre
  montrée avant `load_url`. Testé : ouvrir, fermer, double clic, clic de plus, fermer, rouvrir, double clic.
  CRAFT, Cooking : catégories du jeu (Camping, Everyday Meals, Stamina Food…). L'addon relève à l'ouverture d'un métier
  la catégorie de TOUTES ses recettes (`C_TradeSkillUI.GetRecipeInfo().categoryID` -> `GetCategoryInfo`, chemin
  jusqu'à la racine, `uiOrder`) dans `GuildToolDB.recipeCats[métier]` ; l'exe les lit (`_merge_recipe_cats`), les
  partage (doc `rcats_<métier>`, officiers) et les envoie à l'interface (`ST.recipeCats`) ; craft.js `profCats` :
  métiers de `GAME_CATS` (Cooking) regroupés par catégorie du jeu (niveau sous la racine commune), dans l'ordre de la
  fenêtre du métier, recettes non classées dans leur catégorie ProfDB à la suite ; sans relevé : ProfDB. Il faut
  ouvrir une fois la fenêtre Cooking en jeu (addon à jour). Test : `tools/wowsim/test_rcats.lua`.
- 2026-11-25 : EXE UNIQUE, corrections : fenêtre Settings (appli ouverte) = état de l'appli (`active_bridge` : synchro
  de fond, sinon le Bridge de l'appli montrée ; actions Login / guilde / dossier faites par lui) au lieu de « En pause /
  Pas connecté » ; menu de l'icône : Settings, Open App, Quitter (clic gauche : l'appli) ; `show_app` protégé (erreur
  -> journal, synchro de fond reprise, jamais bloqué « appli ouverte » sans fenêtre) ; `hide_app` : page vide 0,5 s
  après (l'appel JavaScript du « × » se termine d'abord) ; attente de la synchro de l'appli : 2 min au plus. Journal
  `APPDATA\GuildTool\host.log` (démarrage, ouverture / fermeture de l'appli, erreurs). Testé avec l'exe compilé :
  lancement Windows sans fenêtre, relance = ouverture, fermeture = cachée, relance = rouverte.
- 2026-11-25 : EXE UNIQUE + 2E SPÉ SANS CHANGER DE SPÉ + onglets de spé de Members (jeu).
  - Exe unique (`sync.py` = point d'entrée de GuildTool.exe ; GuildToolSync.exe = copie) : l'appli et la synchro de
    fond dans un seul processus, icône près de l'horloge. Fenêtre de l'appli créée à la 1re ouverture (thread de
    `webview.start`), ensuite cachée / remontrée : fermer (× de l'appli `win_close`, Alt+F4 `on_app_closing`) = cachée
    + page vide (son JavaScript s'arrête), `hide_app` ; remontrée (`show_app`) : `Bridge.reload_from_disk` puis
    `load_url(real_url)`. Synchro de fond (ancien Sync) en pause tant que l'appli est montrée, et tant que l'appli
    finit une synchro (`_lock` de son Bridge). Un seul serveur pywebview sur 42001 (port et stockage `webview` de
    l'ancien exe : préférences d'affichage gardées ; la page de l'appli est `/web/index.html`, la fenêtre Settings
    `/sync.html`). ATTENTION : attributs exposés au JavaScript -> privés (`Bridge._host`, `_window`) sinon pywebview
    parcourt les fenêtres (erreurs en boucle). Une seule instance : verrou `Local\GuildToolHost` ; relancer l'exe =
    événement `Local\GuildToolOpenApp` -> l'appli s'ouvre dans celui qui tourne ; `--startup` (Windows) : icône seule.
    Verrous `Local\GuildToolApp` et `Local\GuildToolSync` gardés : un ancien GuildTool Sync reste en pause / s'arrête.
    Lancement avec Windows (valeur `GuildToolSync` de Run) réécrit vers cet exe. Mise à jour : `EXE_NAME` =
    GuildTool.exe ; `self_update` ferme tout (`host.quit`). Icône : clic gauche = l'appli (entrée invisible par
    défaut), clic droit = Settings (ancienne fenêtre Sync), Ouvrir Guild Tool (web), Quitter. Fenêtre Settings :
    titre « Guild Tool », boutons « Open App » (`Api.open_app`) et « Web App ».
  - Addon, 2e spé : relue à chaque relevé par l'identifiant de sa config (`traitTabs(forConfig)`, `inactiveTabs` :
    refusée si vide ou identique à la spé active) ; jamais vue : identifiant cherché dans la fenêtre des talents du jeu
    (`PlayerSpellsFrame` / `ClassTalentFrame` / `PlayerTalentFrame` / `TalentFrame`, champs `*configID*` sur 3 niveaux,
    `GetConfigID()`), relue toutes les 2 s tant qu'elle est ouverte (`hookTalentUI`, ADDON_LOADED « *Talent* » /
    « PlayerSpells »). `/gt talents` : diagnostic (configs connues, lecture, identifiants trouvés dans la fenêtre).
    Non vérifié en jeu : le jeu accepte-t-il de lire une config inactive ? (`/gt talents` le dit).
  - Members (jeu), détail : « SPEC 2 » à 34 px de « SPEC 1 », icône de rôle dans le bouton (soulignée avec le nom).
- 2026-11-25 : 2E SPÉ DE TALENTS jamais relevée en jeu (Comm.lua). Le jeu donne bien la spé active
  (`C_SpecializationInfo.GetActiveSpecGroup` 1 / 2, config de talents différente : 1086130 / 8250823 sur Badboi One),
  mais un changement de spé envoie une rafale d'événements : le 1er relevé (5 s après) tombait pendant le changement,
  les suivants étaient ABANDONNÉS par la limite de 30 s entre deux envois. Maintenant : relevé 3 s après le DERNIER
  événement (`ns.infoTimer`), envoi trop rapproché reporté (`trailing`, relevé local tout de suite) ; chaque spé
  garde l'identifiant de sa config (`talents[g].cfg`) : spé active encore sur la config de l'autre = changement pas
  fini, rien d'écrasé, relevé refait 5 s plus tard. Test : `tools/wowsim/test_spec2.lua` (échoue avec l'ancien code).
- 2026-11-25 : ADDON SANS L'APPLI (joueurs qui n'utilisent pas d'exe) + Members / Loots de l'appli portés en jeu.
  SERVEUR : redéployer la fonction Edge `api` (nouvelle route `relay`). Addon testé hors du jeu seulement (voir
  `tools/wowsim`) : à vérifier en jeu.
  - Appli qui tourne : Import.lua `app = {on, kind = exe|sync, t}`, écrit au lancement de l'exe (`main`) et de
    GuildTool Sync (`SyncBridge.__init__`), `on` faux à leur fermeture (`Bridge.app_closed`, `Sync.quit`) ;
    `ns:AppOn()` (2 jours sans nouvelle = éteinte). `HOST` = « exe » / « sync ».
  - Import.lua aussi : `myTag` (pseudo du compte connecté), `discordDir` / `discordDirT` (annuaire du serveur Discord,
    `_discord_dir` : pseudo -> {n nom sur le serveur, id, r / rc rôle montré dans Members et sa couleur, a admin,
    o officier (membre Guild Tool officier, rôle officier choisi, rôle « Offic* » / « Admin »), own propriétaire}),
    `specPicks` (spés / Main choisies), `charTags` = pseudos annoncés en jeu (`_game_tags`) + persos partagés.
  - Identity.lua (nouveau, après Comm.lua) : joueur jamais identifié et sans l'appli -> fenêtre « Your Discord
    account » 12 s après la connexion (Later = à la prochaine connexion ; `/gt discord` la rouvre) ; pseudo vérifié
    (2-32 caractères [a-z0-9_.], jamais celui d'un officier / admin, absent de l'annuaire = 2e OK pour le garder) ;
    gardé pour le compte (`GuildToolDB.discordTag`), posé sur mes persos (`tags`), annoncé (`E`). Un pseudo réservé
    annoncé par un joueur sans l'appli est refusé à la réception. Annuaire / spés : `db.dir`, `db.specPicks`.
  - Roster : plus de note de guilde (`ns.TagFromNote` n'est plus appelé) ; `on` = connecté en jeu.
  - Members (jeu) : pastille verte (appli) / rouge (sans) devant les persos connectés ; sans l'appli : bouton de
    synchro (`r`) ; en-tête : synchro de tous les connectés sans l'appli (`R noexe`), alignée ; colonnes Main
    (Main / Main², un par joueur, menu), Specs (principale / secondaire, choix par icônes, Shockadin = Retribution,
    case vide au survol de la ligne si modifiable : officier ou mes persos / mon pseudo), Role (rôle Discord en
    couleur, couronne du propriétaire) ; tris Main, Role, Logged ; roster relu toutes les 30 s sur la page.
    Spé choisie = spé des compos en jeu (`ns:PickedSpec` dans GetUnits / UnitFor) ; Autofill.lua : Main d'abord.
  - Loots (jeu) : sous-onglets à gauche, cadre néon de la surbrillance (halo), texte de la même couleur, +30 % au
    survol / choisi ; phase au milieu (`ns:LayoutLootSub`, poussée à droite si elle touche le dernier sous-onglet,
    sans toucher le lockout / la recherche) ; lockout seulement sur Compare / History, à droite juste à gauche de la
    recherche (même place pour les deux), filtre de semaine ignoré sur les autres vues (`ns:LootWeekTab`).
  - Exe : spés choisies en jeu lues dans les SavedVariables (`_merge_game_picks` : partagées si officier / mes
    persos, sinon `gamePicks` relayées) ; persos des joueurs sans l'appli reçus en jeu envoyés au serveur
    (`_sync_relay` -> route `relay`, doc `rc_<perso>` {d, u, sp, c, l, t, by}, jamais un perso de la table chars),
    reçus (`relayChars`) et montrés dans Members (`_all_chars`, `_char_owners` via l'annuaire, `_spec_picks`,
    `_char_gone`). Textes de l'appli sans « note de guilde ».
  - Bugs trouvés par le banc de test avant le jeu : couleurs lues trop tôt dans Identity.lua (chargé avant UI.lua) ;
    barre de tri limitée à 6 séparateurs (Members en a 8 : plantage) -> un par critère.
  - `tools/wowsim/` : banc de test (fengari = Lua en JS, API WoW simulée `wow.lua`, scénarios `test_*.lua`,
    `luacheck.js`, `upvalues.js`) ; dépendances npm hors du dossier du jeu (voir l'en-tête de `run.js`).
- 2026-11-15 : v2.34.0 PUBLIÉE (release GitHub v2.34.0 sur gechar/GuildTool-releases : GuildTool.exe, GuildToolSync.exe,
  version.json (date 2026-11-15) + zip ; tag v2.34.0 ; version web publiée par deploy_web.py).
- 2026-11-11 : INFOBULLES DES TALENTS à jour (mise à jour du jeu du 7 novembre : noms, icônes et effets changés).
  - `talents_ref.py` écrit aussi `TALENT_TIPS` dans `web/talentref.js` : par n° de sort, [nom, icône, description de
    chaque rang] tirés du calculateur Wowhead Forever (texte seul). `TalentRef.lua` inchangé (l'addon prend noms et
    icônes dans le jeu).
  - Appli : `talentTip` / `talName` / `talIcon` (app.js) passent avant le cache Wowhead (`ST.spells`, data.json, gardé
    à vie et donc périmé pour les talents modifiés) ; `ensureSpells` ne demande plus les talents connus.
    `spellTip` d'un talent : nom, rang, description du rang pris (sinon du 1er), puis « Next rank: » et la suivante.
    Talents d'anciens relevés absents de la référence : toujours l'infobulle Wowhead.
  - Bislist : `BIS_TALENT_FX` aux nouvelles valeurs (ex. Conviction 2 %/rang crit + crit des sorts, Sharpened Claws
    3 %, Heart of the Wild 2 % d'intelligence, Suppression / Shadow Focus 1 %) ; talents disparus remplacés
    (Lethal Attacks, Tidal Focus, Nature's Reach, Nature's Majesty, MAGE:Precision) ; ajoutés : Arcane Mind, Mental
    Strength, Ancestral Knowledge, Living Spirit, SHAMAN:Toughness. Bonus limités à une école / une forme ignorés.
- 2026-11-10 : ARBRES DE TALENTS mis à jour depuis Wowhead Forever (`python Bridge/talents_ref.py` -> `web/talentref.js`
  + `TalentRef.lua`, même format). Mise à jour du jeu du 2026-11-07 : talents ajoutés / retirés / déplacés dans toutes
  les classes (paladin et voleur surtout, démoniste presque rien). Vérifié sur les relevés : persos relevés après la
  mise à jour 100 % à leur place (Badboi One 51/51, Owling 52/52 ; ancienne référence 20/51, 40/52) ; persos relevés
  avant : talents de l'ancienne version, mal placés jusqu'à leur prochain relevé en jeu (connexion avec l'addon).
  wsimsref.js (WoWSims) pas touché. Exe + Sync recompilés, addon repackagé (TalentRef.lua).
- 2026-11-03 : traits entre les onglets dans l'écart de 1px (`.pagetabs` gap 1px, `left: -1px`, hauteur fixe
  14px du haut / du bas) : centrés entre deux surbrillances ; nom agrandi dans son propre calque (`will-change`).
  Logs : sélecteur de phase au milieu comme Compos / Loots (`layoutLootSub` aussi pour Logs, `body.pg-logs`) ; phase
  sans log : « No logs in this phase (N in all the phases: choose ALL) » (la version web chargeait bien les 245
  reports, tous en P1, mais P2 y était choisie). Exe + Sync recompilés.
- 2026-11-03 : nom de la guilde (en haut à gauche) plus tronqué trop tôt : quand la barre manque de place, l'état
  (Last Sync) rétrécit d'abord (`.status { flex-shrink: 1000 }`), le nom ensuite. Entier jusqu'à 1200 px. Exe + Sync recompilés.
- 2026-11-03 : ONGLETS ET SOUS-BARRE DE LOOTS. Exe + Sync recompilés (pas de fonction Edge).
  - Onglets : contenu dans `.ptl` (index.html), agrandi de 30 % au survol / choisi (transform, voisins immobiles,
    padding 20px) ; fine ligne entre deux onglets (`.ptab + .ptab::before`, 30 % du haut et du bas).
  - Sous-onglets de Loots (`.vbtns`, texte dans un span) : à gauche ; choisi = cadre + néon fondu de la surbrillance,
    texte de la surbrillance ; agrandis de 30 % au survol / choisi. Ancienne règle `left: max(25% + 190px…)` retirée.
  - Lockout de Loots : seulement Compare et History (`body.lweek`), à droite juste à gauche de la recherche
    (`#navPrev` margin-left auto, `#navNext` margin-right 236px : même place pour les deux) ; `#subTitle` caché sinon.
  - Phase de Loots (`#lootPhSel`, absolue) : `layoutLootSub()` (à chaque rendu et redimensionnement) = au milieu,
    décalée à droite du dernier sous-onglet (écart 14px) sans toucher le lockout / la recherche.
  - Members : cases de spé vides aussi seulement au survol de la ligne.
- 2026-11-03 : Members, case vide de Main en pointillés seulement au survol de la ligne ; Loots, choix de la spé d'un
  Off Spec = rangée d'icônes des spés de la classe (`.eflist.osspecs`, nom et rôle en infobulle). Exe + Sync recompilés.
- 2026-11-03 : MAIN / MAIN², LARGEUR DES COLONNES DE MEMBERS, OFF SPEC AVEC SA SPÉ. Exe + Sync recompilés (pas de
  fonction Edge).
  - Members : colonne « Main » entre perso et Discord (`memberMainHtml` / `memberMainMenu`, `data-mmain`) : Main,
    Main², rien ; même droits et même partage que les spés (`set_spec_pick(name, "mn", 1|2|None)`, clé `mn` de
    `specPicks`) ; un seul Main et un seul Main² par joueur (`_char_player` : id Discord du propriétaire, sinon tag
    du roster) : retiré de ses autres persos. Critère de tri « main » (puce + titre de colonne).
  - Largeur des colonnes : `UI.mCols` (8 largeurs, `MCOLS` d'origine) -> `--mcols` sur `#page-members` ; traits
    `.mcolh` (position absolue dans `.mhead`, hors grille) visibles au survol, glisser = largeur de la colonne de
    gauche, double-clic = d'origine.
  - Autofill : pool trié Main, puis Main², puis les autres (`mainRank`), puis état de l'inscription.
  - Loots : réaction Off Spec avec sa spé (`r.spec`, déjà écrite par /tlc) : icône devant « Off Spec » (`specIcon`,
    infobulle spé + rôle) ; changement de réaction -> Off Spec = choix de la spé (`lootKindOs`, `data-lootkspec`,
    `loot_edit(..., kind, spec)`) ; ligne ajoutée à la main : liste de spé (`#lnSpec`, secondaire du perso d'abord).
    Compare : rôle de la spé principale choisi = tout ; sinon perso montré pour son Off Spec (`u.offOnly`, « OFF
    SPEC ») si un loot Off Spec ou sa spé secondaire de Members remplit un rôle choisi, avec ses seuls loots Off Spec
    de ces rôles (icône de spé devant l'objet). `osRoleOf` : chasseurs = Melee, comme le reste de Compare.
- 2026-11-03 : SPÉS CHOISIES DANS MEMBERS + SHOCKADIN + WEBHOOKS RETIRÉS. Exe + Sync recompilés (pas de fonction Edge).
  - Members, colonne Spec : case principale + case secondaire (`memberSpecsHtml`, `data-mspick` ; `data-mspec` = onglets
    de spé de talents du détail, ne pas confondre). Sans choix : principale = spé des compos (`charSpec`), secondaire =
    2e spé des talents. Propriétaire du perso ou officier (`member.officer`) : clic = menu des spés de la classe
    (`memberSpecMenu`), « From the talents » retire le choix ; une seule spé -> case vide (`.spbox.add`) à remplir.
    Icône pas reçue : initiales (`.sptx`).
  - Choix `{m, o, t}` : `set_spec_pick` (droits revérifiés) -> `data.specPicks` ; partagé par le propriétaire dans les
    données de son perso (`chars.data.sp`) et par un officier en doc `spec_<perso>` (RLS docs : officiers) ;
    `_spec_picks()` = le plus récent des deux -> `ST.specPicks`. La principale passe avant tout dans `charSpec` /
    `unitFor` (compos, autofill, buffs) et Import.lua ; menu de spé d'une case de compo : MS / OS en tête ; clic droit
    de la liste des compos : principale partagée si permis.
  - Shockadin (paladin) : `SPEC_EXTRA`, `classSpecs`, `baseSpec` (data.js) / `base_spec` (app.py) : un Retribution
    pour rôle, buffs, Raid-Helper et l'addon (Import.lua écrit Retribution), icône Holy Shock (`specIcon`, `u.sk`).
    Détecté quand la spé de talents a Holy Shock ET Consecrated Ground (`isShockadin` / `_shockadin`, rang `r` > 0).
    La Bislist garde son Shockadin à elle (rôle Healer, bis.js).
  - Webhooks retirés (Settings, `check_webhook`, `remote.post_webhook`) : les compos partent seulement par le bot du
    serveur de la guilde (`post_discord` -> route « post ») ; hors guilde : message pour se connecter.
- 2026-11-02 : SETTINGS > SOCIAL, LÉGENDE DES NOTES dans la description en haut du cadre (`socLegend()` sous le texte
  d'aide, `.soclgs`) au lieu de l'infobulle des étoiles et du titre « Score ». Exe + Sync recompilés (pas de fonction Edge).
- 2026-11-02 : DONNÉES SORTANTES (QUOTA SUPABASE) + ÉTOILES. Exe + Sync recompilés (pas de fonction Edge).
  - Défaut corrigé : la fenêtre de recouvrement de 2 min (`marks.docs/chars - 120`) retéléchargeait à chaque appel
    direct les derniers docs / persos avec leurs données (ex. un perso de 11 Ko toutes les 30 s, sans fin).
    `cloud.pull_docs(since, known)` / `pull_chars(since, known)` : d'abord `id,t` (`name,t`) seuls, puis les données des
    seuls nouveaux (`id=in.(…)`, plus de 40 : tout d'un coup) ; docs déjà reçus renvoyés en `(t, None)` (sautés par
    `seen`). Mesuré au repos : persos 3,2 Ko -> 40 octets par appel, mêmes résultats qu'avant (premier Sync compris).
  - `_http` : `Accept-Encoding: gzip` (Supabase compresse, JSON ~5x plus petit), décompressé si `Content-Encoding`
    gzip + octets 1F 8B (`GZ_MAGIC`) ; fichiers .gz du stockage intacts (pas de Content-Encoding) ; navigateur (web) :
    en-tête interdit, il compresse / décompresse lui-même.
  - Sync : direct seulement jeu lancé (`wow_running()`, processus wow*.exe relu toutes les 10 s), toutes les 30 s
    (`LIVE_GAP`), complet toutes les 60 s (`FULL_GAP`) au lieu de 10 / 30 s ; jeu qui démarre : direct tout de suite ;
    jeu fermé : seulement le Get de chaque heure et le Push des SavedVariables (live du Push seulement si enregistrées,
    bouton, ou jeu lancé).
  - Estimation (8 h de PC / jour, 16 relogs) : avant ~2 Go / mois par joueur avec Sync ; après < 100 Mo.
  - Settings > Social : sans note, 3 étoiles affichées (compte comme 3) ; couleur par note (1-2 rouge `--evred`, 3 jaune,
    4-5 vert `--evgreen`), opacité 2 et 4 : .8, 3 : .6, pleine au survol (`.stars.sc1..5`, légende aussi).
- 2026-11-02 : CASES DU CALENDRIER. Exe + Sync recompilés (pas de fonction Edge).
  - `dayEvOrder` : Main Raids d'abord (case et menu du survol), puis à l'heure, puis id.
  - Case : tous les events dans `.evs` (heure grisée `.dt` puis titre `.dl`, comme le menu du survol, en permanence) ;
    plus de 4 : « +x events ⇩ » en haut à droite (`.dmore`) et liste qui défile, barre toujours visible (`.evs.over`).
  - Survol : plus d'éclairage de tout le lockout (`lockhl` retiré) ; la case survolée garde son fond et prend le néon
    des infobulles, moitié moins lumineux et plus étendu (z-index 5).
- 2026-11-02 : VERSION WEB, RAPPEL DES DONNÉES DU JEU (webapp/shim.js seulement, exe inchangé).
  - `staleGate()` : dossier lié sans accès, ou copie importée relue il y a plus de 24 h (`files.t`) -> fenêtre « Game
    data out of date » avec un gros bouton Update (une fois par visite, « Later » ; vérifié 1,5 s après le démarrage
    puis chaque minute, seulement quand aucune autre fenêtre `.gate` n'est ouverte). Pas pour GuildTool Sync.
  - Update : lié = `requestPermission` sur le même dossier (rien à choisir) ; importé = fenêtre de choix du dossier
    ouverte directement (le navigateur ne donne jamais le chemin complet, seulement le nom : relecture sans demander
    impossible). « Change Path » (surligné au survol) : nom du dernier dossier + bouton Browse… (autre dossier, même mode).
- 2026-11-01 : CALENDRIER SANS DÉFILEMENT HORIZONTAL, LARGEUR LIMITÉE. Exe + Sync recompilés (pas de fonction Edge).
  - La marge de -1 px des cases dépassait d'1 px à droite (barre horizontale, Maj + molette) : dernière case de chaque
    semaine sans marge + `overflow-x: hidden` sur `.calweeks`.
  - `calFit()` (rendu + redimensionnement) : hauteur des semaines (5 visibles) et `max-width` du calendrier pour des
    cases de `CAL_RATIO` = 1,6 de large pour 1 de haut au plus, calendrier centré ; garde la même semaine en haut quand
    la hauteur change.
- 2026-11-01 : SÉLECTEURS DE PHASE, LOGS, ICÔNES D'OBJETS. Exe + Sync recompilés (pas de fonction Edge à redéployer).
  - Cases de phase : texte dans un `<span>` rogné à la hauteur des capitales (`text-box: trim-both cap alphabetic`) puis
    centré par le flex (centrage exact, web et exe) ; « P1 »… plus grand (16 px dans la sous-barre), « ALL » (classe
    `all`) garde sa taille.
  - Logs : sélecteur de phase dans la sous-barre (même `#lootPhSel` que Loots, `data-logsph` sur l'onglet Logs) ;
    bouton Refresh à droite, juste avant le lien Warcraft Logs. Onglet Logs placé entre Assigns et Members.
  - Members et Loots : clic sur l'icône d'un objet (`ITEM_ICON_SEL` dans app.js : stuff, historique RCLC, sets, lignes
    de loots) = `open_url` de https://www.wowhead.com/forever/item=ID (exe : navigateur par défaut ; web : nouvel
    onglet). Pas dans la Bislist (clic = choisir l'objet).
- 2026-11-01 : CALENDRIER, PHASES, LOOTS, BISLIST PAR PHASE + WOWSIMS. Exe + Sync recompilés, fonction Edge à REDÉPLOYER.
  - Calendrier : ordre des events d'un jour identique dans la case et dans le menu du survol (`dayEvOrder` : heure,
    puis Main Raid à la même heure, puis id). Archivés (`march` / `carch`) : seulement sans fond, barre de gauche de
    la même couleur que les autres (Main / commu, compo publiée…).
  - Sélecteurs de phase : Raid Comps aussi en cases (`phaseBtns`, sans ALL ; plus de « Phase » ni de roulette de
    chiffres) ; cases plus grandes dans Loots et Comps ; texte centré (inline-flex, l'exe le décalait) ; 2e case de
    chaque côté à opacité .5.
  - Loots : sous-onglets Tables > Wishlist > Bislist > Compare > History.
  - Bislist : sets propres à chaque phase (`ph` {phase: [sets]} dans le doc bis_*, phase = sélecteur de Loots, ALL =
    phase de la guilde ; phase sans sets = ceux de la phase précédente, sinon les anciens `sets`, copiés au 1er
    changement) ; sets renommables (✎, `c: true`, rangés après les Bis qui gardent Bis / Bis 2…) ; bouton
    Import / Export = JSON WoWSims (wowsims.com/forever) : `player.equipment.items` (17 cases, ordre `WS_SLOTS`),
    `player.talentsString` (un chiffre par talent dans l'ordre des arbres de WoWSims : `web/wsimsref.js`, généré par
    `Bridge/wsims_talents.py` depuis github.com/wowsims/forever) ; import : talents de la spé pour le 1er set, sinon
    talents propres au set. ATTENTION : talentref.js (Wowhead) est en retard sur Forever (talents déplacés / nouveaux
    chez WoWSims) : les talents importés absents de talentref.js ne s'affichent pas dans le calculateur.
  - app.py `bis_save` garde `ph` et `c` ; `_bis_tip` lit les sets de la phase de la guilde. Fonction serveur `bis` :
    garde `ph` (limite 200 ko).

## Version web (depuis le 2026-10-28)
- Contourne Smart App Control et sert sur Mac / Linux : les mêmes fichiers que l'exe, rien à mettre à jour côté joueur.
  L'appli Python (`app.py`, `cloud.py`, `remote.py`, `luaio.py`) tourne TELLE QUELLE dans le navigateur (Pyodide 0.27.7,
  Python 3.12, + Pillow, depuis cdn.jsdelivr.net), dans un Web Worker ; l'interface est `Bridge/web` sans changement.
- `Bridge/webapp/` : `webrt.py` (remplace pywebview : module `webview` factice, `urlopen` -> XMLHttpRequest synchrone
  sans User-Agent, threads / Timer -> setTimeout, session sans DPAPI, pas de mise à jour d'exe, clé Raid-Helper LOCALE
  impossible : Raid-Helper refuse les requêtes des sites -> clé de la guilde gardée par le serveur obligatoire),
  `worker.js` (Pyodide, fichiers, file d'appels), `shim.js` (`window.pywebview.api` = appels au Worker, dialogues de
  fichiers, connexion par redirection, pastille du dossier du jeu en bas à gauche), `shim.css`.
- Fichiers : `/appdata` = %APPDATA%\GuildTool de l'exe, `/wow` = copie utile du dossier du jeu (SavedVariables
  GuildTool / RCLootCouncil, dossiers comptes / serveurs / persos, .toc de l'addon, `.git`, liste des images en
  fichiers vides) ; les deux gardés dans IndexedDB (IDBFS). Fichiers de l'addon écrits par l'appli (Import.lua,
  textures) repérés par leur date (`ws.known` / `ws.pending`, `/appdata/web_state.json`).
- Dossier du jeu, deux façons (fenêtre ouverte par `pick_wow_folder`) :
  - LIÉ (Chrome / Edge, File System Access) : lu et écrit directement, poignée gardée (IndexedDB « guildtool-web »),
    accès redemandé à chaque visite (« Autoriser l'accès à … ») sauf « Autoriser à chaque visite ». SavedVariables
    relues quand le jeu les réécrit. Addon installé / mis à jour depuis le site (`addon/GuildTool.zip`).
    Chrome / Edge REFUSENT tout dossier sous C:\Program Files (liste noire de Chromium) : dossier du jeu par défaut.
  - COPIE IMPORTÉE (tous navigateurs, <input webkitdirectory>) : relue avec « Importer de nouveau » ; changements
    pour l'addon téléchargés (« Télécharger Import.lua », ou GuildTool.zip s'il y a des images) à recopier dans
    Interface\AddOns\GuildTool ; lien « Addon x.y.z » si l'addon manque ou est plus ancien.
- Connexion Discord : la page part vers Supabase (`web_login_start`, vérificateur PKCE dans sessionStorage) et revient
  avec `?code=` (`web_login_finish`). L'ADRESSE DU SITE doit être dans Supabase > Authentication > URL Configuration >
  Redirect URLs. Un seul onglet à la fois (Web Locks).
- Fabriquer : `python Bridge/package_addon.py && python Bridge/build_web.py` -> `Cloud/web` (ignoré par git, ~10 Mo :
  interface, Python, addon ; scripts versionnés `?v=<build>`, page en noindex).
- Publier : `python Bridge/deploy_web.py` -> GitHub Pages du dépôt public `gechar/GuildTool-releases`, branche
  `gh-pages`, dossier au nom aléatoire : https://gechar.github.io/GuildTool-releases/app-6b0251dfd276/ (lien seul : rien
  ne pointe dessus, robots.txt + noindex ; visible quand même par qui parcourt la branche gh-pages du dépôt public).
  Copie de travail hors du dossier du jeu : `C:\Users\Gabriel\dev\GuildTool-web`. Pages activé une fois (Settings >
  Pages > branche gh-pages, dossier /).
- Tests (scratchpad de la session du 2026-10-28, `webtest/`) : serveur local + Edge (DevTools) et Firefox (BiDi).

## GuildTool Sync (depuis le 2026-10-28, v2.34.0)
- Pour jouer avec la version web SANS dossier du jeu (Chrome / Edge refusent C:\Program Files, Firefox n'a que la copie
  importée). Petit exe avec fenêtre (style de l'exe, `sync.html` + `syncui/`) et icône près de l'horloge :
  `Bridge/sync.py` -> `GuildToolSync.exe` (release). Push Sync = SavedVariables (si contenu changé) + mes changements
  (`live`) ; Get Sync = `sync()` (events, guilde, Import.lua). Automatique à chaque enregistrement des SavedVariables.
- Fait tourner `app.py` sans interface (`SyncBridge`) : SavedVariables relues (3 s), direct (`live` 10 s, complet 30 s),
  Sync au lancement puis toutes les `autoSyncMinutes` (60 min par défaut, 15 min minimum), Import.lua / images écrits,
  inscriptions et droits demandés en jeu exécutés, addon mis à jour (`update_addon`), pas de présence « Online ».
- Envoie les données du jeu (`Bridge/gamesync.py`) dans le stockage PERSONNEL du joueur (bucket privé `personal`,
  dossier = son id Supabase, lu / écrit par lui seul : migration `20261028000000_personal.sql`) : `game/manifest.json`
  (`files` {chemin: date ms}, `dirs`, `t`) + un `game/f/<sha1>.gz` par fichier (SavedVariables GuildTool /
  RCLootCouncil / RaidPlanner de chaque compte, .toc de l'addon). Seuls les fichiers changés sont renvoyés ; dernier
  envoi gardé dans `APPDATA\GuildTool\sync.json` (`sent`, et `autostart`).
- Même dossier de données que l'exe (réglages, session Discord) : EN PAUSE tant que l'exe est ouvert (verrou
  `Local\GuildToolApp`), repris à sa fermeture (relit tout). Une seule instance (`Local\GuildToolSync`).
- Dossier du jeu : celui de l'exe, sinon trouvé seul (`find_wow` : Battle.net, Program Files, X:\World of Warcraft ;
  version qui contient Guild Tool, `_forever_` d'abord), sinon menu « Dossier du jeu » (dialogue de Windows).
- Menu (FR / EN selon Windows) : état, Ouvrir Guild Tool (site), Synchroniser, connexion Discord (navigateur, comme
  l'exe), Guilde, Dossier du jeu, Lancer avec Windows (activé au 1er lancement, HKCU\...\Run, `--startup` = sans
  bulle), Mettre à jour (`GuildToolSync.exe` des releases, même `self_update` que l'exe), Se déconnecter, Quitter.
- Version web, mode « cloud » (3e choix de la fenêtre du dossier, choisi d'office si rien n'est choisi et que des
  données existent) : `webrt.cloud_pull` -> `gamesync.pull` refait `/wow` (index `.gtsync.json`), relu toutes les 20 s
  (`tick` du Worker) ; rien n'est recopié vers le jeu (GuildTool Sync s'en charge) et le site ne fait pas les
  inscriptions / droits demandés en jeu (`_process_queue` / `_process_grants` inactifs en mode cloud).
- Compiler : `python -m PyInstaller --noconfirm --onefile --windowed --name GuildToolSync --icon <Bridge>\icon.ico
  --add-data "<Bridge>\web;web" --add-data "<Bridge>\syncui;syncui" --add-data "<Bridge>\sync.html;."
  --add-data "<Bridge>\cloud.json;." --add-data "<Bridge>\icon.ico;."
  --hidden-import pystray._win32 --exclude-module numpy --distpath <GuildTool>\Cloud\public
  --workpath %TEMP%
pbuild_sync --specpath %TEMP%
pbuild_sync <Bridge>\sync.py` (pystray installé par pip).
  Release : joindre `GuildToolSync.exe` à côté de `GuildTool.exe` (lien du site : releases/latest/download).

## Git / GitHub
- Dépôt privé https://github.com/gechar/GuildTool (branche `main`), dossier GuildTool seul ; auteur des commits
  « Badboi » avec l'adresse noreply GitHub (config locale du dépôt).
- Pas dans le dépôt (`.gitignore`) : exe et zip compilés, `Import.lua` (données de la guilde), images de `media/` écrites
  par l'exe (seules celles de `package_addon.py` + `media/specs/` sont suivies). Fins de ligne gardées telles quelles
  (`.gitattributes`).
- Versions publiques de l'exe : dépôt public `gechar/GuildTool-releases` (releases seulement, pas de code).
- Après chaque lot de modifications : commit (message en français, version en tête) + push ; à chaque version publiée,
  tag `vX.Y.Z`. Revenir en arrière : `git log --oneline`, `git diff <commit>`, `git checkout <commit> -- fichier`
  (un fichier) ou `git revert <commit>` (annule un commit en gardant l'historique).
- Git et GitHub CLI installés (winget) : `C:\Program Files\Git\cmd\git.exe`, `C:\Program Files\GitHub CLI\gh.exe`.
- Base git HORS du dossier du jeu (depuis le 2026-10-18, `git init --separate-git-dir`) : `C:\Users\Gabriel\dev\GuildTool.git`.
  Dans GuildTool, `.git` est un simple fichier pointeur (« gitdir: … ») : ne pas le supprimer, ni le dossier de dev.
  Raison : l'agent Battle.net vérifie tout `_classic_beta_` et échouait sur les objets git en lecture seule (bouton
  Update de WoW Classic Beta en boucle) ; détail dans `BATTLENET_GIT_ISSUE.md`. L'exe reconnaît toujours le dossier
  de développement (`os.path.exists(.git)`, pas de mise à jour automatique de l'addon ici) ; le zip ne prend pas `.git`.

## Compiler (à chaque modification de l'exe, depuis le 2026-10-24)
- `Bridge/dist` n'est plus utilisé. Avant de compiler : copier `Cloud\public\GuildTool.exe` dans
  `Cloud\public\versions\GuildTool_<version>_<date>_<heure>.exe` (ignoré par git).
- EXE UNIQUE depuis le 2026-11-25 (point d'entrée `sync.py`, plus `app.py`). Arrêter GuildTool / GuildToolSync, puis
  compiler directement dans `Cloud\public` (chemins ABSOLUS : PyInstaller résout `--add-data` depuis `--specpath`) :
  `python -m PyInstaller --noconfirm --onefile --windowed --name GuildTool --icon <Bridge>\icon.ico --add-data "<Bridge>\web;web"
  --add-data "<Bridge>\syncui;syncui" --add-data "<Bridge>\sync.html;." --add-data "<Bridge>\cloud.json;."
  --add-data "<Bridge>\icon.ico;." --hidden-import pystray._win32 --exclude-module numpy --distpath <GuildTool>\Cloud\public
  --workpath %TEMP%\rpbuild_one --specpath %TEMP%\rpbuild_one <Bridge>\sync.py`, puis copier `GuildTool.exe` en
  `GuildToolSync.exe` (anciennes installations : leur mise à jour télécharge ce nom) et relancer `GuildTool.exe --startup`.
- Puis `python Bridge/package_addon.py` (zip) et `Cloud/public/version.json` (version + date) ; fonction Edge à
  redéployer seulement si `Cloud/supabase/functions/api/index.ts` a changé.
- Version web : `python Bridge/build_web.py` (après le zip) puis publier `Cloud/web`.
- Release : GuildTool.exe, GuildToolSync.exe (copie), version.json, GuildTool.zip.

## Vérifier
- Lua : `node upvalues.js fichier.lua` (luaparse) ; le jeu ne peut être testé que par l'utilisateur (nouveau fichier = redémarrer le jeu).
- Python : `python -m py_compile`, lancer `python Bridge/sync.py --debug` (exe unique ; `app.py` seul : appli sans icône).
- Addon hors du jeu : `tools/wowsim` (voir l'en-tête de `run.js`).
