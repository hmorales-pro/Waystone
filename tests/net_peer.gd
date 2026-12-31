extends SceneTree
## Test réseau à deux processus (lancé par tools/run_net_test.sh) :
##   godot --headless --path . -s tests/net_peer.gd -- --role=host --profil=test_hote
##   godot --headless --path . -s tests/net_peer.gd -- --role=client --profil=test_client
## Affichage de chacun : --relief=1 (relief sans cubes) ou --relief=0 (cubes),
## contrôlé ; chacun doit voir l'autre les pieds sur le sol qu'il affiche.
## Le profil (--profil=…, obligatoire) est effacé au départ : jamais le vrai.
## L'hôte casse un bloc avant l'arrivée du client ; le client doit le voir
## cassé (modifications envoyées avec la seed) et vérifier que son relief est
## identique (empreinte). Chacun voit l'autre avec son pseudo ; l'hôte se
## déplace, le client voit son personnage suivre. Le client casse un bloc, que
## l'hôte doit voir. Enfin le client se déconnecte et revient : il doit
## retrouver son inventaire (même pseudo et même jeton). L'hôte appelle aussi
## un radeau avant l'arrivée du client puis le fait naviguer : le client doit le
## voir à son arrivée, puis le voir bouger. Il l'a agrandi : le client le reçoit
## entier, y pose et y reprend un bloc (il est invité), mais pas sur le radeau d'une
## inconnue (refus dit), et redemande un radeau dont il a manqué un bloc. Bases : l'hôte fonde la sienne et
## y invite le client ; le client fonde la sienne, y rentre (H) et la retrouve
## après reconnexion. Barre de blocs : le client envoie une barre mal formée
## (request_set_hotbar) ; l'hôte la sauvegarde rendue valide, et le client la
## retrouve à son retour. Artisanat : l'hôte donne des troncs au client, qui
## fabrique des planches (request_craft) ; ses demandes refusées (établi
## manquant, nombre invalide) lui sont expliquées, et il retrouve ses planches
## après reconnexion. Heure du monde : l'hôte la règle sur la nuit avant
## l'arrivée du client, qui la reçoit avec le monde (sans annonce « La nuit
## tombe ») ; son horloge, déréglée exprès, est recalée par l'envoi régulier
## du serveur (receive_time). Le Passeur : l'hôte voit le client creuser
## (geste relayé par le serveur) puis tenir le bloc ramassé ; le client voit
## l'hôte tenir des planches et creuser. Bloc inconnu : l'hôte a dans son
## monde un bloc d'un pack absent ; le client le reçoit avec son id d'origine
## et le voit en bloc inconnu. Carnet de route : le client reçoit avec le
## monde les découvertes (la base de l'hôte) et « had_guests » ; le bloc qu'il
## casse est noté dans son carnet (notification « Carnet : … ») ; l'hôte voit
## arriver la découverte des planches du client (receive_discovery), que le
## client reçoit avant l'entrée de son carnet (même canal fiable), et
## apprend qu'un invité est venu (receive_had_guests) ; après
## reconnexion, le client retrouve son carnet. Mon Passeur : chacun a choisi
## son apparence dans son profil ; l'hôte voit celle du client (vérifiée par
## le serveur), souvenir porté compris (collier de coquillages, rapporté
## dans le profil du client), et le client celle de l'hôte ; chaque contrée
## terrestre notée dans le carnet du client en chemin lui a donné son
## souvenir (receive_journal_entry), et après reconnexion, ceux qu'on a
## retirés de son profil lui reviennent d'après son carnet (vétéran,
## world_info), d'un seul message (avant cela, le client attend, sur place, que
## la contrée où il se tient soit notée : plus aucune ne l'est ensuite).
## Émotes : le client salue, l'hôte voit la salutation relayée une seule fois ;
## une émote inconnue envoyée par le client n'est jamais relayée. Pierres de
## chemin : l'hôte donne au client l'offrande de la pierre endormie la plus
## proche du départ et se place en témoin (entre 20 et 32 blocs, sans l'avoir
## trouvée) ; le client y vole et la rallume (E, sans prédiction) ; il voit son
## offrande retirée, la pierre allumée et son fragment ; l'hôte voit la pierre
## rallumée par le client, son geste, et lit le fragment dans son carnet
## (témoin). Bêtes (jalon 10) : à son arrivée, le client reçoit des instantanés
## et trouve chacune dans la laisse d'une ancre qu'il calcule lui-même avec les
## contrôles du serveur (bases, zones des pierres, modifications), troupeau
## d'accueil compris ; à la fin, tous deux au-dessus de ce troupeau, chacun voit
## la même bête au même endroit, et la méfiance envers l'un jamais chez l'autre
## (l'hôte écrit ce qu'il voit dans BEASTS_FILE, que le client lit) ; avant
## cela, les bêtes en liberté, le client vient à l'une d'elles au pas
## (_walk_to), une craintive s'il y en a : elle reste, et E lui donne son
## présent ; son carnet reçoit l'espèce, « vue d'abord par… » et ses faits
## (approchée, caressée, un présent) ; l'hôte lui donne de quoi la nourrir : E,
## elle mange, « te suit » chez lui et pas chez l'hôte, son carnet le note, et
## elle vient derrière lui quand il s'éloigne (« Un bout de chemin ensemble »
## entre alors au carnet, pas avant) ; puis, les bêtes figées, il
## approche la main d'une autre et reçoit son présent, l'hôte le voit et reçoit le sien de la
## même bête, le même jour ; frappée de trop loin elle ne sent rien, de près elle se méfie du client, pas
## de l'hôte ; à 250 blocs de là, plus aucune de ces bêtes n'est affichée.
## Glanage (jalon 10) : le client casse un feuillage d'origine où il sait, par
## le même tirage que le serveur, qu'il y a des baies ; elles lui arrivent par
## leur clé texte (receive_inventory), son sac les montre, et il les retrouve
## après reconnexion. Outils (jalon 10) : l'hôte lui donne aussi une hache ; il
## abat un arbre d'un clic : il ne prédit que le plus haut rondin, l'arbre
## tombe quand le serveur le dit, la souche reste, et il a tout dans son sac.
## Code de sortie 0 = réussi.
## Jalon 10, second scénario (--role=voyage_host / voyage_client, monde
## __test_reseau_voyage en Voyage) : le client arrive avec un corps plein,
## ses jauges et la carte d'annonce ; l'hôte lui donne deux baies : le ventre
## plein, le serveur refuse (« Ton ventre est plein. », rien de mangé) ; puis,
## l'appétit baissé par l'hôte, une baie rend un cran, et l'hôte voit son
## geste. Le client envoie ensuite lui-même des positions
## (12 blocs plus haut, puis au sol, chacune jusqu'à ce que le serveur l'y
## voie) : 2 crans, reçus avec la raison « fall » ; puis 40 blocs : évanoui
## (receive_fainted), forces à 6, sac intact, étape du carnet ; l'hôte voit
## l'évanouissement de ce client. Chaque chute est envoyée une seule fois : vue
## par le serveur et pas comptée, c'est un échec.
## Jalon 11, troisième scénario (--role=raft_host / raft_client, monde
## __test_reseau_radeau). D'abord un arbre : l'hôte le frappe à la main, l'invité voit
## l'encoche du même côté, puis l'arbre tomber du même côté, et sa grille est la même (il
## écrit ce qu'il voit dans TREE_FILE) ; revenu plus tard dans la partie, il y trouve la
## souche. Puis l'hôte prend la barre : le radeau passe devant l'invité, dans l'eau, qui
## s'y hisse d'un appui sur Espace, et l'hôte le voit à bord. Ensuite, le radeau de l'hôte,
## devenu une cabane, navigue à 10
## blocs/s ; le client marche et saute à bord, et l'hôte le voit là où il est, à un
## demi-bloc près, dans le repère du radeau (le client écrit sa place dans RIDE_FILE).
## Puis le client part sans descendre ; le radeau va plus loin ; il revient, à bord, à la
## même place, et le client voit à travers la reconnexion les blocs du radeau. Enfin, la
## nuit : le client dort seul, elle garde son rythme et l'hôte apprend ce qu'on attend ;
## l'hôte se couche aussi, et chacun voit le jour se lever. Puis les pierres de passage :
## l'hôte en a deux ; le client, invité près d'une seule, est refusé ; invité aux deux, il
## doit d'abord venir à la seconde ; ensuite il passe, l'hôte l'y voit, et il revient.
## Enfin l'arbre du début : trois jours après sa chute, l'invité à côté, il revient ; un seul
## message le dit, et sa grille est la même que chez l'hôte.
## Deux versions du jeu (--role=version_host / version_client --hote=N
## --invite=N, monde __test_reseau_version) : l'un des deux processus joue une
## copie du jeu au protocole d'après, avec un message de plus, rangé en premier,
## sur Game et sur Game/Server (EXTRA_MESSAGE, écrit par tools/run_net_test.sh).
## Le client doit lire dans le menu « Version du jeu différente… » avec les deux
## numéros, tout de suite et non au bout de WS.JOIN_TIMEOUT ; revenu sans la
## scène de partie, il demande quand même à entrer : le serveur le refuse avec
## la même phrase, puis coupe. Les quatre messages de l'accueil y passent.

const HOST_NICK := "Hôte test"
const CLIENT_NICK := "Client test"
## Rallume les autres pierres pour la Pierre-Mère (pas dans la partie).
const TIERS_NICK := "Tiers"
## Où l'hôte va se placer (en vol) une fois le client arrivé, par rapport au
## point d'apparition.
const HOST_MOVE := Vector3(3, 5, 2)

## Objet glané par le client, et où le chercher (blocs autour de lui, hauteur
## d'un arbre au-dessus du sol).
const BERRIES := "waystone:berries"
const GLEAN_SEARCH := 96
const GLEAN_TREE_HEIGHT := 20
## Hache donnée au client, et hauteur du tronc qu'il coupe avec.
const AXE := "waystone:axe"
const BOOTS := "waystone:walking_boots"
const LAMP := "waystone:pocket_lantern"
const TART := "waystone:berry_tart"
const CLIENT_TRUNK := WS.TREE_TRUNK_MIN
## Ce qu'il en a : la souche reste (Felling).
const CLIENT_FELLED := CLIENT_TRUNK - 1

const WORLD := "__test_reseau"
const WORLD_VOYAGE := "__test_reseau_voyage"
const WORLD_VERSION := "__test_reseau_version"
const WORLD_RAFT := "__test_reseau_radeau"
const WORLD_RIDDLE := "__test_reseau_enigme"
## Message de plus de la copie au protocole d'après, et la phrase attendue.
const EXTRA_MESSAGE := &"aaa_essai"
const VERSION_REFUSAL := "Version du jeu différente de celle de l'hôte (hôte : %d, toi : %d). Mettez le jeu à jour."
## Baies données au client, et appétit que l'hôte lui laisse ensuite (crans).
const VOYAGE_BERRIES := 2
const VOYAGE_APPETITE := 4
## Chutes envoyées par le client du scénario Voyage (blocs) ; attente avant
## chaque position (ms), le temps que le serveur refasse sa réserve de
## déplacement (WS.MAX_REPORT_GAP) ; écart toléré (blocs) entre la position
## envoyée et celle où le serveur dit le voir.
const VOYAGE_HURT_DROP := 12
const VOYAGE_FAINT_DROP := 40
const VOYAGE_DROP_MS := 1000
const VOYAGE_SEEN_TOLERANCE := 0.01
## Les mesures faites sur la tortue-île, et sa mise en route.
const Dos := preload("res://tools/creatures/essais/dos_tortue.gd")
const SEED := 424242
const PORT := 24699
## Énigmes, en Voyage : une seed qui a celle du marais et celle de la forêt ; ce que
## l'hôte écrit pour le client (les mousses qui restent à poser, puis le daguet à
## mener) ; combien de mousses il lui laisse ; son appétit ; les heures (nuit, jour) ;
## où le client attend le daguet qui traîne (blocs).
const RIDDLE_SEED := 15838
const RIDDLE_MOSS_FILE := "user://__test_reseau_mousse.json"
const RIDDLE_DEER_FILE := "user://__test_reseau_daguet.json"
const RIDDLE_LEFT := 3
const RIDDLE_APPETITE := 3
const RIDDLE_NIGHT := 0.93
const RIDDLE_DAY := 1.35
const RIDDLE_LAG := 5.0
## Où le client se met pour le nourrir, et où il s'arrête devant la pierre (blocs).
const RIDDLE_BESIDE := 1.8
const RIDDLE_STOP := 3.0
## Le dragon, à deux (--role=dragon_host / dragon_client), dans un monde neuf où l'option est
## cochée : la graine de l'essai du dragon ; le matin où il se réveille ; ce que le client en
## a vu, [horloge, x, y, z] par relevé ; de combien de blocs il peut s'écarter de l'hôte ; et
## combien de fois TIMEOUT_MS attendre un vol.
const WORLD_DRAGON := "__test_reseau_dragon"
const DRAGON_SEED := DragonTrial.SEED
const DRAGON_FILE := "user://__test_reseau_dragon.json"
const DRAGON_MORNING := 2.4
const DRAGON_EVERY := 0.2
const DRAGON_GAP := 1.0
const SPYGLASS := "waystone:spyglass"
const DRAGON_PATIENCE := 4
## Le géant de mousse, à deux (--role=giant_host / giant_client) : la graine de son essai, dans
## un monde neuf ; ce que le client en a vu, [horloge, x, y, z, penché, assis, heure de
## l'ordinateur] par relevé ; à combien de blocs de lui l'hôte dépose le client, et où il
## l'emmène ensuite ; de combien de secondes les deux horloges peuvent s'écarter, une fois
## rattrapé, sans à-coup, le retard pris en chargeant (la seconde moitié des relevés).
const WORLD_GIANT := "__test_reseau_geant"
const GIANT_FILE := "user://__test_reseau_geant.json"
const GIANT_BESIDE := 8.0
const GIANT_AWAY := 40.0
const GIANT_LAG := 0.3
## La tortue-île, à deux (--role=tortue_host / tortue_client) : la graine de son essai, dans un
## monde neuf ; le client sur son dos, l'hôte à terre ; ce que le client en a vu, puis son saut,
## enfin son retour pendant que l'hôte est sur elle. Où ils s'y tiennent (son repère), pendant
## combien de secondes ils comparent, et à combien de blocs près ; où il saute à l'eau.
const WORLD_TURTLE := "__test_reseau_tortue"
const TURTLE_FILE := "user://__test_reseau_tortue.json"
const TURTLE_JUMP_FILE := "user://__test_reseau_tortue_saut.json"
const TURTLE_BACK_FILE := "user://__test_reseau_tortue_retour.json"
const TURTLE_GUEST := Vector3(3.0, 2.0, -3.0)
const TURTLE_HOST := Vector3(-2.5, 2.0, 3.0)
const TURTLE_SECONDS := 8.0
const TURTLE_GAP := 0.3
const TURTLE_LAG := 0.3
const TURTLE_WATER := Vector3(16.0, 0.0, -2.3)
const TURTLE_AWAY := 25.0
## Dit par chaque hôte quand son monde est prêt : tools/run_net_test.sh lance alors
## le client (à tenir d'accord avec lui).
const CLIENT_AWAITED := "client attendu"
const TIMEOUT_MS := 60000
## Durée au bout de laquelle un scénario est arrêté (secondes ; il en prend une
## trentaine) : sans elle, une erreur de script au milieu l'arrêterait sans
## jamais finir le processus.
const SCENARIO_MAX_SECONDS := 600.0
## Numéro de connexion fictif du barreur qui fait naviguer le radeau de l'hôte.
const FAKE_DRIVER := 4242
## Premier trajet du radeau, puis va-et-vient de deux fois cette durée (ms).
const RAFT_DRIVE_MS := 2000
## Ce que l'hôte bâtit à bord de son radeau avant l'arrivée du client (jalon 11) :
## une planche de plus au pont, et un mur dessus.
const RAFT_BUILT := {Vector3i(-1, 0, 1): Blocks.PLANKS, Vector3i(-1, 1, 1): Blocks.PLANKS}
## La case où le client, invité, pose une planche puis la reprend.
const RAFT_GUEST_CELL := Vector3i(-1, 0, 2)
const STRANGER_NICK := "Zoé" # absente ; son radeau, lui, est là
## Barre envoyée par le client : totem hors de sa case, doublon, id inconnu.
const SENT_HOTBAR: Array[int] = [Blocks.SAND, Blocks.TOTEM, Blocks.SAND, 999, Blocks.CLAY, Blocks.LOG]
## Troncs donnés par l'hôte au client (il en fait une fois des planches).
const CLIENT_LOGS := 2
## Images attendues après la reconnexion avant de vérifier qu'aucune recette
## n'est annoncée (l'inventaire peut être renvoyé juste après l'arrivée).
const RECONNECT_NOTICE_FRAMES := 30
## Heure réglée par l'hôte avant l'arrivée du client (3e jour, 21 h 36 : la
## nuit), et avance tolérée (jours) pendant que le client se connecte.
const HOST_TIME := 2.9
const HOST_TIME_TOLERANCE := 0.05
## Décalage imposé à l'horloge du client (jours) : l'envoi régulier de
## l'heure doit le corriger.
const CLIENT_CLOCK_OFFSET := 0.3
## Planches données à l'hôte pour qu'il en tienne en main (le Passeur), et
## d'où il creuse le bloc sous son premier trou (à portée).
const HOST_PLANKS := 2
const HOST_DIG_FROM := Vector3(0.5, 3.0, 2.5)
## Bloc d'un pack absent dans le monde de l'hôte (id d'origine), en plein
## ciel, loin du chemin de l'hôte (décalage depuis le point d'apparition).
const UNKNOWN_NET_ID := 1500
const UNKNOWN_OFFSET := Vector3i(-6, 30, -6)

## Apparences choisies dans « Mon Passeur » (profils test_hote, test_client).
const HOST_LOOK := {"build": "waystone:robuste", "haircut": "waystone:courte", "skin": "waystone:peau_brune",
	"hair": "waystone:cheveux_gris", "coat": "waystone:rouille", "scarf": "waystone:ciel", "trousers": "waystone:noisette",
	"souvenir": WS.SOUVENIR_NONE}
const CLIENT_LOOK := {"build": "waystone:fine", "haircut": "waystone:bonnet", "skin": "waystone:peau_claire",
	"hair": "waystone:cheveux_roux", "coat": "waystone:sapin", "scarf": "waystone:paille", "trousers": "waystone:ecru",
	"souvenir": WS.SOUVENIR_SHELL_NECKLACE}
## Où se place l'hôte, témoin du rallumage : à mi-chemin entre la distance
## où l'on trouve une pierre et celle où l'on en est témoin.
const WITNESS_OFFSET := (WS.WAYSTONE_FOUND_DISTANCE + WS.WAYSTONE_WITNESS_DISTANCE) / 2.0
const WAVE := "waystone:wave"
## Bêtes : ce que l'hôte voit et sait, écrit pour le client (même dossier
## user:// ; effacé avant et après). Premier instantané attendu (s) ; rendez-vous
## au-dessus de l'ancre du troupeau d'accueil (décalage de chacun, hors de
## portée de ses sens) ; attente avant de comparer, bêtes figées (s) ; écart
## toléré entre deux joueurs (blocs) ; distance où le client s'en va.
const BEASTS_FILE := "user://__test_reseau_betes.json"
## La bête que chacun approche, écrite par l'hôte (même usage) ; distance entre
## son flanc et le joueur ; distance d'un coup qui ne porte pas.
const TOUCH_FILE := "user://__test_reseau_approche.json"
const TOUCH_GAP := 2.0
const TOUCH_TOO_FAR := 12.0
## Approche au pas : la bête et d'où partir, écrites par l'hôte, puis son
## signal, les bêtes remises en liberté. Vitesse du client (blocs/s : au pas,
## sous WS.ANIMAL_CALM_SPEED), distance de départ, distance où il s'arrête, et
## décisions que la bête doit avoir prises entre-temps (elle vit).
const WALK_FILE := "user://__test_reseau_marche.json"
const WALK_GO_FILE := "user://__test_reseau_marche_va.json"
const WALK_SPEED := 4.0
const WALK_FROM := 12.0
const WALK_GAP := 2.0
const WALK_DECISIONS := 3
## Puis il la nourrit : ce que l'hôte lui a donné pour elle. Il s'en éloigne
## ensuite de FEED_WALK blocs, par où il est venu ; elle doit en avoir fait
## FEED_MOVED, et finir arrêtée à FEED_GAP blocs de lui au plus (chez le
## client, qui la voit lissée : BEASTS_GAP_MAX de plus).
const FEED_FILE := "user://__test_reseau_nourrir.json"
const FEED_WALK := 7.0
const FEED_MOVED := 3.0
const FEED_GAP := WS.ANIMAL_FOLLOW_GAP + 1.5
const BEASTS_FIRST_WAIT := 3.0
const BEASTS_MEET_HOST := Vector3(-3, 40, 0)
const BEASTS_MEET_CLIENT := Vector3(3, 40, 0)
const BEASTS_SETTLE := 2.0
const BEASTS_GAP_MAX := 1.0
const BEASTS_LEAVE := 250.0
const UNKNOWN_EMOTE := "waystone:inexistante"
## Radeau en route : ce que le client écrit (ses places à bord, à quelle heure), et le
## signal de l'hôte (« reviens »). Vitesse, durée de la promenade à bord (s), retard
## qu'on laisse à l'image de l'hôte (s), écart toléré (blocs), et ce que le radeau
## parcourt sans lui.
const RIDE_FILE := "user://__test_reseau_a_bord.json"
const RIDE_BACK_FILE := "user://__test_reseau_a_bord_reviens.json"
const RIDE_SPEED := 10.0
const RIDE_SECONDS := 6.0
const RIDE_LATE := 0.5
const RIDE_GAP := 0.5
const RIDE_AWAY := 40.0
const RIDE_WATER := 170.0
const RIDE_SPOT := Vector3(0.0, 1.05, 0.8)
## Tour du pont que fait le passager (x, z, repère du radeau), et à quelle distance un
## coin est atteint.
const RIDE_WALK: Array[Vector2] = [Vector2(-0.9, -0.1), Vector2(-0.9, 0.8), Vector2(0.1, 0.8), Vector2(0.1, -0.1)]
const RIDE_CORNER := 0.25
## L'arbre que l'hôte abat, vu de l'invité : ce qu'il en a vu, étape par étape.
const TREE_FILE := "user://__test_reseau_arbre.json"
var _host_tree := Vector4i.ZERO # celui-là, chez l'hôte
## Le radeau que l'hôte barre quand l'invité s'y hisse : sa vitesse, et où l'invité nage,
## à côté du pont (repère du radeau).
const HOIST_SPEED := 2.0
## Puis l'hôte se laisse porter : ce qu'en a vu l'invité, et de combien de blocs il l'attend.
const DRIFT_FILE := "user://__test_reseau_derive.json"
const DRIFT_SEEN := 0.8
const HOIST_APART := 0.6
## Leurs lits, la nuit : celui de l'hôte, à terre (d'après le point d'arrivée), et la
## couchette qu'il pose à bord pour le client.
const HOST_BED := Vector3i(3, 0, 0)
const GUEST_BED := Vector3i(0, 1, 3)
## Les bases reliées de l'hôte, et les mots du client : l'hôte peut se lever, puis « refusé ».
const PASSAGE_NAMES: Array[String] = ["Le moulin", "La tour"]
const PASSAGE_FILE := "user://__test_reseau_passage.json"

var _role := ""
## Deux versions du jeu : protocole de l'hôte, protocole du client.
var _host_version := 0
var _client_version := 0
## Émotes relayées par le serveur de l'hôte : [peer, clé].
var _emotes_relayed: Array = []
var _session: Node
var _game: Node
## Vrai une fois que le barreur simulé de l'hôte a fini.
var _raft_drive_done := false
var _raft_guest_done := false # la planche du client vue posée, puis reprise
## Messages du HUD apparus depuis le début de la partie en cours, dans
## l'ordre (un nouveau message, ou le texte changé d'un message affiché :
## entrées du carnet regroupées), relevés à chaque image : un message
## s'efface au bout de WS.NOTIFICATION_DURATION, et une machine chargée peut
## n'arriver à sa vérification qu'après (ex. « Nouvelle recette possible »,
## affiché dès l'arrivée des troncs, vérifié bien plus tard). Une attente
## qui suit une requête ne lit que les messages apparus après elle
## (_notice_mark).
var _notice_log := PackedStringArray()
## Dernier texte relevé de chaque message affiché (id de son Label → texte).
var _notice_labels := {}
## Affichage demandé sur la ligne de commande ("" : aucun).
var _relief_asked := ""
## Ancre du troupeau d'accueil : celle du serveur (hôte), celle calculée par le
## client à son arrivée.
var _welcome_anchor := Vector3i.ZERO


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.trim_prefix("--role=")
		elif arg.begins_with("--hote="):
			_host_version = arg.trim_prefix("--hote=").to_int()
		elif arg.begins_with("--invite="):
			_client_version = arg.trim_prefix("--invite=").to_int()
		elif arg == WS.RELIEF_ON_ARG or arg == WS.RELIEF_OFF_ARG:
			_relief_asked = arg
	process_frame.connect(_watch_notices)
	create_timer(SCENARIO_MAX_SECONDS).timeout.connect(func() -> void:
		_fail("scénario pas fini au bout de %.0f s" % SCENARIO_MAX_SECONDS))
	_run.call_deferred()


func _log(msg: String) -> void:
	print("[test %s] %s" % [_role, msg])


func _fail(msg: String) -> void:
	_log("ÉCHEC : " + msg)
	quit(1)


## Blocs cassés par l'hôte et par le client : sous le point d'apparition, et
## deux blocs plus loin (connus des deux côtés grâce à la seed).
static func host_target(shape: WorldShape) -> Vector3i:
	var s := shape.find_spawn_point()
	return Vector3i(floori(s.x) + 1, shape.surface_height(floori(s.x) + 1, floori(s.z)) - 1, floori(s.z))


static func unknown_spot(shape: WorldShape) -> Vector3i:
	return Vector3i(shape.find_spawn_point().floor()) + UNKNOWN_OFFSET


## Constante de scenes/game.gd (pas de class_name).
func _game_const(name: String) -> Variant:
	return (_game.get_script() as Script).get_script_constant_map()[name]


## Carte de texte `title` affichée, ou en attente.
func _card_seen(title: String) -> bool:
	var hud: Hud = _game.hud
	if hud.text_card().size() == 2 and hud.text_card()[0] == title:
		return true
	for c in hud.queued_text_cards():
		if c[0] == title:
			return true
	return false


## La pierre que rallume le client : endormie, d'offrande connue, la plus
## proche du point d'apparition (mêmes données chez l'hôte et le client).
static func offering_stone(ws: Waystones, shape: WorldShape) -> Waystones.Stone:
	var spawn := shape.find_spawn_point()
	var best: Waystones.Stone = null
	var keys := ws.stones.keys()
	keys.sort()
	for key: String in keys:
		var s: Waystones.Stone = ws.stones[key]
		if s.lit or Waystones.offering_id(s) < 0:
			continue
		if best == null or Waystones.horizontal_distance(spawn, s.pos) < Waystones.horizontal_distance(spawn, best.pos):
			best = s
	return best


## D'où le client fait son offrande : à deux blocs de la pierre, côté libre.
static func offer_spot(world: World, stone: Waystones.Stone) -> Vector3:
	var top := stone.top()
	for d: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
		var y := world.standing_y(top.x + d.x, top.z + d.y)
		if y <= top.y + 1:
			return Vector3(top.x + d.x + 0.5, maxi(y, top.y - 1), top.z + d.y + 0.5)
	return Vector3(top.x + 2.5, top.y + 2, top.z + 0.5)


static func client_target(shape: WorldShape) -> Vector3i:
	var s := shape.find_spawn_point()
	return Vector3i(floori(s.x) - 1, shape.surface_height(floori(s.x) - 1, floori(s.z)) - 1, floori(s.z))


func _run() -> void:
	_session = root.get_node("Session")
	# Profil repris de zéro (souvenirs des essais précédents) ; le jeton reste.
	# Toujours un profil de test : sans --profil, ce serait le vrai du joueur.
	if _session.profile.is_empty():
		return _fail("--profil=… attendu (le test efface son profil : jamais le vrai)")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_session._profile_path(_session.PROFILE_FILE)))
	var hosting := _role.ends_with("host")
	_session.set_nickname(HOST_NICK if hosting else CLIENT_NICK)
	if _session.set_appearance(HOST_LOOK if hosting else CLIENT_LOOK) != OK:
		return _fail("apparence non enregistrée dans le profil")
	if _role == "client" and (_session.add_souvenirs({WS.SOUVENIR_SHELL_NECKLACE: 1}) != OK
			or not _session.get_souvenirs().has(WS.SOUVENIR_SHELL_NECKLACE)):
		return _fail("souvenir non enregistré dans le profil")
	if _role == "host":
		await _run_host()
	elif _role == "client":
		await _run_client()
	elif _role == "voyage_host":
		await _run_voyage_host()
	elif _role == "voyage_client":
		await _run_voyage_client()
	elif _role == "raft_host":
		await _run_raft_host()
	elif _role == "raft_client":
		await _run_raft_client()
	elif _role == "riddle_host":
		await _run_riddle_host()
	elif _role == "riddle_client":
		await _run_riddle_client()
	elif _role == "dragon_host":
		await _run_dragon_host()
	elif _role == "dragon_client":
		await _run_dragon_client()
	elif _role == "giant_host":
		await _run_giant_host()
	elif _role == "giant_client":
		await _run_giant_client()
	elif _role == "tortue_host":
		await _run_turtle_host()
	elif _role == "tortue_client":
		await _run_turtle_client()
	elif _role == "version_host":
		await _run_version_host()
	elif _role == "version_client":
		await _run_version_client()
	else:
		_fail("--role=host, client, voyage_host, voyage_client, raft_host, raft_client, riddle_host, riddle_client, dragon_host, dragon_client, giant_host, giant_client, tortue_host, tortue_client, version_host ou version_client attendu")


func _start_game() -> Player:
	_notice_log.clear()
	_notice_labels.clear()
	_game = load("res://scenes/game.tscn").instantiate()
	root.add_child(_game)
	var t0 := Time.get_ticks_msec()
	while (_game.local_player == null or _game.local_player.waiting_for_terrain) \
			and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await physics_frame
	return _game.local_player


func _display_name() -> String:
	return "cubes" if _game.world.relief == null else "relief sans cubes"


## L'affichage de ce processus est celui demandé.
func _display_as_asked() -> bool:
	if _relief_asked != "" and (_game.world.relief != null) != (_relief_asked == WS.RELIEF_ON_ARG):
		_fail("affichage demandé : %s, obtenu : %s" % [_relief_asked, _display_name()])
		return false
	_log("affichage : %s" % _display_name())
	return true


## À trois blocs au plus du départ, là où le sol montré et la grille sont le plus
## loin l'un de l'autre (le même endroit des deux côtés) : colonne (x, z).
func _feet_spot(world: World) -> Vector2:
	var spawn := world.shape.find_spawn_point()
	var best := Vector2(spawn.x, spawn.z)
	var gap := 0.0
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var at := Vector2(floorf(spawn.x) + dx + 0.5, floorf(spawn.z) + dz + 0.5)
			var face := world.shape.surface_height(floori(at.x), floori(at.y))
			var open := ShownGround.is_relief(world.get_block(Vector3i(floori(at.x), face - 1, floori(at.y))))
			for up in 3:
				open = open and world.get_block(Vector3i(floori(at.x), face + up, floori(at.y))) == Blocks.AIR
			var away := absf(world.shown_floor(at.x, at.y, INF) - face)
			if open and away > gap:
				gap = away
				best = at
	return best


