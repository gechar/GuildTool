-- GuildTool : traduction française (option « Français » des Settings, partagée avec l'exe)
-- L'interface est écrite en anglais ; ns.L("texte", a, b) renvoie la version française si elle est choisie ({0}, {1} = paramètres).
local _, ns = ...

local FR = {
    -- fenêtre, pages
    ["Date"] = "Date", ["No loot attributed yet: use /tlc in game during the raid."] = "Aucun loot attribué : utilise /tlc en jeu pendant le raid.",
    ["Add item"] = "Ajouter", ["List/Tab opac/blur"] = "Liste/Onglets opac./flou", ["Members Background opac/blur"] = "Fond de Members opac./flou",
    ["Members custom background"] = "Fonds personnalisés de Members", ["none"] = "aucune", ["Char details opac/blur"] = "Détails perso opac./flou",
    ["Members, character details: opacity and blur of the frames of the talents and of the attendance."] = "Members, détail des persos : opacité et flou des cadres des talents et de la présence.", ["Full screen map"] = "Carte en plein écran", ["Exit full screen"] = "Quitter le plein écran",
    ["Attendance"] = "Présence", ["20-player raids: this character (all his characters)"] = "Raids 20 : ce perso (tous ses persos)",
    ["Hide picture"] = "Cacher l'image", ["Talent background"] = "Fond des talents", ["User custom image opacity"] = "Opacité des images des joueurs",
    ["Compare looting"] = "Comparer les loots", ["Push · {0}"] = "Push · {0}", ["Everyone received it."] = "Tout le monde l'a reçu.", ["{0} player(s) did not receive it:"] = "{0} joueur(s) ne l'ont pas reçu :", ["Items"] = "Objets", ["Players: name, name, …"] = "Joueurs : pseudo, pseudo, …", ["Search an item"] = "Chercher un objet", ["Type"] = "Type", ["Cloth"] = "Tissu", ["Leather"] = "Cuir", ["Mail"] = "Mailles", ["Plate"] = "Plaques", ["Cloak"] = "Cape", ["Shield"] = "Bouclier", ["One-Handed Axes"] = "Haches à une main", ["Two-Handed Axes"] = "Haches à deux mains", ["One-Handed Maces"] = "Masses à une main", ["Two-Handed Maces"] = "Masses à deux mains", ["One-Handed Swords"] = "Épées à une main", ["Two-Handed Swords"] = "Épées à deux mains", ["Daggers"] = "Dagues", ["Fist Weapons"] = "Armes de pugilat", ["Polearms"] = "Armes d'hast", ["Staves"] = "Bâtons", ["Bows"] = "Arcs", ["Guns"] = "Armes à feu", ["Crossbows"] = "Arbalètes", ["Wands"] = "Baguettes", ["Thrown"] = "Armes de jet", ["Add an attribution by hand"] = "Ajouter une attribution à la main", ["Shift + click an item (or its ID + Enter)"] = "Maj + clic sur un objet (ou son n° + Entrée)", ["Choose an item and a character."] = "Choisis un objet et un perso.", ["Double-click to change the roll"] = "Double-clic pour changer le roll", ["No item found."] = "Aucun objet trouvé.", ["Cancel"] = "Annuler", ["Default settings"] = "Réglages par défaut", ["Publish guild settings"] = "Publier pour la guilde",
    ["Admin"] = "Admin", ["Loot window settings"] = "Réglages de la fenêtre de loot",
    ["Trade window size"] = "Taille de la fenêtre d'échange", ["Show the reaction lists to everyone"] = "Listes de réactions visibles par tous",
    ["Off: each player only sees his own reaction (the officers see everything)."] = "Désactivé : chaque joueur ne voit que sa réaction (les officiers voient tout).", ["History"] = "Historique", ["No second spec detected."] = "Aucune 2e spé relevée.", ["Other"] = "Autre", ["View by :"] = "Vue par :", ["No Discord name"] = "Sans nom Discord", ["Boss"] = "Boss", ["Trash"] = "Trash", ["{0} items"] = "{0} objets",
    ["All roles"] = "Tous les rôles", ["All classes"] = "Toutes les classes", ["No raid in this phase."] = "Aucun raid dans cette phase.",
    ["Not traded color"] = "Couleur des objets pas échangés", ["Not traded opacity"] = "Opacité des objets pas échangés",
    ["Not traded yet"] = "Pas encore échangés", ["Trade"] = "Échanger", ["Every attributed item has been traded."] = "Tous les objets attribués ont été échangés.",
    ["Forget (the attribution stays in the database)"] = "Oublier (l'attribution reste dans la base)", ["All lockouts"] = "Tous les lockouts", ["Role"] = "Rôle", ["Raids"] = "Raids",
    ["{0} raids · {1} loots"] = "{0} raids · {1} loots", ["No character with this role."] = "Aucun perso avec ce rôle.", ["Compos"] = "Compos", ["Reload the interface (/reload)"] = "Recharger l'interface (/reload)",
    ["Indicator bar opacity"] = "Opacité de la barre d'indicateur", ["Item bars: dark / light"] = "Barres des objets : sombre / clair",
    ["Item bars opacity"] = "Opacité des barres des objets", ["Item bars blurred"] = "Barres des objets floutées",
    ["Item bars size"] = "Taille des barres des objets", ["Names text size"] = "Taille des noms", ["Received by"] = "Reçu par",
    ["Nobody yet."] = "Personne pour l'instant.", ["See"] = "Voir", ["Loot Council has been pushed"] = "Le Loot Council a été envoyé", ["Off Spec"] = "Off Spec", ["Background image"] = "Image de fond",
    ["Background opacity"] = "Opacité du fond", ["Bars opacity"] = "Opacité des barres", ["Columns opacity"] = "Opacité des colonnes",
    ["Loot window appearance"] = "Apparence de la fenêtre de loot", ["All"] = "Tout", ["View"] = "Vue", ["Add {0}"] = "Ajouter {0}", ["Remove from the list"] = "Retirer de la liste", ["Disenchant"] = "Désenchanter",
    ["Vendor"] = "Vendre", ["Back"] = "Retour", ["No enchanter in the raid"] = "Aucun enchanteur dans le raid", ["Loots"] = "Loots",
    ["All dates"] = "Toutes les dates", ["Same roll: {0}"] = "Même roll : {0}", ["Nobody else"] = "Personne d'autre",
    ["Double-click to give it to another character"] = "Double-clic pour le donner à un autre perso",
    ["Attributed loots of the guild · double-click a name to change it"] = "Loots attribués de la guilde · double-clic sur un nom pour le changer",
    ["Loot distribution"] = "Distribution du loot", ["Scan"] = "Scan", ["Reactions open"] = "Réactions ouvertes", ["Reactions closed"] = "Réactions fermées",
    ["Off"] = "Off", ["{0} item(s)"] = "{0} objet(s)", ["not in a group: nothing is sent"] = "pas en groupe : rien n'est envoyé", ["note"] = "note",
    ["Attrib"] = "Attribuer", ["Roll"] = "Roll", ["Remove"] = "Retirer", ["Pass"] = "Passer", ["traded"] = "échangé", ["click to trade"] = "clic pour échanger",
    ["not traded yet"] = "pas encore échangé", ["Officer colors"] = "Couleurs des officiers", ["{0} is too far to trade."] = "{0} est trop loin pour échanger.",
    ["No tradeable raid loot yet. Items with the blue « You may trade this item… » line appear here."] = "Aucun loot échangeable pour l'instant. Les objets avec la ligne bleue « Vous pouvez échanger cet objet… » apparaissent ici.",
    ["Pending"] = "En attente", ["Updates"] = "Modifs", ["Addon"] = "Addon", ["Pending Updates"] = "Modifications en attente",
    ["Add rolls"] = "Ajouter les jets", ["Hold and drag: window height"] = "Maintenir et glisser : hauteur de la fenêtre",
    ["Not a softres.it CSV export."] = "Ce n'est pas un export CSV de softres.it.", ["Paste CSV"] = "Coller le CSV", ["{0} reserves"] = "{0} réservations",
    ["Paste the CSV export of softres.it here (Ctrl+V)."] = "Colle ici l'export CSV de softres.it (Ctrl+V).",    ["Click: open ({0})"] = "Clic : ouvrir ({0})", ["Shift + click: loot council (/tlc)"] = "Maj + clic : loot council (/tlc)",
    ["Alt + click: tradeable loots (/tlc trade)"] = "Alt + clic : loots échangeables (/tlc trade)", ["Drag: move"] = "Glisser : déplacer",
    ["Talents not read yet: this player has not logged in with Guild Tool."] = "Talents pas encore relevés : ce joueur ne s'est pas connecté avec Guild Tool.",
    ["Color of the bars (tab bar, indicator bar of each tab) and of the buttons. The window background keeps its color. Applies after /reload."] = "Couleur des barres (barre d'onglets, barre indicateur de chaque onglet) et des boutons. Le fond de la fenêtre garde sa couleur. Appliquée après /reload.",
    ["Appearance of this tab"] = "Apparence de cet onglet", ["Only this tab · general settings: Settings"] = "Cet onglet seulement · réglages généraux : Paramètres",
    ["Opacity of the window background image in this tab only."] = "Opacité de l'image de fond de la fenêtre, dans cet onglet seulement.",
    ["Opacity and blur of the tab bar (and of the list of this tab) in this tab only."] = "Opacité et flou de la barre d'onglets (et de la liste de cet onglet), dans cet onglet seulement.",
    ["Custom Background opac/blur"] = "Fond perso opac./flou", ["List opac/blur"] = "Liste opac./flou",
    ["Opacity and blur of the background picture of a character (Members, character details)."] = "Opacité et flou de l'image de fond d'un perso (Members, détail du perso).",
    ["Opacity and blur of the item lines (History), of the raid and boss bars (Boss) and of the player frames (Player)."] = "Opacité et flou des lignes d'objets (History), des barres de raid et de boss (Boss) et des cadres de joueurs (Player).",
    ["In the Assigns tab, the window background becomes the image of the raid instead of the general background. The placement of the image is edited in Guild Tool."] = "Dans l'onglet Assigns, le fond de la fenêtre devient l'image du raid au lieu du fond général. Le placement de l'image se règle dans Guild Tool.",
    ["Temporary officers"] = "Officiers temporaires", ["Add a member..."] = "Ajouter un membre...", ["Reload to send"] = "Recharger pour envoyer",
    ["Removal pending"] = "Retrait en attente", ["Give the officer rights"] = "Donner les droits d'officier", ["Remove the officer rights"] = "Retirer les droits d'officier",
    ["Pending changes are sent by Guild Tool after /reload."] = "Les modifications en attente sont envoyées par Guild Tool après /reload.",
    ["Changes are sent by Guild Tool after /reload; the most recent change wins."] = "Les modifications sont envoyées par Guild Tool après /reload ; la plus récente l'emporte.",
    ["Officer rights given by an officer (on top of the Discord officer role). Sent by Guild Tool after /reload; the most recent change wins."] = "Droits d'officier donnés par un officier (en plus du rôle officier Discord). Envoyés par Guild Tool après /reload ; la modification la plus récente l'emporte.",
    ["Addon Updates"] = "Modifications reçues (addon)", ["Nothing yet."] = "Rien pour l'instant.", ["Raid comps"] = "Compos",
    ["Appearance"] = "Apparence", ["Reaction"] = "Réaction", ["Minimap"] = "Mini-carte",
    ["Calendar"] = "Calendrier", ["Raid Comps"] = "Compos", ["Assigns"] = "Assigns", ["Members"] = "Membres", ["Settings"] = "Paramètres",
    ["Today"] = "Aujourd'hui", ["Absence"] = "Absence", ["Confirm"] = "Valider", ["Scale"] = "Échelle", ["Min lvl"] = "Niv min",
    ["Phase · scroll or click to change"] = "Phase · molette ou clic pour changer",
    ["Bridge data {0}"] = "Données du pont {0}", ["No bridge data yet: run Guild Tool"] = "Pas encore de données : lance Guild Tool",
    ["{0} event(s) this lockout week · click a comp's background to select it"] = "{0} event(s) ce lockout · clic sur le fond d'une compo pour la sélectionner",
    ["No event this lockout week"] = "Aucun event ce lockout",
    ["Shading = lockouts (Wednesday to Tuesday) · click the month to jump · click a day to plan its lockout"] = "Teinte = lockouts (mercredi à mardi) · clique sur le mois pour changer · clic sur un jour pour planifier son lockout",
    ["Guild members"] = "Membres de la guilde",
    ["Professions and gear come from members who use Guild Tool · loot from RCLootCouncil"] = "Métiers et équipement viennent des membres qui utilisent Guild Tool · loot de RCLootCouncil",
    ["Click the title to choose a comp (wheel: next / previous) · click a name to change it"] = "Clique sur le titre pour choisir une compo (molette : suivante / précédente) · clic sur un nom pour le changer",
    ["Level {0}+"] = "Niveau {0}+", ["Ctrl+C, then paste it in Discord. Esc to close."] = "Ctrl+C, puis colle-le dans Discord. Échap pour fermer.",
    -- compos
    ["No event"] = "Aucun event", ["Empty"] = "Vide", ["Group"] = "Groupe", ["Locked"] = "Verrouillé", ["New comp"] = "Nouvelle compo",
    ["Not signed for that event"] = "Pas inscrit à cet event", ["Assigns of this comp"] = "Assigns de cette compo",
    ["Click again to empty this comp"] = "Clique encore pour vider cette compo", ["Reset: remove every character from this comp"] = "Réinitialiser : retire tous les persos de cette compo",
    ["Tank"] = "Tank", ["Healer"] = "Heal", ["Melee"] = "Mêlée", ["Ranged"] = "Distance",
    ["Signed"] = "Inscrits", ["Rest"] = "Reste", ["Sort priority · drag to reorder"] = "Priorité de tri · glisser pour réordonner",
    ["Spec"] = "Spé", ["Class"] = "Classe", ["Player"] = "Joueur", ["A-Z"] = "A-Z", ["Level"] = "Niveau",
    ["Unknown spec"] = "Spé inconnue", ["Unknown"] = "Inconnu", ["No Discord tag"] = "Sans tag Discord",
    ["Warrior"] = "Guerrier", ["Paladin"] = "Paladin", ["Druid"] = "Druide", ["Priest"] = "Prêtre", ["Shaman"] = "Chaman",
    ["Rogue"] = "Voleur", ["Hunter"] = "Chasseur", ["Mage"] = "Mage", ["Warlock"] = "Démoniste",
    ["Autofill"] = "Remplir", ["Clear"] = "Vider", ["Replace?"] = "Remplacer ?", ["Confirm?"] = "Confirmer ?", ["Scan guild"] = "Scanner",
    ["Fill the selected comp (or every comp of the week linked to an event) with its sign-ups"] = "Remplit la compo sélectionnée (ou toutes celles de la semaine liées à un event) avec ses inscrits",
    ["Empty the selected comp, or every comp of the week"] = "Vide la compo sélectionnée, ou toutes celles de la semaine",
    ["Already in {0} with {1}"] = "Déjà dans {0} avec {1}", ["already in {0}"] = "déjà dans {0}",
    ["Selected: {0} · {1}"] = "Sélection : {0} · {1}", ["All events of the week"] = "Tous les events de la semaine",
    ["locked"] = "verrouillé", ["Unlinked"] = "Non lié", ["Tentative"] = "Peut-être", ["Late"] = "En retard", ["Bench"] = "Banc", ["no spec"] = "sans spé",
    ["No other level {0}+ in the guild roster."] = "Aucun autre niveau {0}+ dans le roster de guilde.",
    ["No Raid-Helper event this lockout week."] = "Aucun event Raid-Helper ce lockout.",
    ["No sign-ups left. Link a comp to an event (arrow next to its title) to see its sign-ups."] = "Plus d'inscrits. Lie une compo à un event (flèche à côté du titre) pour voir ses inscrits.",
    -- members
    ["{0} characters · {1} with Guild Tool data"] = "{0} persos · {1} avec des données Guild Tool",
    ["Character"] = "Personnage", ["Discord"] = "Discord", ["Specs"] = "Spés", ["Professions"] = "Métiers",
    ["Last known gear"] = "Dernier équipement connu", ["Loot history (RCLootCouncil)"] = "Historique de loot (RCLootCouncil)",
    ["Updated {0}"] = "Mis à jour {0}", ["No gear data yet: this player has not logged in with Guild Tool."] = "Pas encore d'équipement : ce joueur ne s'est pas connecté avec Guild Tool.",
    ["No loot recorded for this character."] = "Aucun loot enregistré pour ce perso.", ["RCLootCouncil is not installed or has no history yet."] = "RCLootCouncil n'est pas installé ou n'a pas encore d'historique.",
    -- paramètres
    ["Appearance"] = "Apparence", ["Français"] = "Français", ["Translate the interface (exe and addon) into French."] = "Traduit l'interface (exe et addon) en français.",
    ["Comp images"] = "Images des compos", ["Opacity of the raid image behind each comp."] = "Opacité de l'image du raid derrière chaque compo.",
    ["List glass"] = "Verre de la liste", ["Translucency and blur of the character list (Raid Comps)."] = "Transparence et flou de la liste des persos (Compos).",
    ["Base color"] = "Couleur de base", ["The other shades (bars, panels, slots, borders) are derived from it. Applies after /reload."] = "Les autres teintes (barres, panneaux, cases, bordures) en sont dérivées. Appliqué après /reload.",
    ["Default color"] = "Couleur par défaut", ["Lockouts"] = "Lockouts", ["Default colors"] = "Couleurs par défaut",
    ["Alternate lockout weeks in the calendar (Wednesday to Tuesday)."] = "Alternance des semaines de lockout dans le calendrier (mercredi à mardi).",
    ["Background opacity"] = "Opacité du fond", ["Background"] = "Fond",
    ["Opacity of the window background image. The image itself is chosen in Guild Tool (Settings)."] = "Opacité de l'image de fond de la fenêtre. L'image se choisit dans Guild Tool (Paramètres).",
    ["Phases, raids, assign tabs and the background image are edited in Guild Tool."] = "Phases, raids, onglets d'assigns et image de fond se modifient dans Guild Tool.",
    ["Undo"] = "Annuler", ["Undo: {0}"] = "Annuler : {0}", ["Close (Esc)"] = "Fermer (Échap)", ["Language"] = "Langue", ["Lockout colors"] = "Couleurs des lockouts",
    ["The interface reloads to change the language."] = "L'interface se recharge pour changer de langue.",
    -- assigns
    ["Recap"] = "Récap", ["No comp"] = "Aucune compo", ["No comp yet: create one in Raid Comps."] = "Pas encore de compo : crée-en une dans Compos.",
    ["No tab yet: create the boss tabs of this raid in Guild Tool (Assigns, Config)."] = "Pas encore d'onglet : crée les onglets de boss de ce raid dans Guild Tool (Assigns, Config).",
    ["Auto (criteria)"] = "Auto (critères)", ["Click to change"] = "Clic pour changer", ["Changed by hand · click to change"] = "Changé à la main · clic pour changer",
    ["Type to filter"] = "Tape pour filtrer",
    ["Assigns image"] = "Image d'Assigns", ["Opacity of the raid image behind the Assigns page."] = "Opacité de l'image du raid derrière la page Assigns.",
    ["Tabs bar opacity"] = "Opacité barre d'onglets", ["Opacity of the Assigns tabs bar background (Recap, bosses)."] = "Opacité du fond de la barre d'onglets d'Assigns (Récap, boss).",
    ["Highlight"] = "Surbrillance", ["Color of the selections, hovers and selected tabs."] = "Couleur des sélections, survols et onglets sélectionnés.",
    ["Gradient"] = "Dégradé", ["Alternate progressively between two highlight colors."] = "Alterne progressivement entre deux couleurs de surbrillance.",
    ["Source"] = "Source", ["Target"] = "Cible",
    ["Translucency and blur of the character list (Raid Comps) and blur of the Assigns tabs bar."] = "Transparence et flou de la liste des persos (Compos) et flou de la barre d'onglets d'Assigns.",
    ["List/Tab Blurred"] = "Flou liste/onglets", ["List/Tab opacity"] = "Opacité liste/onglets",
    ["Blur behind the character list (Raid Comps) and the Assigns tabs bar."] = "Flou derrière la liste des persos (Compos) et la barre d'onglets d'Assigns.",
    ["Background opacity of the character list (Raid Comps) and the Assigns tabs bar. Lower it with some blur for a glass look."] = "Opacité du fond de la liste des persos (Compos) et de la barre d'onglets d'Assigns. Baisse-la avec un peu de flou pour un effet verre.",
    ["Opacity of the raid image behind the Assigns page. Its fade zone is chosen in Guild Tool (Settings, Locate Fade)."] = "Opacité de l'image du raid derrière Assigns. Sa zone de fondu se choisit dans Guild Tool (Paramètres, Placer le fondu).",
    ["Assigns: no window background"] = "Assigns : sans fond de fenêtre",
    ["Hide the general window background in the Assigns tab, so the raid image becomes its background."] = "Masque le fond général de la fenêtre dans l'onglet Assigns : l'image du raid devient le fond.",
    ["Equipment sets"] = "Sets d'équipement", ["Talents"] = "Talents", ["Spec {0}"] = "Spé {0}", ["active"] = "active",
    ["No equipment set saved (character frame, equipment manager)."] = "Aucun set enregistré (fenêtre de personnage, gestionnaire d'équipement).",
    ["No data yet: this player has not logged in with Guild Tool."] = "Pas encore de données : ce joueur ne s'est pas connecté avec Guild Tool.",
    ["No talents yet: this player has not logged in with Guild Tool."] = "Pas encore de talents : ce joueur ne s'est pas connecté avec Guild Tool.",
    ["Only the officers can change the comps, assigns and raids of the guild."] = "Seuls les officiers peuvent modifier les compos, assigns et raids de la guilde.",
    ["Only the admins can change the phase of the guild."] = "Seuls les admins peuvent changer la phase de la guilde.",
    ["Assign's Thematic Background"] = "Fond thématique d'Assigns",
    ["In the Assigns tab, the window background becomes the image of the raid instead of the general background."] = "Dans l'onglet Assigns, le fond de la fenêtre devient l'image du raid au lieu du fond général.",
    ["Opacity of the raid image behind the window in Assigns. Its placement and fade zone are chosen in Guild Tool (Settings, Assign background)."] = "Opacité de l'image du raid derrière la fenêtre dans Assigns. Sa position et sa zone de fondu se choisissent dans Guild Tool (Settings, Fond d'Assigns).",
    ["Opacity of the window background image (and of the raid image when the Assigns thematic background is on). The images are chosen in Guild Tool (Settings)."] = "Opacité de l'image de fond de la fenêtre (et de l'image du raid quand le fond thématique d'Assigns est actif). Les images se choisissent dans Guild Tool (Settings).",
    ["Show History"] = "Afficher l'historique",
    ["Validated: visible to everyone"] = "Validée : visible de tous", ["Hidden: officers only"] = "Cachée : officiers seulement",
    ["The event is green in the calendar. Click to hide this comp again."] = "L'event est vert dans le calendrier. Clic pour cacher de nouveau cette compo.",
    ["Click to validate this comp and show it to everyone."] = "Clic pour valider cette compo et la montrer à tous.",
    ["Sign up (your classes of the Event Class)"] = "S'inscrire (tes classes de l'Event Class)", ["Sign up"] = "Inscription",
    ["sent to Raid-Helper by Guild Tool at your next /reload or logout."] = "envoyé à Raid-Helper par Guild Tool à ton prochain /reload ou déconnexion.",
    ["Sent at your next /reload or logout (Guild Tool must be running)."] = "Envoyé à ton prochain /reload ou déconnexion (Guild Tool doit être lancé).",
    ["Icons on the right: sign up, late, tentative, absence."] = "Icônes à droite : inscription, en retard, incertain, absent.",
    ["Signed"] = "Inscrit",
    ["Push"] = "Push", ["Show this map to the whole raid"] = "Afficher cette carte à tout le raid",
    ["Raid buff icons size"] = "Taille des icônes de raid", ["Group buff icons size"] = "Taille des icônes de groupe",
    ["Buff frame thickness"] = "Épaisseur du cadre des buffs", ["Buff frame color"] = "Couleur du cadre des buffs", ["Buff icons color"] = "Couleur des icônes de buffs",
    ["Size of the raid buff and debuff icons (pixels)."] = "Taille des icônes de buffs et debuffs de raid (pixels).",
    ["Size of the buff icons of each group (pixels)."] = "Taille des icônes de buffs de chaque groupe (pixels).",
    ["Thickness of the green / red frame around the buff icons (pixels)."] = "Épaisseur du cadre vert / rouge autour des icônes de buffs (pixels).",
    ["Intensity of the green / red frame color: 100% = normal, 0% = black."] = "Intensité de la couleur du cadre vert / rouge : 100 % = normale, 0 % = noir.",
    ["Intensity of the buff icon colors: 100% = normal, 0% = black."] = "Intensité des couleurs des icônes de buffs : 100 % = normale, 0 % = noir.",
    ["Autofill Buffs"] = "Autofill Buffs",
    ["Compare"] = "Comparer", ["Tables"] = "Tables", ["Wishlist"] = "Wishlist", ["Discord name"] = "Nom Discord", ["Obtained"] = "Obtenu",
    ["Add to wishlist"] = "Ajouter à la wishlist", ["Added to the wishlist of {0}."] = "Ajouté à la wishlist de {0}.",
    ["Wishlist of {0}"] = "Wishlist de {0}", ["No player found with this Discord name."] = "Aucun joueur avec ce nom Discord.",
    ["Add an item to the wishlist of one of your characters"] = "Ajouter un objet à la wishlist d'un de tes persos",
    ["No character of yours is known yet: log in with Discord and play them once with Guild Tool."] = "Aucun de tes persos n'est encore connu : connecte-toi avec Discord et joue-les une fois avec Guild Tool.",
    ["Shift + click an item (or its ID)"] = "Maj + clic sur un objet (ou son n°)", ["Phase {0}"] = "Phase {0}",
    ["Complete the selected comp (or every comp of the week linked to an event) with its sign-ups: raid buffs first, then classes and uncertain presences balanced (players already placed stay)"] = "Complète la compo sélectionnée (ou toutes les compos de la semaine liées à un event) avec ses inscrits : buffs de raid d'abord, puis classes et présences incertaines équilibrées (les joueurs déjà placés restent)",
    ["Add only the sign-ups that bring missing raid buffs / debuffs to each comp that can be filled at 80% (players already placed stay)"] = "Ajoute seulement les inscrits qui apportent des buffs / debuffs de raid manquants à chaque compo remplissable à 80 % (les joueurs déjà placés restent)",
    ["Force"] = "Forcer", ["Open this map for the whole raid, on this view"] = "Ouvrir cette carte chez tout le raid, sur cette vue",
    ["Switch to this view for the raid members who have the map open"] = "Passer sur cette vue chez les membres du raid qui ont la carte ouverte",
    ["Map settings"] = "Réglages de la carte", ["Opacity"] = "Opacité", ["Opacity no mouseover"] = "Opacité sans survol",
    ["Opacity combat"] = "Opacité en combat", ["Assigns scale"] = "Échelle des assigns",
    ["Opacity of the map (mouse over it, or always if the other options are off)."] = "Opacité de la carte (souris dessus, ou toujours si les autres options sont désactivées).",
    ["Opacity of the map when the mouse is not over it."] = "Opacité de la carte quand la souris n'est pas dessus.",
    ["Opacity of the map in combat when the mouse is not over it (wins over \"no mouseover\")."] = "Opacité de la carte en combat quand la souris n'est pas dessus (prioritaire sur « sans survol »).",
    ["Size of the map window."] = "Taille de la fenêtre de la carte.",
    ["Size of the icons, names and texts on the map (not the arrows, lines, drawings and shapes)."] = "Taille des icônes, noms et textes sur la carte (pas des flèches, lignes, dessins et formes).",
    ["Join a raid or a party to push the map."] = "Rejoins un raid ou un groupe pour envoyer la carte.",
    ["No assigns tab for this raid yet (created in the exe)."] = "Pas encore d'onglet d'assigns pour ce raid (créé dans l'exe).",
    ["No assigns tab."] = "Aucun onglet d'assigns.", ["No comp"] = "Aucune compo",
    ["Edit Comp"] = "Modifier la compo", ["Next Raid"] = "Raid suivant", ["No raid planned after this one."] = "Aucun raid prévu après celui-ci.",
}

-- Mois (le jeu donne les noms dans la langue du client)
local MON = {
    en = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" },
    fr = { "janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc." },
}
local MON_LONG = {
    en = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" },
    fr = { "janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre" },
}
local DAYS = {
    en = { "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday" },
    fr = { "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche" },
}

function ns.Lang() return ns.db and ns.db.appearance and ns.db.appearance.lang == "fr" and "fr" or "en" end

function ns.L(s, ...)
    local out = ns.Lang() == "fr" and FR[s] or s
    if select("#", ...) > 0 then
        local args = { ... }
        out = out:gsub("{(%d)}", function(i) return tostring(args[tonumber(i) + 1] or "") end)
    end
    return out
end

function ns.MonthShort(m) return MON[ns.Lang()][m] end
function ns.MonthLong(m) return MON_LONG[ns.Lang()][m] end
-- jour de la semaine : 1 = lundi
function ns.DayName(d) return DAYS[ns.Lang()][d] end
-- jour en 3 lettres d'une date (« Wed », « Mer »)
function ns.DayShort(t)
    local wd = date("*t", t).wday            -- 1 = dimanche
    local n = DAYS[ns.Lang()][(wd + 5) % 7 + 1]
    return n:sub(1, 1):upper() .. n:sub(2, 3)
end