## Va se poser à cet endroit, puis attend d'y voir l'autre joueur (`peer`), les
## pieds sur le sol tel qu'il est affiché ICI, quel que soit son affichage à lui.
func _sees_feet_on_own_ground(player: Player, peer: int) -> bool:
	var world: World = _game.world
	var spot := _feet_spot(world)
	player.global_position = Vector3(spot.x, world.shape.surface_height(floori(spot.x), floori(spot.y)) + 0.6, spot.y)
	var t0 := Time.get_ticks_msec()
	var last := "jamais vu debout sur le sol naturel"
	while Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
		var other: RemotePlayer = _game.remote_players.get(peer)
		if other == null or not other._ground:
			continue
		var at := other.global_position
		var face := world.shape.surface_height(floori(at.x), floori(at.z))
		if not ShownGround.is_relief(world.get_block(Vector3i(floori(at.x), face - 1, floori(at.z)))) \
				or absf(at.y - face) > 1.0:
			continue
		var shown := world.shown_floor(at.x, at.z, INF)
		var here := float(face) if world.relief == null else shown
		var feet := other.avatar.global_position.y
		last = "pieds reçus à %.2f, vus à %.2f ; sol affiché ici à %.2f (grille %d, sol montré %.2f)" % [at.y, feet, here, face, shown]
		if Vector2(at.x, at.z).distance_to(spot) < 0.2 and absf(feet - here) < 0.12 and absf(shown - face) > 0.25:
			_log("l'autre joueur vu les pieds sur le sol d'ici, en %s : %s" % [_display_name(), last])
			return true
	_fail("l'autre joueur n'a pas les pieds sur le sol affiché ici : %s" % last)
	return false


func _run_host() -> void:
	_remove_world()
	_remove_beasts_file()
	if _session.start_host(WORLD, SEED, PORT) != OK:
		return _fail("impossible d'ouvrir le port %d" % PORT)
	var player := await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur hôte n'a pas atterri")
	if not _display_as_asked():
		return
	var world: World = _game.world
	_game.server.emote_relayed.connect(func(peer: int, key: String) -> void: _emotes_relayed.append([peer, key]))
	if player.avatar.appearance != HOST_LOOK:
		return _fail("l'hôte n'a pas l'apparence de son profil : %s" % [player.avatar.appearance])
	# Règles du monde : le monde de test est en Balade, l'hôte vole toujours.
	if _game.server.rules().preset != WS.RULES_BALADE or not player.rules.free_flight():
		return _fail("le monde de test devrait être en Balade (vol libre permis)")
	if not player.toggle_fly() or not player.flying:
		return _fail("l'hôte ne peut pas voler en Balade")
	player.toggle_fly()
	_log("règles du monde : Balade, l'hôte vole (F)")
	# Il met ses bottes avant que personne n'arrive ; la lanterne, plus tard, sous leurs yeux.
	_game.server.get_player(WS.SERVER_PEER_ID).inventory.add_item(BOOTS)
	_game.server.get_player(WS.SERVER_PEER_ID).inventory.add_item(LAMP)
	player.toggle_worn(BOOTS)
	var mine := host_target(world.shape)
	if _game.server.handle_break(WS.SERVER_PEER_ID, mine) != "":
		return _fail("l'hôte ne peut pas casser %s" % mine)
	_log("bloc cassé par l'hôte : %s" % mine)
	# Comme un monde sauvegardé avec un pack que ce jeu n'a pas.
	world.apply_block_change(unknown_spot(world.shape), UNKNOWN_NET_ID)
	var raft_id := _summon_host_raft(player)
	if raft_id == 0:
		return _fail("l'hôte n'a pas pu appeler de radeau")
	_log("radeau %d appelé" % raft_id)
	if not _build_host_raft(raft_id):
		return
	var host_base_id := _found_host_base(player)
	if host_base_id == 0:
		return _fail("l'hôte n'a pas pu fonder de base")
	_log("base %d fondée" % host_base_id)
	_game.server.set_world_time(HOST_TIME)
	_log("heure du monde : %s" % DayCycle.clock_text(HOST_TIME))
	_log(CLIENT_AWAITED)

	var t0 := Time.get_ticks_msec()
	while _game.server.players.size() < 2 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await physics_frame
	if _game.server.players.size() < 2:
		return _fail("le client n'est pas entré dans la partie")
	if not _game.server.animal_keeper.enabled or _game.server.animal_keeper._welcome.is_empty():
		return _fail("pas de bêtes (ou pas de troupeau d'accueil) dans le monde de test")
	_welcome_anchor = _game.server.animal_keeper._welcome["anchor"]
	# L'hôte s'envole un peu plus loin : le client doit voir son personnage suivre.
	_teleport_host(player, world.shape.find_spawn_point() + HOST_MOVE)
	_log("l'hôte s'est déplacé en %s" % player.global_position)
	if _game.server.handle_base_guest(WS.SERVER_PEER_ID, host_base_id, CLIENT_NICK, true) != "":
		return _fail("l'hôte ne peut pas inviter le client")
	# Artisanat : de quoi fabriquer des planches.
	for id: int in _game.server.players:
		if id != WS.SERVER_PEER_ID:
			var guest: ServerPlayer = _game.server.players[id]
			guest.inventory.add(Blocks.LOG, CLIENT_LOGS)
			guest.inventory.add_item(AXE)
			_game.server._send_inventory(guest)
	_log("%d troncs et une hache donnés au client" % CLIENT_LOGS)
	# Un barreur simulé fait aller et venir le radeau, en parallèle de la
	# suite, jusqu'à ce que le client l'ait vu (il casse son bloc après).
	_drive_host_raft(raft_id)
	_watch_guest_aboard(raft_id)
	_place_stranger_raft()

	var theirs := client_target(world.shape)
	t0 = Time.get_ticks_msec()
	while world.get_block(theirs) != Blocks.AIR and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await physics_frame
	if world.get_block(theirs) != Blocks.AIR:
		return _fail("le bloc du client (%s) n'a pas été cassé côté hôte" % theirs)
	_log("le client a cassé %s : vu par l'hôte" % theirs)
	if _game.server.players.size() != 2:
		return _fail("l'hôte devrait connaître 2 joueurs, il en connaît %d" % _game.server.players.size())
	var client_inv: Inventory = null
	for id: int in _game.server.players:
		if id != WS.SERVER_PEER_ID:
			client_inv = _game.server.players[id].inventory
	if client_inv == null or client_inv.is_empty():
		return _fail("l'inventaire du client côté serveur est vide")
	var client_key := ""
	var client_id := 0
	for id: int in _game.server.players:
		if id != WS.SERVER_PEER_ID:
			client_key = _game.server.players[id].key
			client_id = id
	var avatar: RemotePlayer = _game.remote_players.get(client_id)
	if avatar == null or avatar.get_label_text() != CLIENT_NICK:
		return _fail("l'hôte ne voit pas le client avec son pseudo")
	if avatar.position.distance_to(_game.server.players[client_id].position) > 1.0:
		return _fail("le personnage du client n'est pas à sa position")
	_log("l'hôte voit « %s »" % CLIENT_NICK)
	# Mon Passeur : l'apparence du client, reçue par le serveur puis relayée.
	if _game.server.players[client_id].appearance != CLIENT_LOOK or avatar.avatar.appearance != CLIENT_LOOK:
		return _fail("apparence du client mal reçue : %s" % [avatar.avatar.appearance])
	_log("l'hôte voit le client avec l'apparence qu'il a choisie")
	if avatar.avatar.appearance["souvenir"] != WS.SOUVENIR_SHELL_NECKLACE:
		return _fail("l'hôte ne voit pas le souvenir du client")
	_log("l'hôte voit le souvenir du profil test_client (collier de coquillages)")
	# Émotes : le client a salué ; reçu une fois, et rien d'inconnu.
	t0 = Time.get_ticks_msec()
	while int(avatar.emote_counts.get(WAVE, 0)) < 1 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if avatar.emote_counts != {WAVE: 1}:
		return _fail("salut du client mal reçu : %s" % [avatar.emote_counts])
	_log("l'hôte voit le client saluer")
	# Le Passeur : le geste du client (il a creusé), puis le bloc ramassé
	# qu'il prend en main, relayés par le serveur.
	if int(avatar.gesture_counts.get(WS.GESTURE_DIG, 0)) < 1:
		return _fail("l'hôte n'a pas vu le client creuser (geste)")
	var client_drop := Blocks.drop_of(world.shape.block_at(theirs.x, theirs.y, theirs.z))
	t0 = Time.get_ticks_msec()
	while not Items.same_entry(avatar.held, client_drop) and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if not Items.same_entry(avatar.held, client_drop):
		return _fail("le client devrait tenir %d, l'hôte voit %s" % [client_drop, avatar.held])
	_log("l'hôte voit le client creuser puis tenir le bloc %d" % client_drop)
	# À son tour, l'hôte prend des planches en main (par sa barre, comme un
	# joueur) et creuse : le client doit le voir.
	var host_sp: ServerPlayer = _game.server.get_player(WS.SERVER_PEER_ID)
	host_sp.inventory.add(Blocks.PLANKS, HOST_PLANKS)
	_game.server._send_inventory(host_sp)
	player.interaction.assign_to_selected(Blocks.PLANKS)
	t0 = Time.get_ticks_msec()
	while host_sp.held_entry() != Blocks.PLANKS and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if host_sp.held_entry() != Blocks.PLANKS:
		return _fail("le serveur ne voit pas les planches dans la main de l'hôte")
	var dig := host_target(world.shape) + Vector3i.DOWN
	_teleport_host(player, Vector3(dig) + HOST_DIG_FROM)
	var refusal: String = _game.server.handle_break(WS.SERVER_PEER_ID, dig)
	if refusal != "":
		return _fail("l'hôte ne peut pas creuser %s : %s" % [dig, refusal])
	_log("l'hôte tient des planches et creuse %s" % dig)
	# Puis des objets : la hache, la tourte ; le client répond par ce qu'il tient.
	host_sp.inventory.add_item(AXE)
	host_sp.inventory.add_item(TART)
	_game.server._send_inventory(host_sp)
	var host_slot := player.interaction.selected_slot
	for step: Array in [[Blocks.AIR, AXE], [client_drop, TART], [Blocks.AIR, Blocks.PLANKS]]:
		if not await _sees_held(avatar, step[0]):
			return _fail("le client devrait tenir %s, l'hôte voit %s" % [step[0], avatar.held])
		player.interaction.assign_to_selected(step[1])
	player.interaction.select_slot(host_slot)
	if not await _sees_held(avatar, client_drop):
		return _fail("le client devrait reprendre son bloc")
	player.toggle_worn(LAMP)
	if player.worn() != {WS.EQUIP_FEET: BOOTS, WS.EQUIP_BELT: LAMP}:
		return _fail("l'hôte devrait porter bottes et lanterne (%s)" % player.worn())
	_log("l'hôte a montré sa hache, puis sa tourte, et porte sa lanterne")
	# Carnet : « had_guests », et la découverte des planches par le client,
	# annoncée à tous (receive_discovery).
	if not _game.server.save.had_guests:
		return _fail("le monde devrait savoir qu'un invité est venu (had_guests)")
	# … et l'hôte, déjà là, l'apprend aussi (receive_had_guests), pas seulement
	# ceux qui arrivent après (world_info).
	t0 = Time.get_ticks_msec()
	while not _game.had_guests and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if not _game.had_guests:
		return _fail("l'hôte devrait savoir qu'un invité est venu (had_guests côté client de l'hôte)")
	_log("had_guests : le monde et l'hôte le savent")
	t0 = Time.get_ticks_msec()
	while _game.discoveries.by_of(Journal.SAVOIR_FAIRE, "waystone:planks") != CLIENT_NICK \
			and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if _game.discoveries.by_of(Journal.SAVOIR_FAIRE, "waystone:planks") != CLIENT_NICK:
		return _fail("l'hôte n'a pas reçu la découverte des planches par le client")
	_log("l'hôte sait que « %s » a découvert les planches" % CLIENT_NICK)
	# Pierres de chemin : l'hôte se place en témoin de la pierre que le client
	# va rallumer, puis lui donne son offrande (le client part à ce signal).
	var keeper: WaystoneKeeper = _game.server.waystone_keeper
	var stone := offering_stone(keeper.state, world.shape)
	if stone == null:
		return _fail("aucune pierre endormie à rallumer")
	# La Pierre-Mère (étape 7) : un tiers (pas dans la partie) rallume une
	# pierre de chaque autre biome terrestre ; celle du client sera la
	# cinquième et l'embrasera devant les deux.
	var mother_events: Array[String] = []
	_game.mother_received.connect(func(event: String) -> void: mother_events.append(event))
	var tiers := ServerPlayer.new(99, TIERS_NICK, "")
	var ws_keys := keeper.state.stones.keys()
	ws_keys.sort()
	var by_tiers := 0
	for b in Waystones.land_biome_keys():
		if b == stone.biome:
			continue
		for key: String in ws_keys:
			var s: Waystones.Stone = keeper.state.stones[key]
			if s.biome == b and s != stone and keeper._top_dormant(s):
				keeper.relight(key, tiers)
				by_tiers += 1
				break
	if by_tiers != Waystones.land_biome_keys().size() - 1 or keeper.state.mother.lit or not keeper.state.mother.placed:
		return _fail("préparation de la Pierre-Mère : %d pierre(s) rallumée(s) par « %s », Mère %s"
			% [by_tiers, TIERS_NICK, "embrasée" if keeper.state.mother.lit else "endormie"])
	_log("« %s » a rallumé %d pierre(s) d'autres biomes ; la Mère attend la cinquième" % [TIERS_NICK, by_tiers])
	# Filons : l'hôte lit un rocher d'une autre pierre ; le client en verra le
	# trait avant que son offrande lui arrive (même canal, dans l'ordre).
	var vein: Waystones.Stone = null
	var rock := {}
	for key: String in ws_keys:
		var s: Waystones.Stone = keeper.state.stones[key]
		if s != stone and not s.lit and not s.found and vein == null:
			for r: Dictionary in keeper.state.veins.get(key, []):
				if keeper.shows_rock(r) and not s.has_seen(r["pos"].x, r["pos"].z):
					vein = s
					rock = r
	if vein == null:
		return _fail("aucun rocher de filon à lire")
	_teleport_host(player, Vector3(rock["pos"]) + Vector3(0.5, 3.0, 0.5))
	t0 = Time.get_ticks_msec()
	while not vein.has_seen(rock["pos"].x, rock["pos"].z) and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if not vein.has_seen(rock["pos"].x, rock["pos"].z):
		return _fail("le serveur n'a pas noté le rocher lu par l'hôte")
	_log("rocher de filon lu par l'hôte (%s)" % vein.key)
	var stone_events: Array = []
	_game.waystone_received.connect(func(k: String, event: String) -> void: stone_events.append([k, event]))
	var cards_before: int = _game.hud.text_cards_shown
	_teleport_host(player, Vector3(stone.pos.x + 0.5 + WITNESS_OFFSET, stone.pos.y + 10.0, stone.pos.z + 0.5))
	var offer_id := Waystones.offering_id(stone)
	var guest_sp: ServerPlayer = _game.server.players[client_id]
	var guest_had := guest_sp.inventory.get_count(offer_id)
	guest_sp.inventory.add(offer_id, stone.amount)
	_game.server._send_inventory(guest_sp)
	_log("offrande donnée au client : %d × %s pour %s ; l'hôte attend en témoin à %.0f blocs"
		% [stone.amount, Blocks.text_key(offer_id), stone.key, WITNESS_OFFSET])
	var notice_mark := _notice_mark()
	t0 = Time.get_ticks_msec()
	while not [stone.key, "lit"] in stone_events and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if not [stone.key, "lit"] in stone_events:
		return _fail("l'hôte n'a pas vu la pierre %s rallumée (%s)" % [stone.key, stone_events])
	var seen: Waystones.Stone = _game.waystones.stones[stone.key]
	if seen.lit_by != CLIENT_NICK or seen.fragment.is_empty() or not stone.lit:
		return _fail("pierre rallumée mal reçue (par « %s », fragment « %s »)" % [seen.lit_by, seen.fragment])
	if guest_sp.inventory.get_count(offer_id) != guest_had:
		return _fail("offrande mal retirée côté serveur (%d au lieu de %d)" % [guest_sp.inventory.get_count(offer_id), guest_had])
	if world.get_block(stone.top()) != Blocks.WAYSTONE_LIT:
		return _fail("le haut de la pierre n'est pas allumé chez l'hôte")
	_log("l'hôte voit la pierre %s rallumée par « %s » (%s)" % [stone.key, seen.lit_by, seen.fragment])
	t0 = Time.get_ticks_msec()
	while not _game.journal.has(Journal.FRAGMENTS, seen.fragment) and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if not _game.journal.has(Journal.FRAGMENTS, seen.fragment) or not _game.journal.has(Journal.PIERRES, stone.key):
		return _fail("le témoin n'a pas le fragment ou la pierre dans son carnet (%s)" % [_game.journal.to_network()["entries"]])
	if _game.journal.has(Journal.SAVOIR_FAIRE, Journal.RELIGHT_STONE):
		return _fail("le témoin a reçu « Rallumer une pierre » (le geste est au donneur)")
	# La carte du fragment passe par la file (montrée à l'image suivante, ou
	# après celle qui est affichée) ; + 2 : celle de l'embrasement, ensuite.
	t0 = Time.get_ticks_msec()
	while _game.hud.text_cards_shown < cards_before + 1 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if _game.hud.text_cards_shown < cards_before + 1 or _game.hud.text_cards_shown > cards_before + 2:
		return _fail("le fragment ne s'est pas affiché en carte chez le témoin")
	if not await _wait_notification("%s a rallumé la pierre de chemin" % CLIENT_NICK, notice_mark):
		return _fail("l'hôte n'a pas été prévenu du rallumage")
	if int(avatar.gesture_counts.get(WS.GESTURE_PLACE, 0)) < 1:
		return _fail("l'hôte n'a pas vu le geste de l'offrande")
	_log("témoin : fragment « %s » dans le carnet de l'hôte, carte affichée, geste vu"
		% CarnetContent.name_of(Journal.FRAGMENTS, seen.fragment))
	# La cinquième contrée : la Pierre-Mère s'embrase, chez l'hôte aussi.
	t0 = Time.get_ticks_msec()
	while not mother_events.has("lit") and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	var hm: Waystones.Mother = _game.waystones.mother
	if not mother_events.has("lit") or not hm.lit or not keeper.state.mother.lit:
		return _fail("l'hôte n'a pas vu la Pierre-Mère s'embraser (%s)" % [mother_events])
	if world.get_block(hm.heart()) != Blocks.MOTHER_LIT:
		return _fail("le cœur de la Pierre-Mère n'est pas embrasé chez l'hôte")
	if hm.participants != [TIERS_NICK, CLIENT_NICK] or hm.lit_time != keeper.state.mother.lit_time:
		return _fail("Pierre-Mère mal reçue par l'hôte (%s)" % [hm.participants])
	var host_step: Dictionary = _game.journal.entry_of(Journal.ETAPES, Journal.MOTHER_LIT)
	if host_step.get(Journal.ENTRY_ABSENT) != false or not _card_seen(_game_const("MOTHER_LIT_TITLE")):
		return _fail("l'hôte n'a pas l'étape « La Pierre-Mère » ou sa carte (%s)" % [host_step])
	_log("la Pierre-Mère s'embrase chez l'hôte : cœur, carte, étape (avec %s)" % ", ".join(hm.participants))
	# Le client part puis revient.
	t0 = Time.get_ticks_msec()
	while _game.server.players.size() > 1 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if _game.server.players.size() != 1:
		return _fail("le départ du client n'a pas été vu")
	_log("le client est parti (clé %s)" % client_key)
	if _emotes_relayed != [[client_id, WAVE]]:
		return _fail("émotes relayées par le serveur : %s (un seul salut attendu)" % [_emotes_relayed])
	_log("une seule émote relayée (le salut) ; l'émote inconnue ne l'a pas été")
	if _game.journals_received != 0:
		return _fail("le carnet demandé par le client est arrivé chez l'hôte (%d)" % _game.journals_received)
	var client_bases := 0
	for id: int in _game.server.bases.bases:
		if _game.server.bases.bases[id].owner_key == client_key:
			client_bases += 1
	if client_bases != 1:
		return _fail("la base du client devrait exister côté serveur (%d)" % client_bases)
	_log("la base du client est enregistrée par l'hôte")
	var stored: Dictionary = _game.server.save.load_player(client_key)
	if stored.has("token") or not PlayerToken.is_valid_proof(str(stored.get("proof", ""))):
		return _fail("la sauvegarde du client devrait contenir une preuve, jamais son jeton")
	var stored_bar: Variant = stored.get("hotbar")
	if not stored_bar is Array or Hotbar.sanitize(stored_bar) != Hotbar.sanitize(SENT_HOTBAR) \
			or Hotbar.sanitize(stored_bar)[Hotbar.TOTEM_SLOT] != Blocks.TOTEM:
		return _fail("barre du client mal sauvegardée : %s" % [stored_bar])
	_log("barre du client sauvegardée, rendue valide : %s" % [stored_bar])
	var stored_journal: Variant = stored.get("journal")
	if not stored_journal is Dictionary or stored_journal.get("pistes_done") != true:
		return _fail("pistes du client pas terminées dans sa sauvegarde (request_pistes_done)")
	_log("carnet du client : demandé par lui seul, pistes terminées")
	# Relu par Inventory, quelle que soit la forme des clés (ids ou clés
	# texte) : ce test ne dépend pas du format de sauvegarde.
	var stored_inv: Dictionary = stored.get("inventory", {})
	var reread := Inventory.new()
	reread.load_dict(stored_inv)
	if reread.get_count(Blocks.PLANKS) != 4 or reread.get_count(Blocks.LOG) != CLIENT_LOGS - 1 + CLIENT_FELLED \
			or reread.get_item(AXE) != 1:
		return _fail("inventaire du client après fabrication et coupe mal sauvegardé : %s" % stored_inv)
	_log("planches, tronc coupé et hache du client sauvegardés : %s" % stored_inv)
	t0 = Time.get_ticks_msec()
	while _game.server.players.size() < 2 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	for id: int in _game.server.players:
		if id != WS.SERVER_PEER_ID and _game.server.players[id].key != client_key:
			return _fail("le client revenu a la clé %s au lieu de %s" % [_game.server.players[id].key, client_key])
	_log("le client est revenu avec la même clé")
	if not await _host_beasts(player):
		return
	# Laisser au client le temps de finir ses vérifications.
	t0 = Time.get_ticks_msec()
	while root.multiplayer.get_peers().size() > 0 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	while not _raft_drive_done or not _raft_guest_done:
		await process_frame
	_log("RÉUSSI")
	_game.free()
	_session.stop()
	_remove_world()
	_remove_beasts_file()
	quit(0)


func _run_client() -> void:
	if not await _connect():
		return _fail("pas connecté à l'hôte")
	var t0: int
	_log("connecté (peer %d)" % root.multiplayer.get_unique_id())
	var player := await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur client n'a pas atterri")
	if not _display_as_asked():
		return
	var world: World = _game.world
	var rules_info: Dictionary = _game.world_rules_received
	if rules_info.get("preset") != WS.RULES_BALADE or not rules_info.get("values", {}).get(WS.RULE_FREE_FLIGHT, false) \
			or not player.rules.free_flight():
		return _fail("règles du monde mal reçues : %s" % [rules_info])
	_log("règles du monde reçues : %s" % [rules_info])
	if world.shape.world_seed != SEED:
		return _fail("seed reçue %d au lieu de %d" % [world.shape.world_seed, SEED])
	var host_block := host_target(world.shape)
	if world.get_block(host_block) != Blocks.AIR:
		return _fail("le bloc cassé par l'hôte avant l'arrivée (%s) n'est pas cassé côté client" % host_block)
	_log("le bloc cassé par l'hôte est bien absent")
	var ghost := unknown_spot(world.shape)
	if world.edits.get_raw_block(ghost) != UNKNOWN_NET_ID or world.get_block(ghost) != Blocks.UNKNOWN:
		return _fail("bloc inconnu de l'hôte mal reçu (%d, montré %d)" % [world.edits.get_raw_block(ghost), world.get_block(ghost)])
	_log("bloc inconnu reçu avec son id d'origine, montré en bloc inconnu")
	# Bloc incassable (réglage « unbreakable ») : le clic part au serveur
	# (pour l'explication) sans prédiction locale ni geste de creuser.
	var gestures: Array[int] = []
	var on_gesture := func(g: int) -> void: gestures.append(g)
	player.interaction.action_sent.connect(on_gesture)
	player.interaction.target = ghost
	var sent := player.interaction.try_break()
	player.interaction.action_sent.disconnect(on_gesture)
	player.interaction.target = null
	if not sent or not gestures.is_empty() or world.edits.get_raw_block(ghost) != UNKNOWN_NET_ID:
		return _fail("bloc incassable prédit côté client (envoyé %s, gestes %s, id %d)"
			% [sent, gestures, world.edits.get_raw_block(ghost)])
	_log("bloc incassable : demande envoyée, ni prédiction ni geste")
	if not _game.terrain_matches_host:
		return _fail("empreinte du relief différente de celle de l'hôte")
	_log("relief identique à celui de l'hôte (empreinte)")
	if not await _client_first_beasts():
		return
	# Carnet : les découvertes du monde et « had_guests » arrivent avec lui.
	if _game.discoveries.by_of(Journal.SAVOIR_FAIRE, Journal.FOUND_BASE) != HOST_NICK:
		return _fail("découverte de la base de l'hôte non reçue (%s)" % [_game.discoveries.to_network()])
	if not _game.had_guests:
		return _fail("had_guests non reçu avec le monde")
	if _game.journal.stat(Journal.STAT_DAYS) != 1.0 or _game.journal.count(Journal.SAVOIR_FAIRE) != 0:
		return _fail("carnet du nouveau venu inattendu : %s" % [_game.journal.to_network()])
	_log("carnet : découvertes du monde et had_guests reçus, carnet du nouveau venu vierge")

	# Heure du monde : reçue avec le monde, puis envoyée régulièrement.
	var sky: SkyController = _game.sky
	if not sky.running or sky.time < HOST_TIME or sky.time > HOST_TIME + HOST_TIME_TOLERANCE:
		return _fail("heure reçue %f au lieu de %f" % [sky.time, HOST_TIME])
	if not sky.is_night() or sky.daylight != 0.0:
		return _fail("il devrait faire nuit chez le client (jour : %f)" % sky.daylight)
	for text: String in _notice_log:
		if text == SkyController.NIGHTFALL_TEXT or text == SkyController.DAWN_TEXT:
			return _fail("annonce « %s » à l'arrivée" % text)
	if _game.hud.dawn_cards_shown != 0:
		return _fail("carte de l'aube à l'arrivée (la nuit)")
	_log("heure reçue avec le monde : %s, la nuit, sans annonce" % sky.clock_text())

	var host_avatar: RemotePlayer = _game.remote_players.get(WS.SERVER_PEER_ID)
	if host_avatar == null or host_avatar.get_label_text() != HOST_NICK:
		return _fail("le client ne voit pas l'hôte avec son pseudo")
	var expected := world.shape.find_spawn_point() + HOST_MOVE
	t0 = Time.get_ticks_msec()
	while host_avatar.position.distance_to(expected) > 0.3 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if host_avatar.position.distance_to(expected) > 0.3:
		return _fail("le personnage de l'hôte n'a pas suivi (%s au lieu de %s)" % [host_avatar.position, expected])
	_log("le client voit « %s » se déplacer" % HOST_NICK)
	# Mon Passeur : chacun avec l'apparence de son profil.
	if host_avatar.avatar.appearance != HOST_LOOK:
		return _fail("le client voit l'hôte avec %s" % [host_avatar.avatar.appearance])
	if player.appearance != CLIENT_LOOK or player.avatar.appearance != CLIENT_LOOK:
		return _fail("apparence du client renvoyée par le serveur : %s" % [player.appearance])
	_log("le client voit l'hôte avec l'apparence qu'il a choisie, et la sienne lui revient")
	# Souvenirs : le collier mis dans son profil au départ (porté, vu par
	# l'hôte) ; ceux des contrées notées en chemin sont vérifiés plus bas.
	if not _session.get_souvenirs().has(WS.SOUVENIR_SHELL_NECKLACE):
		return _fail("collier perdu du profil à l'arrivée : %s" % [_session.get_souvenirs()])
	# Émotes : on salue (joué tout de suite, relayé par le serveur) ; puis une
	# émote inconnue, envoyée directement : le serveur doit la refuser.
	if player.emote(WAVE) != "" or player.avatar.current_emote() != WAVE:
		return _fail("le client ne peut pas saluer")
	_game.server.request_emote.rpc_id(WS.SERVER_PEER_ID, UNKNOWN_EMOTE)
	_log("le client salue, puis envoie une émote inconnue")

	# Le radeau de l'hôte, reçu à l'arrivée, puis qui avance.
	var raft := _raft_named(HOST_NICK)
	if raft == null:
		return _fail("le client devrait voir le radeau de l'hôte (%s)" % [_game.rafts])
	var built := RaftShape.original().cells.duplicate()
	built.merge(RAFT_BUILT)
	if raft.shape.cells != built or raft.revision < RAFT_BUILT.size():
		return _fail("radeau reçu à l'arrivée sans ce que l'hôte y a bâti : %s, révision %d" % [raft.shape.cells, raft.revision])
	_log("le radeau agrandi de l'hôte est là à l'arrivée : %d blocs, révision %d" % [built.size(), raft.revision])
	var raft_seen := raft.global_position
	t0 = Time.get_ticks_msec()
	while raft.global_position.distance_to(raft_seen) < 2.0 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if raft.global_position.distance_to(raft_seen) < 2.0:
		return _fail("le radeau de l'hôte ne bouge pas côté client")
	_log("le client voit le radeau de l'hôte avancer")

	# L'horloge, déréglée exprès, est recalée par l'envoi régulier de l'heure.
	var wrong := sky.time + CLIENT_CLOCK_OFFSET
	sky.time = wrong
	t0 = Time.get_ticks_msec()
	while sky.time > wrong - CLIENT_CLOCK_OFFSET / 2.0 \
			and Time.get_ticks_msec() - t0 < int(3.0 * WS.TIME_SYNC_INTERVAL * 1000.0):
		await process_frame
	if sky.time > wrong - CLIENT_CLOCK_OFFSET / 2.0:
		return _fail("horloge du client pas recalée par le serveur (%f)" % sky.time)
	_log("horloge déréglée recalée par receive_time : %s" % sky.clock_text())

	var mine := client_target(world.shape)
	var before := world.get_block(mine)
	_game.server.request_break.rpc_id(WS.SERVER_PEER_ID, mine, _game.local_player.global_position)
	if world.get_block(mine) != before:
		return _fail("pas de prédiction attendue avant la réponse (appel direct au serveur)")
	t0 = Time.get_ticks_msec()
	while _game.inventory.get_count(Blocks.drop_of(before)) == 0 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if _game.inventory.get_count(Blocks.drop_of(before)) != 1:
		return _fail("inventaire non reçu du serveur")
	if world.get_block(mine) != Blocks.AIR:
		return _fail("le bloc cassé n'a pas été confirmé côté client")
	_log("bloc cassé et inventaire reçu")
	var drop_key := Blocks.text_key(Blocks.drop_of(before))
	if not Journal.is_material(Blocks.drop_of(before)):
		return _fail("le bloc cassé par le client devrait donner une matière (%s)" % drop_key)
	t0 = Time.get_ticks_msec()
	while not _game.journal.has(Journal.MATIERES, drop_key) and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if not _game.journal.has(Journal.MATIERES, drop_key):
		return _fail("matière %s absente du carnet du client" % drop_key)
	if not await _wait_carnet_notice(CarnetContent.name_of(Journal.MATIERES, drop_key)):
		return _fail("pas de notification du carnet pour %s" % drop_key)
	_log("carnet : %s noté, notification affichée" % drop_key)

	# Le Passeur : on prend en main le bloc ramassé (l'hôte le verra) ; l'hôte,
	# lui, prend des planches et creuse : on doit voir les deux.
	var drop_slot := player.interaction.hotbar.slots.find(Blocks.drop_of(before))
	if drop_slot < 0:
		return _fail("le bloc ramassé n'est pas dans la barre du client")
	player.interaction.select_slot(drop_slot)
	t0 = Time.get_ticks_msec()
	while (not Items.same_entry(host_avatar.held, Blocks.PLANKS) or int(host_avatar.gesture_counts.get(WS.GESTURE_DIG, 0)) < 1) \
			and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if not Items.same_entry(host_avatar.held, Blocks.PLANKS):
		return _fail("le client ne voit pas les planches dans la main de l'hôte (%s)" % host_avatar.held)
	if int(host_avatar.gesture_counts.get(WS.GESTURE_DIG, 0)) < 1:
		return _fail("le client n'a pas vu l'hôte creuser (geste)")
	if host_avatar.gesture_counts.size() != 1:
		return _fail("gestes inattendus de l'hôte : %s" % host_avatar.gesture_counts)
	_log("le client voit l'hôte tenir des planches et creuser")
	if host_avatar.avatar.worn.get(WS.EQUIP_FEET) != BOOTS:
		return _fail("le client, en arrivant, devrait voir les bottes de l'hôte (%s)" % host_avatar.avatar.worn)
	for step: Array in [[-1, AXE], [drop_slot, TART], [-1, Blocks.PLANKS]]:
		player.interaction.select_slot(step[0] if step[0] >= 0 else player.interaction.hotbar.slots.find(Blocks.AIR))
		if not await _sees_held(host_avatar, step[1]):
			return _fail("le client devrait voir l'hôte tenir %s (%s)" % [step[1], host_avatar.held])
		if host_avatar.avatar._held.mesh != ItemMesh.of(step[1]):
			return _fail("%s : pas la même forme que chez l'hôte" % [step[1]])
	player.interaction.select_slot(drop_slot)
	_log("le client voit la hache, puis la tourte, dans la main de l'hôte")
	t0 = Time.get_ticks_msec()
	while host_avatar.avatar.worn.size() < 2 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if host_avatar.avatar.worn != {WS.EQUIP_FEET: BOOTS, WS.EQUIP_BELT: LAMP}:
		return _fail("le client devrait voir la lanterne que l'hôte vient de prendre (%s)" % host_avatar.avatar.worn)
	_log("le client voit la lanterne de l'hôte")

	# Artisanat : l'hôte nous donne des troncs ; on en fait des planches.
	t0 = Time.get_ticks_msec()
	while _game.inventory.get_count(Blocks.LOG) < CLIENT_LOGS and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if _game.inventory.get_count(Blocks.LOG) != CLIENT_LOGS:
		return _fail("troncs de l'hôte non reçus")
	if not await _wait_notification("Nouvelle recette possible : Planches"):
		return _fail("pas d'annonce « Nouvelle recette possible : Planches »")
	player.craft("planks", 1)
	t0 = Time.get_ticks_msec()
	while _game.inventory.get_count(Blocks.PLANKS) == 0 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if _game.inventory.get_count(Blocks.PLANKS) != 4 or _game.inventory.get_count(Blocks.LOG) != CLIENT_LOGS - 1:
		return _fail("planches non fabriquées (%s)" % _game.inventory.to_network())
	_log("planches fabriquées par le serveur, inventaire reçu")
	# La découverte du monde part avant l'entrée du carnet, sur le même canal
	# fiable : quand l'entrée est là, la découverte doit déjà y être.
	t0 = Time.get_ticks_msec()
	while not _game.journal.has(Journal.SAVOIR_FAIRE, "waystone:planks") and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if not _game.journal.has(Journal.SAVOIR_FAIRE, "waystone:planks"):
		return _fail("planches absentes du carnet du client")
	var planks_by: String = _game.discoveries.by_of(Journal.SAVOIR_FAIRE, "waystone:planks")
	if planks_by != CLIENT_NICK:
		return _fail("planches dans le carnet du client sans leur découverte (« %s ») : reçue après l'entrée ?" % planks_by)
	_log("carnet : planches notées, découvertes par le client (découverte reçue avant l'entrée)")
	var mark := _notice_mark()
	player.craft("glass", 1)
	if not await _wait_notification("Fabrication : %s." % Recipes.station_refusal("bench"), mark):
		return _fail("refus du verre (pas d'établi) non expliqué")
	mark = _notice_mark()
	player.craft("planks", 1 << 40)
	if not await _wait_notification("Fabrication : nombre de fabrications invalide", mark):
		return _fail("refus d'un nombre énorme non expliqué")
	if _game.inventory.get_count(Blocks.PLANKS) != 4 or _game.inventory.get_count(Blocks.LOG) != CLIENT_LOGS - 1:
		return _fail("un refus a changé l'inventaire (%s)" % _game.inventory.to_network())
	_log("fabrications refusées expliquées, inventaire intact")

	# Bases : celle de l'hôte (où il nous invite), puis la nôtre.
	var host_base := _base_of(HOST_NICK)
	if host_base.is_empty():
		return _fail("le client ne voit pas la base de l'hôte")
	t0 = Time.get_ticks_msec()
	while not player.is_member_of(_base_of(HOST_NICK)) and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if not player.is_member_of(_base_of(HOST_NICK)):
		return _fail("l'invitation de l'hôte n'est pas arrivée")
	_log("le client voit la base de l'hôte et y est invité")
	# Pierres de chemin : reçues avec le monde ; le cœur de la Pierre-Mère ne
	# se casse pas (refus expliqué par le serveur, rien de prédit).
	var ws: Waystones = _game.waystones
	if ws.stones.is_empty() or ws.mother == null or not ws.mother.placed or player.waystones != ws:
		return _fail("pierres de chemin non reçues (%d pierre(s), Mère %s)"
			% [ws.stones.size(), ws.mother.pos if ws.mother != null else null])
	var heart := ws.mother.heart()
	if world.get_block(heart) != Blocks.MOTHER_DORMANT:
		return _fail("cœur de la Pierre-Mère absent chez le client (%s : %d)" % [heart, world.get_block(heart)])
	_log("pierres de chemin reçues : %d pierre(s), Pierre-Mère en %s" % [ws.stones.size(), ws.mother.pos])
	var beside_z := heart.z - WS.MOTHER_GUARD_HALF - 2
	await _fly_to(player, Vector3(heart.x + 0.5, maxi(heart.y, world.standing_y(heart.x, beside_z)), beside_z + 0.5))
	var mother_mark := _notice_mark()
	_game.server.request_break.rpc_id(WS.SERVER_PEER_ID, heart, player.global_position)
	if not await _wait_notification("Pierre-Mère : ça ne se casse pas.", mother_mark):
		return _fail("casser la Pierre-Mère : refus non expliqué")
	if world.get_block(heart) != Blocks.MOTHER_DORMANT:
		return _fail("la Pierre-Mère a disparu chez le client")
	_log("la Pierre-Mère ne se casse pas (refus expliqué)")
	# Rallumer une pierre : l'hôte nous donne l'offrande de la pierre la plus
	# proche du départ ; on y vole et on la rallume (E), sans prédiction.
	var stone := offering_stone(ws, world.shape)
	if stone == null:
		return _fail("aucune pierre endormie à rallumer chez le client")
	var offer_id := Waystones.offering_id(stone)
	t0 = Time.get_ticks_msec()
	while _game.inventory.get_count(offer_id) < stone.amount and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	var have: int = _game.inventory.get_count(offer_id)
	if have < stone.amount:
		return _fail("offrande de l'hôte non reçue (%d × %s)" % [have, Blocks.text_key(offer_id)])
	# Le rocher lu par l'hôte est sur la carte du client.
	if not _vein_seen(ws):
		return _fail("le rocher lu par l'hôte n'est pas arrivé chez le client")
	_log("le trait du rocher lu par l'hôte est sur la carte du client")
	var spot := offer_spot(world, stone)
	var fly_from := player.global_position
	var t_fly := Time.get_ticks_msec()
	await _fly_to(player, spot)
	_log("vol vers la pierre %s : %.0f blocs en %d ms" % [stone.key, fly_from.distance_to(spot), Time.get_ticks_msec() - t_fly])
	var offer_mark := _notice_mark()
	player.interaction.target = stone.top()
	if player.targeted_stone() != stone.key:
		return _fail("la pierre visée n'est pas reconnue (%s)" % player.targeted_stone())
	var offer_hint: String = _game.hud.hint_text()
	if offer_hint != "%s : offrir %d × %s (tu en as %d)" % [KeyLabels.of("interact"), stone.amount, Blocks.get_display_name(offer_id), have]:
		return _fail("aide devant la pierre : « %s »" % offer_hint)
	player.interact()
	player.interaction.target = null
	if _game.inventory.get_count(offer_id) != have or ws.stones[stone.key].lit:
		return _fail("offrande prédite par le client")
	t0 = Time.get_ticks_msec()
	while not (ws.stones[stone.key] as Waystones.Stone).lit and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	var lit_stone: Waystones.Stone = ws.stones[stone.key]
	if not lit_stone.lit or lit_stone.lit_by != CLIENT_NICK:
		return _fail("pierre pas rallumée par le client (%s)" % [lit_stone.to_network()])
	if _game.inventory.get_count(offer_id) != have - stone.amount:
		return _fail("offrande mal retirée (%d au lieu de %d)" % [_game.inventory.get_count(offer_id), have - stone.amount])
	if not await _wait_notification(WaystoneKeeper.LIT_SELF, offer_mark):
		return _fail("pas de message « %s »" % WaystoneKeeper.LIT_SELF)
	# Le fragment, puis « Première lueur » : deux messages, dans cet ordre.
	t0 = Time.get_ticks_msec()
	while (not _game.journal.has(Journal.FRAGMENTS, lit_stone.fragment) or not _game.journal.has(Journal.ETAPES, Journal.FIRST_STONE) \
			or world.get_block(stone.top()) != Blocks.WAYSTONE_LIT) and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if not _game.journal.has(Journal.FRAGMENTS, lit_stone.fragment) or not _game.journal.has(Journal.ETAPES, Journal.FIRST_STONE):
		return _fail("fragment ou « Première lueur » absents du carnet du client")
	if world.get_block(stone.top()) != Blocks.WAYSTONE_LIT:
		return _fail("le haut de la pierre n'est pas allumé chez le client")
	_log("pierre %s rallumée : offrande retirée, fragment « %s » lu" % [stone.key,
		CarnetContent.name_of(Journal.FRAGMENTS, lit_stone.fragment)])
	# C'était la cinquième contrée : la Pierre-Mère s'embrase (receive_mother),
	# son cœur aussi (receive_block_change) ; la carte et l'étape.
	t0 = Time.get_ticks_msec()
	while not (ws.mother.lit and world.get_block(heart) == Blocks.MOTHER_LIT and _game.journal.has(Journal.ETAPES, Journal.MOTHER_LIT)) \
			and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if not ws.mother.lit or world.get_block(heart) != Blocks.MOTHER_LIT:
		return _fail("la Pierre-Mère ne s'est pas embrasée chez le client")
	var step: Dictionary = _game.journal.entry_of(Journal.ETAPES, Journal.MOTHER_LIT)
	if step.get(Journal.ENTRY_ABSENT) != false or not (step.get(Journal.ENTRY_PARTICIPANTS) as Array).has(CLIENT_NICK):
		return _fail("étape « La Pierre-Mère » mal reçue : %s" % [step])
	if not _card_seen(_game_const("MOTHER_LIT_TITLE")) or ws.mother.lit_time <= 0.0:
		return _fail("pas de carte de l'embrasement chez le client")
	_log("la Pierre-Mère s'embrase chez le client : cœur, carte, épilogue (« %s »)" % JournalPanel.epilogue_of(_game.journal))
	if not await _client_gleans(player):
		return
	if not await _client_fells(player):
		return
	if not await _client_builds_aboard(player):
		return
	# Pas de base près du point de départ : le client s'éloigne vers l'ouest
	# (la base de l'hôte est à l'est), jusqu'à la terre ferme, hors de portée
	# des zones protégées des pierres (sinon le serveur refuse le totem).
	var s := world.shape.find_spawn_point()
	var totem := Vector3i(floori(s.x) - WS.BASE_ZONE_HALF - WS.BASE_SPAWN_CLEARANCE - 1, 0, floori(s.z))
	while (world.shape.surface_height(totem.x, totem.z) <= WS.SEA_LEVEL + 1 or _touches_waystone(ws, totem)) \
			and totem.x > floori(s.x) - 400:
		totem.x -= 1
	totem.y = world.shape.surface_height(totem.x, totem.z)
	_log("totem du client en %s" % totem)
	await _fly_to(player, Vector3(totem) + Vector3(0.5, 4.0, 3.5))
	while world.get_block(totem) != Blocks.AIR:
		totem += Vector3i.UP
	_game.server.request_place.rpc_id(WS.SERVER_PEER_ID, totem, Blocks.TOTEM, player.global_position)
	# Deux messages, dans cet ordre : la base (receive_base), puis son point de
	# réapparition (receive_home), parfois lu à une image suivante.
	t0 = Time.get_ticks_msec()
	while (_base_of(CLIENT_NICK).is_empty() or _game.home_base != int(_base_of(CLIENT_NICK)["id"])) \
			and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	var own := _base_of(CLIENT_NICK)
	if own.is_empty():
		return _fail("base du client non fondée")
	if _game.home_base != int(own["id"]):
		return _fail("la base du client (n° %d) n'est pas devenue son point de réapparition (n° %d)" % [int(own["id"]), _game.home_base])
	_log("base du client fondée : « %s »" % own["name"])
	player.go_home()
	t0 = Time.get_ticks_msec()
	while Vector2(player.global_position.x - totem.x, player.global_position.z - totem.z).length() > 5.0 \
			and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if Vector2(player.global_position.x - totem.x, player.global_position.z - totem.z).length() > 5.0:
		return _fail("retour à la base : le client n'a pas été replacé près du totem")
	_log("retour à la base (H) : le client est près de son totem")
	# Carnet à l'écran : le carnet à jour, demandé à l'ouverture (au seul
	# demandeur), avec la distance parcourue à pied depuis l'arrivée ; puis la
	# dernière piste faite (request_pistes_done).
	var journals_before: int = _game.journals_received
	_game.server.request_journal.rpc_id(WS.SERVER_PEER_ID)
	_game.server.request_pistes_done.rpc_id(WS.SERVER_PEER_ID)
	t0 = Time.get_ticks_msec()
	while _game.journals_received == journals_before and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if _game.journals_received != journals_before + 1:
		return _fail("carnet à jour non reçu (request_journal)")
	if _game.journal.stat(Journal.STAT_ON_FOOT) <= 0.0:
		return _fail("distance à pied nulle après les déplacements (%s)" % [_game.journal.to_network()["stats"]])
	if not _game.journal.has(Journal.SAVOIR_FAIRE, Journal.FOUND_BASE):
		return _fail("carnet reçu sans la base fondée")
	_log("carnet à jour reçu : %.0f blocs à pied" % _game.journal.stat(Journal.STAT_ON_FOOT))
	# Souvenirs : chaque contrée terrestre notée en chemin (receive_journal_entry)
	# lui a donné le sien, dans son profil, annoncé (« Souvenir : … »).
	# Le serveur ne note une contrée qu'après WS.JOURNAL_REGION_DWELL s sans en
	# changer : on attend celle où il se tient (il ne bouge plus d'ici).
	var here := _region_at(player.global_position)
	t0 = Time.get_ticks_msec()
	while not _game.journal.has(Journal.CONTREES, here) and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if not _game.journal.has(Journal.CONTREES, here):
		return _fail("le client se tient dans la contrée %s, jamais notée (%s)"
			% [here, _game.journal.to_network().get(Journal.CONTREES)])
	var regions := _souvenir_regions(_game.journal)
	if regions.is_empty():
		return _fail("aucune contrée terrestre notée en chemin : souvenirs pas vérifiés (%s)"
			% [_game.journal.to_network().get(Journal.CONTREES)])
	var owned: Dictionary = _session.get_souvenirs()
	for region: String in regions:
		var souvenir := Souvenirs.of_region(region)
		if not owned.has(souvenir):
			return _fail("contrée %s notée, souvenir %s pas rapporté (%s)" % [region, souvenir, owned])
		# Le collier était déjà dans le profil : pas regagné, pas annoncé.
		if souvenir != WS.SOUVENIR_SHELL_NECKLACE and not await _wait_notification(Souvenirs.name_in_text(souvenir)):
			return _fail("souvenir %s pas annoncé" % souvenir)
	_log("souvenirs rapportés en chemin (%s) : %s" % [", ".join(regions), owned.keys()])
	# Barre de blocs : la sienne d'abord (bloc ramassé rangé dans une case),
	# puis une barre mal formée envoyée telle quelle.
	var interaction := player.interaction
	if not interaction.hotbar.slots.has(Blocks.drop_of(before)):
		return _fail("le bloc ramassé n'est pas dans la barre du client")
	interaction.flush_hotbar_sync()
	_game.server.request_set_hotbar.rpc_id(WS.SERVER_PEER_ID, Array(SENT_HOTBAR))
	if interaction.is_hotbar_sync_pending():
		return _fail("un envoi de la barre est encore en attente")
	_log("barre envoyée au serveur")
	var own_id := int(own["id"])
	_game.free()
	_session.stop()
	# Profil changé entre deux parties (autre machine, souvenirs effacés) :
	# on retire du sien ceux des contrées notées ; à l'arrivée, ils doivent
	# lui revenir d'après son carnet (vétéran, world_info).
	var profile_cfg := ConfigFile.new()
	var profile_path: String = _session._profile_path(_session.PROFILE_FILE)
	if profile_cfg.load(profile_path) != OK:
		return _fail("profil du client illisible avant la reconnexion")
	for region: String in regions:
		profile_cfg.erase_section_key(_session.SOUVENIRS_SECTION, Souvenirs.of_region(region))
	profile_cfg.save(profile_path)
	var kept: Dictionary = _session.get_souvenirs()
	if Souvenirs.missing(_journal_of(regions), kept).size() != regions.size():
		return _fail("souvenirs pas retirés du profil : %s" % [kept])

	# Reconnexion : nouveau n° de connexion, mais même jeton.
	await process_frame
	if not await _connect():
		return _fail("reconnexion impossible")
	_log("reconnecté (peer %d)" % root.multiplayer.get_unique_id())
	player = await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur n'a pas atterri après reconnexion")
	if _game.inventory.get_count(Blocks.drop_of(before)) != 1 or _game.inventory.get_count(Blocks.PLANKS) != 4:
		return _fail("inventaire perdu à la reconnexion (%s)" % _game.inventory.to_network())
	if _game.inventory.get_item(AXE) != 1:
		return _fail("la hache n'est pas revenue avec le client (%s)" % _game.inventory.to_network())
	if _game.inventory.get_item(BERRIES) != 1:
		return _fail("baies perdues à la reconnexion (%s)" % _game.inventory.to_network())
	if not _game.bases.has(own_id) or _game.home_base != own_id:
		return _fail("base ou point de réapparition perdus à la reconnexion")
	# Ce que l'inventaire retrouvé permet déjà (des planches : il reste un
	# tronc) n'est pas annoncé comme une nouvelle recette.
	if not Recipes.keys_with_ingredients(_game.inventory).has("planks"):
		return _fail("après reconnexion, les planches devraient être possibles (%s)" % _game.inventory.to_network())
	for i in RECONNECT_NOTICE_FRAMES:
		await process_frame
	_watch_notices()
	for text in _notice_log: # depuis l'arrivée, même effacés entre-temps
		if text.contains("recette possible") or text.contains("recettes possibles"):
			return _fail("recette annoncée à l'arrivée alors qu'elle était déjà possible : « %s »" % text)
		if text.begins_with("+ "):
			return _fail("objet retrouvé à l'arrivée annoncé comme gagné : « %s »" % text)
	_log("aucune « nouvelle recette » annoncée pour l'inventaire retrouvé")
	if not _game.journal.has(Journal.SAVOIR_FAIRE, "waystone:planks") \
			or not _game.journal.has(Journal.MATIERES, drop_key):
		return _fail("carnet perdu à la reconnexion (%s)" % [_game.journal.to_network()])
	_log("carnet retrouvé après reconnexion")
	# Vétéran : les souvenirs retirés reviennent d'après le carnet reçu avec
	# le monde, d'un seul message.
	var back_missing := Souvenirs.missing(_game.journal, _session.get_souvenirs())
	var regained := Souvenirs.missing(_game.journal, kept)
	if not back_missing.is_empty() or regained.size() != regions.size() \
			or not _session.get_souvenirs().has(WS.SOUVENIR_SHELL_NECKLACE):
		return _fail("souvenirs pas revenus après reconnexion : manquent %s (profil %s)"
			% [back_missing, _session.get_souvenirs()])
	var expected_notice := Souvenirs.notice(Souvenirs.ordered(regained))
	if not await _wait_notification(expected_notice):
		return _fail("pas de message « %s » à la reconnexion" % expected_notice)
	_log("vétéran : souvenirs revenus d'après le carnet, un message (« %s »)" % expected_notice)
	# La Pierre-Mère embrasée, avec son heure ; présent ce soir-là : pas de
	# « Pendant ton absence… ».
	var back_ws: Waystones = _game.waystones
	if back_ws.mother == null or not back_ws.mother.lit or back_ws.mother.lit_time <= 0.0 \
			or _game.world.get_block(back_ws.mother.heart()) != Blocks.MOTHER_LIT:
		return _fail("Pierre-Mère pas embrasée à la reconnexion")
	if _game.journal.entry_of(Journal.ETAPES, Journal.MOTHER_LIT).get(Journal.ENTRY_ABSENT) != false \
			or _card_seen(CarnetContent.name_of(Journal.PIERRES, WS.MOTHER_KEY)):
		return _fail("présent à l'embrasement : rien ne devrait lui être annoncé au retour")
	if not _vein_seen(back_ws) or back_ws.veins.is_empty():
		return _fail("filons perdus à la reconnexion")
	_log("reconnexion : la Pierre-Mère embrasée, pas d'annonce d'absence, les filons et le rocher noté")
	# La barre revient du serveur, rendue valide, puis complétée par le bloc
	# ramassé s'il n'y est pas.
	var expected_bar := Hotbar.new()
	expected_bar.slots = Hotbar.sanitize(SENT_HOTBAR)
	expected_bar.auto_fill(_game.inventory)
	if player.interaction.hotbar.slots != expected_bar.slots:
		return _fail("barre retrouvée %s au lieu de %s" % [player.interaction.hotbar.slots, expected_bar.slots])
	_log("barre retrouvée après reconnexion : %s" % [player.interaction.hotbar.slots])
	_log("inventaire retrouvé après reconnexion")
	if not await _client_beasts(player):
		return
	_log("RÉUSSI")
	_game.free()
	_session.stop()
	quit(0)


## Vrai si la copie `ws` des pierres a un rocher noté, et que ce rocher est de la
## liste reçue avec le monde.
func _vein_seen(ws: Waystones) -> bool:
	for key: String in ws.stones:
		for e: Array in (ws.stones[key] as Waystones.Stone).seen:
			for r: Dictionary in ws.veins.get(key, []):
				if r["pos"].x == e[0] and r["pos"].z == e[1] and r["heading"] == e[2]:
					return true
	return false


# --- Glanage (jalon 10) -----------------------------------------------------------------

## Feuillage d'origine le plus proche de `from` qui cache des baies, d'après la
## seed seule (Glean.item_at), hors des zones protégées ; (-1, -1, -1) s'il n'y
## en a pas à moins de GLEAN_SEARCH blocs.
func _berry_leaves(from: Vector3) -> Vector3i:
	var world: World = _game.world
	var ws: Waystones = _game.waystones
	for r in GLEAN_SEARCH:
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var x := floori(from.x) + dx
				var z := floori(from.z) + dz
				var h := world.shape.surface_height(x, z)
				for y in range(h, h + GLEAN_TREE_HEIGHT):
					var pos := Vector3i(x, y, z)
					if world.shape.block_at(x, y, z) == Blocks.LEAVES and world.edits.get_raw_block(pos) < 0 \
							and Glean.item_at(world.shape.world_seed, Blocks.LEAVES, pos) == BERRIES \
							and not ws.guard_contains(pos):
						return pos
	return Vector3i(-1, -1, -1)


## Le client casse un feuillage où il y a des baies : elles arrivent du serveur
## par leur clé texte, avec le bloc.
func _client_gleans(player: Player) -> bool:
	var leaves := _berry_leaves(player.global_position)
	if leaves.x < 0:
		_fail("aucun feuillage à baies autour de %s" % player.global_position)
		return false
	await _fly_to(player, Vector3(leaves) + Vector3(0.5, 1.5, 0.5))
	if _game.inventory.get_item(BERRIES) != 0:
		_fail("des baies avant d'avoir glané (%s)" % _game.inventory.to_network())
		return false
	var had: int = _game.inventory.get_count(Blocks.LEAVES)
	var mark := _notice_mark()
	_game.server.request_break.rpc_id(WS.SERVER_PEER_ID, leaves, player.global_position)
	var t0 := Time.get_ticks_msec()
	while _game.inventory.get_item(BERRIES) == 0 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if _game.inventory.get_item(BERRIES) != 1 or _game.inventory.get_count(Blocks.LEAVES) != had + 1 \
			or _game.inventory.to_network().get(BERRIES) != 1:
		_fail("baies du feuillage %s non reçues (%s)" % [leaves, _game.inventory.to_network()])
		return false
	if not await _wait_notification(Hud.item_notice(BERRIES, 1), mark):
		_fail("baies glanées sans annonce « %s »" % Hud.item_notice(BERRIES, 1))
		return false
	t0 = Time.get_ticks_msec()
	while not _game.journal.has(Journal.MATIERES, BERRIES) and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if not _game.journal.has(Journal.MATIERES, BERRIES):
		_fail("baies absentes du carnet du client")
		return false
	_game.hud.open_bag()
	await process_frame
	var bag: BagPanel = _game.hud.bag_panel
	var shown: bool = bag.item_keys(false).has(BERRIES) \
		and bag.find_child("Provision_%s" % BagPanel.node_key(BERRIES), true, false) != null
	bag.close_bag()
	if not shown:
		_fail("le sac du client ne montre pas les baies")
		return false
	_log("baies glanées dans le feuillage %s : reçues, notées, montrées dans le sac" % leaves)
	return true


## Arbre d'origine le plus proche de `from` dont le tronc a CLIENT_TRUNK blocs,
## sans modification ni zone : Vector4i(x, z, pied, sommet), ou zéro.
func _trunk_near(from: Vector3) -> Vector4i:
	var world: World = _game.world
	var ccx := WorldFeatures.cell_of(floori(from.x), WS.TREE_CELL)
	var ccz := WorldFeatures.cell_of(floori(from.z), WS.TREE_CELL)
	for r in GLEAN_SEARCH / WS.TREE_CELL:
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				var t := WorldFeatures.tree_cell(world.shape, ccx + dx, ccz + dz)
				if maxi(absi(dx), absi(dz)) != r or t.w - t.z != CLIENT_TRUNK:
					continue
				var free := true
				for id: int in _game.bases:
					free = free and not BaseZone.contains(_game.bases[id]["totem"], t.x, t.y)
				for y in range(t.z, t.w):
					var pos := Vector3i(t.x, y, t.y)
					free = free and world.edits.get_raw_block(pos) < 0 and not _game.waystones.guard_contains(pos)
				if free:
					return t
	return Vector4i.ZERO


## Le client abat un arbre avec sa hache, en visant le pied : son clic ne prédit que le
## premier rondin que prendra le serveur (Felling.first_taken) ; l'arbre tombe quand le
## serveur le dit, et la souche reste.
func _client_fells(player: Player) -> bool:
	var tree := _trunk_near(player.global_position)
	if tree.w == 0:
		_fail("aucun arbre libre autour de %s" % player.global_position)
		return false
	var world: World = _game.world
	var foot := Vector3i(tree.x, tree.z, tree.y)
	await _fly_to(player, Vector3(foot) + Vector3(1.5, 0.5, 0.5))
	var had: int = _game.inventory.get_count(Blocks.LOG)
	var had_leaves: int = _game.inventory.get_count(Blocks.LEAVES)
	var before := Felling.read(world.shape, world.edits, tree)
	var mark := _notice_mark()
	# Une case sans rien à poser : elle suivra le tronc, mais seulement quand
	# l'inventaire du serveur sera là (jamais à la prédiction).
	var hand := player.interaction
	var slot_before := hand.selected_slot
	hand.select_slot(range(Hotbar.TOTEM_SLOT).filter(func(i: int) -> bool:
		return hand.hotbar.slots[i] != Blocks.LOG and not _game.inventory.has(hand.hotbar.slots[i])).front())
	var empty_slot := hand.selected_slot
	player.interaction.target = foot
	if not player.interaction.press_break() or player.interaction.gesture_tool != AXE:
		_fail("la hache ne sert pas sur le tronc %s (%s)" % [foot, _game.inventory.to_network()])
		return false
	var standing := Felling.read(world.shape, world.edits, tree)
	if standing.log_count() != CLIENT_FELLED or standing.logs[-1] or standing.leaves != before.leaves:
		_fail("le client ne doit prédire que le plus haut rondin (reste %s, %d feuilles)" % [standing.logs, standing.leaves.size()])
		return false
	if hand.selected_slot != empty_slot:
		_fail("la case suit le bloc avant la réponse du serveur")
		return false
	var t0 := Time.get_ticks_msec()
	while _game.inventory.get_count(Blocks.LOG) < had + CLIENT_FELLED and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	await process_frame
	var left := Felling.read(world.shape, world.edits, tree)
	if left.cells() != [foot] or _game.inventory.get_count(Blocks.LOG) != had + CLIENT_FELLED or _game.inventory.get_item(AXE) != 1 \
			or _game.inventory.get_count(Blocks.LEAVES) != had_leaves + Felling.leaves_given(before.leaves.size()):
		_fail("arbre mal coupé : il reste %s (souche %s), sac %s" % [left.cells(), foot, _game.inventory.to_network()])
		return false
	for text in _notice_log.slice(mark):
		if GameServer.is_refusal_text(text):
			_fail("un message de refus pendant la coupe : « %s »" % text)
			return false
	if hand.held_block() != Blocks.LOG:
		_fail("main vide : la case choisie (%d, barre %s) devrait suivre le tronc pris" % [hand.selected_slot + 1, hand.hotbar.slots])
		return false
	hand.select_slot(slot_before)
	_log("arbre %s abattu d'un clic : %d rondins, dits par le serveur ; la souche reste" % [foot, CLIENT_FELLED])
	return true


# --- Bêtes (jalon 10) ------------------------------------------------------------------

func _remove_beasts_file() -> void:
	_remove_files([BEASTS_FILE, TOUCH_FILE, WALK_FILE, WALK_GO_FILE, FEED_FILE])


func _remove_files(paths: Array) -> void:
	for path: String in paths:
		for file: String in [path, path + ".tmp"]:
			if FileAccess.file_exists(file):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(file))


## Le monde tel que le client le connaît permet-il un troupeau à cette ancre ?
## Les contrôles du serveur (AnimalKeeper.accepts) : bases, zones protégées des
## pierres, modifications proches. (Radeaux : aucun près d'ici.)
func _client_accepts(anchor: Vector3i) -> bool:
	for id: int in _game.bases:
		if BaseZone.rect(_game.bases[id]["totem"]).has_point(Vector2i(anchor.x, anchor.z)):
			return false
	var world: World = _game.world
	return not (_game.waystones as Waystones).guard_contains(anchor) and not HerdSites.is_disturbed(world.shape, world.edits, anchor)


## Problème d'une bête affichée ("" : aucun) : elle doit être de l'espèce d'un
## troupeau que propose la seed, dans sa laisse de fuite. Une cellule refusée
## par le monde a pu changer de troupeau : proposition pure ou retenue.
func _stray_beast(v: AnimalView, welcome: Dictionary) -> String:
	var world: World = _game.world
	var spawn := world.shape.find_spawn_point()
	var at := Vector2(v.target.x, v.target.z)
	var here := HerdSites.cell_of(floori(at.x), floori(at.y))
	for cx in range(here.x - 1, here.x + 2):
		for cz in range(here.y - 1, here.y + 2):
			var cell := Vector2i(cx, cz)
			for h: Dictionary in [welcome, HerdSites.ordinary_herd(world.shape, spawn, cell),
					HerdSites.ordinary_herd(world.shape, spawn, cell, null, _client_accepts)]:
				if h.is_empty() or h["species"] != v.species_key:
					continue
				var a: Vector3i = h["anchor"]
				if at.distance_to(Vector2(a.x + 0.5, a.z + 0.5)) <= float(h["leash"]) * WS.ANIMAL_FLEE_LEASH_FACTOR + 1.5:
					return ""
	return "%s (n° %d) en %s" % [v.species_key, v.net_id, v.target]


## À l'arrivée : table des espèces, instantanés en moins de BEASTS_FIRST_WAIT
## secondes, chacun sous la MTU ; chaque bête dans la laisse d'une ancre
## calculée ici, celles du troupeau d'accueil comprises.
func _client_first_beasts() -> bool:
	var field: AnimalField = _game.animal_field
	if not field.enabled or field.species != Animals.keys():
		_fail("table des bêtes mal reçue (%s, %s)" % [field.enabled, field.species])
		return false
	var world: World = _game.world
	var welcome := HerdSites.welcome_herd(world.shape, world.shape.find_spawn_point(), null, _client_accepts)
	if welcome.is_empty():
		_fail("pas de troupeau d'accueil calculé par le client")
		return false
	_welcome_anchor = welcome["anchor"]
	var center := Vector2(_welcome_anchor.x + 0.5, _welcome_anchor.z + 0.5)
	var t0 := Time.get_ticks_msec()
	var home := 0
	while home < int(welcome["size"]) and Time.get_ticks_msec() - t0 < int(BEASTS_FIRST_WAIT * 1000.0):
		await process_frame
		home = 0
		for id: int in field.views:
			var v: AnimalView = field.views[id]
			home += int(v.species_key == welcome["species"] and Vector2(v.target.x, v.target.z).distance_to(center)
				<= float(welcome["leash"]) * WS.ANIMAL_FLEE_LEASH_FACTOR + 1.5)
	if home < int(welcome["size"]):
		_fail("troupeau d'accueil (%s × %d en %s) mal reçu : %d bête(s), %s"
			% [welcome["species"], welcome["size"], _welcome_anchor, home, field.debug_text()])
		return false
	for id: int in field.views:
		var stray := _stray_beast(field.views[id], welcome)
		if not stray.is_empty():
			_fail("bête hors de toute laisse calculée : %s" % stray)
			return false
	if field.largest_packet > AnimalSnapshot.byte_size(WS.ANIMAL_SNAPSHOT_MAX) or field.packets_ignored > 0:
		_fail("instantanés : %s, %d ignorés" % [field.debug_text(), field.packets_ignored])
		return false
	_log("bêtes : troupeau d'accueil (%s × %d) à l'ancre calculée %s ; %s"
		% [welcome["species"], welcome["size"], _welcome_anchor, field.debug_text()])
	return true


## L'hôte, au-dessus du troupeau d'accueil avec le client : une bête en liberté
## approchée au pas par le client (_host_walk), puis nourrie par lui
## (_host_feed) ; puis, les bêtes figées, l'une
## approchée par chacun (_host_touch), une frappée par chacun ; ce qu'il en
## voit, écrit pour le client.
func _host_beasts(player: Player) -> bool:
	var keeper: AnimalKeeper = _game.server.animal_keeper
	var field: AnimalField = _game.animal_field
	var anchor := Vector3(_welcome_anchor)
	_teleport_host(player, anchor + BEASTS_MEET_HOST)
	var guest: ServerPlayer = null
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await physics_frame
		for id: int in _game.server.players:
			if id != WS.SERVER_PEER_ID:
				guest = _game.server.players[id]
		if guest != null and guest.position.distance_to(anchor + BEASTS_MEET_CLIENT) < 1.0:
			break
	if guest == null or guest.position.distance_to(anchor + BEASTS_MEET_CLIENT) >= 1.0:
		_fail("le client n'est pas venu au-dessus du troupeau d'accueil (%s)" % [guest.position if guest != null else null])
		return false
	var walked := await _host_walk(player, guest)
	if walked == null or not await _host_feed(player, guest, walked):
		return false
	var host_sp: ServerPlayer = _game.server.get_player(WS.SERVER_PEER_ID)
	var near := keeper.beasts_near(anchor, WS.ANIMAL_SEND_RADIUS - 8.0)
	if near.is_empty():
		_fail("aucune bête près de %s" % anchor)
		return false
	# Une bête approchée par chacun puis frappée par le client, une d'un autre
	# troupeau frappée par l'hôte.
	var struck := await _host_touch(player, guest, near)
	if struck == null:
		return false
	_teleport_host(player, anchor + BEASTS_MEET_HOST)
	var other: AnimalKeeper.Beast = null
	for b in near:
		if other == null and b.herd != struck.herd:
			other = b
	if other != null:
		keeper.strike(host_sp, other)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(BEASTS_SETTLE * 1000.0):
		await process_frame
	var seen := []
	for b in near:
		var v := field.view_of(b.net_id, b.generation)
		if v == null or v.position.distance_to(b.pos) > BEASTS_GAP_MAX:
			_fail("l'hôte voit mal la bête %s (%s au lieu de %s)" % [b.key, v.position if v != null else null, b.pos])
			return false
		if v.is_wary() != (other != null and b.herd == other.herd):
			_fail("méfiance de %s chez l'hôte : %s" % [b.key, v.is_wary()])
			return false
		seen.append({"id": b.net_id, "generation": b.generation, "species": v.species_key,
			"pos": [v.position.x, v.position.y, v.position.z], "wary_of_client": b.herd == struck.herd})
	_tell(BEASTS_FILE, {"anchor": [_welcome_anchor.x, _welcome_anchor.y, _welcome_anchor.z], "seen": seen})
	_log("bêtes : l'hôte en voit %d à leur place ; le client a frappé un troupeau%s" % [seen.size(),
		", l'hôte un autre" if other != null else ""])
	return true


## Écrit `data` pour l'autre joueur, d'un coup (il ne lit jamais un fichier à
## moitié écrit).
func _tell(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path))


## Ce que l'autre joueur a écrit dans `path` (null : rien, ou illisible) ; le
## joueur reste sur place en attendant.
func _hear(path: String, player: Player) -> Variant:
	await _until(player, func() -> bool: return FileAccess.file_exists(path))
	return JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null


## Attend, sur place, que `done` soit vrai ; faux au bout de TIMEOUT_MS.
func _until(player: Player, done: Callable) -> bool:
	var t0 := Time.get_ticks_msec()
	while true:
		await _with_other()
		if done.call():
			return true
		if Time.get_ticks_msec() - t0 > TIMEOUT_MS:
			return false
		player.velocity = Vector3.ZERO
		await physics_frame
	return false


## Dans une attente où l'autre joueur doit rester. S'il est parti (son scénario
## a échoué : la cause est dans son journal), celui-ci s'arrête là, sans rien
## relire de la partie, déjà libérée.
func _with_other() -> void:
	var peer := root.multiplayer.multiplayer_peer
	if peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED \
			and not root.multiplayer.get_peers().is_empty():
		return
	_fail("l'autre joueur est parti au milieu : la cause est dans son journal")
	while true:
		await process_frame # jusqu'à la fin du processus (quit)


## Contrée de la position `pos`, comme le serveur la relève
## (JournalKeeper.region_at), d'après le relief du client.
func _region_at(pos: Vector3) -> String:
	var shape: WorldShape = _game.world.shape
	var col := shape.column(floori(pos.x), floori(pos.z))
	return Journal.region_of(col.y, shape.continentalness(floori(pos.x), floori(pos.z)), pos.y, col.x)


## D'où venir à pied à la bête `b` : les pieds d'un joueur à WALK_FROM blocs
## d'elle, à pied sec, sans marche de plus d'un bloc jusqu'à elle, ni rien à la
## hauteur du corps, ni place interdite aux bêtes (elle le suivra par là) ;
## Vector3.INF s'il n'y a pas de tel chemin.
func _walk_start(b: AnimalKeeper.Beast) -> Vector3:
	var world: World = _game.world
	var ground: AnimalGround = _game.server.animal_keeper.ground
	var is_solid := func(p: Vector3i) -> bool: return Blocks.is_solid(world.get_block(p))
	for side in 16:
		var dir := Vector2.from_angle(side * TAU / 16.0)
		var y := b.feet
		var clear := true
		for i in range(1, roundi(WALK_FROM * 2.0) + 1):
			var x := floori(b.pos.x + dir.x * i * 0.5)
			var z := floori(b.pos.z + dir.y * i * 0.5)
			var h := AnimalView.find_ground(Vector3i(x, y, z), is_solid)
			if is_nan(h) or absf(h - y) > 1.0 or AnimalGround.in_zone(ground.column(Vector2i(x, z), true)):
				clear = false
				break
			y = int(h)
			for up in 3:
				clear = clear and world.get_block(Vector3i(x, y + up, z)) == Blocks.AIR
			if not clear:
				break
		if clear:
			return Vector3(b.pos.x + dir.x * WALK_FROM, y, b.pos.z + dir.y * WALK_FROM)
	return Vector3.INF


## Hôte : une bête que le client va approcher au pas, en liberté (le seul
## moment où elles ne sont pas figées), craintive de préférence, en plein jour.
## Elle ne guette ni ne fuit, et accepte sa main. Renvoie la bête, ou null
## (échec).
func _host_walk(player: Player, guest: ServerPlayer) -> AnimalKeeper.Beast:
	var server: GameServer = _game.server
	var keeper := server.animal_keeper
	server.set_world_time(ceilf(server.world_time) + 0.5)
	keeper.frozen = true
	var b: AnimalKeeper.Beast = null
	var from := Vector3.INF
	for shy: bool in [true, false]:
		for c in keeper.beasts_near(Vector3(_welcome_anchor), WS.ANIMAL_SEND_RADIUS - 8.0):
			if b == null and (c.herd.def["temper"] == AnimalBrain.SHY) == shy and c.moves != AnimalGround.Moves.SWIM \
					and keeper.has_gift_for(c, guest) and not (c.herd.def["likes"] as Array).is_empty():
				from = _walk_start(c)
				if from.is_finite():
					b = c
	if b == null:
		_fail("aucune bête à approcher au pas")
		return null
	var item: String = b.herd.def["gift"]["item"]
	var n: int = b.herd.def["gift"]["n"]
	_tell(WALK_FILE, {"id": b.net_id, "generation": b.generation, "from": [from.x, from.y, from.z], "item": item, "n": n})
	# Il est arrivé, et ne bouge plus : elles revivent.
	if not await _until(player, func() -> bool: return guest.position.distance_to(from) < 1.0 \
			and guest.ground_speed(Time.get_ticks_msec()) < 0.1):
		_fail("le client n'est pas venu à %.0f blocs de la bête (%s au lieu de %s)" % [WALK_FROM, guest.position, from])
		return null
	var actions: Array = []
	server.animal_action.connect(func(id: int, action: String, beast: String, refusal: String) -> void:
		actions.append([id, action, beast, refusal])
		keeper.frozen = true, CONNECT_ONE_SHOT)
	var had := guest.inventory.get_item(item)
	var decided := b.decisions
	var gap := b.pos.distance_to(guest.position)
	var seen := {"afraid": false, "fastest": 0.0}
	keeper.frozen = false
	_tell(WALK_GO_FILE, {"go": true})
	var touched := await _until(player, func() -> bool:
		seen["afraid"] = seen["afraid"] or b.alert_until >= 0.0 or keeper._clock < b.flee_until
		seen["fastest"] = maxf(seen["fastest"], guest.ground_speed(Time.get_ticks_msec()))
		return not actions.is_empty())
	keeper.frozen = true
	var how := "%s (%s), approchée au pas depuis %.0f blocs, à %.1f blocs/s au plus" % [b.key, b.herd.def["key"], gap, seen["fastest"]]
	if not touched or actions != [[guest.peer_id, "approcher", b.key, ""]] or guest.inventory.get_item(item) != had + n:
		_fail("%s : %s, a eu peur : %s, client à %.1f blocs d'elle" % [how, actions, seen["afraid"], b.pos.distance_to(guest.position)])
		return null
	if seen["afraid"] or b.decisions < decided + WALK_DECISIONS or seen["fastest"] < WALK_SPEED * 0.5:
		_fail("%s : a eu peur : %s, %d décisions" % [how, seen["afraid"], b.decisions - decided])
		return null
	_log("bêtes : %s : elle reste (%d décisions) et donne son présent" % [how, b.decisions - decided])
	return b


## Hôte : donne au client de quoi nourrir la bête `b` (figée, son présent déjà
## donné) ; nourrie, elle revit, suit le client qui s'éloigne, puis tout se fige
## de nouveau. Elle ne « te suit » pas chez l'hôte.
func _host_feed(player: Player, guest: ServerPlayer, b: AnimalKeeper.Beast) -> bool:
	var server: GameServer = _game.server
	var keeper := server.animal_keeper
	var treat: String = b.herd.def["likes"][0]
	guest.inventory.add_item(treat, 1)
	server._send_inventory(guest)
	var had := guest.inventory.get_item(treat)
	var fed_at := b.pos
	var actions: Array = []
	server.animal_action.connect(func(id: int, action: String, beast: String, refusal: String) -> void:
		actions.append([id, action, beast, refusal])
		keeper.frozen = false, CONNECT_ONE_SHOT)
	_tell(FEED_FILE, {"id": b.net_id, "generation": b.generation, "item": treat, "had": had})
	if not await _until(player, func() -> bool: return not actions.is_empty()):
		_fail("le client n'a pas nourri la bête %s" % b.key)
		return false
	if actions != [[guest.peer_id, "approcher", b.key, ""]] or guest.inventory.get_item(treat) != had - 1 \
			or not AnimalKeeper.follows(b, guest.key):
		_fail("nourrie par le client : %s, %d %s sur %d, suit « %s »" % [actions, guest.inventory.get_item(treat), treat, had, b.follow_key])
		return false
	if guest.journal.has(Journal.ETAPES, Journal.ANIMAL_FOLLOWS):
		_fail("« Un bout de chemin ensemble » au carnet du client avant tout pas derrière lui")
		return false
	var came := await _until(player, func() -> bool:
		return b.pos.distance_to(fed_at) >= FEED_MOVED and b.pos.distance_to(guest.position) <= FEED_GAP and not b.moving \
			and guest.journal.has(Journal.ETAPES, Journal.ANIMAL_FOLLOWS) \
			and guest.position.distance_to(fed_at) >= FEED_WALK * 0.75 and guest.ground_speed(Time.get_ticks_msec()) < 0.1)
	keeper.frozen = true
	if not came or not AnimalKeeper.follows(b, guest.key):
		_fail("%s ne suit pas le client : en %s, nourrie en %s, client en %s" % [b.key, b.pos, fed_at, guest.position])
		return false
	var v: AnimalView = (_game.animal_field as AnimalField).view_of(b.net_id, b.generation)
	if v == null or v.follows():
		_fail("%s suit l'hôte, à ce qu'il voit" % b.key)
		return false
	_log("bêtes : %s, nourrie par le client (%s), l'a suivi sur %.1f blocs, à %.1f blocs de lui" % [b.key, treat,
		b.pos.distance_to(fed_at), b.pos.distance_to(guest.position)])
	return true


## Places (pieds du joueur, qui vole) d'où l'on voit la bête `b` à TOUCH_GAP
## blocs, rien entre elle et l'œil : ni bloc, ni autre bête (on vise la première).
func _touch_spots(b: AnimalKeeper.Beast) -> Array[Vector3]:
	var world: World = _game.world
	var size: Vector3 = b.herd.def["size"]
	var heart := b.pos + Vector3.UP * size.y * 0.5
	var out: Array[Vector3] = []
	for side in 8:
		var out_dir := Vector3.FORWARD.rotated(Vector3.UP, side * PI / 4.0)
		var feet := b.pos + out_dir * (maxf(size.x, size.z) * 0.5 + TOUCH_GAP) + Vector3.UP * 0.3
		var eye := feet + Vector3.UP * WS.PLAYER_EYE_HEIGHT
		var clear := not _is_behind_another(b, eye, heart)
		for i in 21:
			clear = clear and not Blocks.is_solid(world.get_block(Vector3i(eye.lerp(heart, i / 20.0).floor())))
		# Et la place du corps, sans rien qui le repousse.
		for y: float in [-0.1, 0.9, 1.8]:
			for x: float in [-0.5, 0.5]:
				for z: float in [-0.5, 0.5]:
					clear = clear and not Blocks.is_solid(world.get_block(Vector3i((feet + Vector3(x, y, z)).floor())))
		if clear:
			out.append(feet)
	return out


## Vrai si une autre bête que `b` passe entre l'œil et `heart`, ou les frôle (le sol
## montré la porte un peu plus haut ou plus bas que la grille).
func _is_behind_another(b: AnimalKeeper.Beast, eye: Vector3, heart: Vector3) -> bool:
	for c in _game.server.animal_keeper.all_beasts():
		var size: Vector3 = c.herd.def["size"] + Vector3(0.4, BEASTS_GAP_MAX, 0.4)
		if c != b and AnimalAim.ray_distance(eye, eye.direction_to(heart), c.pos + Vector3.UP * Animals.body_lift(c.herd.def), c.yaw, size) \
				<= eye.distance_to(heart):
			return true
	return false


## Se tourne vers le corps de la bête affichée, et attend de la viser.
func _aim_at_beast(player: Player, v: AnimalView) -> bool:
	return await _until(player, func() -> bool:
		if not is_instance_valid(v):
			return false
		_look_at_beast(player, v)
		return player.interaction.beast() == v)


static func _look_at_beast(player: Player, v: AnimalView) -> void:
	var d := v.position + Vector3.UP * (v.def["size"] as Vector3).y * 0.5 - player.head.global_position
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


## Hôte : le client approche la main d'une bête, l'hôte aussi (chacun son
## présent) ; le client la frappe de trop loin, puis pour de bon. Renvoie la
## bête, ou null (échec).
func _host_touch(player: Player, guest: ServerPlayer, near: Array[AnimalKeeper.Beast]) -> AnimalKeeper.Beast:
	var server: GameServer = _game.server
	var keeper := server.animal_keeper
	var field: AnimalField = _game.animal_field
	var host_sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	var b: AnimalKeeper.Beast = null
	var spots: Array[Vector3] = []
	for c in near:
		if b == null and keeper.has_gift_for(c, guest) and keeper.has_gift_for(c, host_sp) and c.moves != AnimalGround.Moves.SWIM:
			spots = _touch_spots(c)
			if spots.size() >= 2:
				b = c
	if b == null:
		_fail("aucune bête à approcher parmi %d" % near.size())
		return null
	var item: String = b.herd.def["gift"]["item"]
	var n: int = b.herd.def["gift"]["n"]
	var actions: Array = []
	server.animal_action.connect(func(id: int, action: String, beast: String, refusal: String) -> void:
		actions.append([id, action, beast, refusal]))
	var avatar: RemotePlayer = _game.remote_players.get(guest.peer_id)
	var tends := int(avatar.gesture_counts.get(WS.GESTURE_TEND, 0))
	var digs := int(avatar.gesture_counts.get(WS.GESTURE_DIG, 0))
	var had := guest.inventory.get_item(item)
	var feet := spots[0]
	_tell(TOUCH_FILE, {"id": b.net_id, "generation": b.generation, "feet": [feet.x, feet.y, feet.z], "item": item, "n": n})
	# La main du client.
	if not await _until(player, func() -> bool: return not actions.is_empty() \
			and int(avatar.gesture_counts.get(WS.GESTURE_TEND, 0)) > tends):
		_fail("le client n'a pas approché la main (%s, gestes %s)" % [actions, avatar.gesture_counts])
		return null
	if actions != [[guest.peer_id, "approcher", b.key, ""]] or guest.inventory.get_item(item) != had + n:
		_fail("présent du client : %s, %d %s" % [actions, guest.inventory.get_item(item), item])
		return null
	if keeper.has_gift_for(b, guest) or not keeper.has_gift_for(b, host_sp):
		_fail("présent encore prêt : client %s, hôte %s" % [keeper.has_gift_for(b, guest), keeper.has_gift_for(b, host_sp)])
		return null
	# La main de l'hôte, sur la même bête, le même jour.
	_teleport_host(player, spots[1])
	var v := field.view_of(b.net_id, b.generation)
	if v == null or not await _aim_at_beast(player, v) or not v.has_gift():
		_fail("l'hôte ne vise pas la bête %s (il vise %s), ou n'y voit pas son présent (%s)" % [b.key, player.interaction.beast(),
			v != null and is_instance_valid(v) and v.has_gift()])
		return null
	had = host_sp.inventory.get_item(item)
	player.interact()
	if actions.back() != [WS.SERVER_PEER_ID, "approcher", b.key, ""] or host_sp.inventory.get_item(item) != had + n:
		_fail("présent de l'hôte : %s, %d %s" % [actions, host_sp.inventory.get_item(item), item])
		return null
	_log("bêtes : %s a donné son présent (%d %s) au client puis à l'hôte, le même jour" % [b.key, n, item])
	# Le coup de trop loin, puis celui qui porte.
	if not await _until(player, func() -> bool: return actions.size() >= 3):
		_fail("pas de coup du client")
		return null
	if actions[2] != [guest.peer_id, "frapper", b.key, AnimalKeeper.REFUSAL_TOO_FAR] or keeper.is_wary(b, guest.key) \
			or keeper.shown_activity(b) == AnimalBrain.Activity.STARTLE:
		_fail("coup de trop loin : %s, méfiante %s" % [actions[2], keeper.is_wary(b, guest.key)])
		return null
	if not await _until(player, func() -> bool: return actions.size() >= 4 \
			and int(avatar.gesture_counts.get(WS.GESTURE_DIG, 0)) > digs):
		_fail("le coup du client n'est pas vu (%s, gestes %s)" % [actions, avatar.gesture_counts])
		return null
	if actions[3] != [guest.peer_id, "frapper", b.key, ""] or not keeper.is_wary(b, guest.key) or keeper.is_wary(b, host_sp.key) \
			or int(avatar.gesture_counts[WS.GESTURE_DIG]) != digs + 1:
		_fail("coup du client : %s, méfiante du client %s, de l'hôte %s, gestes %s"
			% [actions[3], keeper.is_wary(b, guest.key), keeper.is_wary(b, host_sp.key), avatar.gesture_counts])
		return null
	_log("bêtes : frappée de trop loin, rien ; de près, elle se méfie du client seul")
	return b


## Client : vient au pas à la bête en liberté que l'hôte lui désigne, approche
## la main (E), reçoit son présent.
func _client_walk(player: Player) -> bool:
	var field: AnimalField = _game.animal_field
	var read: Variant = await _hear(WALK_FILE, player)
	if not read is Dictionary:
		_fail("pas de bête à approcher au pas")
		return false
	var from := Vector3(read["from"][0], read["from"][1], read["from"][2])
	var item: String = read["item"]
	var n := int(read["n"])
	await _fly_to(player, Vector3(from.x, player.global_position.y, from.z))
	await _fly_to(player, from)
	if await _hear(WALK_GO_FILE, player) == null:
		_fail("pas de signal de l'hôte pour partir")
		return false
	var v := field.view_of(int(read["id"]), int(read["generation"]))
	if v == null or not v.has_gift():
		_fail("bête n° %d : pas affichée, ou sans présent" % int(read["id"]))
		return false
	var inventory: Inventory = _game.inventory
	var had := inventory.get_item(item)
	var mark := _notice_mark()
	var said := AnimalTexts.gift(v.species_key, item, n)
	if not await _walk_to(player, v):
		_fail("le client n'arrive pas à la bête n° %d (lui en %s)" % [int(read["id"]), player.global_position])
		return false
	player.interact()
	if not await _until(player, func() -> bool: return inventory.get_item(item) == had + n and not v.has_gift() \
			and _notice_log.slice(mark).has(said)):
		_fail("présent après l'approche au pas : %d %s, encore prêt %s, méfiante %s, messages %s"
			% [inventory.get_item(item), item, v.has_gift(), v.is_wary(), _notice_log.slice(mark)])
		return false
	# Le geste est noté après le message du présent.
	if not await _until(player, func() -> bool: return (_game.journal as Journal).has(Journal.SAVOIR_FAIRE, Journal.TEND_ANIMAL)):
		_fail("« Approcher une bête » absent du carnet du client")
		return false
	# Au carnet (étape 9) : l'espèce avec sa contrée, « vue d'abord par… »,
	# puis ses faits, un message chacun ; « approchée » vient au relevé suivant.
	var journal: Journal = _game.journal
	var species := v.species_key
	var facts := func() -> Array: return Journal.FACTS.filter(func(f: String) -> bool: return journal.has_fact(Journal.BETES, species, f))
	if not await _until(player, func() -> bool: return ([Journal.FACT_CLOSE, Journal.FACT_PETTED, Journal.FACT_GIFT] as Array).all(
			func(f: String) -> bool: return facts.call().has(f))):
		_fail("faits du carnet sur %s : %s" % [species, journal.entry_of(Journal.BETES, species)])
		return false
	var entry := journal.entry_of(Journal.BETES, species)
	var first: String = _game.discoveries.by_of(Journal.BETES, species)
	if not CarnetContent.has_entry(Journal.CONTREES, str(entry.get(Journal.ENTRY_REGION))) or Journal.entry_day(entry) < 1 \
			or not first in [HOST_NICK, CLIENT_NICK]:
		_fail("entrée de %s au carnet : %s, vue d'abord par « %s »" % [species, entry, first])
		return false
	_log("bêtes : approchée au pas, « %s » ; au carnet : %s, %s (vue d'abord par %s)" % [said, entry[Journal.ENTRY_REGION], facts.call(), first])
	return await _client_feed(player, v, from)


## Client : donne à la bête `v`, devant lui, ce que l'hôte lui a donné pour
## elle ; puis s'éloigne vers `from`, d'où il est venu : elle le suit.
func _client_feed(player: Player, v: AnimalView, from: Vector3) -> bool:
	var read: Variant = await _hear(FEED_FILE, player)
	if not read is Dictionary or int(read["id"]) != v.net_id:
		_fail("rien pour nourrir la bête n° %d (%s)" % [v.net_id, read])
		return false
	var item: String = read["item"]
	var had := int(read["had"])
	var inventory: Inventory = _game.inventory
	if not await _until(player, func() -> bool: return inventory.get_item(item) == had) or not await _aim_at_beast(player, v):
		_fail("de quoi nourrir la bête : %d %s sur %d" % [inventory.get_item(item), item, had])
		return false
	await _until(player, _after(WS.ANIMAL_TEND_INTERVAL * 2.0))
	var hint: String = _game.hud.hint_text()
	if v.follows() or not Items.display_name(item) in hint or not KeyLabels.of("interact") in hint:
		_fail("aide devant une bête à nourrir : « %s », suit déjà : %s" % [hint, v.follows()])
		return false
	var fed_at := v.position
	player.interact()
	if inventory.get_item(item) != had:
		_fail("nourrir prédit par le client")
		return false
	var journal: Journal = _game.journal
	if not await _until(player, func() -> bool: return inventory.get_item(item) == had - 1 and v.follows() \
			and journal.has(Journal.SAVOIR_FAIRE, Journal.FEED_ANIMAL) \
			and journal.has_fact(Journal.BETES, v.species_key, Journal.FACT_FED)):
		_fail("nourrie : %d %s sur %d, suit %s, carnet %s" % [inventory.get_item(item), item, had, v.follows(),
			journal.entry_of(Journal.BETES, v.species_key)])
		return false
	await _walk_off(player, from, FEED_WALK)
	if not await _until(player, func() -> bool: return v.position.distance_to(fed_at) >= FEED_MOVED \
			and v.position.distance_to(player.global_position) <= FEED_GAP + BEASTS_GAP_MAX and v.follows() \
			and journal.has(Journal.ETAPES, Journal.ANIMAL_FOLLOWS)):
		_fail("la bête nourrie ne vient pas : en %s, nourrie en %s, client en %s, suit %s, étape au carnet %s" % [v.position, fed_at,
			player.global_position, v.follows(), journal.has(Journal.ETAPES, Journal.ANIMAL_FOLLOWS)])
		return false
	_log("bêtes : nourrie (%s), elle le suit : %.1f blocs derrière lui ; au carnet" % [item, v.position.distance_to(player.global_position)])
	return true


## Client : sa main sur la bête que l'hôte lui désigne, le présent de celle-ci,
## la main de l'hôte ; puis un coup de trop loin, et un qui porte.
func _client_touch(player: Player) -> bool:
	var field: AnimalField = _game.animal_field
	var read: Variant = await _hear(TOUCH_FILE, player)
	if not read is Dictionary:
		_fail("pas de bête à approcher")
		return false
	var feet := Vector3(read["feet"][0], read["feet"][1], read["feet"][2])
	var item: String = read["item"]
	await _fly_to(player, feet)
	var v := field.view_of(int(read["id"]), int(read["generation"]))
	if v == null or not await _aim_at_beast(player, v):
		_fail("le client ne vise pas la bête n° %d depuis %s" % [int(read["id"]), feet])
		return false
	if not v.has_gift() or v.is_wary():
		_fail("bête n° %d : présent %s, méfiante %s" % [v.net_id, v.has_gift(), v.is_wary()])
		return false
	var inventory: Inventory = _game.inventory
	var had := inventory.get_item(item)
	var mark := _notice_mark()
	var said := AnimalTexts.gift(v.species_key, item, int(read["n"]))
	var host_avatar: RemotePlayer = _game.remote_players.get(WS.SERVER_PEER_ID)
	var tends := int(host_avatar.gesture_counts.get(WS.GESTURE_TEND, 0))
	player.interact()
	if inventory.get_item(item) != had:
		_fail("présent prédit par le client")
		return false
	if not await _until(player, func() -> bool: return inventory.get_item(item) == had + int(read["n"]) and not v.has_gift() \
			and _notice_log.slice(mark).has(said)):
		_fail("présent du client : %d %s, encore prêt %s, messages %s" % [inventory.get_item(item), item, v.has_gift(), _notice_log.slice(mark)])
		return false
	if not await _until(player, func() -> bool: return int(host_avatar.gesture_counts.get(WS.GESTURE_TEND, 0)) > tends):
		_fail("le client n'a pas vu l'hôte approcher la main")
		return false
	_log("bêtes : « %s » ; l'hôte en approche la main à son tour" % said)
	# De trop loin : la demande part quand même, la bête ne sent rien.
	await _fly_to(player, feet + Vector3.UP * TOUCH_TOO_FAR)
	player.server.request_hit_animal.rpc_id(WS.SERVER_PEER_ID, v.net_id, v.generation, player.global_position)
	await _until(player, _after(BEASTS_SETTLE))
	if v.is_wary():
		_fail("frappée de %.0f blocs : elle se méfie" % TOUCH_TOO_FAR)
		return false
	await _fly_to(player, feet)
	if not await _aim_at_beast(player, v) or not player.interaction.hit_beast():
		_fail("le client ne peut pas frapper la bête")
		return false
	if not await _until(player, func() -> bool: return v.is_wary()):
		_fail("frappée par le client : elle ne se méfie pas de lui")
		return false
	if inventory.get_item(item) != had + int(read["n"]):
		_fail("frapper a changé son inventaire")
		return false
	_log("bêtes : frappée, elle se méfie de lui")
	return true


## Vrai une fois `seconds` écoulées (pour _until).
static func _after(seconds: float) -> Callable:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	return func() -> bool: return Time.get_ticks_msec() >= until


## Le client rejoint l'hôte au-dessus du troupeau d'accueil, compare ce qu'ils
## voient, puis s'en va à BEASTS_LEAVE blocs.
func _client_beasts(player: Player) -> bool:
	var field: AnimalField = _game.animal_field
	var anchor := Vector3(_welcome_anchor)
	# Par le haut : les bêtes ne le voient pas passer.
	await _fly_to(player, player.global_position + Vector3(0, BEASTS_MEET_CLIENT.y, 0))
	await _fly_to(player, anchor + BEASTS_MEET_CLIENT)
	if not await _client_walk(player) or not await _client_touch(player):
		return false
	await _fly_to(player, anchor + BEASTS_MEET_CLIENT)
	var read: Variant = await _hear(BEASTS_FILE, player)
	if not read is Dictionary or not (read as Dictionary).get("seen") is Array:
		_fail("pas de nouvelles des bêtes de l'hôte (%s)" % [read])
		return false
	var a: Array = read["anchor"]
	if Vector3i(int(a[0]), int(a[1]), int(a[2])) != _welcome_anchor:
		_fail("ancre du troupeau d'accueil : %s chez le serveur, %s calculée par le client" % [a, _welcome_anchor])
		return false
	var gap := 0.0
	var wary := 0
	var known := {}
	for e: Dictionary in read["seen"]:
		var v := field.view_of(int(e["id"]), int(e["generation"]))
		var p: Array = e["pos"]
		var there := Vector3(p[0], p[1], p[2])
		if v == null or v.species_key != e["species"] or v.position.distance_to(there) > BEASTS_GAP_MAX:
			_fail("bête n° %d : %s en %s chez l'hôte, %s chez le client" % [int(e["id"]), e["species"], there,
				"%s en %s" % [v.species_key, v.position] if v != null else "absente"])
			return false
		if v.is_wary() != bool(e["wary_of_client"]):
			_fail("bête n° %d : méfiante envers le client %s, attendu %s" % [int(e["id"]), v.is_wary(), e["wary_of_client"]])
			return false
		gap = maxf(gap, v.position.distance_to(there))
		wary += int(v.is_wary())
		known[[v.net_id, v.generation]] = true
	if known.is_empty() or wary == 0:
		_fail("aucune bête à comparer (%d, dont %d méfiantes)" % [known.size(), wary])
		return false
	_log("bêtes : les %d mêmes que l'hôte, aux mêmes places (écart %.2f au plus), %d méfiantes envers le client seul"
		% [known.size(), gap, wary])
	# Il s'éloigne, du côté où il reste du monde.
	var side := -1.0 if anchor.x > WS.WORLD_SIZE / 2.0 else 1.0
	await _fly_to(player, player.global_position + Vector3(side * BEASTS_LEAVE, 0, 0))
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int((WS.ANIMAL_STALE_SECONDS + 0.5) * 1000.0):
		player.velocity = Vector3.ZERO
		await physics_frame
	for id: int in field.views:
		var v: AnimalView = field.views[id]
		var d := Vector2(v.target.x - player.global_position.x, v.target.z - player.global_position.z).length()
		if known.has([v.net_id, v.generation]) or d > WS.ANIMAL_SEND_RADIUS + 2.0:
			_fail("bête n° %d encore affichée à %.0f blocs" % [v.net_id, d])
			return false
	if field.largest_packet > AnimalSnapshot.byte_size(WS.ANIMAL_SNAPSHOT_MAX):
		_fail("instantané trop grand : %d octets" % field.largest_packet)
		return false
	_log("bêtes : à %.0f blocs, plus aucune de celles-là ; %s" % [BEASTS_LEAVE, field.debug_text()])
	return true


## Scénario Voyage, hôte : ouvre le monde, attend le client et son
## évanouissement, puis son départ.
func _run_voyage_host() -> void:
	_remove_dir(WS.SAVES_DIR.path_join(WORLD_VOYAGE))
	if _session.start_host(WORLD_VOYAGE, SEED, PORT, WS.RULES_VOYAGE) != OK:
		return _fail("impossible d'ouvrir le port %d" % PORT)
	var player := await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur hôte n'a pas atterri")
	if not _display_as_asked():
		return
	if not _game.server.rules().body_enabled() or _game.hud.body_gauges.health != WS.BODY_HEALTH_MAX:
		return _fail("monde Voyage sans corps chez l'hôte")
	var fainted: Array[int] = []
	_game.server.fainted.connect(func(peer: int) -> void: fainted.append(peer))
	_log(CLIENT_AWAITED)
	var t0 := Time.get_ticks_msec()
	while _game.server.players.size() < 2 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if _game.server.players.size() < 2:
		return _fail("le client Voyage n'est pas venu")
	var client_id := 0
	for id: int in _game.server.players:
		if id != WS.SERVER_PEER_ID:
			client_id = id
	if not await _sees_feet_on_own_ground(player, client_id):
		return
	if not await _voyage_host_meal(client_id):
		return
	var inv_before: Dictionary = _game.server.get_player(client_id).inventory.to_save()
	t0 = Time.get_ticks_msec()
	while fainted.is_empty() and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	var cp: ServerPlayer = _game.server.get_player(client_id)
	if fainted != [client_id] or cp == null or cp.body.health != WS.BODY_FAINT_HEALTH or cp.inventory.to_save() != inv_before:
		return _fail("évanouissement du client mal vu par l'hôte (%s, forces %s)" % [fainted, cp.body.health if cp != null else -1])
	if _game.hud.body_gauges.health != WS.BODY_HEALTH_MAX or _game.faints_received != 0:
		return _fail("l'hôte ne devrait rien avoir senti")
	_log("évanouissement du client vu par le serveur : forces %d, sac intact" % cp.body.health)
	t0 = Time.get_ticks_msec()
	while root.multiplayer.get_peers().size() > 0 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	_log("Voyage : RÉUSSI")
	_game.free()
	_session.stop()
	_remove_dir(WS.SAVES_DIR.path_join(WORLD_VOYAGE))
	quit(0)


## Les énigmes des pierres, à deux et en Voyage : l'hôte lit la gravure du marais et
## pose presque tout le chemin ; le client arrive au milieu et le finit ; puis il
## mène un daguet, nourri d'une baie, jusqu'à la pierre de la forêt.
func _run_riddle_host() -> void:
	_remove_dir(WS.SAVES_DIR.path_join(WORLD_RIDDLE))
	_remove_files([RIDDLE_MOSS_FILE, RIDDLE_DEER_FILE])
	if _session.start_host(WORLD_RIDDLE, RIDDLE_SEED, PORT, WS.RULES_VOYAGE) != OK:
		return _fail("impossible d'ouvrir le port %d" % PORT)
	var player := await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur hôte n'a pas atterri")
	if not _display_as_asked():
		return
	var server: GameServer = _game.server
	var keeper := server.waystone_keeper
	var me := server.get_player(WS.SERVER_PEER_ID)
	var marsh := _riddle_stone(keeper.state, StoneRiddles.MOSS_PATH)
	var forest := _riddle_stone(keeper.state, StoneRiddles.DEER_FOLLOWS)
	if marsh == null or forest == null:
		return _fail("les deux énigmes attendues dans ce monde")
	server.world_time = RIDDLE_NIGHT
	var way := _moss_way(server.world, marsh.pos)
	if way.size() <= RIDDLE_LEFT:
		return _fail("pas de chemin à poser (%s)" % [way])
	await _bring(me, _by(way[-1]), player)
	var read := server.handle_offer(me.peer_id, marsh.top())
	if read != WaystoneKeeper.RIDDLE_TOO_FAR:
		return _fail("gravure lue de trop loin : « %s »" % read)
	await _bring(me, _by(way[0]), player)
	read = server.handle_offer(me.peer_id, marsh.top())
	if not StoneRiddles.is_told(read) or not _card_seen(StoneRiddles.CARD_TITLE):
		return _fail("la gravure n'est pas sur une carte de texte : « %s »" % read)
	# De l'eau vers la pierre ; les RIDDLE_LEFT dernières au client.
	me.inventory.add(Blocks.GLOWMOSS, way.size())
	for i in range(way.size() - 1, RIDDLE_LEFT - 1, -1):
		me.position = _by(way[i])
		var refusal := server.handle_place(me.peer_id, way[i], Blocks.GLOWMOSS)
		if refusal != "":
			return _fail("mousse n° %d refusée à l'hôte : %s" % [i, refusal])
	if marsh.lit:
		return _fail("la pierre s'est rallumée sans tout son chemin")
	await _bring(me, _by(way[-1]), player) # il regarde, à l'écart de la dernière case
	_log("gravure lue, %d mousses posées, il en manque %d" % [way.size() - RIDDLE_LEFT, RIDDLE_LEFT])
	_log(CLIENT_AWAITED)
	if not await _until_alone(func() -> bool: return server.players.size() == 2):
		return _fail("le client n'est pas venu")
	var guest: ServerPlayer = null
	for id: int in server.players:
		if id != WS.SERVER_PEER_ID:
			guest = server.players[id]
	if not await _until(player, func() -> bool: return guest.arrived):
		return _fail("le client n'est pas arrivé")
	guest.inventory.add(Blocks.GLOWMOSS, RIDDLE_LEFT)
	server._send_inventory(guest)
	await _bring(guest, _by(way[RIDDLE_LEFT]), player)
	_tell(RIDDLE_MOSS_FILE, {"way": way.map(func(c: Vector3i) -> Array: return [c.x, c.y, c.z])})
	if not await _until(player, func() -> bool: return (_game.waystones.stones[marsh.key] as Waystones.Stone).lit):
		return _fail("la pierre du marais n'est pas rallumée chez l'hôte (chemin entier : %s, client en %s, mousses %s)" % [
			StoneRiddles.moss_path(server.world.get_block, marsh.pos), guest.position,
			way.map(func(c: Vector3i) -> int: return server.world.get_block(c))])
	if guest.inventory.get_count(Blocks.GLOWMOSS) != 0:
		return _fail("mousses du client : %d de trop" % guest.inventory.get_count(Blocks.GLOWMOSS))
	_log("pierre du marais rallumée par %s, le client a posé les dernières mousses" % marsh.lit_by)

	# Le daguet : le client, qui a presque le ventre vide, lui donne une de ses baies.
	server.world_time = RIDDLE_DAY
	var animals := server.animal_keeper
	var herd := keeper.deer_herd(forest.pos)
	if herd.is_empty():
		return _fail("pas de daguets près de la pierre de la forêt")
	guest.inventory.add_item(BERRIES, 1)
	server._send_inventory(guest)
	guest.body.appetite = RIDDLE_APPETITE
	server._send_body(guest, Body.CAUSE_NONE)
	var health := guest.body.health
	animals.frozen = true
	await _bring(guest, Vector3(herd["anchor"]) + Vector3(0.5, 0.0, 0.5), player)
	animals.frozen = false
	if not await _until(player, func() -> bool: return animals.herds.has(herd["key"])):
		return _fail("les daguets ne se réveillent pas")
	animals.frozen = true
	var deer: AnimalKeeper.Beast = animals.herds[herd["key"]].beasts[0]
	await _bring(guest, deer.pos + Vector3(RIDDLE_BESIDE, 0.0, 0.0), player)
	server.animal_action.connect(func(_id: int, _action: String, _beast: String, _refusal: String) -> void:
		animals.frozen = not AnimalKeeper.follows(deer, guest.key))
	_tell(RIDDLE_DEER_FILE, {"id": deer.net_id, "generation": deer.generation, "goal": [forest.pos.x, forest.pos.z]})
	if not await _until(player, func() -> bool: return (_game.waystones.stones[forest.key] as Waystones.Stone).lit):
		return _fail("la pierre de la forêt n'est pas rallumée (daguet en %s, suit « %s », client en %s)" % [deer.pos, deer.follow_key, guest.position])
	if forest.lit_by != CLIENT_NICK or guest.inventory.get_item(BERRIES) != 0 or guest.body.health != health \
			or Body.appetite_pips(guest.body.appetite) < RIDDLE_APPETITE - 1:
		return _fail("rallumée par %s ; client : %d baies, forces %d sur %d, appétit %s" % [forest.lit_by, guest.inventory.get_item(BERRIES),
			guest.body.health, health, guest.body.appetite])
	_log("pierre de la forêt rallumée par le client ; forces %d, appétit %d" % [guest.body.health, Body.appetite_pips(guest.body.appetite)])
	await _until_alone(func() -> bool: return root.multiplayer.get_peers().is_empty())
	_log("énigmes : RÉUSSI")
	_game.free()
	_session.stop()
	_remove_dir(WS.SAVES_DIR.path_join(WORLD_RIDDLE))
	_remove_files([RIDDLE_MOSS_FILE, RIDDLE_DEER_FILE])
	quit(0)


func _run_riddle_client() -> void:
	if not await _connect():
		return _fail("pas connecté à l'hôte (énigmes)")
	var player := await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur client n'a pas atterri (énigmes)")
	if not _display_as_asked():
		return
	var world: World = _game.world
	var ws: Waystones = _game.waystones
	var read: Variant = await _hear(RIDDLE_MOSS_FILE, player)
	if not read is Dictionary:
		return _fail("pas de chemin à finir")
	var way: Array = (read["way"] as Array).map(func(c: Array) -> Vector3i: return Vector3i(int(c[0]), int(c[1]), int(c[2])))
	var marsh := _riddle_stone(ws, StoneRiddles.MOSS_PATH)
	if marsh == null or not Waystones.has_riddle(marsh) or marsh.lit:
		return _fail("l'énigme du marais n'est pas arrivée avec le monde")
	if not await _until(player, func() -> bool:
			return player.global_position.distance_to(_by(way[RIDDLE_LEFT])) < 3.0 and not player.waiting_for_terrain \
				and way.slice(RIDDLE_LEFT).all(func(c: Vector3i) -> bool: return world.get_block(c) == Blocks.GLOWMOSS)):
		return _fail("les mousses posées avant l'arrivée du client lui manquent (client en %s)" % player.global_position)
	# Ce qu'on en dit : jamais une offrande.
	player.interaction.target = marsh.top()
	var said: Array = [_game.hud.hint_text(), MapView.hover_text({"kind": MapView.LAYER_STONE, "key": marsh.key}, ws),
		Waystones.fill(CarnetContent.field_of(Journal.PIERRES, "waystone:stone", "text_riddle"), marsh)]
	if said.any(func(l: String) -> bool: return l.is_empty() or l.contains(Blocks.get_display_name(Waystones.offering_id(marsh)))) \
			or not said[1].contains(StoneRiddles.WAITS[marsh.riddle]):
		return _fail("ce qui se dit de la pierre à énigme : %s" % [said])
	player.interact()
	if not await _until(player, func() -> bool: return _card_seen(StoneRiddles.CARD_TITLE)):
		return _fail("la gravure n'arrive pas au client")
	player.interaction.target = null
	for i in range(RIDDLE_LEFT - 1, -1, -1):
		if not await _until(player, func() -> bool: return _game.inventory.get_count(Blocks.GLOWMOSS) == i + 1):
			return _fail("mousses du client : %d, %d attendues" % [_game.inventory.get_count(Blocks.GLOWMOSS), i + 1])
		if (ws.stones[marsh.key] as Waystones.Stone).lit:
			return _fail("rallumée avant la dernière mousse")
		_game.server.request_place.rpc_id(WS.SERVER_PEER_ID, way[i], Blocks.GLOWMOSS, player.global_position)
	if not await _until(player, func() -> bool: return (ws.stones[marsh.key] as Waystones.Stone).lit \
			and world.get_block(marsh.top()) == Blocks.WAYSTONE_LIT \
			and _game.journal.has(Journal.FRAGMENTS, ws.stones[marsh.key].fragment)):
		return _fail("la pierre du marais ne se rallume pas chez le client")
	_log("arrivé au milieu, chemin fini : pierre rallumée, fragment lu")

	read = await _hear(RIDDLE_DEER_FILE, player)
	if not read is Dictionary:
		return _fail("pas de daguet à mener")
	var field: AnimalField = _game.animal_field
	if not await _until(player, func() -> bool: return field.view_of(int(read["id"]), int(read["generation"])) != null \
			and _game.inventory.get_item(BERRIES) == 1):
		return _fail("ni daguet, ni baie chez le client")
	var v := field.view_of(int(read["id"]), int(read["generation"]))
	if not await _aim_at_beast(player, v):
		return _fail("le client ne vise pas le daguet")
	# Un présent d'abord, s'il en a un ; puis la baie.
	if not await _until(player, func() -> bool:
			if not v.follows() and Engine.get_physics_frames() % 60 == 0:
				_look_at_beast(player, v)
				player.interact()
			return v.follows()):
		return _fail("le daguet ne suit pas (« %s »)" % _game.hud.hint_text())
	var goal := Vector2(float(read["goal"][0]) + 0.5, float(read["goal"][1]) + 0.5)
	player.flying = true
	var mask := player.collision_mask
	player.collision_mask = 0
	var there := await _until(player, func() -> bool:
		var way_left := goal - Vector2(player.global_position.x, player.global_position.z)
		if way_left.length() > RIDDLE_STOP and v.position.distance_to(player.global_position) < RIDDLE_LAG:
			_step_on_ground(player, way_left)
		return ws.stones.values().filter(func(s: Waystones.Stone) -> bool: return s.riddle == StoneRiddles.DEER_FOLLOWS and s.lit).size() == 1)
	player.collision_mask = mask
	if not there:
		return _fail("le daguet n'est pas venu à la pierre (en %s, suit %s, client en %s)" % [v.position, v.follows(), player.global_position])
	if not await _wait_notification(WaystoneKeeper.LIT_SELF):
		return _fail("pas de message « %s »" % WaystoneKeeper.LIT_SELF)
	_log("daguet mené à la pierre de la forêt, rallumée ; appétit %s" % _game.body.get("appetite"))
	_log("énigmes : RÉUSSI")
	_game.free()
	_session.stop()
	quit(0)


static func _riddle_stone(ws: Waystones, riddle: String) -> Waystones.Stone:
	for key: String in ws.stones:
		if (ws.stones[key] as Waystones.Stone).riddle == riddle:
			return ws.stones[key]
	return null


## Debout sur la mousse posée en `cell`.
static func _by(cell: Vector3i) -> Vector3:
	return Vector3(cell) + Vector3(0.5, 1.0, 0.5)


## Hôte : pose un joueur ailleurs, par le chemin de tout déplacement du serveur, et
## attend qu'il s'y dise.
func _bring(p: ServerPlayer, at: Vector3, player: Player) -> void:
	_game.server._move_player_to(p, at)
	_game.receive_teleport.rpc_id(p.peer_id, at, 0, Vector3.ZERO)
	var here := func() -> bool: return not player.waiting_for_terrain and p.position.distance_to(at) < 4.0
	if _game.server.players.size() < 2:
		await create_timer(1.0).timeout
		await _until_alone(here)
		return
	await _until(player, _after(1.0))
	await _until(player, here)


## Le dragon, à deux : l'annonce de l'option à chacun, son réveil devant les deux, puis sa
## ronde pendant que le client marche : son chemin se refait en vol, et le client le voit là
## où il est chez l'hôte.
func _run_dragon_host() -> void:
	_remove_dir(WS.SAVES_DIR.path_join(WORLD_DRAGON))
	_remove_files([DRAGON_FILE])
	if _session.start_host(WORLD_DRAGON, DRAGON_SEED, PORT) != OK:
		return _fail("impossible d'ouvrir le port %d" % PORT)
	_session.options = {WS.RULE_GREAT_BEASTS: true} # comme un monde neuf commencé au menu
	var player := await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur hôte n'a pas atterri")
	var server: GameServer = _game.server
	var great := server.great_keeper
	if great == null or not await _until_alone(func() -> bool: return great.status == GreatKeeper.Status.ACTIVE and great.nest != null):
		return _fail("pas de dragon dans ce monde neuf")
	if not _card_seen(_game.GREAT_NOTICE_TITLE):
		return _fail("l'option n'est pas annoncée à l'hôte")
	var stone := great._stone()
	if stone == null:
		return _fail("le dragon n'a pas de pierre dans ce monde")
	server.set_world_time(DRAGON_MORNING)
	var me := server.get_player(WS.SERVER_PEER_ID)
	await _bring(me, _before_stone(server, stone, 1.0), player)
	_equip(me)
	player.toggle_worn(BOOTS)
	player.toggle_worn(LAMP)
	player.interaction.assign_to_selected(SPYGLASS)
	_log("le dragon dort, sa pierre aussi")
	_log(CLIENT_AWAITED)
	if not await _until_alone(func() -> bool: return server.players.size() == 2):
		return _fail("le client n'est pas venu")
	var guest: ServerPlayer = null
	for id: int in server.players:
		if id != WS.SERVER_PEER_ID:
			guest = server.players[id]
	if not await _until(player, func() -> bool: return guest.arrived):
		return _fail("le client n'est pas arrivé")
	await _bring(guest, _before_stone(server, stone, -1.0), player)
	_equip(guest)
	# Où il est chez l'hôte, à chaque image.
	var clocks := PackedFloat64Array()
	var places := PackedVector3Array()
	var note := func() -> void:
		var at := great.nest.place
		if great.flight != null:
			at = great.flight.transform_at(great.clock)
		elif great.waking != null:
			at = great.waking.transform_at(great.clock)
		clocks.append(great.clock)
		places.append(at.origin)
	physics_frame.connect(note)
	server.waystone_keeper.relight(stone.key, me)
	if not await _until_later(player, func() -> bool: return great.is_awake() and great.waking == null):
		return _fail("le dragon ne se réveille pas (scène : %s)" % [great.waking])
	if not me.journal.has(Journal.GRANDES, GreatBeasts.DRAGON) or not guest.journal.has(Journal.GRANDES, GreatBeasts.DRAGON):
		return _fail("son réveil n'est pas dans les deux carnets")
	_log("réveillé devant les deux, noté dans les deux carnets")
	var seen := {"last": null, "bends": -1}
	server.set_world_time(floorf(server.world_time) + WS.GREAT_ROUND_FROM + 0.0005)
	if not await _until_later(player, func() -> bool:
			seen["bends"] += int(great.flight != seen["last"])
			seen["last"] = great.flight
			return guest.great.has("shadow") and me.great.has("shadow") and FileAccess.file_exists(DRAGON_FILE)):
		return _fail("ronde pas finie : ombre de l'hôte %s, du client %s, %d chemins refaits" % [me.great, guest.great, seen["bends"]])
	physics_frame.disconnect(note)
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(DRAGON_FILE))
	var worst := 0.0
	var moved := 0.0
	var count := 0
	for r: Array in read["seen"]:
		var i := clocks.bsearch(float(r[0]))
		if i <= 0 or i >= clocks.size():
			continue
		var part := (float(r[0]) - clocks[i - 1]) / maxf(clocks[i] - clocks[i - 1], 1e-6)
		var here := places[i - 1].lerp(places[i], part)
		worst = maxf(worst, here.distance_to(Vector3(r[1], r[2], r[3])))
		moved = maxf(moved, here.distance_to(great.nest.place.origin))
		count += 1
	if guest.equipment != {WS.EQUIP_FEET: BOOTS, WS.EQUIP_BELT: LAMP} or not Items.same_entry(guest.held_entry(), SPYGLASS):
		return _fail("le client devrait porter bottes et lanterne, longue-vue en main (%s, %s)" % [guest.equipment, guest.held_entry()])
	_log("%d relevés comparés, %d chemins refaits en vol, écart %.2f bloc au plus" % [count, seen["bends"], worst])
	if count < 100 or moved < 60.0 or seen["bends"] < 1 or worst > DRAGON_GAP:
		return _fail("le client ne voit pas le dragon là où il est")
	_log("dragon : RÉUSSI")
	_remove_files([DRAGON_FILE]) # le client s'en va quand il ne le voit plus
	await _until_alone(func() -> bool: return root.multiplayer.get_peers().is_empty())
	_game.free()
	_session.stop()
	_remove_dir(WS.SAVES_DIR.path_join(WORLD_DRAGON))
	quit(0)


func _run_dragon_client() -> void:
	if not await _connect():
		return _fail("pas connecté à l'hôte (dragon)")
	var player := await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur client n'a pas atterri (dragon)")
	var field: GreatField = _game.great_field
	if field == null or field.place(GreatBeasts.DRAGON) == null or field.is_awake():
		return _fail("le dragon endormi n'est pas arrivé avec le monde")
	if not _card_seen(_game.GREAT_NOTICE_TITLE):
		return _fail("l'option n'est pas annoncée au client")
	var seen := []
	var since := [0.0]
	var note := func() -> void:
		since[0] += 1.0 / Engine.physics_ticks_per_second
		if since[0] < DRAGON_EVERY:
			return
		since[0] = 0.0
		var at: Vector3 = (field.place(GreatBeasts.DRAGON) as Transform3D).origin
		seen.append([field.clock.time, at.x, at.y, at.z])
	if not await _until_later(player, func() -> bool: return field.beasts[GreatBeasts.DRAGON]["scene"] != null):
		return _fail("son réveil n'arrive pas au client")
	physics_frame.connect(note)
	# Équipés tous les deux, sous ses yeux.
	if not await _until(player, func() -> bool: return _game.inventory.has_item(SPYGLASS)):
		return _fail("le client n'a pas reçu son équipement")
	player.toggle_worn(BOOTS)
	player.toggle_worn(LAMP)
	player.interaction.assign_to_selected(SPYGLASS)
	var host_avatar: RemotePlayer = _game.remote_players.get(WS.SERVER_PEER_ID)
	if not await _until(player, func() -> bool: return host_avatar.avatar.worn.size() == 2 and Items.same_entry(host_avatar.held, SPYGLASS)):
		return _fail("le client devrait voir l'hôte équipé (%s, %s)" % [host_avatar.avatar.worn, host_avatar.held])
	if not await _until_later(player, func() -> bool: return field.is_awake() and field.beasts[GreatBeasts.DRAGON]["scene"] == null):
		return _fail("il ne finit pas de se réveiller chez le client")
	if not _game.journal.has(Journal.GRANDES, GreatBeasts.DRAGON):
		return _fail("pas de page du dragon chez le client")
	if not await _until_later(player, func() -> bool: return field.beasts[GreatBeasts.DRAGON]["flight"] != null):
		return _fail("sa ronde n'arrive pas au client")
	_log("réveil vu en entier, le voilà en vol")
	# Il marche : le chemin de l'ombre doit se refaire jusqu'à lui.
	player.flying = true
	player.collision_mask = 0
	var way := Vector2(WS.WORLD_SIZE * 0.5 - player.global_position.x, WS.WORLD_SIZE * 0.5 - player.global_position.z).normalized() * 100.0
	if not await _until_later(player, func() -> bool:
			_step_on_ground(player, way)
			return Array(_notice_log).any(func(l: String) -> bool: return l.contains(GreatKeeper.SHADOW_TEXT))):
		return _fail("son ombre ne passe pas sur le client")
	await _until(player, _after(2.0))
	physics_frame.disconnect(note)
	_tell(DRAGON_FILE, {"seen": seen})
	_log("son ombre est passée sur lui en marchant")
	if not await _until_later(player, func() -> bool: return not FileAccess.file_exists(DRAGON_FILE)):
		return _fail("l'hôte n'a pas fini de comparer")
	_log("dragon : RÉUSSI")
	_game.free()
	_session.stop()
	quit(0)


## De quoi s'équiper, dans son sac.
func _equip(p: ServerPlayer) -> void:
	for key: String in [BOOTS, LAMP, SPYGLASS]:
		p.inventory.add_item(key)
	_game.server._send_inventory(p)


## Le géant de mousse, à deux, une nuit : il marche, s'arrête devant le client qui ne bouge
## pas, repart quand celui-ci s'en va, et s'assied à l'aube ; le client le voit là où il est.
func _run_giant_host() -> void:
	_remove_dir(WS.SAVES_DIR.path_join(WORLD_GIANT))
	_remove_files([GIANT_FILE])
	if _session.start_host(WORLD_GIANT, GiantTrial.SEED, PORT) != OK:
		return _fail("impossible d'ouvrir le port %d" % PORT)
	_session.options = {WS.RULE_GREAT_BEASTS: true}
	var player := await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur hôte n'a pas atterri")
	var server: GameServer = _game.server
	var great := server.great_keeper
	if great == null or not await _until_alone(func() -> bool: return great.status == GreatKeeper.Status.ACTIVE) or great.giant == null:
		return _fail("pas de géant dans ce monde neuf")
	server.set_world_time(DRAGON_MORNING)
	var me := server.get_player(WS.SERVER_PEER_ID)
	var glade := GiantNight.clearing(server.world.shape, server.spawn_point) + Vector3.UP * 0.5
	await _bring(me, glade, player)
	_log("en forêt, le jour : pas de géant")
	_log(CLIENT_AWAITED)
	if not await _until_alone(func() -> bool: return server.players.size() == 2):
		return _fail("le client n'est pas venu")
	var guest: ServerPlayer = null
	for id: int in server.players:
		if id != WS.SERVER_PEER_ID:
			guest = server.players[id]
	if not await _until(player, func() -> bool: return guest.arrived):
		return _fail("le client n'est pas arrivé")
	await _bring(guest, _on_ground(server, glade + Vector3(2, 0, 0)), player)
	var giant := great.giant
	# Où il est chez l'hôte, à chaque image ; et ce qu'il y faisait.
	var clocks := PackedFloat64Array()
	var places := PackedVector3Array()
	var poses := PackedVector2Array()
	var times := PackedFloat64Array()
	var note := func() -> void:
		if giant.walk == null:
			return
		var m := giant.walk.moment(great.clock)
		clocks.append(great.clock)
		places.append(giant.walk.body(m).origin)
		poses.append(Vector2(giant.walk.bow(m), giant.walk.seat(m)))
		times.append(Time.get_unix_time_from_system())
	physics_frame.connect(note)
	server.set_world_time(floorf(server.world_time) + GiantTrial.EVENING)
	if not await _until_later(player, func() -> bool: return giant.walk != null and giant.walk.moment(great.clock).step >= 3):
		return _fail("la nuit, il ne marche pas")
	_log("il marche")
	await _bring(guest, _before_giant(server, giant, great.clock), player)
	if not await _until_later(player, func() -> bool:
			return giant.walk.bow(giant.walk.moment(great.clock)) >= 1.0):
		return _fail("il ne s'arrête pas devant le client")
	if not guest.journal.has(Journal.GRANDES, GreatBeasts.GIANT):
		return _fail("sa page n'est pas dans le carnet du client")
	_log("il s'est arrêté devant le client")
	await _bring(guest, _by_giant(server, giant, great.clock, GIANT_AWAY), player)
	if not await _until_later(player, func() -> bool: return giant.walk.moment(great.clock).waiting < 0.0):
		return _fail("il ne repart pas")
	server.set_world_time(floorf(server.world_time) + 1.0 + WS.GREAT_GIANT_SIT)
	if not await _until_later(player, func() -> bool:
			return giant.walk.seat(giant.walk.moment(great.clock)) >= 1.0 and FileAccess.file_exists(GIANT_FILE)):
		return _fail("il ne s'assied pas, ou le client ne l'a pas vu assis")
	physics_frame.disconnect(note)
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(GIANT_FILE))
	var worst := 0.0
	var worst_pose := 0.0
	var lag := 0.0
	var moved := 0.0
	var count := 0
	for r: Array in read["seen"]:
		var i := clocks.bsearch(float(r[0]))
		if i <= 0 or i >= clocks.size():
			continue
		var part := (float(r[0]) - clocks[i - 1]) / maxf(clocks[i] - clocks[i - 1], 1e-6)
		worst = maxf(worst, places[i - 1].lerp(places[i], part).distance_to(Vector3(r[1], r[2], r[3])))
		var pose := (poses[i - 1].lerp(poses[i], part) - Vector2(r[4], r[5])).abs()
		worst_pose = maxf(worst_pose, maxf(pose.x, pose.y))
		if count * 2 > read["seen"].size():
			lag = maxf(lag, absf(times[i] - float(r[6])))
		moved = maxf(moved, places[i].distance_to(places[0]))
		count += 1
	_log("%d relevés comparés sur %.0f blocs, écart %.2f bloc au plus, %.2f pour sa pose, horloges à %.2f s" % [count, moved, worst, worst_pose, lag])
	if count < 100 or moved < 10.0 or worst > DRAGON_GAP or worst_pose > 0.2 or lag > GIANT_LAG:
		return _fail("le client ne voit pas le géant là où il est")
	_log("géant : RÉUSSI")
	_remove_files([GIANT_FILE]) # le client s'en va quand il ne le voit plus
	await _until_alone(func() -> bool: return root.multiplayer.get_peers().is_empty())
	_game.free()
	_session.stop()
	_remove_dir(WS.SAVES_DIR.path_join(WORLD_GIANT))
	quit(0)


func _run_giant_client() -> void:
	if not await _connect():
		return _fail("pas connecté à l'hôte (géant)")
	var player := await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur client n'a pas atterri (géant)")
	var field: GreatField = _game.great_field
	if field == null or field.place(GreatBeasts.GIANT) != null:
		return _fail("le jour, il ne devrait pas être là")
	var seen := []
	var since := [0.0]
	var pose := func() -> Vector2:
		if not field.beasts.has(GreatBeasts.GIANT) or field.beasts[GreatBeasts.GIANT]["walk"] == null:
			return Vector2(-1, -1)
		var walk: GiantWalk = field.beasts[GreatBeasts.GIANT]["walk"]
		var m := walk.moment(field.clock.time)
		return Vector2(walk.bow(m), walk.seat(m))
	var note := func() -> void:
		since[0] += 1.0 / Engine.physics_ticks_per_second
		var now: Vector2 = pose.call()
		if since[0] < DRAGON_EVERY or now.x < 0.0:
			return
		since[0] = 0.0
		var at: Vector3 = (field.place(GreatBeasts.GIANT) as Transform3D).origin
		seen.append([field.clock.time, at.x, at.y, at.z, now.x, now.y, Time.get_unix_time_from_system()])
	physics_frame.connect(note)
	if not await _until_later(player, func() -> bool: return field.giant != null and field.giant.visible):
		return _fail("la nuit, il n'arrive pas chez le client")
	_log("il marche entre les arbres")
	if not await _until_later(player, func() -> bool: return pose.call().x >= 1.0):
		return _fail("le client ne le voit pas se pencher")
	if not await _until_later(player, func() -> bool: return _game.journal.has(Journal.GRANDES, GreatBeasts.GIANT)):
		return _fail("pas de page du géant chez le client")
	_log("il s'est penché vers lui")
	if not await _until_later(player, func() -> bool: return pose.call().y >= 1.0 and field.giant.is_mound()):
		return _fail("le client ne le voit pas s'asseoir")
	physics_frame.disconnect(note)
	_log("il s'est assis : une butte de mousse")
	_tell(GIANT_FILE, {"seen": seen})
	if not await _until_later(player, func() -> bool: return not FileAccess.file_exists(GIANT_FILE)):
		return _fail("l'hôte n'a pas fini de comparer")
	_log("géant : RÉUSSI")
	_game.free()
	_session.stop()
	quit(0)


## La tortue-île, à deux : le client sur son dos pendant qu'elle nage, l'hôte à terre ; il saute,
## elle s'arrête et lui tend la nageoire de son côté ; il s'en va, et revient sur elle pendant
## que l'hôte y est. Sa route est posée ici, telle que son gardien l'enverrait.
func _run_turtle_host() -> void:
	_remove_dir(WS.SAVES_DIR.path_join(WORLD_TURTLE))
	_remove_files([TURTLE_FILE, TURTLE_JUMP_FILE, TURTLE_BACK_FILE])
	if _session.start_host(WORLD_TURTLE, TurtleTrial.SEED, PORT) != OK:
		return _fail("impossible d'ouvrir le port %d" % PORT)
	_session.options = {WS.RULE_GREAT_BEASTS: true}
	var player := await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur hôte n'a pas atterri")
	var server: GameServer = _game.server
	var great := server.great_keeper
	if great == null or not await _until_alone(func() -> bool: return great.status == GreatKeeper.Status.ACTIVE) or great.turtle == null:
		return _fail("pas de tortue dans ce monde neuf")
	_log("elle dort à son mouillage")
	_log(CLIENT_AWAITED)
	if not await _until_alone(func() -> bool: return server.players.size() == 2):
		return _fail("le client n'est pas venu")
	var guest := _turtle_guest(server)
	if not await _until(player, func() -> bool: return guest.arrived):
		return _fail("le client n'est pas arrivé")
	var body: TurtleBody = _game.great_field.turtle
	var her := Dos.Mesures.new(self, _game)
	await her.set_out(0)
	_put_on_her(server, guest, TURTLE_GUEST)
	if not await _until(player, func() -> bool: return guest.raft_id == WS.ABOARD_TURTLE and not guest.waits_aboard):
		return _fail("le client n'est pas sur elle")
	# Où l'hôte la voit, et le client sur elle : [heure, horloge, place, place du client].
	var seen := []
	var note := func() -> void:
		var other: RemotePlayer = _game.remote_players.get(guest.peer_id)
		if other != null:
			seen.append([Time.get_unix_time_from_system(), _game.great_field.clock.time, body.moment.place.origin, body.global_transform.affine_inverse() * other.global_position])
	physics_frame.connect(note)
	if not await _until_later(player, func() -> bool: return FileAccess.file_exists(TURTLE_FILE)):
		return _fail("le client n'a pas dit ce qu'il a vu d'elle")
	physics_frame.disconnect(note)
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TURTLE_FILE))
	var clocks := PackedFloat64Array(seen.map(func(s: Array) -> float: return s[1]))
	var times := PackedFloat64Array(seen.map(func(s: Array) -> float: return s[0]))
	var apart := 0.0
	var lag := 0.0
	var slip := 0.0
	var count := 0
	for row: Array in told["seen"]:
		var i := clocks.bsearch(row[1])
		var k := times.bsearch(row[0])
		if i <= 0 or i >= seen.size() or k <= 0 or k >= seen.size():
			continue
		count += 1
		apart = maxf(apart, (seen[i][2] as Vector3).distance_to(Vector3(row[2], row[3], row[4])))
		lag = maxf(lag, absf(clocks[k] - row[1]))
		slip = maxf(slip, (seen[k][3] as Vector3).distance_to(Vector3(row[5], row[6], row[7])))
	var gone: float = (seen[-1][2] as Vector3).distance_to(seen[0][2])
	_log("%d relevés sur %.0f blocs : elle est à %.2f bloc près, l'horloge à %.2f s, le client sur elle à %.2f bloc" % [count, gone, apart, lag, slip])
	if count < 100 or gone < 5.0 or apart > TURTLE_GAP or lag > TURTLE_LAG or slip > TURTLE_GAP:
		return _fail("les deux ne la voient pas à la même place, ou lui sur elle")
	# Il saute à l'eau : elle s'arrête, et lui tend la nageoire de son côté.
	if not await _until(player, func() -> bool: return guest.raft_id == 0 and guest.position.y < WS.SEA_LEVEL + 0.2):
		return _fail("le client n'est pas à l'eau")
	var side := signf((great.turtle.moment().place.affine_inverse() * guest.position).x)
	great.turtle.way.then(great.clock + WS.GREAT_TURTLE_TOLD, 0.0, 1.0, 0.0)
	great.turtle.way.then(great.clock + WS.GREAT_TURTLE_TOLD + WS.GREAT_TURTLE_PACE, 0.0, 1.0, side)
	great._tell(GreatBeasts.TURTLE)
	if not await _until_later(player, func() -> bool: return FileAccess.file_exists(TURTLE_JUMP_FILE)):
		return _fail("le client n'est pas remonté")
	var jump: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TURTLE_JUMP_FILE))
	if jump["side"] != body.moment.side or side != body.moment.side or not body.has_quay() \
			or (body.moment.place.origin - Vector3(jump["x"], jump["y"], jump["z"])).length() > TURTLE_GAP:
		return _fail("elle ne s'est pas arrêtée au même endroit, du même côté : %s" % [jump])
	if not await _until(player, func() -> bool: return guest.raft_id == WS.ABOARD_TURTLE):
		return _fail("le serveur ne sait pas le client remonté")
	_log("elle s'est arrêtée, nageoire %s tendue ; il est remonté par là" % ("droite" if side > 0.0 else "gauche"))
	_remove_files([TURTLE_JUMP_FILE])
	# Il s'en va ; l'hôte prend sa place, et elle repart.
	if not await _until_alone(func() -> bool: return server.players.size() == 1):
		return _fail("le client n'est pas parti")
	var from := guest.raft_local
	great.turtle.way.then(great.clock, 0.0, 1.0, 0.0)
	_put_on_her(server, server.get_player(WS.SERVER_PEER_ID), TURTLE_HOST)
	await her.pas(300)
	await her.set_out(4)
	var left_at := body.moment.place.origin
	if not await _until_alone(func() -> bool: return body.moment.place.origin.distance_to(left_at) > TURTLE_AWAY):
		return _fail("elle n'avance pas")
	_tell(TURTLE_BACK_FILE, {"x": from.x, "y": from.y, "z": from.z})
	if not await _until_alone(func() -> bool: return server.players.size() == 2):
		return _fail("le client ne revient pas")
	guest = _turtle_guest(server)
	if not await _until(player, func() -> bool: return guest.raft_id == WS.ABOARD_TURTLE and guest.arrived and not guest.waits_aboard) \
			or not await _until(player, func() -> bool: return _seen_on_her(guest.peer_id)):
		return _fail("revenu, l'hôte ne le voit pas debout sur elle")
	if not await _until_later(player, func() -> bool: return not FileAccess.file_exists(TURTLE_BACK_FILE)):
		return _fail("le client ne voit pas l'hôte debout sur elle")
	if player.carrier_under() != body or body.moment.swim < 1.0:
		return _fail("l'hôte n'est plus sur elle, ou elle ne nage plus")
	_log("il est revenu pendant qu'elle nageait, l'hôte dessus")
	_log("tortue : RÉUSSI")
	_remove_files([TURTLE_FILE]) # le client s'en va quand il ne le voit plus
	await _until_alone(func() -> bool: return root.multiplayer.get_peers().is_empty())
	_game.free()
	_session.stop()
	_remove_dir(WS.SAVES_DIR.path_join(WORLD_TURTLE))
	quit(0)


func _run_turtle_client() -> void:
	if not await _connect():
		return _fail("pas connecté à l'hôte (tortue)")
	var player := await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur client n'a pas atterri (tortue)")
	var body: TurtleBody = _game.great_field.turtle
	if body == null:
		return _fail("elle n'est pas arrivée avec le monde")
	if not await _until_later(player, func() -> bool: return player.carrier_under() == body and not player.waiting_for_terrain and body.moment.swim >= 1.0):
		return _fail("il n'est pas sur elle, ou elle ne nage pas")
	var seen := []
	var going := 0.0
	while going < TURTLE_SECONDS:
		await _with_other()
		await physics_frame
		going += 1.0 / Engine.physics_ticks_per_second
		var her := body.moment.place.origin
		var local := body.next_transform.affine_inverse() * player.global_position
		seen.append([Time.get_unix_time_from_system(), body.clock.time, her.x, her.y, her.z, local.x, local.y, local.z])
		if player.carrier_under() != body:
			return _fail("tombé d'elle, en %s" % local)
	_log("%.0f secondes sur son dos" % going)
	await _until(player, _after(1.0)) # l'hôte en voit la fin
	_tell(TURTLE_FILE, {"seen": seen})
	# À l'eau, par sa droite ; il attend sa nageoire, et remonte.
	if not await _heads(player, body, TURTLE_WATER, ["move_forward", "jump"], func() -> bool: return player.in_water):
		return _fail("il ne saute pas à l'eau (%s)" % (body.next_transform.affine_inverse() * player.global_position))
	_hold("jump", false)
	if not await _until_later(player, body.has_quay):
		return _fail("elle ne lui tend pas la nageoire")
	var swum := (body.next_transform.affine_inverse() * player.global_position).x
	if not await _heads(player, body, Vector3(10.0 * signf(swum), 0, -2.3), ["move_forward", "jump"], func() -> bool:
			return player.hoist == null and player.is_on_floor() and player.carrier_under() == body):
		return _fail("il ne remonte pas (%s)" % (body.next_transform.affine_inverse() * player.global_position))
	var at := body.moment.place.origin
	_tell(TURTLE_JUMP_FILE, {"side": body.moment.side, "x": at.x, "y": at.y, "z": at.z})
	if not await _until(player, func() -> bool: return not FileAccess.file_exists(TURTLE_JUMP_FILE)):
		return _fail("l'hôte ne l'a pas vu remonter")
	_log("à l'eau, puis remonté par la nageoire qu'elle lui tend")
	# Il coupe, et revient pendant que l'hôte est sur elle.
	_game.free()
	_session.stop()
	if not await _until_alone(func() -> bool: return FileAccess.file_exists(TURTLE_BACK_FILE)):
		return _fail("l'hôte n'est pas monté sur elle")
	var from: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TURTLE_BACK_FILE))
	if not await _connect():
		return _fail("reconnexion impossible (tortue)")
	player = await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur n'a pas atterri après reconnexion (tortue)")
	body = _game.great_field.turtle
	var there := body.next_transform.affine_inverse() * player.global_position
	# Parti de sa nageoire, rentrée depuis : sur sa carapace, au plus près.
	var wanted := GreatShape.onto(GreatShape.turtle(0), Vector3(from["x"], from["y"], from["z"]))
	if player.carrier_under() != body or there.distance_to(wanted) > TURTLE_GAP or body.moment.swim < 1.0:
		return _fail("revenu en %s au lieu de %s, sur elle" % [there, wanted])
	if not await _until(player, func() -> bool: return _seen_on_her(WS.SERVER_PEER_ID)):
		return _fail("il ne voit pas l'hôte debout sur elle")
	await _until(player, _after(1.0))
	_remove_files([TURTLE_BACK_FILE])
	_log("revenu sur elle, en %s ; l'hôte y est debout" % there)
	if not await _until_later(player, func() -> bool: return not FileAccess.file_exists(TURTLE_FILE)):
		return _fail("l'hôte n'a pas fini")
	_log("tortue : RÉUSSI")
	_game.free()
	_session.stop()
	quit(0)


func _turtle_guest(server: GameServer) -> ServerPlayer:
	for id: int in server.players:
		if id != WS.SERVER_PEER_ID:
			return server.players[id]
	return null


## Pose `p` sur elle en `local`, par le chemin de tout déplacement du serveur.
func _put_on_her(server: GameServer, p: ServerPlayer, local: Vector3) -> void:
	server._move_player_to(p, server.great_keeper.turtle.moment().place * local)
	server._put_on_turtle(p, local)
	_game.receive_teleport.rpc_id(p.peer_id, p.position, p.raft_id, p.raft_local)


## L'autre joueur se voit-il debout sur elle ?
func _seen_on_her(peer: int) -> bool:
	var other: RemotePlayer = _game.remote_players.get(peer)
	var body: TurtleBody = _game.great_field.turtle
	return other != null and other.get_carrier() == body and other._ground \
		and body.carries(body.global_transform.affine_inverse() * other.global_position)


## Va vers `to` (son repère, là où il est à cet instant), ces touches tenues, jusqu'à `done`.
func _heads(player: Player, body: TurtleBody, to: Vector3, keys: Array, done: Callable) -> bool:
	var t0 := Time.get_ticks_msec()
	for key: String in keys:
		_hold(key, true)
	var ok := false
	while not ok and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		var way := body.next_transform * to - player.global_position
		if player.hoist == null:
			player.rotation.y = atan2(-way.x, -way.z)
		await _with_other()
		await physics_frame
		ok = done.call()
	for key: String in keys:
		_hold(key, false)
	return ok


## À `far` blocs du géant, sur le côté de sa route, au sol.
static func _by_giant(server: GameServer, giant: GiantKeeper, clock: float, far: float) -> Vector3:
	var place := giant.walk.body(giant.walk.moment(clock))
	return _on_ground(server, place.origin + (place.basis.x - place.basis.z * 0.5).normalized() * far)


## Sur sa route, à GIANT_BESIDE blocs devant lui, là où il se montrera : il s'y arrêtera.
static func _before_giant(server: GameServer, giant: GiantKeeper, clock: float) -> Vector3:
	var step := giant.walk.moment(clock).step
	for i in range(step + 3, mini(step + 12, giant.walk.steps())):
		var place := giant.walk.halted(i)
		var at := _on_ground(server, place * Vector3(0, 0, -GIANT_BESIDE))
		if GiantNight.is_shown(server.world.shape, server.world.edits, at + Vector3.UP * WS.PLAYER_EYE_HEIGHT, place):
			return at
	return _by_giant(server, giant, clock, GIANT_BESIDE)


static func _on_ground(server: GameServer, at: Vector3) -> Vector3:
	at.y = server.world.shape.surface_height(floori(at.x), floori(at.z)) + 0.5
	return at


## Devant la pierre du dragon, du côté où il viendra se poser ; `side` : 1 ou -1.
static func _before_stone(server: GameServer, stone: Waystones.Stone, side: float) -> Vector3:
	var shape := server.world.shape
	var foot := Vector3(stone.pos) + Vector3(0.5, 0, 0.5)
	var to: Vector3 = GreatSites.stage(shape, stone.pos).get("pos", server.great_keeper.nest.place.origin)
	var ahead := (to - foot).slide(Vector3.UP).normalized()
	var at := foot + ahead * DragonTrial.AHEAD + ahead.cross(Vector3.UP) * DragonTrial.ASIDE * side
	at.y = shape.surface_height(floori(at.x), floori(at.z)) + 0.5
	return at


## Comme _until, plus longtemps : une scène ou une ronde du dragon.
func _until_later(player: Player, done: Callable) -> bool:
	for i in DRAGON_PATIENCE:
		if await _until(player, done):
			return true
	return false


## Attend `done` sans rien demander à l'autre joueur, pas encore là ou déjà parti.
func _until_alone(done: Callable) -> bool:
	var t0 := Time.get_ticks_msec()
	while not done.call():
		if Time.get_ticks_msec() - t0 > TIMEOUT_MS:
			return false
		await process_frame
	return true


## Un chemin de mousses à poser sur le sol, du pied de la pierre (`stone`, son socle) à
## l'eau : colonnes voisines, à un bloc de haut près.
static func _moss_way(world: World, stone: Vector3i) -> Array[Vector3i]:
	var from := {}
	var todo: Array[Vector3i] = []
	var height := func(x: int, z: int) -> int: return world.shape.surface_height(x, z)
	for x in range(-WS.RIDDLE_FOOT_REACH, WS.RIDDLE_FOOT_REACH + 1):
		for z in range(-WS.RIDDLE_FOOT_REACH, WS.RIDDLE_FOOT_REACH + 1):
			var h: int = height.call(stone.x + x, stone.z + z)
			if maxi(absi(x), absi(z)) == WS.RIDDLE_FOOT_REACH and h >= stone.y - WS.RIDDLE_FOOT_BELOW and h < stone.y + WS.WAYSTONE_HEIGHT:
				todo.append(Vector3i(stone.x + x, h, stone.z + z))
				from[todo[-1]] = null
	while not todo.is_empty():
		var at: Vector3i = todo.pop_front()
		for x in range(-1, 2):
			for z in range(-1, 2):
				var h: int = height.call(at.x + x, at.z + z)
				if h < WS.SEA_LEVEL and at.y <= WS.SEA_LEVEL + 1:
					var way: Array[Vector3i] = []
					var c: Variant = at
					while c != null:
						way.push_front(c)
						c = from[c]
					return way
				var next := Vector3i(at.x + x, h, at.z + z)
				if h < WS.SEA_LEVEL or absi(h - at.y) > 1 or from.has(next) or world.get_block(next) != Blocks.AIR \
						or maxi(absi(next.x - stone.x), absi(next.z - stone.z)) > WS.RIDDLE_REACH:
					continue
				from[next] = at
				todo.append(next)
	return []


## Le radeau devenu maison, en route, avec un passager (jalon 11).
func _run_raft_host() -> void:
	_remove_dir(WS.SAVES_DIR.path_join(WORLD_RAFT))
	_remove_files([TREE_FILE, RIDE_FILE, RIDE_BACK_FILE, PASSAGE_FILE, DRIFT_FILE])
	if _session.start_host(WORLD_RAFT, SEED, PORT) != OK:
		return _fail("impossible d'ouvrir le port %d" % PORT)
	var player := await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur hôte n'a pas atterri")
	var server: GameServer = _game.server
	server.animal_keeper.frozen = true
	var course := _long_water(server.vehicles)
	if course.is_empty():
		return _fail("pas %d blocs d'eau d'affilée dans ce monde" % RIDE_WATER)
	player.flying = true
	_teleport_host(player, course[0] + Vector3(0, 4, 4))
	if server.handle_summon_raft(WS.SERVER_PEER_ID, course[0], course[1]) != "":
		return _fail("l'hôte n'a pas pu appeler son radeau")
	var r: VehicleManager.RaftData = server.vehicles.raft_of_owner(server.get_player(WS.SERVER_PEER_ID).key)
	for x in 3:
		for y in [1, 2]:
			server._set_raft_block(r, Vector3i(x, y, 0), Blocks.PLANKS)
	server._set_raft_block(r, Vector3i(-1, 0, 1), Blocks.PLANKS)
	server._set_raft_block(r, Vector3i(2, 1, 3), Blocks.SAIL)
	_log("le radeau est une cabane de %d blocs, sous voile" % r.shape.cells.size())
	server.rules().overrides[WS.RULE_WAYSTONE_TRAVEL] = true # l'option que l'invité doit voir en entrant
	_log(CLIENT_AWAITED)
	if not await _host_fells(player):
		return
	var guest := await _host_steers(player, r)
	if guest == null:
		return
	_teleport_host(player, r.position + Vector3(0, 4, 4))
	# En route : on relève où l'hôte voit son passager, dans le repère du radeau.
	r.max_speed = RIDE_SPEED - Wind.sail_boost(1, Wind.favor(server.vehicles.wind, r.yaw))
	var raft: Raft = _game.rafts[r.id]
	var seen: Array = []
	var start: Vector3 = course[0]
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(RIDE_FILE) and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		_steer(r)
		await process_frame
		var other: RemotePlayer = _game.remote_players.get(guest.peer_id)
		if other != null:
			seen.append([Time.get_unix_time_from_system(), raft.global_transform.affine_inverse() * other.global_position])
	if not FileAccess.file_exists(RIDE_FILE):
		return _fail("le client n'a pas dit où il était à bord")
	var ride: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RIDE_FILE))
	var gap := _ride_gap(ride["places"], seen)
	if r.speed < RIDE_SPEED - 0.5 or gap[1] < 20 or gap[0] > RIDE_GAP or not ride["jumped"] or ride["walked"] < 1.0:
		return _fail("passager : vu à %.2f bloc(s) près sur %d places (vitesse %.1f, marché %.1f, sauté %s)"
			% [gap[0], gap[1], r.speed, ride["walked"], ride["jumped"]])
	# Le serveur n'a rien dit du vent : le passager trouve le même.
	var apart := absf(server.vehicles.wind.angle_to(Vector2(ride["wind"][0], ride["wind"][1])))
	if not ride["sail"] or apart > 0.05:
		return _fail("voile : gonflée chez le passager %s, vents à %.3f rad l'un de l'autre" % [ride["sail"], apart])
	_log("à %.0f blocs/s, le passager marche et saute ; l'hôte le voit à %.2f bloc près (%d places)" % [r.speed, gap[0], gap[1]])
	# Il part sans descendre ; le radeau continue.
	t0 = Time.get_ticks_msec()
	while server.players.size() > 1 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		_steer(r)
		await process_frame
	var local := guest.raft_local
	var left_at := r.position
	while r.position.distance_to(left_at) < RIDE_AWAY and r.position.distance_to(start) < RIDE_WATER - 20.0:
		_steer(r)
		await process_frame
	server.vehicles.stop_driving(FAKE_DRIVER)
	if guest.raft_owner != r.owner_key or r.position.distance_to(left_at) < RIDE_AWAY * 0.5:
		return _fail("le client est parti de « %s », le radeau n'a fait que %.0f blocs" % [guest.raft_owner, r.position.distance_to(left_at)])
	_log("parti sans descendre, en %s ; le radeau est %.0f blocs plus loin" % [local, r.position.distance_to(left_at)])
	_tell(RIDE_BACK_FILE, {"x": local.x, "y": local.y, "z": local.z})
	var back := await _guest_aboard(r)
	if back == null or back.raft_local.distance_to(local) > RIDE_GAP:
		return _fail("revenu ailleurs qu'à bord : %s" % [back.raft_local if back != null else null])
	_log("revenu à bord, en %s" % back.raft_local)
	# La nuit : le client dort, l'hôte est debout.
	_teleport_host(player, raft.global_transform * Vector3(0, 3, 0))
	server.set_world_time(floorf(server.world_time) + 0.95)
	server._set_raft_block(r, GUEST_BED, Blocks.BUNK)
	if not await _until(player, func() -> bool: return server.night_keeper.rest.sleeps(back.key)):
		return _fail("la nuit : le serveur ne voit pas le client dormir")
	var night := floorf(server.world_time)
	var waited: float = server.night_keeper.rest.settled
	for i in int((WS.SLEEP_SETTLE + 1.0) * Engine.physics_ticks_per_second):
		await _with_other()
		await physics_frame
	var asked := NightRest.line(false, [CLIENT_NICK], [])
	if waited > 0.0 or floorf(server.world_time) != night or asked not in _game.hud.get_notification_texts():
		return _fail("un seul dort : %s, l'hôte a lu %s" % [DayCycle.clock_text(server.world_time), _game.hud.get_notification_texts()])
	var lying: Variant = (_game.remote_players[back.peer_id] as RemotePlayer).bed()
	if lying != [r.id, GUEST_BED]:
		return _fail("le client dort, l'hôte ne le voit pas couché (%s)" % [lying])
	# Son lit est à terre : une même nuit pour tous, où qu'ils dorment.
	var ashore := Vector3i(server.spawn_point.floor()) + HOST_BED
	ashore.y = _game.world.standing_y(ashore.x, ashore.z)
	server._set_block(ashore, Blocks.BUNK)
	player._lie_down([Bed.ASHORE, ashore])
	if not await _until(player, func() -> bool: return floorf(server.world_time) > night):
		return _fail("tous dorment, et la nuit ne passe pas")
	var cards: int = _game.hud.dawn_cards_shown
	if not await _until(player, func() -> bool: return _game.hud.dawn_cards_shown > cards and not _game.sky.is_night_passing()):
		return _fail("le jour ne se lève pas chez l'hôte (%s)" % _game.sky.clock_text())
	_log("tous deux dorment, l'un à terre, l'autre à bord : %s" % DayCycle.clock_text(server.world_time))
	if not await _host_passages(player, back) or not await _host_stone_travel(player, back) or not await _host_regrows(player):
		return
	_remove_files([RIDE_BACK_FILE]) # vu : il peut partir
	t0 = Time.get_ticks_msec()
	while root.multiplayer.get_peers().size() > 0 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	_log("radeau : RÉUSSI")
	_game.free()
	_session.stop()
	_remove_dir(WS.SAVES_DIR.path_join(WORLD_RAFT))
	_remove_files([TREE_FILE, RIDE_FILE, RIDE_BACK_FILE, PASSAGE_FILE, DRIFT_FILE])
	quit(0)


## L'hôte abat un arbre à la main, sous les yeux de l'invité, qui dit ce qu'il en voit
## (TREE_FILE) : avant le premier coup, après lui, puis une fois l'arbre tombé.
func _host_fells(player: Player) -> bool:
	var server: GameServer = _game.server
	var world: World = _game.world
	var tree := _trunk_near(world.shape.find_spawn_point())
	if tree.w == 0:
		_fail("aucun arbre libre près du départ")
		return false
	_host_tree = tree
	var t0 := Time.get_ticks_msec()
	while server.players.size() < 2 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	var foot := Vector3i(tree.x, tree.z, tree.y)
	# D'un côté qui n'est pas celui que l'arbre montre à qui n'a rien vu.
	var way := Vector2.from_angle(TAU * (Felling.own_side(tree) + Felling.WAYS / 2 - 3) / Felling.WAYS)
	_teleport_host(player, Vector3(foot) + Vector3(0.5 + way.x * 2.2, 0.6, 0.5 + way.y * 2.2))
	var side := Felling.side(tree, player.global_position)
	if await _hear_step(0, player) == null:
		_fail("l'invité n'a pas l'arbre %s sous les yeux" % foot)
		return false
	var fell := []
	var keep := func(_f: Felling, sens: int) -> void: fell.append(sens)
	server.tree_fell.connect(keep)
	player.interaction.target = foot
	if side == Felling.own_side(tree) or not player.interaction.press_break() or Felling.read(world.shape, world.edits, tree).log_count() != CLIENT_TRUNK - 1:
		_fail("le premier coup de l'hôte ne porte pas (côté %d)" % side)
		return false
	var notch: Variant = await _hear_step(1, player)
	if notch == null or int(notch["side"]) != side or int(notch["logs"]) != CLIENT_TRUNK - 1 or _game.forest.entames.cote_de(Entames.cellule_de(tree), tree) != side:
		_fail("l'encoche : du côté %d chez l'hôte, l'invité voit %s" % [side, notch])
		return false
	for i in CLIENT_TRUNK - 2:
		player.interaction.target = foot
		player.interaction.press_break()
		await _until_frames(player, 12)
	server.tree_fell.disconnect(keep)
	var grid := _tree_grid(tree)
	var seen: Variant = await _hear_step(2, player)
	if fell.size() != 1 or seen == null or int(seen["sens"]) != fell[0] or seen["grid"].map(func(v: float) -> int: return int(v)) != grid or grid.count(-1) != 1:
		_fail("la chute : %s chez l'hôte, l'invité a vu %s" % [fell, seen])
		return false
	_log("arbre abattu : l'invité voit l'encoche du même côté (%d), la chute du même côté (%d), et la même grille" % [side, fell[0]])
	return true


## L'arbre que l'hôte a abattu au début revient, l'invité à côté : la même grille chez les deux.
func _host_regrows(player: Player) -> bool:
	var server: GameServer = _game.server
	var tree := _host_tree
	var cell := Entames.cellule_de(tree)
	_teleport_host(player, Vector3(tree.x + 9.5, tree.w + 6.5, tree.y + 0.5)) # pas dans ses jambes
	if await _hear_step(3, player) == null:
		_fail("l'invité n'est pas revenu devant la souche")
		return false
	var state := server.grove_keeper.network_state()
	if state.size() != 1 or state[0].slice(0, 2) != [cell.x, cell.y] or _tree_grid(tree).count(-1) != 1:
		_fail("ce que l'hôte sait des souches : %s, et il reste %s" % [state, _tree_grid(tree)])
		return false
	server.set_world_time(server.world_time + WS.GROVE_BACK_DAYS)
	if not await _until(player, func() -> bool: return _tree_grid(tree).count(-1) == _tree_grid(tree).size()):
		_fail("trois jours plus tard, l'arbre n'est pas revenu (%s)" % GroveKeeper.Wait.find_key(server.grove_keeper.back_refusal(Felling.read(_game.world.shape, _game.world.edits, tree), server.get_player(WS.SERVER_PEER_ID).key)))
		return false
	var seen: Variant = await _hear_step(4, player)
	if seen == null or seen["grid"].any(func(v: float) -> bool: return int(v) != -1) or int(seen["day"]) != 0:
		_fail("l'arbre est revenu chez l'hôte, l'invité a %s" % [seen])
		return false
	_log("l'arbre abattu au début a repoussé, le même chez les deux")
	return true


## Les blocs d'origine de l'arbre `tree`, un par un : -1 encore là, sinon ce qu'il y a.
func _tree_grid(tree: Vector4i) -> Array:
	return ForetView.blocs_de(_game.world.shape, tree).map(func(p: Vector3i) -> int: return _game.world.edits.get_raw_block(p))


## Ce que l'autre joueur a écrit dans TREE_FILE à l'étape `n`, ou null.
func _hear_step(n: int, player: Player) -> Variant:
	var heard := [null]
	var there := await _until(player, func() -> bool:
		if FileAccess.file_exists(TREE_FILE):
			heard[0] = JSON.parse_string(FileAccess.get_file_as_string(TREE_FILE))
		return heard[0] is Dictionary and int(heard[0]["step"]) == n)
	return heard[0] if there else null


## `n` images de physique sur place.
func _until_frames(player: Player, n: int) -> void:
	var left := [n]
	await _until(player, func() -> bool:
		left[0] -= 1
		return left[0] < 0)


## L'hôte barre, comme un joueur (E, puis la touche avancer), dès que l'invité nage à côté
## du pont ; celui-ci s'y hisse en route. Revient l'invité, à bord, ou null.
func _host_steers(player: Player, r: VehicleManager.RaftData) -> ServerPlayer:
	var server: GameServer = _game.server
	var raft: Raft = _game.rafts[r.id]
	var usual := r.max_speed
	_teleport_host(player, raft.global_transform * r.shape.seat)
	player.flying = false
	await _until_frames(player, 10)
	server.request_drive.rpc_id(WS.SERVER_PEER_ID, r.id)
	if not await _until(player, func() -> bool: return player.driving_raft == raft):
		_fail("l'hôte n'a pas pris la barre")
		return null
	var guest: ServerPlayer = null
	var swims := func() -> bool:
		for id: int in server.players:
			var p: ServerPlayer = server.players[id]
			if id != WS.SERVER_PEER_ID and p.raft_id == 0 and p.position.y < WS.SEA_LEVEL and p.position.distance_to(r.position) < 6.0:
				return true
		return false
	if not await _until(player, swims):
		_fail("l'invité n'est pas venu nager à côté du radeau")
		return null
	r.max_speed = maxf(HOIST_SPEED - Wind.sail_boost(1, Wind.favor(server.vehicles.wind, r.yaw)), 0.2)
	_hold("move_forward", true)
	guest = await _guest_aboard(r)
	var speed := r.speed
	var driver := r.driver_peer
	_hold("move_forward", false)
	r.max_speed = usual
	if guest == null or driver != WS.SERVER_PEER_ID or speed < 1.0:
		_fail("l'invité ne s'est pas hissé à bord en route (%s, barreur %d, %.1f blocs/s)" % [guest, driver, speed])
		return null
	# Vu de l'hôte, il est sur le pont, là où il se dit.
	var other: RemotePlayer = _game.remote_players[guest.peer_id]
	if not await _until(player, func() -> bool:
			return (raft.global_transform.affine_inverse() * other.global_position).distance_to(guest.raft_local) < RIDE_GAP and raft.shape.stands(guest.raft_local)):
		_fail("l'hôte voit l'invité en %s, à bord, et non en %s" % [raft.global_transform.affine_inverse() * other.global_position, guest.raft_local])
		return null
	_log("l'hôte à la barre, à %.1f blocs/s : l'invité s'est hissé à bord, en %s" % [speed, guest.raft_local])
	return guest if await _host_drifts(player, raft, r, guest) else null


## L'hôte lâche la barre en avançant, comme le dit l'aide : le courant les emmène tous deux.
## L'invité dit ce qu'il en a vu ; puis l'hôte jette l'ancre.
func _host_drifts(player: Player, raft: Raft, r: VehicleManager.RaftData, guest: ServerPlayer) -> bool:
	var server: GameServer = _game.server
	_hold("move_forward", true)
	if not await _until(player, func() -> bool: return player.lets_drift and r.speed >= WS.DRIFT_LEAVE_SPEED):
		_fail("à la barre, en avançant : l'aide ne parle pas de se laisser porter")
		return false
	var from := r.position
	player.toggle_helm()
	_hold("move_forward", false)
	if not await _until(player, func() -> bool: return player.driving_raft == null and r.driver_peer == 0) or r.anchored:
		_fail("la barre lâchée en avançant : le radeau est %s" % ("à l'ancre" if r.anchored else "encore barré"))
		return false
	var told: Variant = await _hear(DRIFT_FILE, player)
	if told == null or not told["said"] or told["moved"] < DRIFT_SEEN or told["slid"] > RIDE_GAP or r.anchored or guest.raft_id != r.id:
		_fail("à la dérive, l'invité a vu %s ; ancre : %s" % [told, r.anchored])
		return false
	var noted := guest.journal.has(Journal.SAVOIR_FAIRE, Journal.DRIFT)
	if noted or not server.get_player(WS.SERVER_PEER_ID).journal.has(Journal.SAVOIR_FAIRE, Journal.DRIFT):
		_fail("« Au fil de l'eau » : à qui barrait, et à lui seul (l'invité : %s)" % noted)
		return false
	_log("à la dérive, %.1f blocs ; l'invité l'a su et n'a pas glissé (%.2f bloc)" % [r.position.distance_to(from), told["slid"]])
	_remove_files([DRIFT_FILE]) # le même papier dira qu'il a vu l'ancre
	server.request_drive.rpc_id(WS.SERVER_PEER_ID, r.id)
	if not await _until(player, func() -> bool: return player.driving_raft == raft):
		_fail("l'hôte n'a pas repris la barre d'un radeau qui file")
		return false
	await _until_frames(player, 30)
	player.toggle_helm()
	if not await _until(player, func() -> bool: return player.driving_raft == null and r.driver_peer == 0 and r.anchored):
		_fail("la barre lâchée sans avancer : pas d'ancre")
		return false
	if await _hear(DRIFT_FILE, player) == null:
		_fail("l'invité n'a pas vu l'ancre")
		return false
	return true


## Deux bases de l'hôte, une pierre de passage dans chacune ; `guest` n'est d'abord invité
## que dans la première. Il passe de l'une à l'autre quand il est venu aux deux.
func _host_passages(player: Player, guest: ServerPlayer) -> bool:
	if await _hear(PASSAGE_FILE, player) == null:
		_fail("le client n'a pas dit qu'il voyait l'hôte dans son lit")
		return false
	_remove_files([PASSAGE_FILE]) # le même papier servira au mot suivant
	player.interact() # il se lève : couché, il resterait près de son lit
	var server: GameServer = _game.server
	var stones: Array[Vector3i] = []
	var ids: Array[int] = []
	server.get_player(WS.SERVER_PEER_ID).inventory.add(Blocks.PASSAGE_STONE, 2)
	for base_name in PASSAGE_NAMES:
		var id := _found_host_base(player)
		var cell := _stone_place(player, server.bases.get_base(id).totem) if id != 0 else Vector3i.ZERO
		if id == 0 or server.handle_base_rename(WS.SERVER_PEER_ID, id, base_name) != "" \
				or server.handle_place(WS.SERVER_PEER_ID, cell, Blocks.PASSAGE_STONE) != "":
			_fail("« %s » ou sa pierre de passage n'a pas pu se poser" % base_name)
			return false
		ids.append(id)
		stones.append(cell)
	server.handle_base_guest(WS.SERVER_PEER_ID, ids[0], CLIENT_NICK, true)
	_log("deux bases, une pierre de passage dans chacune (%s, %s)" % [stones[0], stones[1]])
	if await _hear(PASSAGE_FILE, player) == null:
		_fail("le client n'a pas dit qu'il était refusé")
		return false
	server.handle_base_guest(WS.SERVER_PEER_ID, ids[1], CLIENT_NICK, true)
	for i: int in [0, 1]: # il part de la seconde, où il est venu à pied, et y revient
		if not await _until(player, func() -> bool:
				return guest.journal.has(Journal.SAVOIR_FAIRE, Journal.PASS_STONE) and guest.position.distance_to(Vector3(stones[i])) < 4.0):
			_fail("le client n'est pas passé à « %s » : le serveur le voit en %s" % [PASSAGE_NAMES[i], guest.position])
			return false
		if not await _until(player, func() -> bool:
				return (_game.remote_players[guest.peer_id] as RemotePlayer).global_position.distance_to(Vector3(stones[i])) < 4.0):
			_fail("l'hôte ne voit pas le client arriver à « %s »" % PASSAGE_NAMES[i])
			return false
		# Il est resté près de la seconde pierre : sa barque s'éloigne, puis revient.
		var basin: PassageBoats.Basin = _game.passage_boats._basins.get(stones[1])
		if basin == null or is_nan(basin.trip) or basin.leaves != (i == 0):
			_fail("à « %s », l'hôte, en %s, ne voit pas la barque du client %s" % [PASSAGE_NAMES[1], player.global_position, ["partir", "revenir"][i]])
			return false
		if not await _until(player, func() -> bool: return not guest.waits_ashore) or guest.raft_id != 0:
			_fail("arrivé à « %s », le client ne le dit pas au serveur" % PASSAGE_NAMES[i])
			return false
	_log("le client est passé de « %s » à « %s », puis est revenu" % [PASSAGE_NAMES[1], PASSAGE_NAMES[0]])
	return true


## Où poser la pierre de passage près du totem `totem`, le joueur à côté.
func _stone_place(player: Player, totem: Vector3i) -> Vector3i:
	for d: Vector2i in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3), Vector2i(4, 2), Vector2i(-4, 2)]:
		var cell := Vector3i(totem.x + d.x, _game.world.standing_y(totem.x + d.x, totem.z + d.y), totem.z + d.y)
		if player.placement_refusal(Blocks.PASSAGE_STONE, cell) == "":
			_teleport_host(player, Vector3(cell) + Vector3(0.5, 2.5, 0.5))
			return cell
	return Vector3i.ZERO


## Le barreur simulé de l'hôte : tout droit.
func _steer(r: VehicleManager.RaftData) -> void:
	r.driver_peer = FAKE_DRIVER
	_game.server.vehicles.set_input(FAKE_DRIVER, 1.0, 0.0, Time.get_ticks_msec())


## Le client une fois debout à bord de `r`, d'après ses propres rapports ; null au
## bout de TIMEOUT_MS.
func _guest_aboard(r: VehicleManager.RaftData) -> ServerPlayer:
	var server: GameServer = _game.server
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		for id: int in server.players:
			var p: ServerPlayer = server.players[id]
			if id != WS.SERVER_PEER_ID and p.raft_id == r.id and not p.waits_aboard and r.shape.stands(p.raft_local):
				return p
		await process_frame
	return null


## Le plus grand écart entre les places `told` par le passager ([heure, x, y, z]) et
## celles où l'hôte l'a vu (`seen` : [heure, place]) dans la demi-seconde qui suit, et
## combien de places ont pu être comparées.
func _ride_gap(told: Array, seen: Array) -> Array:
	var worst := 0.0
	var n := 0
	for place: Array in told:
		var at := Vector3(place[1], place[2], place[3])
		var best := INF
		for s: Array in seen:
			if s[0] >= place[0] and s[0] <= place[0] + RIDE_LATE:
				best = minf(best, (s[1] as Vector3).distance_to(at))
		if best < INF:
			worst = maxf(worst, best)
			n += 1
	return [worst, n]


## Un départ et un cap d'où l'on peut naviguer RIDE_WATER blocs tout droit, sans rien
## rencontrer à dix blocs de part et d'autre : [place, cap], ou [].
func _long_water(vm: VehicleManager) -> Array:
	var from: Vector3 = _game.world.shape.find_spawn_point()
	for ring in range(0, WS.WORLD_SIZE / 2, 32):
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
			var at := Vector3(floorf(from.x) + 0.5 + d.x * ring, Raft.float_height(), floorf(from.z) + 0.5 + d.y * ring)
			for i in 8:
				var yaw := TAU * i / 8.0
				var ahead := Raft.forward_of(yaw)
				var side := Vector3(-ahead.z, 0.0, ahead.x)
				var free := true
				for step in range(-8, int(RIDE_WATER) + 8, 4):
					for off in [-10.0, 0.0, 10.0]:
						free = free and vm.can_float_at(at + ahead * step + side * off, yaw)
					if not free:
						break
				if free:
					return [at, yaw]
	return []


func _run_raft_client() -> void:
	if not await _connect():
		return _fail("pas connecté à l'hôte (radeau)")
	var player := await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur client n'a pas atterri (radeau)")
	var raft := _raft_named(HOST_NICK)
	if raft == null or not raft.shape.cells.values().has(Blocks.SAIL):
		return _fail("la cabane de l'hôte n'est pas là")
	var tree := _trunk_near(_game.world.shape.find_spawn_point())
	if not await _client_sees_fall(player, tree) or not await _client_hoists(player, raft):
		return
	player.global_position = raft.global_transform * RIDE_SPOT
	# Il marche et saute à bord, d'un bout à l'autre, regard vers l'avant du radeau.
	var places: Array = []
	var jumped := false
	var walked := 0.0
	var last := RIDE_SPOT
	var going := 0.0
	var corner := 0
	while going < RIDE_SECONDS:
		await _with_other()
		await physics_frame
		var local := raft.global_transform.affine_inverse() * player.global_position
		if raft._velocity.length() < RIDE_SPEED * 0.8:
			continue # pas encore lancé
		going += 1.0 / Engine.physics_ticks_per_second
		player.rotation.y = raft.global_rotation.y
		var to := RIDE_WALK[corner] - Vector2(local.x, local.z)
		if to.length() < RIDE_CORNER:
			corner = (corner + 1) % RIDE_WALK.size()
		_hold("move_left", to.x < -RIDE_CORNER * 0.5)
		_hold("move_right", to.x > RIDE_CORNER * 0.5)
		_hold("move_forward", to.y < -RIDE_CORNER * 0.5)
		_hold("move_back", to.y > RIDE_CORNER * 0.5)
		_hold("jump", fmod(going, 1.5) > 1.3)
		jumped = jumped or local.y > 1.6
		walked += Vector2(local.x - last.x, local.z - last.z).length()
		last = local
		places.append([Time.get_unix_time_from_system(), local.x, local.y, local.z])
		if player.raft_under() != raft:
			return _fail("tombé du radeau, en %s" % local)
	for key: String in ["move_left", "move_right", "move_forward", "move_back", "jump"]:
		_hold(key, false)
	for i in 60:
		await _with_other()
		await physics_frame
	var wind: Vector2 = _game.wind()
	_tell(RIDE_FILE, {"places": places, "jumped": jumped, "walked": walked, "wind": [wind.x, wind.y],
		"sail": raft.has_sails() and raft.pace == Raft.Pace.SAIL and raft._sail_state[0] >= WS.SAIL_FULL_LEAST - 0.05})
	_log("promenade à bord : %.1f blocs marchés, %s" % [walked, "sauté" if jumped else "pas sauté"])
	for i in 30:
		await physics_frame
	var local := raft.global_transform.affine_inverse() * player.global_position
	_game.free()
	_session.stop()
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(RIDE_BACK_FILE) and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if not await _connect():
		return _fail("reconnexion impossible (radeau)")
	player = await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur n'a pas atterri après reconnexion (radeau)")
	raft = _raft_named(HOST_NICK)
	await _frames_wait(30)
	var there := raft.global_transform.affine_inverse() * player.global_position
	if player.raft_under() != raft or there.distance_to(local) > RIDE_GAP:
		return _fail("revenu en %s au lieu de %s, à bord" % [there, local])
	# La nuit : sa couchette est posée, il s'y couche, et attend l'hôte.
	if not await _until(player, func() -> bool: return raft.structure.get_block(GUEST_BED) == Blocks.BUNK and _game.sky.is_night()):
		return _fail("ni la nuit, ni sa couchette")
	var cards: int = _game.hud.dawn_cards_shown
	player._lie_down([raft.raft_id, GUEST_BED])
	if not await _until(player, func() -> bool: return _game.sky.is_night_passing()):
		return _fail("la nuit ne passe pas chez le client (%s, « %s »)" % [_game.sky.clock_text(), _game.hud.get_notification_texts()])
	if not await _until(player, func() -> bool: return not _game.sky.is_night_passing()):
		return _fail("la nuit n'en finit pas chez le client")
	await _frames_wait(5)
	if _game.sky.is_night() or DayCycle.phase(_game.sky.time) < WS.WAKE_PHASE - WS.TIME_SNAP or _game.hud.dawn_cards_shown != cards + 1 or not player.is_resting():
		return _fail("au matin : %s, %d carte(s) de plus, au lit : %s" % [_game.sky.clock_text(), _game.hud.dawn_cards_shown - cards, player.is_resting()])
	var bed: Variant = (_game.remote_players[WS.SERVER_PEER_ID] as RemotePlayer).bed()
	if bed == null or bed[0] != Bed.ASHORE:
		return _fail("l'hôte n'est pas vu dans son lit, à terre (%s)" % [bed])
	_log("la nuit a passé, il est %s ; l'hôte est vu dans son lit, à terre" % _game.sky.clock_text())
	_tell(PASSAGE_FILE, {}) # vu : il peut se lever
	if not await _client_passages(player) or not await _client_stone_travel(player) \
			or not await _client_finds_stump(player, tree) or not await _client_sees_back(player, tree):
		return
	# L'hôte ne le sait à bord que par ses rapports : partir plus tôt, ce serait n'être
	# jamais revenu.
	t0 = Time.get_ticks_msec()
	while FileAccess.file_exists(RIDE_BACK_FILE) and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	_log("de retour à bord, en %s : RÉUSSI" % there)
	_game.free()
	_session.stop()
	quit(0)


## L'invité regarde l'hôte abattre `tree`, et écrit ce qu'il en voit, étape par étape.
func _client_sees_fall(player: Player, tree: Vector4i) -> bool:
	var forest: ForetView = _game.forest
	var cuts := forest.entames
	var cell := Entames.cellule_de(tree)
	await _fly_to(player, Vector3(tree.x + 5.5, tree.w + 3.5, tree.y + 5.5))
	if not await _until(player, func() -> bool: return forest._entier_de_region(cell) and forest.is_idle()):
		_fail("l'arbre %s n'est pas dessiné" % tree)
		return false
	_tell(TREE_FILE, {"step": 0})
	if not await _until(player, func() -> bool: return cuts._arbres.has(cell) and cuts._arbres[cell]["coupe"] != null and cuts.au_repos()):
		_fail("l'encoche ne se voit pas chez l'invité")
		return false
	_tell(TREE_FILE, {"step": 1, "side": cuts._cotes.get(cell, -1), "logs": (cuts._arbres[cell]["f"] as Felling).log_count()})
	var sens := [null]
	if not await _until(player, func() -> bool:
			for node in cuts.get_children():
				if node is ArbreChute and (node as ArbreChute).avant.tree == tree:
					sens[0] = (node as ArbreChute).sens
			return sens[0] != null and cuts.au_repos() and Entames.est_souche(Felling.read(_game.world.shape, _game.world.edits, tree))):
		_fail("l'invité ne voit pas l'arbre tomber (%s)" % [sens])
		return false
	_tell(TREE_FILE, {"step": 2, "sens": sens[0], "grid": _tree_grid(tree)})
	_log("l'hôte abat un arbre : l'encoche, la chute, la souche")
	return true


## Dans l'eau, à côté du pont, l'hôte à la barre : un appui sur Espace, et il s'y hisse.
func _client_hoists(player: Player, raft: Raft) -> bool:
	var beside := Vector3(raft.shape.deck.end.x + HOIST_APART, 0.0, raft.shape.deck.get_center().y - 0.5)
	await _fly_to(player, raft.global_transform * (beside + Vector3(1.0, 2.0, 0.0)))
	var from := raft.global_transform * beside
	player.global_position = Vector3(from.x, WS.SEA_LEVEL - WS.SWIM_FLOAT, from.z)
	player.flying = false
	if not await _until(player, func() -> bool: return raft.velocity_at(raft.global_position).length() > HOIST_SPEED * 0.5):
		_fail("l'hôte ne barre pas")
		return false
	var said: String = _game.hud.hint_text()
	_hold("jump", true)
	await _frames_wait(3)
	_hold("jump", false)
	var climbed := false
	var steered := 0 # qui tenait la barre quand il a pris le bord
	var t0 := Time.get_ticks_msec()
	while not (player.is_on_floor() and player.raft_under() == raft) and Time.get_ticks_msec() - t0 < TIMEOUT_MS / 4:
		await _with_other()
		await physics_frame
		if player.hoist != null and not climbed:
			climbed = true
			steered = raft.driver_peer
	if not climbed or player.raft_under() != raft or steered != WS.SERVER_PEER_ID or not said.contains(Hud.RAFT_BOARD):
		_fail("l'invité ne s'est pas hissé à bord (%s, %s, barreur %d, l'aide disait « %s »)" % [climbed, raft.global_transform.affine_inverse() * player.global_position, steered, said])
		return false
	await _frames_wait(30)
	if player.raft_under() != raft:
		_fail("hissé, puis retombé (%s)" % (raft.global_transform.affine_inverse() * player.global_position))
		return false
	_log("hissé à bord d'un appui, l'hôte à la barre (« %s »)" % said)
	return await _client_drifts(player, raft)


## L'hôte se laisse porter : l'invité, debout à bord, l'apprend, va avec le radeau sans
## glisser, puis voit l'ancre.
func _client_drifts(player: Player, raft: Raft) -> bool:
	if not await _until(player, func() -> bool: return raft.pace == Raft.Pace.DRIFT and raft.driver_peer == 0):
		_fail("l'invité ne voit pas le radeau à la dérive (allure %d)" % raft.pace)
		return false
	var said := await _wait_notification("Le radeau file avec le courant.")
	await _frames_wait(30)
	var from := raft.global_position
	var stood := raft.global_transform.affine_inverse() * player.global_position
	await _until(player, func() -> bool: return raft.global_position.distance_to(from) > DRIFT_SEEN)
	var slid := (raft.global_transform.affine_inverse() * player.global_position).distance_to(stood)
	_tell(DRIFT_FILE, {"said": said, "moved": raft.global_position.distance_to(from), "slid": slid})
	if not await _until(player, func() -> bool: return raft.is_moored()):
		_fail("l'invité ne voit pas l'ancre (allure %d, barreur %d)" % [raft.pace, raft.driver_peer])
		return false
	_tell(DRIFT_FILE, {"anchor": true})
	return true


## Revenu dans la partie après la chute : la souche est là, chez lui aussi, dessinée du
## côté que l'arbre montre à qui n'a rien vu.
func _client_finds_stump(player: Player, tree: Vector4i) -> bool:
	var forest: ForetView = _game.forest
	var cell := Entames.cellule_de(tree)
	await _fly_to(player, Vector3(tree.x + 4.5, tree.z + 3.5, tree.y + 0.5))
	if not await _until(player, func() -> bool: return forest._regions.has(ForetView._region_de(cell)) and forest.is_idle() and forest.entames._montrees.has(cell)):
		_fail("la souche ne se voit pas à son retour")
		return false
	var left := Felling.read(_game.world.shape, _game.world.edits, tree)
	if left.cells() != [Vector3i(tree.x, tree.z, tree.y)] or forest.entames.cote_de(cell, tree) != Felling.own_side(tree):
		_fail("à son retour, il reste %s de l'arbre, coupé du côté %d" % [left.cells(), forest.entames.cote_de(cell, tree)])
		return false
	_log("revenu après la chute : la souche %s est là" % left.cells()[0])
	return true


## À trois pas de la souche, trois jours plus tard : l'arbre revient d'un seul message, et tous
## ses blocs avec lui.
func _client_sees_back(player: Player, tree: Vector4i) -> bool:
	var shoots: Repousses = _game.forest.repousses
	var cell := Entames.cellule_de(tree)
	if shoots.jour_de(cell) <= 0:
		_fail("arrivé après la chute, il ne sait pas que l'arbre repousse")
		return false
	await _fly_to(player, Vector3(tree.x + 5.5, tree.z + 3.5, tree.y + 0.5))
	_tell(TREE_FILE, {"step": 3})
	if not await _until(player, func() -> bool: return _tree_grid(tree).count(-1) == _tree_grid(tree).size() and shoots.jour_de(cell) == 0):
		_fail("l'arbre n'est pas revenu chez l'invité : %s, jour %d" % [_tree_grid(tree), shoots.jour_de(cell)])
		return false
	_tell(TREE_FILE, {"step": 4, "grid": _tree_grid(tree), "day": shoots.jour_de(cell)})
	_log("l'arbre a repoussé, entier")
	return true


## L'option du monde « voyager entre les pierres de chemin » : trois brûlent, `guest` en
## connaît deux, et passe de l'une à l'autre.
func _host_stone_travel(player: Player, guest: ServerPlayer) -> bool:
	var server: GameServer = _game.server
	var keys := _stones_by_distance(server.waystone_keeper.state)
	for key: String in keys.slice(0, 3):
		server.waystone_keeper.relight(key, ServerPlayer.new(99, TIERS_NICK, ""))
	for key: String in keys.slice(0, 2):
		server.journal_keeper.note(guest, Journal.PIERRES, key, {})
	for i: int in [1, 0]:
		var at: Vector3i = Passages.stone_place(server.waystone_keeper.state, keys[i])
		if not await _until(player, func() -> bool:
				return guest.last_move_ms >= 0 and _is_by_stone(guest.position, at) \
					and _is_by_stone((_game.remote_players[guest.peer_id] as RemotePlayer).global_position, at)):
			_fail("le client n'arrive pas à la pierre %s : le serveur le voit en %s" % [keys[i], guest.position])
			return false
	return true


## Vrai si les pieds `feet` sont là où un voyage les pose (Passages.stone_foot).
static func _is_by_stone(feet: Vector3, at: Vector3i) -> bool:
	var off := (Vector3i(feet.floor()) - at).abs()
	return maxi(off.x, off.z) <= WS.PASSAGE_STAND_BACK and off.y <= 2


## Les clés des pierres de chemin, de la plus proche de l'arrivée à la plus lointaine.
func _stones_by_distance(ws: Waystones) -> Array:
	var start: Vector3 = _game.world.shape.find_spawn_point()
	var away := func(key: String) -> float: return Waystones.horizontal_distance(start, (ws.stones[key] as Waystones.Stone).pos)
	var keys := ws.stones.keys()
	keys.sort_custom(func(a: String, z: String) -> bool: return [away.call(a), a] < [away.call(z), z])
	return keys


## Chez l'invité : l'option reçue avec le monde, l'aide, la liste, et ce qu'il n'a pas trouvé.
func _client_stone_travel(player: Player) -> bool:
	if not _game.world_rules.waystone_travel():
		_fail("l'option du monde n'arrive pas chez l'invité")
		return false
	var keys := _stones_by_distance(_game.waystones)
	var book := player.passages
	if not await _until(player, func() -> bool:
			return keys.slice(0, 3).all(func(key: String) -> bool: return Passages.burns(_game.waystones, key)) \
				and book.stone_places(keys[0]).map(func(p: Dictionary) -> String: return p["key"]) == [keys[1]]):
		_fail("la liste depuis %s : %s" % [keys[0], book.stone_places(keys[0])])
		return false
	var place := func(i: int) -> Vector3i: return Passages.stone_place(_game.waystones, keys[i])
	await _fly_to(player, Vector3(place.call(0)) + Vector3(2.5, 0.5, 0.5))
	for i: int in [0, 1]:
		_look_at_stone(player, place.call(i) + Vector3i.UP)
		await _frames_wait(5)
		if not (_game.hud.hint_text() as String).contains(Hud.STONE_READ + Hud.OR_TRAVEL):
			_fail("devant la pierre %s, l'aide dit « %s »" % [keys[i], _game.hud.hint_text()])
			return false
		if i == 0: # une demande de triche : la troisième n'est pas dans son carnet
			var mark := _notice_mark()
			_game.server.request_waystone_travel.rpc_id(WS.SERVER_PEER_ID, keys[0], keys[2], player.global_position)
			if not await _wait_notification(TravelKeeper.NOT_FOUND_YET, mark):
				_fail("une pierre jamais trouvée n'est pas refusée")
				return false
		player.flying = false
		player.interact()
		await _frames_wait(3)
		var row := _game.hud.travel_panel.get_row(0, keys[1 - i]) as Button
		if row == null or _game.hud.travel_panel.get_row(0, keys[2]) != null:
			_fail("« Où aller ? » : %s" % [_game.hud.travel_panel.get_texts()])
			return false
		row.pressed.emit()
		if not await _until(player, func() -> bool: return _is_by_stone(player.global_position, place.call(1 - i)) and not player.waiting_for_terrain):
			_fail("il n'arrive pas à la pierre %s (en %s, « %s »)" % [keys[1 - i], player.global_position, _game.hud.get_notification_texts()])
			return false
		await _frames_wait(90)
		if player.targeted_stone() != keys[1 - i]:
			_fail("arrivé à %s, il vise « %s »" % [keys[1 - i], player.targeted_stone()])
			return false
	_log("option du monde vue, d'une pierre rallumée à l'autre et retour, la troisième refusée")
	return true


## Les pierres de passage de l'hôte, vues de son invité.
func _client_passages(player: Player) -> bool:
	var book := player.passages
	var base_named := func(base_name: String) -> Dictionary:
		for base: Dictionary in _game.bases.values():
			if base["name"] == base_name:
				return base
		return {}
	var stone_near := func(base: Dictionary) -> Variant: return null if base.is_empty() else Passages.stone_of(base["totem"], book.cells())
	if not await _until(player, func() -> bool:
			return book.cells().size() == 2 and PASSAGE_NAMES.all(func(n: String) -> bool: return stone_near.call(base_named.call(n)) != null) \
				and player.is_member_of(base_named.call(PASSAGE_NAMES[0]))):
		_fail("les pierres de passage de l'hôte n'arrivent pas (%s)" % [book.cells()])
		return false
	var ids: Array[int] = [base_named.call(PASSAGE_NAMES[0])["id"], base_named.call(PASSAGE_NAMES[1])["id"]]
	var stones: Array[Vector3i] = [stone_near.call(_game.bases[ids[0]]), stone_near.call(_game.bases[ids[1]])]
	var ask := func(i: int) -> String: # l'aide devant la pierre `i`, là où il est
		_look_at_stone(player, stones[i])
		await _frames_wait(5)
		return _game.hud.hint_text()
	player.interact() # il se lève
	# Invité près de la première seulement : l'aide le dit, et une demande faite quand même
	# est refusée.
	await _fly_to(player, Vector3(stones[0]) + Vector3(2.5, 0.5, 0.5))
	var closed: String = await ask.call(0)
	var mark := _notice_mark()
	var before := player.global_position
	_game.server.request_passage.rpc_id(WS.SERVER_PEER_ID, stones[0], ids[1], before)
	if closed != PassageBook.ASK_OWNER % HOST_NICK or not await _wait_notification(TravelKeeper.NO_LONGER_INVITED, mark) or player.global_position != before:
		_fail("invité d'une base sur deux : l'aide dit « %s », il est en %s" % [closed, player.global_position])
		return false
	_tell(PASSAGE_FILE, {})
	# Invité à la seconde : il faut y venir une fois.
	if not await _until(player, func() -> bool: return player.is_member_of(_game.bases[ids[1]])):
		_fail("la seconde invitation n'arrive pas")
		return false
	closed = await ask.call(0)
	mark = _notice_mark()
	_game.server.request_passage.rpc_id(WS.SERVER_PEER_ID, stones[0], ids[1], player.global_position)
	if closed != TravelKeeper.NEVER_SEEN % PASSAGE_NAMES[1] or not await _wait_notification(closed, mark):
		_fail("jamais venu : l'aide dit « %s »" % closed)
		return false
	await _fly_to(player, Vector3(stones[1]) + Vector3(2.5, 0.5, 0.5))
	if not await _until(player, func() -> bool: return book.open_bases() == 2):
		_fail("il est venu, et ne le sait pas")
		return false
	_log("refusé, puis invité, puis venu à « %s »" % PASSAGE_NAMES[1])
	# E : de la seconde à la première, et retour.
	for i: int in [0, 1]:
		var open: String = await ask.call(1 - i)
		if not open.contains(Hud.PASSAGE_GO % PASSAGE_NAMES[i]):
			_fail("devant la pierre de « %s », l'aide dit « %s »" % [PASSAGE_NAMES[1 - i], open])
			return false
		player.flying = false
		player.interact()
		if not await _until(player, func() -> bool: return player.global_position.distance_to(Vector3(stones[i])) < 4.0 and not player.waiting_for_terrain):
			_fail("il n'arrive pas à « %s » (en %s, « %s »)" % [PASSAGE_NAMES[i], player.global_position, _game.hud.get_notification_texts()])
			return false
		await _frames_wait(90) # posé, et l'hôte l'a vu ; et le temps qu'il faut entre deux passages
		if player.targeted_passage() != stones[i]:
			_fail("arrivé à « %s », il est en %s et vise %s" % [PASSAGE_NAMES[i], player.global_position, player.interaction.target])
			return false
	_log("passé à « %s », et revenu à « %s »" % PASSAGE_NAMES)
	return true


static func _look_at_stone(player: Player, stone: Vector3i) -> void:
	var d := Vector3(stone) + Vector3(0.5, 0.6, 0.5) - player.head.global_position
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


func _hold(action: String, pressed: bool) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


## Donne des baies au client, attend le refus du ventre plein, baisse son
## appétit, puis attend sa bouchée (et son geste, vu ici).
func _voyage_host_meal(client_id: int) -> bool:
	var server: GameServer = _game.server
	var cp := server.get_player(client_id)
	var meals := []
	var on_eat := func(peer: int, key: String, refusal: String) -> void:
		if peer == client_id:
			meals.append([key, refusal])
	server.eat_action.connect(on_eat)
	cp.inventory.add_item(BERRIES, VOYAGE_BERRIES)
	server._send_inventory(cp)
	for step: int in [1, 2]:
		var t0 := Time.get_ticks_msec()
		while meals.size() < step and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
			await process_frame
		if step == 1 and meals == [[BERRIES, GameServer.EAT_REFUSAL_FULL]] and cp.inventory.get_item(BERRIES) == VOYAGE_BERRIES:
			cp.body.appetite = VOYAGE_APPETITE
			server._send_body(cp, Body.CAUSE_NONE)
	server.eat_action.disconnect(on_eat)
	var avatar: RemotePlayer = _game.remote_players.get(client_id)
	var gestures := int(avatar.gesture_counts.get(WS.GESTURE_EAT, 0)) if avatar != null else -1
	if meals != [[BERRIES, GameServer.EAT_REFUSAL_FULL], [BERRIES, ""]] or gestures != 1 \
			or cp.inventory.get_item(BERRIES) != VOYAGE_BERRIES - 1 or Body.appetite_pips(cp.body.appetite) != VOYAGE_APPETITE + 1 \
			or not cp.journal.has(Journal.SAVOIR_FAIRE, Journal.EAT):
		_fail("repas du client mal vu par l'hôte (%s, %d geste(s), appétit %s)" % [meals, gestures, cp.body.appetite])
		return false
	_log("le client a mangé une baie : appétit %d, geste vu" % Body.appetite_pips(cp.body.appetite))
	return true


## Le ventre plein, puis à VOYAGE_APPETITE crans : ce que le client demande et
## reçoit (voir _voyage_host_meal).
func _voyage_client_meal(player: Player) -> bool:
	var gauges: BodyGauges = _game.hud.body_gauges
	var t0 := Time.get_ticks_msec()
	while _game.inventory.get_item(BERRIES) < VOYAGE_BERRIES and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	player.eat()
	if not await _wait_notification("Ton ventre est plein.") or _game.inventory.get_item(BERRIES) != VOYAGE_BERRIES:
		_fail("ventre plein : refus attendu, rien de mangé (%s, %d baies)" % [_notice_log, _game.inventory.get_item(BERRIES)])
		return false
	t0 = Time.get_ticks_msec()
	while Body.appetite_pips(gauges.appetite) != VOYAGE_APPETITE and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	player.eat()
	t0 = Time.get_ticks_msec()
	while Body.appetite_pips(gauges.appetite) == VOYAGE_APPETITE and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if Body.appetite_pips(gauges.appetite) != VOYAGE_APPETITE + 1 or _game.inventory.get_item(BERRIES) != VOYAGE_BERRIES - 1 \
			or player.avatar.current_gesture() != WS.GESTURE_EAT:
		_fail("une baie aurait dû rendre un cran (appétit %s, %d baies)" % [gauges.appetite, _game.inventory.get_item(BERRIES)])
		return false
	_log("ventre plein : refusé et dit ; à %d crans : une baie, un cran, le geste" % VOYAGE_APPETITE)
	return true


## Scénario Voyage, client : sa propre physique arrêtée, il envoie ses
## positions lui-même (en l'air, puis au sol).
func _run_voyage_client() -> void:
	if not await _connect():
		return _fail("pas connecté à l'hôte (Voyage)")
	var player := await _start_game()
	if player == null or player.waiting_for_terrain:
		return _fail("le joueur client n'a pas atterri (Voyage)")
	if not _display_as_asked():
		return
	if not _game.world_rules.body_enabled() or _game.body.get("health") != WS.BODY_HEALTH_MAX 			or not _game.hud.body_gauges.active:
		return _fail("corps mal reçu : %s" % [_game.body])
	if not _card_seen(_game_const("VOYAGE_NOTICE_TITLE")):
		return _fail("carte d'annonce du Voyage absente")
	_log("Voyage : corps plein, jauges, carte d'annonce")
	if not await _sees_feet_on_own_ground(player, WS.SERVER_PEER_ID):
		return
	if not await _voyage_client_meal(player):
		return
	await _frames_wait(30)
	player.set_physics_process(false)
	var ground := player.global_position
	var inv_before: Dictionary = _game.inventory.to_network()
	if not await _drop(ground, VOYAGE_HURT_DROP, func() -> bool: return _game.body.get("health") != WS.BODY_HEALTH_MAX):
		return
	if _game.body.get("health") != WS.BODY_HEALTH_MAX - 2 or _game.hud.body_gauges.health != WS.BODY_HEALTH_MAX - 2:
		return _fail("chute de %d blocs : forces %s au lieu de %d" % [VOYAGE_HURT_DROP, _game.body.get("health"), WS.BODY_HEALTH_MAX - 2])
	_log("chute de %d blocs : 2 crans (receive_body)" % VOYAGE_HURT_DROP)
	if not await _drop(ground, VOYAGE_FAINT_DROP, func() -> bool: return _game.faints_received > 0):
		return
	await _frames_wait(5)
	if _game.faints_received != 1 or _game.body.get("health") != WS.BODY_FAINT_HEALTH 			or _game.hud.faint_card().size() != 2 or _game.inventory.to_network() != inv_before 			or not _game.journal.has(Journal.ETAPES, Journal.FIRST_FAINT):
		return _fail("évanouissement mal reçu (%d, %s, %s)" % [_game.faints_received, _game.body, _game.hud.faint_card()])
	_log("chute de %d blocs : évanoui, réveillé à %s, sac intact, carnet noté" % [VOYAGE_FAINT_DROP, player.global_position])
	player.set_physics_process(true)
	_log("Voyage : RÉUSSI")
	_game.free()
	_session.stop()
	quit(0)


## Envoie au serveur UNE chute de `height` blocs au-dessus de `ground` (la
## position en l'air, puis celle au sol) et attend sa suite (`felt`). Renvoie
## false (et l'échec est dit) sinon : une chute que le serveur a vue et n'a pas
## comptée ne se recommence jamais.
func _drop(ground: Vector3, height: int, felt: Callable) -> bool:
	for at: Vector3 in [ground + Vector3(0, height, 0), ground]:
		if not await _report_until_seen(at, felt):
			_fail("chute de %d blocs : le serveur ne voit pas le client en %s, mais en %s" % [height, at, _game.server_position])
			return false
	var t0 := Time.get_ticks_msec()
	while not felt.call() and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if not felt.call():
		_fail("chute de %d blocs vue par le serveur, mais sans suite (corps %s)" % [height, _game.body])
	return felt.call()


## Envoie, après VOYAGE_DROP_MS, la position `at` à la cadence d'un vrai client
## jusqu'à ce que le serveur dise l'y voir (Game.server_position), ou que
## `felt` réponde déjà. L'attente est nécessaire : sans réserve de déplacement,
## le serveur suivrait la chute par étapes, et l'une peut se poser sur l'arbre
## du point d'apparition, que cette fausse chute traverse.
## Un rapport n'est pas fiable, même sur une seule machine : quand le temps
## d'aller-retour monte (machine chargée), ENet réduit son débit et jette les
## rapports à l'envoi, jusqu'à tous (mesuré : 4 copies sur 4 perdues). Un vrai
## client n'arrête jamais d'en envoyer, et un même échantillon répété ne
## change rien pour le serveur.
func _report_until_seen(at: Vector3, felt: Callable) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < VOYAGE_DROP_MS:
		await process_frame
	t0 = Time.get_ticks_msec()
	var next := t0
	while Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		if felt.call() or _game.server_position.distance_to(at) <= VOYAGE_SEEN_TOLERANCE:
			return true
		if Time.get_ticks_msec() >= next:
			next = Time.get_ticks_msec() + int(1000.0 / WS.POSITION_REPORT_RATE)
			_game.server.report_position.rpc_id(WS.SERVER_PEER_ID, at, 0.0, 0.0, 0, Vector3.ZERO)
		await process_frame
	return false


func _frames_wait(n: int) -> void:
	for i in n:
		await physics_frame


## Contrées terrestres (qui donnent un souvenir) notées dans `journal`.
static func _souvenir_regions(journal: Journal) -> PackedStringArray:
	var out := PackedStringArray()
	for region: String in WS.SOUVENIRS:
		if journal.has(Journal.CONTREES, region):
			out.append(region)
	return out


## Carnet où seules les contrées `regions` sont notées (jour 1).
static func _journal_of(regions: PackedStringArray) -> Journal:
	var j := Journal.new()
	for region: String in regions:
		j.note(Journal.CONTREES, region, {Journal.ENTRY_DAY: 1})
	return j


## Attend un message affiché par le HUD qui contient `part`, apparu depuis
## la marque `since` (_notice_mark ; 0 : depuis le début de la partie, même
## effacé depuis).
func _wait_notification(part: String, since := 0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		_watch_notices()
		for i in range(since, _notice_log.size()):
			if part in _notice_log[i]:
				return true
		await process_frame
	return false


## Attend un message du carnet qui nomme `entry_name` : « Carnet : … ✎ », seul
## ou regroupé avec des entrées notées juste avant ou après (Hud.journal_noted).
func _wait_carnet_notice(entry_name: String) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		_watch_notices()
		for text: String in _notice_log:
			if _carnet_names(text).has(entry_name):
				return true
		await process_frame
	return false


## Noms d'un message du carnet (forme de Hud.carnet_notice) ; vide pour un
## autre message.
static func _carnet_names(text: String) -> PackedStringArray:
	var around := Hud.carnet_notice(PackedStringArray(["|"])).split("|") # « Carnet : », « ✎ »
	if not text.begins_with(around[0]) or not text.ends_with(around[1]):
		return PackedStringArray()
	return text.trim_prefix(around[0]).trim_suffix(around[1]).split(", ")


## Relève les messages du HUD affichés maintenant (voir _notice_log) : ceux
## qui viennent d'apparaître et ceux dont le texte a changé.
func _watch_notices() -> void:
	if not is_instance_valid(_game) or not _game.is_node_ready() or _game.hud == null:
		return
	var box: Node = _game.hud.get_node_or_null("Notifications")
	if box == null:
		return
	for label in box.get_children():
		var text: String = (label as Label).text
		var id := label.get_instance_id()
		if not _notice_labels.has(id) or _notice_labels[id] != text:
			_notice_labels[id] = text
			_notice_log.append(text)


## Marque pour _wait_notification : les messages apparus après ce point.
func _notice_mark() -> int:
	_watch_notices()
	return _notice_log.size()


## Le client vole jusqu'à `target` à vitesse raisonnable (le serveur refuse
## les positions qui sautent trop loin), puis attend que sa position arrive.
## Tout droit, sans collision : un feuillage sur le chemin ne le retient pas.
func _fly_to(player: Player, target: Vector3) -> void:
	player.flying = true
	var mask := player.collision_mask
	player.collision_mask = 0
	while player.global_position.distance_to(target) > 0.5:
		await _with_other()
		player.velocity = Vector3.ZERO
		player.global_position = player.global_position.move_toward(target, 0.4)
		await physics_frame
	player.global_position = target
	player.collision_mask = mask
	for i in 30:
		await _with_other()
		player.velocity = Vector3.ZERO
		await physics_frame


## Le client marche vers la bête affichée `v`, qui vit sa vie, les pieds au sol
## et les yeux sur elle, à WALK_SPEED blocs/s, jusqu'à la viser à WALK_GAP blocs
## ou moins (cachée par un bloc : il s'approche encore) ; faux au bout de
## TIMEOUT_MS. Un mur se grimpe sur place, à la même vitesse.
func _walk_to(player: Player, v: AnimalView) -> bool:
	# La position est donnée ici : ni chute, ni élan, ni bord de bloc qui retient.
	player.flying = true
	var mask := player.collision_mask
	player.collision_mask = 0
	var there := await _until(player, func() -> bool:
		if not is_instance_valid(v):
			return false
		_look_at_beast(player, v)
		var at := player.global_position
		var way := Vector2(v.position.x - at.x, v.position.z - at.z)
		if way.length() <= WALK_GAP and player.interaction.beast() == v:
			return true
		_step_on_ground(player, way)
		return false)
	player.collision_mask = mask
	return there


## Le client s'éloigne de `blocks` blocs vers `to`, les pieds au sol, à
## WALK_SPEED blocs/s.
func _walk_off(player: Player, to: Vector3, blocks: float) -> void:
	var start := Vector2(player.global_position.x, player.global_position.z)
	var goal := start.move_toward(Vector2(to.x, to.z), blocks)
	player.flying = true
	var mask := player.collision_mask
	player.collision_mask = 0
	await _until(player, func() -> bool:
		var way := goal - Vector2(player.global_position.x, player.global_position.z)
		if way.length() < 0.05:
			return true
		_step_on_ground(player, way)
		return false)
	player.collision_mask = mask


## Un pas du client (une image de physique) dans la direction `way`, les pieds
## au sol ; un mur se grimpe sur place.
func _step_on_ground(player: Player, way: Vector2) -> void:
	var world: World = _game.world
	var is_solid := func(p: Vector3i) -> bool: return Blocks.is_solid(world.get_block(p))
	var step := WALK_SPEED / Engine.physics_ticks_per_second
	var at := player.global_position
	way = way.limit_length(step)
	var cell := Vector3i(floori(at.x + way.x), roundi(at.y), floori(at.z + way.y))
	var ground := AnimalView.find_ground(cell, is_solid)
	if not is_nan(ground):
		player.global_position = Vector3(at.x + way.x, ground, at.z + way.y)
	elif is_solid.call(cell):
		player.global_position.y += step
	else:
		player.global_position = Vector3(at.x + way.x, at.y - step, at.z + way.y)


## Appelle le radeau de l'hôte sur l'eau la plus proche du point d'apparition
## (en passant par le serveur, comme un vrai joueur). Renvoie son numéro, ou 0.
func _summon_host_raft(player: Player) -> int:
	var server: GameServer = _game.server
	var spot: Variant = server.vehicles.find_open_water(player.global_position, 6.0)
	if spot == null:
		return 0
	_teleport_host(player, spot + Vector3(0, 4, 4))
	if server.handle_summon_raft(WS.SERVER_PEER_ID, spot, 0.0) != "":
		return 0
	return server.vehicles.raft_of_owner(server.get_player(WS.SERVER_PEER_ID).key).id


## Le radeau de `nick` que ce joueur voit, ou null.
func _raft_named(nick: String) -> Raft:
	for raft: Raft in _game.rafts.values():
		if raft.owner_name == nick:
			return raft
	return null


## L'hôte agrandit son radeau, par le serveur, comme un vrai joueur ; ses planches
## lui sont données puis reprises, le reste du test compte son sac.
func _build_host_raft(raft_id: int) -> bool:
	var server: GameServer = _game.server
	var host := server.get_player(WS.SERVER_PEER_ID)
	host.position = server.vehicles.get_raft(raft_id).position + Vector3.UP
	host.inventory.add(Blocks.PLANKS, RAFT_BUILT.size())
	for cell: Vector3i in RAFT_BUILT:
		var refusal := server.handle_raft_place(WS.SERVER_PEER_ID, raft_id, cell, RAFT_BUILT[cell])
		if refusal != "":
			_fail("l'hôte ne peut pas bâtir à bord en %s : %s" % [cell, refusal])
			return false
	_log("l'hôte a bâti %d blocs à bord" % RAFT_BUILT.size())
	return true


## Un radeau de plus, à quelqu'un qui n'est pas là et n'a invité personne.
func _place_stranger_raft() -> void:
	var server: GameServer = _game.server
	var spot: Variant = server.vehicles.find_open_water(_game.world.shape.find_spawn_point() + Vector3(30.0, 0, 30.0), 10.0)
	var stranger := ServerPlayer.new(0, STRANGER_NICK, "")
	stranger.position = spot if spot != null else Vector3.ZERO
	var out: Array = server.vehicles.summon(stranger, spot, 0.0) if spot != null else ["pas d'eau"]
	if out[0] != "":
		return _fail("pas de place pour le radeau de %s : %s" % [STRANGER_NICK, out[0]])
	for id: int in server.players:
		_game.receive_vehicle_placed.rpc_id(id, out[1].state(), server._vehicle_info(out[1]))
	_log("le radeau de %s est là" % STRANGER_NICK)


## L'hôte voit le client poser une planche à bord de son radeau, puis la reprendre :
## les mêmes blocs et la même révision que le serveur, dans sa propre copie.
func _watch_guest_aboard(raft_id: int) -> void:
	var raft: Raft = _game.rafts[raft_id]
	var data: VehicleManager.RaftData = _game.server.vehicles.get_raft(raft_id)
	var before := raft.revision
	for there: bool in [true, false]:
		var t0 := Time.get_ticks_msec()
		while raft.shape.cells.has(RAFT_GUEST_CELL) != there and Time.get_ticks_msec() - t0 < TIMEOUT_MS * 3:
			await process_frame
		if raft.shape.cells.has(RAFT_GUEST_CELL) != there:
			return _fail("la planche du client à bord n'a pas été %s" % ("posée" if there else "reprise"))
		if raft.shape.cells != data.shape.cells or raft.revision != data.revision:
			return _fail("l'hôte ne voit pas le radeau du serveur : révision %d au lieu de %d" % [raft.revision, data.revision])
	if raft.revision != before + 2 or data.shape.cells.size() != 12 + RAFT_BUILT.size():
		return _fail("à bord, une pose et une prise attendues : révision %d, %d blocs" % [raft.revision, data.shape.cells.size()])
	_log("le client a posé puis repris une planche à bord : vu par l'hôte, révision %d" % raft.revision)
	_raft_guest_done = true


## Le client, invité de l'hôte, bâtit à bord de son radeau et reprend sa planche ; à
## bord de celui d'une inconnue, le serveur refuse et le dit.
func _client_builds_aboard(player: Player) -> bool:
	var raft := _raft_named(HOST_NICK)
	await _fly_to(player, raft.global_transform * Vector3(-0.5, 3.0, 0.0))
	await _fly_to(player, raft.global_transform * Vector3(-0.5, 1.1, 0.0))
	var had: int = _game.inventory.get_count(Blocks.PLANKS)
	var revision := raft.revision
	if not player.is_crew_of(raft):
		_fail("le client, invité de l'hôte, devrait être de son équipage")
		return false
	for place: bool in [true, false]:
		if place:
			_game.server.request_raft_place.rpc_id(WS.SERVER_PEER_ID, raft.raft_id, RAFT_GUEST_CELL, Blocks.PLANKS, player.global_position)
		else:
			_game.server.request_raft_break.rpc_id(WS.SERVER_PEER_ID, raft.raft_id, RAFT_GUEST_CELL, player.global_position)
		var t0 := Time.get_ticks_msec()
		var expected := had - int(place)
		while (raft.shape.cells.has(RAFT_GUEST_CELL) != place or _game.inventory.get_count(Blocks.PLANKS) != expected) \
				and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
			await process_frame
		if raft.shape.cells.has(RAFT_GUEST_CELL) != place or _game.inventory.get_count(Blocks.PLANKS) != expected:
			_fail("à bord, planche mal %s : sac %s, blocs %s" % ["posée" if place else "reprise", _game.inventory.to_network(), raft.shape.cells])
			return false
	if raft.revision != revision + 2 or not _game.journal.has(Journal.SAVOIR_FAIRE, Journal.EXTEND_RAFT):
		_fail("révision %d (partie de %d), ou carnet sans « Bâtir à bord »" % [raft.revision, revision])
		return false
	var theirs := _raft_named(STRANGER_NICK)
	if theirs == null:
		_fail("le client ne voit pas le radeau posé après son arrivée")
		return false
	await _fly_to(player, theirs.global_transform * Vector3(-0.5, 3.0, 0.0))
	var mark := _notice_mark()
	_game.server.request_raft_place.rpc_id(WS.SERVER_PEER_ID, theirs.raft_id, RAFT_GUEST_CELL, Blocks.PLANKS, player.global_position)
	if not await _wait_notification("seuls %s et les invités" % STRANGER_NICK, mark):
		_fail("visiteur : refus de bâtir pas expliqué")
		return false
	if player.is_crew_of(theirs) or theirs.shape.cells.size() != 12 or _game.inventory.get_count(Blocks.PLANKS) != had:
		_fail("un visiteur a changé le radeau de %s" % STRANGER_NICK)
		return false
	# Le radeau entier, redemandé comme après un message manqué.
	raft.set_structure(Raft.make_structure(), 0)
	_game.server.request_vehicle_structure.rpc_id(WS.SERVER_PEER_ID, raft.raft_id)
	var t1 := Time.get_ticks_msec()
	while raft.revision == 0 and Time.get_ticks_msec() - t1 < TIMEOUT_MS:
		await process_frame
	if raft.revision != revision + 2 or raft.shape.cells.size() != 12 + RAFT_BUILT.size():
		_fail("radeau redemandé : révision %d, %d blocs" % [raft.revision, raft.shape.cells.size()])
		return false
	_log("à bord : invité, le client pose et reprend ; visiteur, il est refusé et sait pourquoi ; radeau redemandé reçu entier")
	return true


## Un barreur simulé fait avancer le radeau RAFT_DRIVE_MS (lancé sans attendre :
## le reste du test continue pendant ce temps), puis reculer deux fois plus
## longtemps, avancer de nouveau… tant que le client n'a pas cassé son bloc : il
## a d'autres vérifications à finir avant de regarder le radeau, plus longues
## sur une machine chargée. Le va-et-vient tient dans une douzaine de blocs.
func _drive_host_raft(raft_id: int) -> void:
	var vm: VehicleManager = _game.server.vehicles
	var world: World = _game.world
	var theirs := client_target(world.shape)
	var raft_data: VehicleManager.RaftData = vm.rafts[raft_id]
	var raft_start := raft_data.position
	var farthest := 0.0
	raft_data.driver_peer = FAKE_DRIVER
	var t0 := Time.get_ticks_msec()
	var elapsed := 0
	while elapsed < RAFT_DRIVE_MS or (world.get_block(theirs) != Blocks.AIR and elapsed < TIMEOUT_MS):
		var ahead := (elapsed + RAFT_DRIVE_MS) / (2 * RAFT_DRIVE_MS) % 2 == 0
		vm.set_input(FAKE_DRIVER, 1.0 if ahead else -1.0, 0.0, Time.get_ticks_msec())
		await physics_frame
		farthest = maxf(farthest, raft_data.position.distance_to(raft_start))
		elapsed = Time.get_ticks_msec() - t0
	vm.stop_driving(FAKE_DRIVER)
	if farthest < 2.0:
		return _fail("le radeau de l'hôte n'a pas avancé")
	_log("le radeau est allé jusqu'à %.1f blocs, en %.1f s" % [farthest, elapsed / 1000.0])
	_raft_drive_done = true


## Fonde la base de l'hôte sur la terre ferme, à l'est du point d'apparition
## (assez loin pour que le client construise librement près du départ).
## Renvoie son numéro, ou 0.
func _found_host_base(player: Player) -> int:
	var world: World = _game.world
	var s := world.shape.find_spawn_point()
	var z := floori(s.z)
	for x in range(floori(s.x) + 4 * WS.BASE_ZONE_HALF, floori(s.x) + 400):
		var h := world.shape.surface_height(x, z)
		if h <= WS.SEA_LEVEL + 1:
			continue
		var cell := Vector3i(x, h, z)
		# Zone qui toucherait celle d'une pierre de chemin : plus loin.
		if _game.server.bases.creation_refusal(_game.server.get_player(WS.SERVER_PEER_ID), cell) != "":
			continue
		_teleport_host(player, Vector3(cell) + Vector3(0.5, 2.0, 2.5))
		var refusal: String = _game.server.handle_place(WS.SERVER_PEER_ID, cell, Blocks.TOTEM)
		if refusal != "":
			_log("totem de l'hôte refusé en %s : %s" % [cell, refusal])
			return 0
		_log("totem de l'hôte en %s" % cell)
		return _game.server.bases.base_with_totem(cell).id
	return 0


## Vrai si la zone d'une base de totem `totem` toucherait celle d'une pierre
## de chemin (copie du client : le serveur refuserait le totem).
static func _touches_waystone(ws: Waystones, totem: Vector3i) -> bool:
	for r: Rect2i in ws.guard_rects():
		if BaseZone.rect(totem).intersects(r):
			return true
	return false


## Base (côté client) dont le propriétaire est `owner_name`, ou {}.
func _base_of(owner_name: String) -> Dictionary:
	for id: int in _game.bases:
		if _game.bases[id]["owner_name"] == owner_name:
			return _game.bases[id]
	return {}


## Déplace l'hôte d'un coup (en vol), côté affichage et côté serveur.
func _teleport_host(player: Player, pos: Vector3) -> void:
	player.flying = true
	player.velocity = Vector3.ZERO
	player.global_position = pos
	var sp: ServerPlayer = _game.server.get_player(WS.SERVER_PEER_ID)
	sp.position = pos
	sp.start_tracking(Time.get_ticks_msec())


# --- Deux versions du jeu --------------------------------------------------------------

## Ce processus joue bien la version attendue `mine` : son numéro, et le message
## de plus si c'est la copie (le plus grand des deux numéros). Sinon l'essai ne
## prouverait rien.
func _is_version(mine: int) -> bool:
	var copy := mine == maxi(_host_version, _client_version)
	if _host_version == _client_version or WS.PROTOCOL_VERSION != mine:
		_fail("versions : hôte %d, client %d, ce processus %d" % [_host_version, _client_version, WS.PROTOCOL_VERSION])
		return false
	var counts: Array[int] = []
	for script: GDScript in [GameLink, GameServer]:
		if script.get_rpc_config().has(EXTRA_MESSAGE) != copy:
			_fail("%s : « %s » %s" % [script.resource_path, EXTRA_MESSAGE, "manque" if copy else "en trop"])
			return false
		counts.append(script.get_rpc_config().size())
	_log("protocole %d, %d messages sur Game, %d sur Game/Server" % [mine, counts[0], counts[1]])
	return true


## L'hôte ouvre son monde et attend les deux visites du client : il lui répond,
## refuse sa demande, et personne n'entre.
func _run_version_host() -> void:
	if not _is_version(_host_version):
		return
	_remove_dir(WS.SAVES_DIR.path_join(WORLD_VERSION))
	if _session.start_host(WORLD_VERSION, SEED, PORT) != OK:
		return _fail("impossible d'ouvrir le port %d" % PORT)
	var hellos: Array[int] = []
	var joins: Array[int] = []
	var gone: Array[int] = []
	root.multiplayer.peer_disconnected.connect(func(peer: int) -> void: gone.append(peer))
	_game = load("res://scenes/game.tscn").instantiate()
	var link: WelcomeLink = _game.get_node("Welcome")
	link.hello_requested.connect(func(peer: int) -> void:
		if peer != WS.SERVER_PEER_ID:
			hellos.append(peer))
	link.join_requested.connect(func(peer: int, data: Dictionary) -> void:
		if peer != WS.SERVER_PEER_ID:
			joins.append(int(data.get("protocol", 0))))
	root.add_child(_game)
	_log(CLIENT_AWAITED)
	var t0 := Time.get_ticks_msec()
	while gone.size() < 2 and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if gone.size() != 2 or hellos.size() != 2 or joins != [_client_version]:
		return _fail("le client d'une autre version : %d départ(s), %d salut(s), demandes d'entrée %s" % [gone.size(), hellos.size(), joins])
	if _game.server.players.keys() != [WS.SERVER_PEER_ID]:
		return _fail("un client d'une autre version est entré : %s" % [_game.server.players.keys()])
	_log("deux visites d'un client en protocole %d, refusé : RÉUSSI" % _client_version)
	_game.free()
	_session.stop()
	_remove_dir(WS.SAVES_DIR.path_join(WORLD_VERSION))
	quit(0)


func _run_version_client() -> void:
	if not _is_version(_client_version):
		return
	var expected := VERSION_REFUSAL % [_host_version, _client_version]
	# 1. Comme un joueur : la scène de partie, puis le menu, qui dit pourquoi.
	if not await _connect():
		return _fail("pas connecté à l'hôte")
	_game = load("res://scenes/game.tscn").instantiate()
	root.add_child(_game)
	current_scene = _game # le menu la remplace, comme en jeu
	var t0 := Time.get_ticks_msec()
	while current_scene == null or current_scene == _game or not current_scene.is_node_ready():
		if Time.get_ticks_msec() - t0 > TIMEOUT_MS:
			return _fail("toujours pas de retour au menu")
		await process_frame
	var said: String = (current_scene.get_node("%Status") as Label).text
	if said != expected:
		return _fail("le menu dit « %s » au lieu de « %s »" % [said, expected])
	_log("au menu : « %s »" % said)
	# 2. Sans la scène de partie : il demande à entrer malgré tout.
	if not await _connect():
		return _fail("pas reconnecté à l'hôte")
	var bare := Node.new()
	bare.name = "Game"
	var link := WelcomeLink.new()
	link.name = "Welcome"
	bare.add_child(link)
	root.add_child(bare)
	var hello := {}
	var refusals: Array[String] = []
	link.hello_received.connect(func(info: Dictionary) -> void: hello.merge(info))
	link.join_refused.connect(func(reason: String) -> void: refusals.append(reason))
	link.request_hello.rpc_id(WS.SERVER_PEER_ID)
	t0 = Time.get_ticks_msec()
	while hello.is_empty() and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if hello.get("protocol") != _host_version or str(hello.get("world_uid", "")).is_empty():
		return _fail("réponse de l'hôte : %s" % hello)
	link.request_join.rpc_id(WS.SERVER_PEER_ID, {"protocol": WS.PROTOCOL_VERSION, "nickname": CLIENT_NICK})
	t0 = Time.get_ticks_msec()
	while _is_connected() and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	if refusals != [expected] or _is_connected():
		return _fail("refus de l'hôte : %s, encore connecté : %s" % [refusals, _is_connected()])
	_log("l'hôte refuse l'entrée avec la même phrase, puis coupe : RÉUSSI")
	bare.free()
	_session.stop()
	quit(0)


func _is_connected() -> bool:
	return root.multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func _connect() -> bool:
	if _session.join(WS.DEFAULT_ADDRESS, PORT) != OK:
		return false
	var t0 := Time.get_ticks_msec()
	while not _is_connected() and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	return _is_connected()


## Attend de voir `entry` dans la main de l'autre joueur.
func _sees_held(who: RemotePlayer, entry: Variant) -> bool:
	var t0 := Time.get_ticks_msec()
	while not Items.same_entry(who.held, entry) and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await process_frame
	return Items.same_entry(who.held, entry)


func _remove_world() -> void:
	_remove_dir(WS.SAVES_DIR.path_join(WORLD))


func _remove_dir(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		_remove_dir(dir.path_join(sub))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
