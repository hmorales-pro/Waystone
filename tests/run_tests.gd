extends SceneTree
## Tests automatiques, sans affichage :
##   godot --headless --path . -s tests/run_tests.gd
## (ou tools/run_tests.sh, qui échoue aussi si Godot affiche une erreur).
## Code de sortie 0 = tout passe.

const TEST_WORLD := "__test_monde"
## Profil local des tests (Session.profile) : les souvenirs gagnés en partie,
## les options et l'apparence n'y touchent jamais le vrai profil du joueur.
const TEST_PROFILE := "__test_jeu"
const TEST_SEED := 123456789
## Banc d'essai du générateur : plafond volontairement large (CI, rendu logiciel).
const GEN_BENCH_MAX_MS := 5.0
const GEN_BENCH_CHUNKS := 64
## Pierres de chemin : graines contrôlées (en parallèle ; 50 et plus avec
## tools/waystone_sites_check.gd, trop long ici), plafond du calcul
## des emplacements d'un monde (visé : 1 s ; large pour la CI), valeurs
## figées de TEST_SEED.
const WAYSTONE_SITES_SEEDS := 12
const WAYSTONE_SITES_BENCH_MAX_MS := 3000.0
const WAYSTONE_FROZEN_COUNT := 30
const WAYSTONE_FROZEN_FIRSTS := '[["waystone:stone.4_4", (1184, 67, 1120), 1, "waystone:log"], ["waystone:stone.3_3", (808, 67, 920), 1, "waystone:clay"], ["waystone:stone.5_3", (1320, 83, 912), 5, "waystone:sand"]]'
const WAYSTONE_FROZEN_MOTHER := Vector3i(1018, 68, 1041)
## Bêtes (jalon 10) : graines contrôlées (50 avec tools/herd_sites_check.gd),
## plafond du calcul de tous les troupeaux d'un monde (visé : 0,1 s ; large
## pour la CI), cellules et valeurs figées de la seed 123 (daguets, rainettes,
## crabes, marsouins, puis le troupeau d'accueil), empreinte du relief de
## TEST_SEED au jalon 9 (les bêtes ne touchent pas au relief).
const HERD_SITES_SEEDS := 12
const HERD_SITES_BENCH_MAX_MS := 2000.0
const HERD_FROZEN_CELLS: Array[Vector2i] = [Vector2i(17, 10), Vector2i(14, 10), Vector2i(20, 10), Vector2i(7, 0)]
const HERD_FROZEN_123 := '[["waystone:herd.17_10", "waystone:moss_deer", (1137, 71, 683), 2], ["waystone:herd.14_10", "waystone:glow_frog", (931, 65, 663), 6], ["waystone:herd.20_10", "waystone:sand_crab", (1294, 66, 658), 2], ["waystone:herd.7_0", "waystone:porpoise", (466, 63, 48), 4], ["waystone:herd.15_16", "waystone:bustard", (1017, 70, 1051), 4]]'
const RELIEF_FINGERPRINT_J9 := "d55e9f70e7fcff92add9bb896e395528d1c096584aebf3ad38f5859fb1211001"
## Artisanat : plafond (ms) de la recherche d'un établi autour du joueur dans
## des chunks remplis de blocs posés (budget visé : 1 ms ; large pour la CI).
const CRAFT_BENCH_MAX_MS := 5.0
## Écart (_color_gap, de 0 à 1) sous lequel deux couleurs de l'interface se
## confondent à l'œil (le sable et la lanterne : 0,08 ; les planches et les
## briques, que l'on distingue : 0,10).
const SWATCH_CLOSE_GAP := 0.09
## Priorité de traitement du nœud qui suit les _process de l'image (_after_process_probe).
const AFTER_PROCESS_PRIORITY := 1000000
## Corps du Passeur (jalon 10) : monde Voyage des tests en partie ; traces de
## chute à 10 Hz (décalages de l'échantillonnage, pas de la physique, dalle
## dans le ciel, demi-largeur des pieds de la physique, hauteur des pentes) ;
## distance minimale de la colonne de chute à l'arrivée (repère de la carte
## gardé).
const TEST_WORLD_BEASTS := "__test_monde_betes"
const TEST_WORLD_VOYAGE := "__test_monde_voyage"
const BODY_TRACE_PHASES: Array[float] = [0.0, 0.013, 0.025, 0.04, 0.05, 0.066, 0.075, 0.09]
const BODY_TRACE_DT := 1.0 / 60.0
const BODY_TRACE_BASE_Y := 196
const BODY_TRACE_FOOT := 0.25
const BODY_TRACE_SLOPE := 30
const BODY_DROP_MIN_DISTANCE := 12
## Totem de la base des tests du corps : à l'est de l'arrivée (hors de la
## zone de la Pierre-Mère).
const BODY_BASE_OFFSET := 33

var _failures := 0
var _checks := 0
var _current := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	_use_test_profile()
	_test("seed : parse et hash stables", _test_seed_util)
	_test("forme du monde : déterminisme", _test_shape_determinism)
	_test("forme du monde : bords = océan profond", _test_shape_edges)
	_test("forme du monde : terre et mer équilibrées", _test_shape_land_ratio)
	_test("forme du monde : point d'apparition", _test_spawn)
	_test("biomes : répartition, îlots, déterminisme", _test_biomes_distribution)
	_test("biomes : tous à portée du point d'apparition", _test_biome_travel)
	_test("biomes : transitions sans falaise, mares", _test_biome_continuity)
	_test("biomes : colonnes (dessus, sous-sol, pierre)", _test_column_layers)
	_test("générateur : chunk = WorldShape", _test_generator_matches_shape)
	_test("éléments générés : hachage figé", _test_hash_stable)
	_test("éléments générés : chunks = block_at (arbres, charbon)", _test_features_match_shape)
	_test("arbres : dans leur cellule, sur l'herbe, dans l'air", _test_trees)
	_test("charbon : en montagne, dans la pierre, près de la surface", _test_ores)
	_test("générateur : hors du monde = vide", _test_generator_outside)
	_test("générateur : banc d'essai (ms par chunk)", _test_generation_benchmark)
	_test("bibliothèque de blocs", _test_block_library)
	_test("blocs : ids figés, atlas, lumières", _test_block_ids)
	_test("pierres de chemin : blocs incassables, signes dans les deux atlas, habillage, rayon", _test_waystone_blocks)
	_test("pierres de chemin : emplacements purs (fils, valeurs figées, banc)", _test_waystone_sites_pure)
	_test("pierres de chemin : emplacements sur %d graines (équilibre, proximité, sites, offrandes, Mère)" % WAYSTONE_SITES_SEEDS,
		_test_waystone_sites_seeds)
	_test("pierres de chemin : secours d'un biome sans site (pente relâchée, spirale)", _test_waystone_sites_rescue)
	_test("pierres de chemin : bornes de la Pierre-Mère, zone floue", _test_waystone_mother_and_hint)
	_test("bêtes : données (animals.json, défauts et avertissements, illisible, registre figé, espèce inconnue)",
		_test_animals_data)
	_test("bêtes : troupeaux purs (FNV-1a, fils, valeurs figées, rendez-vous, places de réveil)", _test_herd_sites_pure)
	_test("bêtes : troupeaux sur %d graines (sol, eau, pente, contrées, départ, troupeau d'accueil)" % HERD_SITES_SEEDS,
		_test_herd_sites_seeds)
	_test("bêtes : monde existant (accept), repli du troupeau d'accueil, accueil sans espèce douce",
		_test_herd_accept_and_fallback)
	_test("bêtes : sels libres, relief et empreinte inchangés, bornes", _test_herd_salts_and_relief)
	_test("bêtes : décisions pures (craintive, curieuse, placide, laisse, heures, méfiance)", _test_animal_brain)
	_test("bêtes : vitesse d'un joueur mesurée par le serveur (calme, course, rapports en retard)", _test_ground_speed)
	_test("bêtes : sol des colonnes (relief, constructions, arbres, eau, budget, cache)", _test_animal_ground)
	_test("bêtes : pas permis (marches, falaises, eau, murs, bloc inconnu, troncs, coins, radeau échoué)",
		_test_animal_steps)
	_test("bêtes : méfiance et chasse par joueur (coup, lendemain, déconnexion, émote)", _test_animal_moods)
	_test("bêtes : viser (boîte orientée, la plus proche, bouffée de poils)", _test_animal_aim)
	_test("bêtes : présents d'un joueur (jours, espèce, heure qui recule, illisibles gardés)", _test_animal_gifts)
	_test("bêtes : textes dits au joueur (présent, rien aujourd'hui, chassée)", _test_animal_texts)
	_test("bêtes : frapper (portée, cadence, chasse, chacun sa méfiance, rien gagné)", _test_animal_hit)
	_test("bêtes : approcher la main (présent de chacun, caresse, sac plein, farouche)", _test_animal_tend)
	_test("bêtes : approche au pas de chaque espèce, bêtes vivantes : elle reste, E est accepté", _test_animal_approach)
	_test("blocs des présents : coussin, feutre, mosaïque (motifs, amorti, recettes)", _test_gift_blocks)
	_test("bêtes : bases, zones, blocs posés sur elles, constructions, candidate suivante", _test_animal_zones)
	_test("bêtes : base neuve près du départ, sortie d'un seul côté permis", _test_animal_zone_exit)
	_test("bêtes : réveil loin d'une maison sans totem", _test_animal_wake_clear)
	_test("bêtes : obstacle plus large qu'un tronc, couchage hors d'atteinte (elles renoncent et se couchent)",
		_test_animal_detours)
	_test("bêtes : le monde change au milieu d'un pas (bloc, demi-tour, trou)", _test_animal_mid_step)
	_test("bêtes : réveil, sommeil, plafond, places du jour, grille, numéros", _test_animal_waking)
	_test("bêtes : six minutes de vie sans une place interdite, sans rien écrire", _test_animal_life)
	_test("bêtes : fichiers illisibles, règle fausse, réglage de session jamais écrit", _test_animal_degraded)
	_test("bêtes : instantané (12 octets par bête, bords du monde, bornes, octets mal formés)", _test_animal_snapshot)
	_test("bêtes : instantané de chaque joueur (rayon, méfiance de lui seul, sursaut gardé, tour de rôle)", _test_animal_feed)
	_test("bêtes : affichage (création, effacement, générations, espèce inconnue, sol, distance)", _test_animal_field)
	_test("pierres de chemin : état, zones protégées, réseau, progression", _test_waystones_state)
	_test("pierres de chemin : rallumer (familles du carnet, fragments, textes, distances, copie du client)",
		_test_waystone_relight_pure)
	_test("pierres de chemin : la Pierre-Mère s'embrase (biomes, compagnons, épilogue, aurore, copie du client)",
		_test_mother_pure)
	_test("pierres de chemin : modifications près d'un point, blocs d'un id", _test_edits_queries_for_waystones)
	_test("pierres de chemin : aucune base ne touche une zone protégée", _test_base_waystone_guards)
	_test("pierres de chemin : pose dans un nouveau monde, réouverture", _test_waystones_new_world)
	_test("pierres de chemin : pose dans un monde existant", _test_waystones_existing_world)
	_test("pierres de chemin : fichiers illisibles, rien de posé ni réécrit", _test_waystones_unreadable)
	_test("pierres de chemin : fichier perdu, pierres reconstruites depuis les blocs", _test_waystones_adoption)
	_test("pierres de chemin : blocs manquants reposés, découvertes, champs inconnus", _test_waystones_reconcile)
	_test("pierres de chemin : règle fausse puis retirée", _test_waystones_rule_off)
	_test("pierres de chemin : sans place, un autre biome du même carré s'il reste équilibré", _test_waystones_other_biome)
	_test("pierres de chemin : Pierre-Mère dans le feuillage (pose, réconciliation)", _test_waystones_mother_leaves)
	_test("pierres de chemin : refus du serveur, totem, joueur coincé", _test_waystones_server_rules)
	_test("pierres de chemin : la Pierre-Mère s'embrase (cinq biomes, une fois, absents, réouverture)",
		_test_waystones_mother_server)
	_test("sauvegarde world.json", _test_world_save)
	_test("seed : grands nombres", _test_seed_overflow)
	_test("inventaire", _test_inventory)
	_test("recettes : données, refus, tout ou rien", _test_recipes)
	_test("objets : items.json, fichier abîmé, entrées, quoi manger", _test_items_content)
	_test("objets : inventaire mêlé, plafonds, inconnus gardés, version sans objets", _test_item_inventory)
	_test("objets : recettes à ingrédients mêlés, postes, exemplaire unique, carnet", _test_item_recipes)
	_test("objets : valeur illisible d'une version plus récente, jamais perdue ni écrasée", _test_item_unreadable_value)
	_test("glanage : tirage, une fois par position et par jour, plafond, redémarrage", _test_glean)
	_test("objets : icônes dessinées par le jeu, bourse par défaut", _test_item_icons)
	_test("modifications : blocs posés autour d'un point (établi)", _test_find_blocks_near)
	_test("modifications : index des sources de lumière", _test_light_index)
	_test("barre et sac : tout bloc du relief se ramasse", _test_hotbar_terrain_blocks)
	_test("barre : remplissage, échange, validation, sauvegarde", _test_hotbar)
	_test("vocabulaire : aucun mot interdit dans les textes du jeu", _test_vocabulary)
	_test("menu : avertissement de version du monde", _test_world_version_notice)
	_test("cycle jour/nuit : jour, nuit, crépuscule, horloge", _test_day_cycle)
	_test("compteur de jours : moments, aube franchie une seule fois", _test_day_counter)
	_test("règles du monde : préréglages, inconnus gardés, réseau", _test_world_rules)
	_test("règles du monde : world.json (absentes = Balade, Voyage relu, fixes)", _test_world_rules_save)
	_test("règles du monde : vitesse horizontale bridée sans vol libre (serveur)", _test_voyage_speed_guard)
	_test("règles du monde : F refusé sans vol libre (joueur)", _test_flight_refused)
	_test("corps du Passeur : chutes, amortis, remontée, attente, régénération, sauvegarde", _test_body_pure)
	_test("corps du Passeur : Voyage seulement, jamais avec le vol libre", _test_body_rules)
	_test("corps du Passeur : serveur (Balade sans rien, joueurs d'avant, appui, choix unique de l'hôte)", _test_body_server)
	_test("corps du Passeur : traces à 10 Hz (falaises, amortis, pentes de 30 blocs)", _test_body_traces)
	_test("lumières : seuls des blocs posés éclairent", _test_light_sources)
	_test("position reçue par le serveur", _test_reported_position)
	_test("pseudos", _test_nicknames)
	_test("empreinte du relief (déterminisme entre machines)", _test_fingerprint)
	_test("modifications : coordonnées et registre", _test_chunk_edits)
	_test("modifications : encodage binaire et réseau", _test_chunk_edits_encoding)
	_test("générateur : réapplique les modifications", _test_generator_applies_edits)
	_test("sauvegarde des chunks modifiés", _test_chunk_save)
	_test("ids de blocs : 0 à 1023 réservés au jeu de base, voxels en 16 bits", _test_block_id_ranges)
	_test("blocs inconnus : gardés dans les modifications, montrés en caisse fantôme", _test_unknown_blocks)
	_test("blocs inconnus : monde rechargé puis réécrit à l'identique", _test_unknown_blocks_save)
	_test("inventaire et barre : entrées inconnues gardées", _test_unknown_player_entries)
	_test("sauvegardes : champs inconnus de world.json et des joueurs gardés", _test_unknown_save_fields)
	_test("sauvegardes : fichiers coupés repris ou gardés (joueurs, chunks, world.json)", _test_interrupted_saves)
	_test("sauvegardes : chunk d'un format plus récent verrouillé, jamais réécrit", _test_newer_chunk_locked)
	_test("inventaire et barre : clés texte « waystone:… » reconnues, barre plus longue gardée", _test_saved_block_keys)
	_test("blocs : clés texte (text_key, id_of, table)", _test_block_text_keys)
	_test("table des blocs : identité, conflit, blocs inconnus gardés", _test_block_table)
	_test("world.json format 2 : table des blocs écrite, conflit refusé, format jamais rabaissé", _test_world_save_format2)
	_test("joueurs format 2 : inventaire et barre par clé texte", _test_player_save_text_keys)
	_test("bases : zones, droits, invités, sauvegarde", _test_base_rules)
	_test("carte : image du relief", _test_map_image)
	_test("style mid-poly : matériaux et paramètres des tuiles", _test_midpoly_materials)
	_test("style mid-poly : apparences des blocs, atlas du style sans grain", _test_block_looks)
	_test("style mid-poly : pierres de minerai lisibles, icônes des blocs", _test_ore_stones_and_icons)
	_test("style mid-poly : éléments décoratifs sur sol intact, déterministes", _test_surface_props)
	_test("style mid-poly : eau à facettes, ambiance chaude, lueurs, troncs", _test_midpoly_ambience)
	_test("réglages de qualité et bascule de style : complets, ordonnés, arguments", _test_quality_presets)
	_test("le Passeur : triangles par version (proche, loin), bloc tenu", _test_avatar_mesh)
	_test("le Passeur : apparence tirée du pseudo, nettoyage", _test_appearance)
	_test("le Passeur : allure et pose déduites du mouvement", _test_avatar_motion)
	_test("le Passeur : bloc tenu et gestes (serveur, réseau, protocole)", _test_avatar_network_rules)
	_test("le Passeur : rame de gouverne en main, sur le côté, pale dans l'eau", _test_avatar_oar)
	_test("caméras : troisième personne (mur, eau, lissage), visée depuis l'œil, photo bornée", _test_camera_math)
	_test("caméras : transitions (V, barre, retour au mode d'avant)", _test_camera_transitions)
	_test("troisième personne : cadrage (au milieu, au-dessus de la barre), effacé contre un mur", _test_third_person_framing)
	_test("bras en vue subjective : poses, place à l'écran (formes, focales, barre), lumière, bloc tenu", _test_fp_arms_pose)
	_test("Mon Passeur : noms des choix, nettoyage, tirage contrasté", _test_appearance_choices)
	_test("souvenirs : un par contrée terrestre, choix jamais tiré, gagnés d'après le carnet", _test_souvenirs)
	_test("souvenirs : profil local (ajout, premier jour, clés inconnues, profil illisible)", _test_souvenir_profile)
	_test("souvenirs sur le Passeur : budget, rien au loin, chapeau, mousse qui luit", _test_souvenir_mesh)
	_test("visage lisible sur toutes les peaux (yeux, pupilles, sourcils)", _test_face_contrast)
	_test("émotes : clés, refus, poses finies, arrêt, roue, état du serveur", _test_emotes)
	_test("carnet : noté une fois, inconnues gardées, plafond, réseau", _test_journal)
	_test("carnet : contrée d'une position (îlots, large, cimes, côte)", _test_region_of)
	_test("carnet : découvert d'abord par… (le premier seulement)", _test_discoveries)
	_test("carnet : pistes (ordre, sauts, soir, fin)", _test_next_piste)
	_test("carnet : content/waystone/carnet.json complet et en clés texte", _test_carnet_content)
	_test("touches selon le clavier (KeyLabels) ; tombée de la nuit", _test_key_labels)
	_test("carnet à l'écran : indices des recettes, « sert à », chiffres, journal daté", _test_journal_texts)
	_test("carnet à l'écran : construit et rempli sans affichage (vide, complet, inconnues)", _test_journal_panel_build)
	_test("pierres de chemin : onglet Pierres (Mère en mots, pages au crayon, fragments, rallumage daté)",
		_test_journal_stones_tab)
	_test("pierres de chemin : piste sans pierres sautée, annonce aux anciens", _test_waystone_pistes)
	_test("pierres de chemin : carte (zones des pierres révélées, losanges, étoile, survol, légende)", _test_map_waystones)
	_test("pierres de chemin : rayons (jour, distance, rapprochés), allumage, habillage (menhir, retiré)",
		_test_waystone_display)
	await _test_async("pierres de chemin : rayons et allumage hors partie (mid-poly, style blocs, fin de partie)",
		_test_waystone_beams_styles)
	await _test_async("carnet à l'écran : défilement (onglet, entrée, Page↑ ↓), tampons sur une colonne", _test_journal_panel_scroll)
	await _test_async("menu : choix des règles d'un nouveau monde, règles d'un monde existant", _test_menu_rules)
	await _test_async("partie solo : le joueur atterrit sur le terrain", _test_solo_spawn)
	await _test_async("bêtes en partie solo : réveil autour du joueur, sommeil au loin, dossier du monde inchangé",
		_test_solo_animals)
	await _test_async("corps du Passeur : rien en Balade (chute de 20 blocs)", _test_solo_balade_no_body)
	await _test_async("partie solo : on nage dans l'eau (pas de marche sur l'eau)", _test_solo_water)
	await _test_async("partie solo : sauvé d'une chute sous le monde, hors des arbres", _test_solo_fall_rescue)
	await _test_async("partie solo : casser et poser via le serveur", _test_solo_break_place)
	await _test_async("partie solo : le serveur refuse les actions invalides", _test_solo_refusals)
	await _test_async("partie solo : inventaire plein, position à jour, chunk en génération", _test_solo_edge_cases)
	await _test_async("partie solo : accueil des joueurs (pseudo, jeton, version)", _test_solo_join_rules)
	await _test_async("partie solo : affichage des autres joueurs", _test_solo_remote_players)
	await _test_async("le Passeur : autres joueurs animés, détail, ombre du joueur local", _test_solo_avatars)
	await _test_async("Mon Passeur et émotes en partie : profil, serveur, arrivants, relais, vue", _test_solo_passeur_emotes)
	await _test_async("le Passeur : tenu au radeau qui avance, vitesse à 10 Hz, corps qui traîne", _test_solo_avatar_motion)
	await _test_async("roue des émotes : un clic dessus ne casse ni ne pose rien", _test_solo_emote_wheel_clicks)
	await _test_async("partie solo : casser en visant (raycast)", _test_solo_aim_and_break)
	await _test_async("caméras en partie : V, mur, visée en troisième personne, bras, mode photo", _test_solo_cameras)
	await _test_async("blocs inconnus : montrés, incassables, irremplaçables (serveur)", _test_solo_unknown_block)
	await _test_async("blocs incassables : refus expliqué, rien de prédit (pierre de chemin)", _test_solo_unbreakable_block)
	await _test_async("pierres de chemin en partie : Mère, zone protégée, refus expliqués", _test_solo_waystones)
	await _test_async("pierres de chemin en partie : trouvée, offrande, fragment, témoins, aide", _test_solo_waystone_offer)
	await _test_async("pierres de chemin en partie : rayon de nuit, allumage, menhir allumé", _test_solo_waystone_display)
	await _test_async("carte de texte : lisible en marchant, effacée au premier pas après l'arrêt", _test_solo_text_card_steps)
	await _test_async("partie solo : les modifications survivent au rechargement", _test_solo_reload)
	await _test_async("radeau : appeler, prendre la barre, naviguer, échouer, passager", _test_solo_raft)
	await _test_async("radeau : sauvegardé avec le monde", _test_solo_raft_reload)
	await _test_async("bases : totem, zone protégée, panneau, retour à la base, carte", _test_solo_bases)
	await _test_async("bases : sauvegardées avec le monde", _test_solo_bases_reload)
	await _test_async("barre de 9 cases et sac (Tab)", _test_solo_hotbar_bag)
	await _test_async("barre : envoyée au serveur et sauvegardée avec le joueur", _test_hotbar_saved)
	await _test_async("artisanat : serveur, établi ou totem, refus, sac", _test_solo_craft)
	await _test_async("objets en partie : glaner, annonce, carnet, sac, cuisine au feu", _test_solo_items)
	await _test_async("cycle jour/nuit : heure du serveur, ciel, annonces, sauvegarde", _test_solo_time)
	await _test_async("règles du monde et compteur de jours en partie (Balade)", _test_solo_rules_and_days)
	await _test_async("lumières des blocs : lanternes posées, cassées, plus proches, jour", _test_block_lights)
	await _test_async("style mid-poly : l'élément disparaît quand on casse le bloc dessous", _test_solo_surface_props)
	await _test_async("carnet de route : tenu par le serveur, copie du client, pistes", _test_solo_journal)
	await _test_async("souvenirs en partie : gagnés à la contrée, vétéran, profil, Mon Passeur, serveur", _test_solo_souvenirs)
	await _test_async("carnet de route à l'écran (J) : touches, panneaux, request_journal, dernière piste", _test_solo_journal_panel)
	await _test_async("la Pierre-Mère s'embrase : carte, cœur, aurore, aube, épilogue, revoir, absent, venu après", _test_solo_mother)
	await _test_async("corps du Passeur en Voyage : jauges, chute, évanouissement, réveil, carte, reprise", _test_solo_body)
	_stop_game()

	print("")
	print("%d vérifications, %d échec(s), %d ms" % [_checks, _failures, Time.get_ticks_msec() - t0])
	_cleanup_test_world()
	_remove_profile(TEST_PROFILE)
	quit(1 if _failures > 0 else 0)


# --- Mini framework ----------------------------------------------------------

func _test(title: String, fn: Callable) -> void:
	_current = title
	var before := _failures
	fn.call()
	print(("  OK   " if _failures == before else "  ÉCHEC ") + title)


func _test_async(title: String, fn: Callable) -> void:
	_current = title
	var before := _failures
	await fn.call()
	print(("  OK   " if _failures == before else "  ÉCHEC ") + title)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("    [%s] %s" % [_current, msg])


# --- Tests unitaires ---------------------------------------------------------

func _test_seed_util() -> void:
	check(SeedUtil.parse("") == null, "vide -> null")
	check(SeedUtil.parse(" 42 ") == 42, "nombre -> entier")
	check(SeedUtil.parse("-7") == -7, "nombre négatif")
	var a: int = SeedUtil.parse("Waystone")
	check(a == SeedUtil.parse("Waystone"), "texte -> hash stable")
	check(a != SeedUtil.parse("waystone"), "hash sensible à la casse")
	# Valeur de référence FNV-1a 64 bits de « a » : 0xaf63dc4c8601ec8c.
	check(SeedUtil.hash_text("a") == -5808556873153909620, "FNV-1a conforme")
	check(SeedUtil.random_seed() >= 0, "seed aléatoire positive")


func _test_shape_determinism() -> void:
	var a := WorldShape.new(TEST_SEED)
	var b := WorldShape.new(TEST_SEED)
	var c := WorldShape.new(TEST_SEED + 1)
	var differs := 0
	for i in 200:
		var x := (i * 7919) % WS.WORLD_SIZE
		var z := (i * 104729) % WS.WORLD_SIZE
		check(a.surface_height(x, z) == b.surface_height(x, z), "même seed, même hauteur en %d,%d" % [x, z])
		if a.surface_height(x, z) != c.surface_height(x, z):
			differs += 1
	check(differs > 100, "une autre seed donne un autre monde (%d/200 différences)" % differs)
	check(WorldShape.derive_seed(1, 1) != WorldShape.derive_seed(1, 2), "sous-seeds distinctes")
	check(WorldShape.derive_seed(-5, 3) >= 0, "sous-seed positive")


func _test_shape_edges() -> void:
	for s in [TEST_SEED, 1, 42, -999]:
		var shape := WorldShape.new(s)
		for i in range(0, WS.WORLD_SIZE, 64):
			for p: Vector2i in [Vector2i(i, 0), Vector2i(0, i), Vector2i(i, WS.WORLD_SIZE - 1), Vector2i(WS.WORLD_SIZE - 1, i)]:
				var h := shape.surface_height(p.x, p.y)
				check(h <= WS.OCEAN_FLOOR + 2, "seed %d : bord %s trop haut (%d)" % [s, p, h])
		check(shape.surface_height(-1, 10) == 0, "hors du monde = 0")
		check(shape.surface_height(WS.WORLD_SIZE, 10) == 0, "hors du monde = 0")


func _test_shape_land_ratio() -> void:
	for s in [TEST_SEED, 1, 42, -999, 2026]:
		var shape := WorldShape.new(s)
		var land := 0
		var total := 0
		var max_h := 0
		for x in range(0, WS.WORLD_SIZE, 32):
			for z in range(0, WS.WORLD_SIZE, 32):
				var h := shape.surface_height(x, z)
				max_h = maxi(max_h, h)
				total += 1
				if h > WS.SEA_LEVEL:
					land += 1
		var ratio := float(land) / total
		check(ratio > 0.15 and ratio < 0.8, "seed %d : part de terre %.2f hors de [0.15, 0.8]" % [s, ratio])
		check(max_h > WS.SEA_LEVEL + 10, "seed %d : pas de relief (max %d)" % [s, max_h])
		check(max_h <= WS.TERRAIN_MAX_Y, "seed %d : dépasse TERRAIN_MAX_Y" % s)


func _test_spawn() -> void:
	for s in [TEST_SEED, 1, 42, -999, 2026]:
		var shape := WorldShape.new(s)
		var p := shape.find_spawn_point()
		var h := shape.surface_height(floori(p.x), floori(p.z))
		check(WorldShape.is_inside(floori(p.x), floori(p.z)), "seed %d : apparition hors du monde" % s)
		check(h > WS.SEA_LEVEL, "seed %d : apparition dans l'eau (h=%d)" % [s, h])
		check(absf(p.y - h) < 1.0, "seed %d : apparition pas au niveau du sol" % s)
		check(shape.block_at(floori(p.x), h - 1, floori(p.z)) == Blocks.GRASS, "seed %d : apparition pas sur l'herbe" % s)
		var biome := shape.biome_at(floori(p.x), floori(p.z))
		check(biome == Biomes.PLAINS or biome == Biomes.FOREST,
			"seed %d : apparition en %s (plaine ou forêt attendue)" % [s, Biomes.get_display_name(biome)])
		check(shape.block_at(floori(p.x), h, floori(p.z)) == Blocks.AIR
			and shape.block_at(floori(p.x), h + 1, floori(p.z)) == Blocks.AIR, "seed %d : place pour se tenir" % s)
		var tree := WorldFeatures.tree_span(shape, floori(p.x), floori(p.z), h)
		check(tree.x == tree.y, "seed %d : apparition dans un tronc" % s)
	# Le point d'apparition évite les troncs : une colonne de tronc n'est
	# jamais un bon point d'apparition.
	var shape := WorldShape.new(TEST_SEED)
	var trunks := 0
	for cx in range(100, 140):
		for cz in range(100, 140):
			var cell := WorldFeatures.tree_cell(shape, cx, cz)
			if cell.w > 0:
				trunks += 1
				check(not shape._is_good_spawn(cell.x, cell.y), "apparition possible sur le tronc %s" % cell)
	check(trunks > 0, "des arbres pour tester le point d'apparition")


## Sur 3 seeds : chaque biome terrestre couvre entre 3 % et 60 % de la terre,
## il y a des îlots, et le calcul ne dépend que de la seed.
func _test_biomes_distribution() -> void:
	for s in [TEST_SEED, 42, 2026]:
		var shape := WorldShape.new(s)
		var twin := WorldShape.new(s)
		var counts := {}
		var land := 0
		var islands := 0
		var step := WS.WORLD_SIZE / 64
		for gx in 64:
			for gz in 64:
				var x := gx * step + step / 2
				var z := gz * step + step / 2
				var col := shape.column(x, z)
				if (gx * 64 + gz) % 37 == 0:
					check(twin.column(x, z) == col, "seed %d : même seed, même colonne en %d,%d" % [s, x, z])
				if col.y == Biomes.OCEAN:
					continue
				land += 1
				counts[col.y] = counts.get(col.y, 0) + 1
		# Îlots : terre au large (continentalité sous le début de la côte).
		for x in range(0, WS.WORLD_SIZE, 8):
			for z in range(0, WS.WORLD_SIZE, 8):
				if shape.continentalness(x, z) < WS.COAST_START and shape.surface_height(x, z) > WS.SEA_LEVEL:
					islands += 1
		for b in Biomes.LAND:
			var part := float(counts.get(b, 0)) / maxi(land, 1)
			check(part >= 0.03 and part <= 0.6, "seed %d : %s couvre %.1f %% de la terre (3 à 60 %% attendus)"
				% [s, Biomes.get_display_name(b), part * 100.0])
		check(islands > 0, "seed %d : aucun îlot" % s)
		check(not counts.has(Biomes.OCEAN), "seed %d : l'océan n'est pas de la terre" % s)
	check(Biomes.biome_of_resource(Blocks.GLOWMOSS) == Biomes.MARSH and Biomes.biome_of_resource(Blocks.DIRT) == -1,
		"ressource → biome")


## Chaque biome terrestre (donc sa ressource) est à moins de
## WS.BIOME_MAX_TRAVEL blocs du point d'apparition (recherche grossière).
func _test_biome_travel() -> void:
	for s in [TEST_SEED, 1, -999]:
		var shape := WorldShape.new(s)
		var sp := shape.find_spawn_point()
		var c := Vector2i(floori(sp.x), floori(sp.z))
		var r := WS.BIOME_MAX_TRAVEL
		var found := {}
		for x in range(c.x - r, c.x + r + 1, 16):
			for z in range(c.y - r, c.y + r + 1, 16):
				if Vector2(x - c.x, z - c.y).length() <= r and WorldShape.is_inside(x, z):
					found[shape.biome_at(x, z)] = true
		for b in Biomes.LAND:
			check(found.has(b), "seed %d : pas de %s à moins de %d blocs du départ" % [s, Biomes.get_display_name(b), r])


## Hors montagne, pas de marche de plus de WS.MAX_BIOME_STEP blocs entre deux
## colonnes voisines visibles (au moins l'une près de la surface de l'eau ou
## au-dessus) de biomes différents, ni dans la plaine et le marais : les
## transitions entre biomes sont continues. Les mares du
## marais ont un fond de boue et au moins deux blocs d'eau au cœur ; la mousse
## n'est jamais sous l'eau.
func _test_biome_continuity() -> void:
	var visible_y := WS.SEA_LEVEL - 2
	for s in [TEST_SEED, 42]:
		var shape := WorldShape.new(s)
		var worst := 0
		var worst_at := Vector2i.ZERO
		var pools := 0
		var deep_pools := 0
		var bad_pool := 0
		var wet_moss := 0
		for x in range(1, WS.WORLD_SIZE - 1, 3):
			for z in range(1, WS.WORLD_SIZE - 1, 7):
				var col := shape.column(x, z)
				if col.y == Biomes.MARSH and col.x < WS.SEA_LEVEL:
					pools += 1
					if col.x <= WS.SEA_LEVEL - 2:
						deep_pools += 1
					if col.z != Blocks.MUD:
						bad_pool += 1
				if col.z == Blocks.GLOWMOSS and col.x < WS.SEA_LEVEL:
					wet_moss += 1
				if col.y == Biomes.MOUNTAINS:
					continue
				for n: Vector2i in [Vector2i(x + 1, z), Vector2i(x, z + 1)]:
					var other := shape.column(n.x, n.y)
					if other.y == Biomes.MOUNTAINS or maxi(other.x, col.x) < visible_y:
						continue
					# Frontières entre biomes, et biomes plats (plaine, marais).
					# Dans la forêt, les pentes des collines restent celles du
					# relief d'origine.
					if other.y == col.y and col.y != Biomes.PLAINS and col.y != Biomes.MARSH:
						continue
					var step := absi(other.x - col.x)
					if step > worst:
						worst = step
						worst_at = Vector2i(x, z)
		check(worst <= WS.MAX_BIOME_STEP, "seed %d : marche de %d blocs en %s" % [s, worst, worst_at])
		check(pools > 0 and deep_pools > 0, "seed %d : des mares dans les marais (%d, %d profondes)" % [s, pools, deep_pools])
		check(bad_pool == 0, "seed %d : %d fonds de mare sans boue" % [s, bad_pool])
		check(wet_moss == 0, "seed %d : %d mousses sous l'eau" % [s, wet_moss])


## Dessus, sous-sol et pierre de chaque sorte de colonne.
func _test_column_layers() -> void:
	var h := 90
	check(WorldShape.column_block(h, Blocks.GRASS, h - 1) == Blocks.GRASS, "dessus d'herbe")
	check(WorldShape.column_block(h, Blocks.GRASS, h - 2) == Blocks.DIRT, "terre sous l'herbe")
	check(WorldShape.column_block(h, Blocks.GRASS, h - 1 - WS.DIRT_DEPTH) == Blocks.DIRT, "terre sur DIRT_DEPTH blocs")
	check(WorldShape.column_block(h, Blocks.GRASS, h - 2 - WS.DIRT_DEPTH) == Blocks.STONE, "puis pierre")
	check(WorldShape.column_block(h, Blocks.CLAY, h - 1 - WS.CLAY_DEPTH) == Blocks.CLAY
		and WorldShape.column_block(h, Blocks.CLAY, h - 2 - WS.CLAY_DEPTH) == Blocks.DIRT, "argile puis terre")
	check(WorldShape.column_block(h, Blocks.GLOWMOSS, h - 1 - WS.MUD_DEPTH) == Blocks.MUD
		and WorldShape.column_block(h, Blocks.GLOWMOSS, h - 2 - WS.MUD_DEPTH) == Blocks.DIRT, "boue sous la mousse")
	check(WorldShape.column_block(h, Blocks.SNOW, h - 2) == Blocks.STONE
		and WorldShape.stone_top(h, Blocks.SNOW) == h - 1, "pierre sous la neige")
	check(WorldShape.column_block(h, Blocks.SAND, h - 1 - WS.DIRT_DEPTH) == Blocks.SAND, "sable sous le sable")
	check(WorldShape.column_block(WS.SEA_LEVEL - 3, Blocks.SAND, WS.SEA_LEVEL - 1) == Blocks.WATER
		and WorldShape.column_block(WS.SEA_LEVEL - 3, Blocks.SAND, WS.SEA_LEVEL) == Blocks.AIR, "eau jusqu'au niveau de la mer")
	check(WorldShape.stone_top(2, Blocks.GRASS) == 0, "pierre bornée à 0")
	var shape := WorldShape.new(TEST_SEED)
	check(shape.column(-1, 5) == Vector3i(0, Biomes.OCEAN, Blocks.AIR), "hors du monde")
	for i in 50:
		var x := (i * 7919) % WS.WORLD_SIZE
		var z := (i * 104729) % WS.WORLD_SIZE
		var col := shape.column(x, z)
		check(col.x == shape.surface_height(x, z) and col.y == shape.biome_at(x, z)
			and shape.block_at(x, col.x - 1, z) == col.z, "column, surface_height, biome_at et block_at d'accord")
		check(col.y != Biomes.MOUNTAINS or col.x > WS.SEA_LEVEL, "pas de montagne sous l'eau")


func _test_generator_matches_shape() -> void:
	var shape := WorldShape.new(TEST_SEED)
	var gen := WorldGenerator.new(shape)
	var spawn := shape.find_spawn_point()
	# Chunks : autour du point d'apparition (terre), et en pleine mer.
	var origins: Array[Vector3i] = []
	var sy := floori(spawn.y) - 8
	for dy in [-16, 0, 16]:
		origins.append(Vector3i(floori(spawn.x) & ~15, (sy + dy) & ~15, floori(spawn.z) & ~15))
	origins.append(Vector3i(64, 48, 64)) # près du bord : océan
	origins.append(Vector3i(64, 16, 64))
	# Un chunk de surface par biome et par bloc de dessus particulier.
	var wanted := {}
	for b in Biomes.COUNT:
		wanted["biome %s" % Biomes.DEFS[b]["key"]] = func(col: Vector3i, _c: float) -> bool: return col.y == b
	for t in [Blocks.CLAY, Blocks.MUD, Blocks.GLOWMOSS, Blocks.SNOW, Blocks.STONE]:
		wanted["dessus %s" % Blocks.DEFS[t]["key"]] = func(col: Vector3i, _c: float) -> bool: return col.z == t
	wanted["îlot"] = func(col: Vector3i, c: float) -> bool: return col.x > WS.SEA_LEVEL and c < WS.COAST_START
	wanted["mare"] = func(col: Vector3i, _c: float) -> bool: return col.y == Biomes.MARSH and col.x < WS.SEA_LEVEL
	for what: String in wanted:
		var found := _find_column(shape, wanted[what])
		check(found != Vector2i(-1, -1), "trouvé : %s" % what)
		if found != Vector2i(-1, -1):
			var h := shape.surface_height(found.x, found.y)
			origins.append(Vector3i(found.x & ~15, (h - 1) & ~15, found.y & ~15))
	var seen := {}
	for origin in origins:
		var buf := VoxelBuffer.new()
		buf.create(WS.CHUNK_SIZE, WS.CHUNK_SIZE, WS.CHUNK_SIZE)
		gen.generate_block(buf, Vector3(origin), 0)
		var mismatches := 0
		for z in WS.CHUNK_SIZE:
			for x in WS.CHUNK_SIZE:
				for y in WS.CHUNK_SIZE:
					var expected := shape.block_at(origin.x + x, origin.y + y, origin.z + z)
					var got := buf.get_voxel(x, y, z, VoxelBuffer.CHANNEL_TYPE)
					if got != expected:
						mismatches += 1
					seen[got] = true
		check(mismatches == 0, "chunk %s : %d voxels différents de WorldShape" % [origin, mismatches])
	for b in [Blocks.STONE, Blocks.DIRT, Blocks.GRASS, Blocks.SAND, Blocks.WATER, Blocks.CLAY, Blocks.MUD,
			Blocks.GLOWMOSS, Blocks.SNOW]:
		check(seen.has(b), "le générateur produit : %s" % Blocks.get_display_name(b))


## Valeurs de référence : le hachage des éléments générés ne doit jamais changer
## (sinon les arbres et le charbon bougent dans les mondes existants).
func _test_hash_stable() -> void:
	check(WorldFeatures.hash2(0, 0, 0) == 0, "hash2(0, 0, 0)")
	check(WorldFeatures.hash2(1, 2, 3) == 1567065411, "hash2(1, 2, 3)")
	check(WorldFeatures.hash2(123456, -7, 42) == 44102720, "hash2(123456, -7, 42)")
	check(WorldFeatures.hash2(0x7FFFFFFF, 1000, -1000) == 926885914, "hash2(0x7FFFFFFF, 1000, -1000)")
	var shape := WorldShape.new(TEST_SEED)
	check(shape.tree_seed == WorldShape.derive_seed(TEST_SEED, 10) and shape.ore_seed == WorldShape.derive_seed(TEST_SEED, 11)
		and shape.tree_seed != shape.ore_seed, "sous-seeds des arbres et du charbon")
	check(WorldFeatures.cell_of(-1, WS.TREE_CELL) == -1 and WorldFeatures.cell_of(0, WS.TREE_CELL) == 0
		and WorldFeatures.cell_of(WS.TREE_CELL - 1, WS.TREE_CELL) == 0 and WorldFeatures.cell_of(WS.TREE_CELL, WS.TREE_CELL) == 1,
		"cellules (aussi en négatif)")


## Le générateur et WorldShape.block_at donnent exactement les mêmes blocs,
## arbres et charbon compris, sur des chunks de tous les biomes : un arbre à
## cheval sur deux chunks (en largeur et en hauteur), des gisements de charbon,
## et plusieurs chunks de surface par biome.
func _test_features_match_shape() -> void:
	var shape := WorldShape.new(TEST_SEED)
	var gen := WorldGenerator.new(shape)
	var origins: Array[Vector3i] = []
	# Arbres dont la couronne déborde sur le chunk voisin (en x) : les deux
	# chunks, et ceux du dessus (le sommet passe souvent dans le chunk suivant).
	var crossing := 0
	for cx in range(120, 220):
		for cz in range(120, 140):
			var cell := WorldFeatures.tree_cell(shape, cx, cz)
			if cell.w == 0 or crossing >= 3:
				continue
			var lx := posmod(cell.x, WS.CHUNK_SIZE)
			if lx >= WS.TREE_CROWN_RADIUS and lx < WS.CHUNK_SIZE - WS.TREE_CROWN_RADIUS:
				continue
			crossing += 1
			for dx in [-WS.TREE_CROWN_RADIUS, WS.TREE_CROWN_RADIUS]:
				for y in [cell.z, cell.w]:
					origins.append(Vector3i((cell.x + dx) & ~15, y & ~15, cell.y & ~15))
	check(crossing == 3, "arbres à cheval sur deux chunks trouvés (%d)" % crossing)
	# Gisements de charbon : le chunk de leur centre.
	var deposits := 0
	for cx in range(0, WS.WORLD_SIZE / WS.ORE_CELL, 3):
		for cz in range(0, WS.WORLD_SIZE / WS.ORE_CELL, 3):
			if deposits >= 4:
				break
			var ore := WorldFeatures.ore_cell(shape, cx, cz)
			if ore.z > 0:
				deposits += 1
				origins.append(Vector3i(ore.x & ~15, ore.w & ~15, ore.y & ~15))
				origins.append(Vector3i(ore.x & ~15, (ore.w + WS.CHUNK_SIZE / 2) & ~15, ore.y & ~15))
	check(deposits == 4, "gisements de charbon trouvés (%d)" % deposits)
	# Deux chunks de surface (et celui du dessus, pour les arbres) par biome.
	for b in Biomes.COUNT:
		var n := 0
		for i in 400:
			if n >= 2:
				break
			var x := (i * 7919 + 13) % WS.WORLD_SIZE
			var z := (i * 104729 + 7) % WS.WORLD_SIZE
			var col := shape.column(x, z)
			if col.y != b:
				continue
			n += 1
			origins.append(Vector3i(x & ~15, (col.x - 1) & ~15, z & ~15))
			origins.append(Vector3i(x & ~15, ((col.x - 1) & ~15) + WS.CHUNK_SIZE, z & ~15))
		check(n == 2, "chunks de surface du biome %s" % Biomes.get_display_name(b))
	var snow := _find_column(shape, func(col: Vector3i, _c: float) -> bool: return col.z == Blocks.SNOW)
	origins.append(Vector3i(snow.x & ~15, (shape.surface_height(snow.x, snow.y) - 1) & ~15, snow.y & ~15))
	var seen := {}
	for origin in origins:
		var buf := VoxelBuffer.new()
		buf.create(WS.CHUNK_SIZE, WS.CHUNK_SIZE, WS.CHUNK_SIZE)
		gen.generate_block(buf, Vector3(origin), 0)
		var mismatches := 0
		var first := ""
		for z in WS.CHUNK_SIZE:
			for x in WS.CHUNK_SIZE:
				for y in WS.CHUNK_SIZE:
					var expected := shape.block_at(origin.x + x, origin.y + y, origin.z + z)
					var got := buf.get_voxel(x, y, z, VoxelBuffer.CHANNEL_TYPE)
					if got != expected:
						if mismatches == 0:
							first = " (%s : %d au lieu de %d)" % [origin + Vector3i(x, y, z), got, expected]
						mismatches += 1
					seen[got] = true
		check(mismatches == 0, "chunk %s : %d voxels différents de block_at%s" % [origin, mismatches, first])
	for b in [Blocks.LOG, Blocks.LEAVES, Blocks.COAL_ORE, Blocks.GLOWMOSS, Blocks.CLAY, Blocks.MUD, Blocks.SNOW]:
		check(seen.has(b), "le générateur produit : %s" % Blocks.get_display_name(b))


## Arbres : la couronne reste dans la cellule du tronc, l'arbre pousse sur
## l'herbe ou la boue (jamais sur le sable, la pierre ou la neige), ne remplace
## que l'air (ni terrain ni eau), et reste sous FEATURE_MAX_Y, lui-même sous
## TERRAIN_MAX_Y (sortie anticipée du générateur). Beaucoup d'arbres en forêt,
## peu en plaine.
func _test_trees() -> void:
	check(WS.FEATURE_MAX_Y <= WS.TERRAIN_MAX_Y, "FEATURE_MAX_Y (%d) <= TERRAIN_MAX_Y (%d)" % [WS.FEATURE_MAX_Y, WS.TERRAIN_MAX_Y])
	check(WS.TREE_TRUNK_MARGIN >= WS.TREE_CROWN_RADIUS
		and WS.TREE_TRUNK_MARGIN + WS.TREE_TRUNK_SPREAD - 1 + WS.TREE_CROWN_RADIUS <= WS.TREE_CELL - 1,
		"la couronne tient dans la cellule (constantes)")
	check(WS.SEA_LEVEL + WS.BEACH_HEIGHT + 1 + WS.TREE_TRUNK_MIN - WS.TREE_CROWN_DROP > WS.SEA_LEVEL,
		"les feuilles ne descendent jamais sous la mer")
	for s in [TEST_SEED, 42]:
		var shape := WorldShape.new(s)
		var trees := {}
		var cells := {}
		var bad_ground := 0
		var bad_cell := 0
		var bad_span := 0
		var too_high := 0
		for cx in range(60, 300, 2):
			for cz in range(60, 300, 2):
				var b := shape.biome_at(cx * WS.TREE_CELL + WS.TREE_CELL / 2, cz * WS.TREE_CELL + WS.TREE_CELL / 2)
				cells[b] = cells.get(b, 0) + 1
				var cell := WorldFeatures.tree_cell(shape, cx, cz)
				if cell.w == 0:
					continue
				trees[b] = trees.get(b, 0) + 1
				var ground := shape.column(cell.x, cell.y)
				if (ground.z != Blocks.GRASS and ground.z != Blocks.MUD) or ground.x != cell.z \
						or cell.z <= WS.SEA_LEVEL + WS.BEACH_HEIGHT:
					bad_ground += 1
				if cell.w + 1 > WS.FEATURE_MAX_Y:
					too_high += 1
				var r := WS.TREE_CROWN_RADIUS + 1
				for dx in range(-r, r + 1):
					for dz in range(-r, r + 1):
						var x := cell.x + dx
						var z := cell.y + dz
						var h := shape.surface_height(x, z)
						var span := WorldFeatures.tree_span_in(cell, x, z, h)
						var has := span.x < span.y or span.z < span.w
						if not has:
							continue
						if WorldFeatures.cell_of(x, WS.TREE_CELL) != cx or WorldFeatures.cell_of(z, WS.TREE_CELL) != cz:
							bad_cell += 1
						# Seulement dans l'air : au-dessus du terrain et de la mer.
						if (span.x < span.y and span.x < maxi(h, WS.SEA_LEVEL)) \
								or (span.z < span.w and span.z < maxi(h, WS.SEA_LEVEL)):
							bad_span += 1
						if span.x < span.y and (dx != 0 or dz != 0):
							bad_span += 1 # du bois hors du tronc
		check(bad_ground == 0, "seed %d : %d arbres hors de l'herbe ou de la boue" % [s, bad_ground])
		check(bad_cell == 0, "seed %d : %d colonnes d'arbre hors de leur cellule" % [s, bad_cell])
		check(bad_span == 0, "seed %d : %d tranches d'arbre hors de l'air" % [s, bad_span])
		check(too_high == 0, "seed %d : %d arbres au-dessus de FEATURE_MAX_Y" % [s, too_high])
		var forest := float(trees.get(Biomes.FOREST, 0)) / maxi(cells.get(Biomes.FOREST, 0), 1)
		var plains := float(trees.get(Biomes.PLAINS, 0)) / maxi(cells.get(Biomes.PLAINS, 0), 1)
		check(forest > 0.5 and plains < 0.15 and plains > 0.0,
			"seed %d : forêt dense (%.2f arbre par cellule), plaine clairsemée (%.2f)" % [s, forest, plains])
		check(not trees.has(Biomes.OCEAN), "seed %d : pas d'arbre en mer" % s)
	# Dans block_at, un tronc posé sur l'herbe, du bois puis une feuille au sommet.
	var shape := WorldShape.new(TEST_SEED)
	var cell := Vector4i.ZERO
	var cx := 150
	while cell.w == 0:
		cell = WorldFeatures.tree_cell(shape, cx, 150)
		cx += 1
	check(shape.block_at(cell.x, cell.z - 1, cell.y) == Blocks.GRASS or shape.block_at(cell.x, cell.z - 1, cell.y) == Blocks.MUD,
		"le tronc pousse sur le sol")
	check(shape.block_at(cell.x, cell.z, cell.y) == Blocks.LOG and shape.block_at(cell.x, cell.w - 1, cell.y) == Blocks.LOG,
		"du bois du pied au sommet")
	check(shape.block_at(cell.x, cell.w, cell.y) == Blocks.LEAVES and shape.block_at(cell.x, cell.w + 1, cell.y) == Blocks.AIR,
		"une feuille au-dessus du tronc")
	check(cell.w - cell.z >= WS.TREE_TRUNK_MIN and cell.w - cell.z <= WS.TREE_TRUNK_MAX, "hauteur du tronc")


## Charbon : seulement dans les colonnes de montagne (centre compris), et
## seulement à la place de
## la pierre, à moins de ORE_MAX_DEPTH + ORE_RADIUS_MAX blocs sous la surface
## du centre ; le gisement tient dans sa cellule. Environ ORE_CELL_PER_MILLE
## cellules de montagne sur mille ont un gisement.
func _test_ores() -> void:
	check(WS.CHUNK_SIZE % WS.ORE_CELL == 0, "ORE_CELL divise CHUNK_SIZE")
	check(WS.ORE_CENTER_MARGIN >= WS.ORE_RADIUS_MAX
		and WS.ORE_CENTER_MARGIN + WS.ORE_CENTER_SPREAD - 1 + WS.ORE_RADIUS_MAX <= WS.ORE_CELL - 1,
		"le gisement tient dans la cellule (constantes)")
	for s in [TEST_SEED, 42]:
		var shape := WorldShape.new(s)
		var deposits := 0
		var mountain_cells := 0
		var coal := 0
		var outcrops := 0
		var border_cols := 0
		var bad := 0
		var n := WS.WORLD_SIZE / WS.ORE_CELL
		for cx in range(0, n, 2):
			for cz in range(0, n, 2):
				var cell := WorldFeatures.ore_cell(shape, cx, cz)
				if cell.z == 0:
					if shape.biome_at(cx * WS.ORE_CELL + WS.ORE_CELL / 2, cz * WS.ORE_CELL + WS.ORE_CELL / 2) == Biomes.MOUNTAINS:
						mountain_cells += 1
					continue
				deposits += 1
				mountain_cells += 1
				var center := shape.column(cell.x, cell.y)
				if center.y != Biomes.MOUNTAINS:
					bad += 1
				if cell.z < WS.ORE_RADIUS_MIN or cell.z > WS.ORE_RADIUS_MAX:
					bad += 1
				var r := WS.ORE_RADIUS_MAX + 1
				for dx in range(-r, r + 1):
					for dz in range(-r, r + 1):
						var x := cell.x + dx
						var z := cell.y + dz
						var col := shape.column(x, z)
						# Biome de chaque colonne : pas de charbon hors de la
						# montagne, même au bord d'un gisement centré en montagne.
						if col.y != Biomes.MOUNTAINS:
							if absi(dx) + absi(dz) <= cell.z:
								border_cols += 1
							for y in range(maxi(cell.w - r, 0), cell.w + r + 1):
								if shape.block_at(x, y, z) == Blocks.COAL_ORE:
									bad += 1
						var span := WorldFeatures.ore_span_in(cell, x, z, col.x, col.y, col.z)
						if span.x >= span.y:
							continue
						if col.y != Biomes.MOUNTAINS:
							bad += 1
						if WorldFeatures.cell_of(x, WS.ORE_CELL) != cx or WorldFeatures.cell_of(z, WS.ORE_CELL) != cz:
							bad += 1
						if span.x < center.x - 1 - (WS.ORE_MAX_DEPTH - 1) - WS.ORE_RADIUS_MAX:
							bad += 1 # trop profond
						for y in range(span.x, span.y):
							coal += 1
							if WorldShape.column_block(col.x, col.z, y) != Blocks.STONE \
									or shape.block_at(x, y, z) != Blocks.COAL_ORE:
								bad += 1
							# Affleure : de l'air à côté (falaise).
							for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
								if shape.block_at(x + d.x, y, z + d.y) == Blocks.AIR:
									outcrops += 1
		check(bad == 0, "seed %d : %d erreurs de gisement (hors montagne, hors pierre, trop profond ou hors cellule)" % [s, bad])
		var part := float(deposits) / maxi(mountain_cells, 1)
		check(deposits > 0 and coal > 0, "seed %d : du charbon (%d gisements, %d blocs)" % [s, deposits, coal])
		check(absf(part - WS.ORE_CELL_PER_MILLE / 1000.0) < 0.1,
			"seed %d : %.2f des cellules de montagne ont un gisement" % [s, part])
		check(outcrops > 0, "seed %d : du charbon visible sur les falaises (%d faces)" % [s, outcrops])
		check(border_cols > 0, "seed %d : des gisements au bord de la montagne, coupés à la limite du biome (%d colonnes)" % [s, border_cols])
	# Pas de charbon hors de la montagne : la pierre sous une forêt reste de la pierre.
	var shape := WorldShape.new(TEST_SEED)
	var p := _find_column(shape, func(col: Vector3i, _c: float) -> bool: return col.y == Biomes.FOREST)
	var col := shape.column(p.x, p.y)
	var stone := 0
	for y in range(0, WorldShape.stone_top(col.x, col.z)):
		if shape.block_at(p.x, y, p.y) == Blocks.STONE:
			stone += 1
	check(stone == WorldShape.stone_top(col.x, col.z), "pierre sans charbon en forêt")


## Première colonne (grille de pas 8, tout le monde) qui satisfait `pred(col, c)`,
## ou (-1, -1).
func _find_column(shape: WorldShape, pred: Callable) -> Vector2i:
	for x in range(0, WS.WORLD_SIZE, 8):
		for z in range(0, WS.WORLD_SIZE, 8):
			if pred.call(shape.column(x, z), shape.continentalness(x, z)):
				return Vector2i(x, z)
	return Vector2i(-1, -1)


func _test_generator_outside() -> void:
	var gen := WorldGenerator.new(WorldShape.new(TEST_SEED))
	for origin in [Vector3i(-16, 32, 0), Vector3i(0, 32, WS.WORLD_SIZE), Vector3i(0, -16, 0), Vector3i(0, WS.WORLD_HEIGHT, 0)]:
		var buf := VoxelBuffer.new()
		buf.create(WS.CHUNK_SIZE, WS.CHUNK_SIZE, WS.CHUNK_SIZE)
		gen.generate_block(buf, Vector3(origin), 0)
		var non_air := 0
		for z in WS.CHUNK_SIZE:
			for x in WS.CHUNK_SIZE:
				for y in WS.CHUNK_SIZE:
					if buf.get_voxel(x, y, z, VoxelBuffer.CHANNEL_TYPE) != Blocks.AIR:
						non_air += 1
		check(non_air == 0, "chunk %s hors du monde non vide (%d)" % [origin, non_air])


## Génère 64 chunks de surface répartis sur une grille au centre du monde
## (toutes sortes de terrains) et affiche le temps moyen par chunk.
func _test_generation_benchmark() -> void:
	var shape := WorldShape.new(TEST_SEED)
	var gen := WorldGenerator.new(shape)
	var origins: Array[Vector3i] = []
	var side := int(sqrt(GEN_BENCH_CHUNKS))
	var spacing := WS.WORLD_SIZE / 2 / side
	for gz in side:
		for gx in side:
			var x := WS.WORLD_SIZE / 4 + gx * spacing
			var z := WS.WORLD_SIZE / 4 + gz * spacing
			var h := maxi(shape.surface_height(x, z), WS.SEA_LEVEL)
			origins.append(Vector3i(x & ~15, (h - 1) & ~15, z & ~15))
	var buf := VoxelBuffer.new()
	buf.create(WS.CHUNK_SIZE, WS.CHUNK_SIZE, WS.CHUNK_SIZE)
	var t0 := Time.get_ticks_usec()
	for origin in origins:
		buf.fill(Blocks.AIR, VoxelBuffer.CHANNEL_TYPE)
		gen.generate_block(buf, Vector3(origin), 0)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / origins.size()
	print("    génération : %.3f ms par chunk de surface (%d chunks)" % [ms, origins.size()])
	check(ms < GEN_BENCH_MAX_MS, "génération trop lente : %.3f ms par chunk" % ms)


func _test_block_library() -> void:
	check(Blocks.DEFS.size() == Blocks.COUNT, "Blocks.DEFS et Blocks.COUNT cohérents")
	var lib := BlockLibrary.build_library()
	check(lib.models.size() == Blocks.COUNT, "un modèle par bloc")
	check(lib.models[Blocks.AIR] is VoxelBlockyModelEmpty, "l'air est vide")
	for id in range(1, Blocks.COUNT):
		var m: VoxelBlockyModel = lib.models[id]
		check(m is VoxelBlockyModelCube, "bloc %d est un cube" % id)
		check(m.collision_aabbs.is_empty() != Blocks.is_solid(id), "boîtes de collision du bloc %d cohérentes" % id)
		check(m.is_mesh_collision_enabled(0) == Blocks.is_solid(id), "collision physique du bloc %d cohérente" % id)
	var img := BlockLibrary.build_atlas_image()
	check(img.get_width() == BlockLibrary.TILE_PX * BlockLibrary.ATLAS_TILES, "taille de l'atlas")
	var grass_top := BlockLibrary.top_tile(Blocks.GRASS) * BlockLibrary.TILE_PX
	check(img.get_pixel(grass_top.x + 3, grass_top.y + 3).g > 0.5, "dessus de l'herbe vert")


func _test_block_ids() -> void:
	var first := ["air", "stone", "dirt", "grass", "sand", "water", "planks", "totem"]
	for id in first.size():
		check(Blocks.DEFS[id]["key"] == first[id], "id %d toujours « %s »" % [id, first[id]])
	check(Blocks.COUNT == Blocks.DEFS.size() and Blocks.COUNT == 30, "30 blocs")
	check(Blocks.UNKNOWN == 21 and Blocks.DEFS[Blocks.UNKNOWN]["key"] == "unknown", "bloc inconnu : id 21 figé")
	var stones := ["waystone_foot", "waystone_dormant", "waystone_lit", "mother_dormant", "mother_lit"]
	for i in stones.size():
		check(Blocks.DEFS[22 + i]["key"] == stones[i], "id %d toujours « %s » (jalon 9)" % [22 + i, stones[i]])
	check(Blocks.WAYSTONE_FOOT == 22 and Blocks.WAYSTONE_DORMANT == 23 and Blocks.WAYSTONE_LIT == 24
		and Blocks.MOTHER_DORMANT == 25 and Blocks.MOTHER_LIT == 26, "ids des pierres de chemin figés")
	var from_beasts := ["feather_cushion", "felt", "shell_mosaic"]
	for i in from_beasts.size():
		check(Blocks.DEFS[27 + i]["key"] == from_beasts[i], "id %d toujours « %s » (jalon 10)" % [27 + i, from_beasts[i]])
	check(Blocks.FEATHER_CUSHION == 27 and Blocks.FELT == 28 and Blocks.SHELL_MOSAIC == 29, "ids du jalon 10 figés")
	check(Blocks.LOG == 8 and Blocks.SNOW == 14 and Blocks.CAMPFIRE == 20, "ids du jalon 6 figés")
	var keys := {}
	var tiles := {}
	var limit := BlockLibrary.ATLAS_TILES
	for id in Blocks.COUNT:
		var def := Blocks.get_def(id)
		check(not keys.has(def["key"]), "clé %s unique" % def["key"])
		keys[def["key"]] = true
		for t: Vector2i in [BlockLibrary.base_tile(id), BlockLibrary.top_tile(id)]:
			check(not tiles.has(t), "tuile %s unique (bloc %d)" % [t, id])
			check(t.x >= 0 and t.y >= 0 and t.x < limit and t.y < BlockLibrary.SPECIAL_ROW, "tuile %s dans l'atlas" % t)
			tiles[t] = true
		var light := Blocks.light_of(id)
		if not light.is_empty():
			check(light.get("color") is Color and float(light.get("energy", 0.0)) > 0.0
				and float(light.get("range", 0.0)) > 0.0, "lumière complète pour %s" % def["key"])
	for t in [BlockLibrary.TILE_GRASS_SIDE, BlockLibrary.TILE_LOG_SIDE]:
		check(not tiles.has(t) and t.y >= BlockLibrary.SPECIAL_ROW and t.y < limit, "tuile spéciale %s à part" % t)
	check(BlockLibrary.side_tile(Blocks.GRASS) == BlockLibrary.TILE_GRASS_SIDE
		and BlockLibrary.side_tile(Blocks.MUD) == BlockLibrary.base_tile(Blocks.MUD), "côtés d'herbe pour l'herbe seule")
	check(not Blocks.light_of(Blocks.TOTEM).is_empty() and Blocks.light_of(Blocks.STONE).is_empty(), "le totem éclaire")
	check(Blocks.is_emissive(Blocks.GLOWMOSS) and not Blocks.is_emissive(Blocks.GRASS), "la mousse brille")
	# Posables : tout sauf l'air, l'eau, le totem, le bloc inconnu et les
	# cinq blocs des pierres de chemin (posés par le serveur seul) ; les
	# planches en font partie.
	var not_placeable: Array[int] = [Blocks.AIR, Blocks.WATER, Blocks.TOTEM, Blocks.UNKNOWN,
		Blocks.WAYSTONE_FOOT, Blocks.WAYSTONE_DORMANT, Blocks.WAYSTONE_LIT, Blocks.MOTHER_DORMANT, Blocks.MOTHER_LIT]
	for id in Blocks.COUNT:
		var expected := not not_placeable.has(id)
		check(Blocks.is_placeable(id) == expected, "bloc %d posable : %s" % [id, expected])
	var inv := Inventory.new()
	check(inv.add(Blocks.PLANKS, 3) == 3 and inv.add(Blocks.CLAY, 2) == 2, "planches et argile vont dans l'inventaire")
	# Mouchetures du charbon, matériau émissif de la mousse.
	var img := BlockLibrary.build_atlas_image()
	var coal := BlockLibrary.base_tile(Blocks.COAL_ORE) * BlockLibrary.TILE_PX
	var dark := 0
	for py in BlockLibrary.TILE_PX:
		for px in BlockLibrary.TILE_PX:
			if img.get_pixel(coal.x + px, coal.y + py).get_luminance() < 0.25:
				dark += 1
	check(dark > 0, "mouchetures sur le charbon")
	var lib := BlockLibrary.get_shared_library()
	check(lib.models.size() == Blocks.COUNT, "un modèle par bloc")
	var moss_mat := lib.models[Blocks.GLOWMOSS].get_material_override(0)
	var grass_mat := lib.models[Blocks.GRASS].get_material_override(0)
	check(moss_mat != null and MidPolyStyle.material_glows(moss_mat) and not MidPolyStyle.material_glows(grass_mat),
		"matériau émissif")
	var glass_mat := lib.models[Blocks.GLASS].get_material_override(0) as StandardMaterial3D
	check(glass_mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and Blocks.is_solid(Blocks.GLASS),
		"verre transparent et solide")


## Jalon 9, étape 1 : les cinq blocs des pierres de chemin (ids 22 à 26).
## Jamais posés par un joueur, fabriqués ni générés ; incassables par un
## réglage de leur définition (comme le bloc inconnu) ; signes peints dans
## les deux atlas (l'état endormi / allumé se lit sans les couleurs) ;
## habillage et rayon en réglages.
func _test_waystone_blocks() -> void:
	var stones: Array[int] = [Blocks.WAYSTONE_FOOT, Blocks.WAYSTONE_DORMANT, Blocks.WAYSTONE_LIT,
		Blocks.MOTHER_DORMANT, Blocks.MOTHER_LIT]
	# Incassables : le bloc inconnu et les pierres, par le réglage seul.
	for id in Blocks.COUNT:
		var unbreakable := id == Blocks.UNKNOWN or stones.has(id)
		check(Blocks.is_unbreakable(id) == unbreakable, "bloc %d incassable : %s" % [id, unbreakable])
		check(Blocks.is_breakable(id) == (Blocks.is_solid(id) and not unbreakable),
			"bloc %d cassable si et seulement si solide et pas incassable" % id)
	check(not Blocks.is_unbreakable(-1) and not Blocks.is_unbreakable(Blocks.COUNT) and not Blocks.is_breakable(500),
		"id inconnu : ni incassable ni cassable (montré en bloc inconnu)")
	for id: int in stones:
		var key: String = Blocks.get_def(id)["key"]
		check(Blocks.is_solid(id) and not Blocks.is_placeable(id) and not Blocks.is_unlimited(id)
			and not Blocks.is_replaceable(id) and not Journal.is_material(id), "%s : solide, ni posable ni matière" % key)
		check(Biomes.biome_of_resource(id) < 0, "%s : ressource d'aucun biome" % key)
		check(Blocks.look_of(id) == Blocks.LOOK_CRAFTED, "%s : bloc fabriqué (biseau, motif net)" % key)
		check(id < WS.BASE_BLOCK_IDS and Blocks.id_of(Blocks.text_key(id)) == id, "%s : id de base, clé texte" % key)
		for r: Dictionary in Recipes.LIST:
			check(not Items.same_entry(r["out"], id) and Recipes.ingredient_count(r, id) == 0,
				"recette %s sans %s" % [r["key"], key])
	# Signes : spirale éteinte endormie, spirale pleine allumée (autre forme).
	check(Blocks.mark_of(Blocks.WAYSTONE_DORMANT) == "spiral" and Blocks.mark_of(Blocks.MOTHER_DORMANT) == "spiral"
		and Blocks.mark_of(Blocks.WAYSTONE_LIT) == "spiral_lit" and Blocks.mark_of(Blocks.MOTHER_LIT) == "spiral_lit"
		and Blocks.mark_of(Blocks.WAYSTONE_FOOT) == "" and Blocks.mark_of(Blocks.UNKNOWN) == "?", "signes des blocs")
	check(BlockLibrary.STYLE_MARKS["spiral"] != BlockLibrary.STYLE_MARKS["spiral_lit"], "allumée : une autre forme")
	for id in Blocks.COUNT:
		var mark := Blocks.mark_of(id)
		check(mark.is_empty() or BlockLibrary.STYLE_MARKS.has(mark), "signe connu pour le bloc %d (%s)" % [id, mark])
		var dress := Blocks.dress_of(id)
		check(dress.is_empty() or Blocks.DRESSES.has(dress), "habillage connu pour le bloc %d (%s)" % [id, dress])
		var beam := Blocks.beam_of(id)
		if not beam.is_empty():
			check(not Blocks.light_of(id).is_empty() and beam.get("color") is Color and float(beam.get("width", 0.0)) > 0.0
				and float(beam.get("height", 0.0)) > 0.0 and beam.get("always") is bool,
				"rayon complet, sur un bloc qui éclaire (%d)" % id)
	check(Blocks.mark_color(Blocks.UNKNOWN) == Blocks.get_def(Blocks.UNKNOWN)["frame"], "sans mark_color : couleur du cadre")
	# Id brut d'une sauvegarde (pack absent, version plus récente) : ni signe,
	# ni habillage, ni rayon, sans erreur (comme light_of).
	for raw: int in [Blocks.COUNT, 500, WS.BLOCK_ID_MAX, -1]:
		check(Blocks.mark_of(raw) == "" and Blocks.mark_color(raw) == Color.TRANSPARENT
			and Blocks.dress_of(raw) == "" and Blocks.beam_of(raw).is_empty() and Blocks.light_of(raw).is_empty(),
			"id %d hors de la table : rien à peindre" % raw)
	# Habillage : le haut des colonnes, pas le socle.
	check(Blocks.dress_of(Blocks.WAYSTONE_DORMANT) == Blocks.DRESS_WAYSTONE
		and Blocks.dress_of(Blocks.WAYSTONE_LIT) == Blocks.DRESS_WAYSTONE
		and Blocks.dress_of(Blocks.MOTHER_DORMANT) == Blocks.DRESS_MOTHER and Blocks.dress_of(Blocks.MOTHER_LIT) == Blocks.DRESS_MOTHER
		and Blocks.dress_of(Blocks.WAYSTONE_FOOT) == "" and Blocks.dress_of(Blocks.STONE) == "", "habillages")
	# Un seul bloc éclaire par pierre (le haut allumé) ; rayon de nuit pour la
	# pierre, de jour aussi pour la Mère. Code froid / chaud.
	for id: int in [Blocks.WAYSTONE_FOOT, Blocks.WAYSTONE_DORMANT, Blocks.MOTHER_DORMANT]:
		check(Blocks.light_of(id).is_empty() and Blocks.beam_of(id).is_empty() and not Blocks.is_emissive(id),
			"%s : ni lumière ni rayon" % Blocks.get_def(id)["key"])
	var stone_beam := Blocks.beam_of(Blocks.WAYSTONE_LIT)
	var mother_beam := Blocks.beam_of(Blocks.MOTHER_LIT)
	check(Blocks.is_emissive(Blocks.WAYSTONE_LIT) and Blocks.is_emissive(Blocks.MOTHER_LIT)
		and Blocks.light_of(Blocks.WAYSTONE_LIT)["color"] == WS.WAYSTONE_LIGHT_COLOR
		and Blocks.light_of(Blocks.MOTHER_LIT)["color"] == WS.MOTHER_LIGHT_COLOR, "allumées : lueur et lumière")
	check(not stone_beam["always"] and mother_beam["always"] and mother_beam["width"] > stone_beam["width"],
		"rayon : la Mère, plus large, se voit aussi le jour")
	check(WS.WAYSTONE_LIGHT_COLOR.b > WS.WAYSTONE_LIGHT_COLOR.r and WS.MOTHER_LIGHT_COLOR.r > WS.MOTHER_LIGHT_COLOR.b,
		"turquoise froid pour les pierres, or blanc chaud pour la Mère")
	# Signes peints dans les deux atlas (le style blocs aussi : réglage
	# générique), de leur couleur ; endormie et allumée diffèrent aussi en
	# niveaux de gris, et par la forme (un rayon de l'allumée).
	var d := BlockLibrary.STYLE_DESIGN_PX
	var ray: Rect2i = BlockLibrary.STYLE_MARKS["spiral_lit"][7]
	for midpoly: bool in [false, true]:
		var style := "mid-poly" if midpoly else "blocs"
		var atlas := BlockLibrary.build_atlas_image(midpoly)
		var px := atlas.get_width() / BlockLibrary.ATLAS_TILES
		var at := func(id: int, design: Vector2i) -> Color:
			return atlas.get_pixelv(BlockLibrary.base_tile(id) * px + design * px / d)
		for id: int in [Blocks.UNKNOWN, Blocks.WAYSTONE_DORMANT, Blocks.WAYSTONE_LIT, Blocks.MOTHER_DORMANT, Blocks.MOTHER_LIT]:
			var first: Rect2i = BlockLibrary.STYLE_MARKS[Blocks.mark_of(id)][0]
			check((at.call(id, first.position) as Color).is_equal_approx(Blocks.mark_color(id)),
				"style %s : signe « %s » peint sur %s" % [style, Blocks.mark_of(id), Blocks.get_def(id)["key"]])
		for pair: Array in [[Blocks.WAYSTONE_DORMANT, Blocks.WAYSTONE_LIT], [Blocks.MOTHER_DORMANT, Blocks.MOTHER_LIT]]:
			var differ := 0
			for y in px:
				for x in px:
					var a: Color = at.call(pair[0], Vector2i(x, y) * d / px)
					var b: Color = at.call(pair[1], Vector2i(x, y) * d / px)
					if absf(a.get_luminance() - b.get_luminance()) > 0.1:
						differ += 1
			check(differ >= px, "style %s : %s et %s diffèrent en niveaux de gris (%d pixels)"
				% [style, Blocks.get_def(pair[0])["key"], Blocks.get_def(pair[1])["key"], differ])
			check((at.call(pair[1], ray.position) as Color).is_equal_approx(Blocks.mark_color(pair[1]))
				and not (at.call(pair[0], ray.position) as Color).is_equal_approx(Blocks.mark_color(pair[0])),
				"style %s : rayon sur l'allumée seulement (%s)" % [style, Blocks.get_def(pair[1])["key"]])
		check((at.call(Blocks.WAYSTONE_FOOT, Vector2i.ZERO) as Color).is_equal_approx(Blocks.get_def(Blocks.WAYSTONE_FOOT)["frame"]),
			"style %s : socle encadré" % style)


# --- Pierres de chemin : rayons, habillage, allumage (jalon 9, étape 6) ---------

## Fonctions pures de l'affichage des pierres : rayons (jour et nuit,
## distance, rapprochés au-delà de la caméra), allumage, habillages (triangles,
## débord, cubes enveloppés), plan des habillages (posés, allumés, retirés),
## signes et lueur de l'habillage.
func _test_waystone_display() -> void:
	# Distance des rayons (ordre en coût : _test_quality_presets) : au-delà du
	# relief dessiné ; l'île entière en qualité haute.
	for level in WS.QUALITY_LEVELS:
		var cap := float(WS.QUALITY_PRESETS[level]["beam_distance"])
		check(cap >= WS.VIEW_DISTANCE + WS.BEAM_DISTANCE_FADE, "%s : rayons au-delà du relief dessiné (%d)" % [level, cap])
	check(float(WS.QUALITY_PRESETS[WS.QUALITY_HIGH]["beam_distance"]) >= WS.WORLD_SIZE * sqrt(2.0),
		"haute : les rayons de toute l'île")
	check(WS.BEAM_PROXY_FAR_PART < 1.0 and WS.BEAM_NIGHT_DAYLIGHT < WS.BEAM_HIDE_DAYLIGHT
		and WS.BEAM_DAY_STRENGTH > 0.0 and WS.BEAM_DAY_STRENGTH < 1.0, "bornes des rayons")
	# Jour et nuit : francs la nuit, en fondu au crépuscule, cachés le jour ;
	# la Mère (always) plus pâle le jour, jamais cachée.
	check(is_equal_approx(WaystoneBeams.strength(0.0, false), 1.0)
		and is_equal_approx(WaystoneBeams.strength(WS.BEAM_NIGHT_DAYLIGHT, false), 1.0), "nuit : rayon franc")
	check(WaystoneBeams.strength(WS.BEAM_HIDE_DAYLIGHT, false) == 0.0 and WaystoneBeams.strength(1.0, false) == 0.0,
		"plein jour : rayon caché")
	var dusk := (WS.BEAM_NIGHT_DAYLIGHT + WS.BEAM_HIDE_DAYLIGHT) / 2.0
	check(WaystoneBeams.strength(dusk, false) > 0.0 and WaystoneBeams.strength(dusk, false) < 1.0, "crépuscule : en fondu")
	var falling := true
	for i in 20:
		falling = falling and WaystoneBeams.strength(i / 20.0, false) >= WaystoneBeams.strength((i + 1) / 20.0, false)
	check(falling, "plus il fait jour, moins le rayon se voit")
	check(is_equal_approx(WaystoneBeams.strength(1.0, true), WS.BEAM_DAY_STRENGTH)
		and is_equal_approx(WaystoneBeams.strength(0.0, true), 1.0), "Mère : visible de jour, plus pâle")
	# Distance : plafond, fondu avant, ignoré par la Mère.
	var cap_mid := float(WS.QUALITY_PRESETS[WS.QUALITY_MEDIUM]["beam_distance"])
	check(WaystoneBeams.distance_factor(0.0, cap_mid, false) == 1.0
		and WaystoneBeams.distance_factor(cap_mid - WS.BEAM_DISTANCE_FADE, cap_mid, false) == 1.0, "en deçà : entier")
	check(is_equal_approx(WaystoneBeams.distance_factor(cap_mid - WS.BEAM_DISTANCE_FADE / 2.0, cap_mid, false), 0.5),
		"fondu avant le plafond")
	check(WaystoneBeams.distance_factor(cap_mid, cap_mid, false) == 0.0
		and WaystoneBeams.distance_factor(cap_mid * 3.0, cap_mid, false) == 0.0, "au-delà du plafond : rien")
	check(WaystoneBeams.distance_factor(cap_mid * 3.0, cap_mid, true) == 1.0, "la Mère ignore le plafond")
	# Caméra dans la colonne d'un rayon (posée sur la pierre, en vol) : il
	# s'efface autour de son prisme, pas au-dessous de son pied ni au-dessus
	# de son sommet.
	var foot_at := Vector3(300.5, 42.0, 300.5)
	var half_w := WS.BEAM_WIDTH / 2.0
	for inside: Vector3 in [Vector3(0.0, 1.6, 0.0), Vector3(half_w, 0.0, 0.0), Vector3(0.0, WS.BEAM_HEIGHT, -half_w * 0.5)]:
		check(WaystoneBeams.outside_factor(foot_at + inside, foot_at, WS.BEAM_HEIGHT, WS.BEAM_WIDTH) == 0.0,
			"œil dans le rayon (%s) : rien" % inside)
	# (Vector3 en simple précision : à quelques millièmes près.)
	check(absf(WaystoneBeams.outside_factor(foot_at + Vector3(0.0, 1.6, half_w + WS.BEAM_INSIDE_FADE / 2.0),
		foot_at, WS.BEAM_HEIGHT, WS.BEAM_WIDTH) - 0.5) < 0.001, "œil tout près du rayon : en fondu")
	check(WaystoneBeams.outside_factor(foot_at + Vector3(half_w + WS.BEAM_INSIDE_FADE + 0.01, 1.6, 0.0), foot_at,
		WS.BEAM_HEIGHT, WS.BEAM_WIDTH) == 1.0 and WaystoneBeams.outside_factor(foot_at + Vector3(40.0, 10.0, 0.0), foot_at, WS.BEAM_HEIGHT,
		WS.BEAM_WIDTH) == 1.0, "œil hors du rayon : entier")
	check(WaystoneBeams.outside_factor(foot_at + Vector3(0.0, -0.4, 0.0), foot_at, WS.BEAM_HEIGHT, WS.BEAM_WIDTH) == 1.0
		and WaystoneBeams.outside_factor(foot_at + Vector3(0.0, WS.BEAM_HEIGHT / 2.0 + 1.0, 0.0), foot_at,
		WS.BEAM_HEIGHT / 2.0, WS.BEAM_WIDTH) == 1.0, "œil sous le pied, ou au-dessus d'un rayon qui monte : entier")
	check(WaystoneBeams.outside_factor(foot_at + Vector3(WS.MOTHER_BEAM_WIDTH / 2.0 - 0.05, 1.6, 0.0), foot_at,
		WS.BEAM_HEIGHT, WS.MOTHER_BEAM_WIDTH) == 0.0, "dans le rayon plus large de la Mère : rien")
	# Rapproché : un rayon proche reste où il est ; un rayon lointain garde sa
	# direction et sa taille à l'écran, ses deux bouts en deçà de la portée.
	var eye := Vector3(100.0, 70.0, 100.0)
	var near_base := Vector3(130.5, 64.0, 90.5)
	var t := WaystoneBeams.placement(eye, near_base, WS.BEAM_HEIGHT, WS.BEAM_WIDTH, WS.BEAM_PROXY_DISTANCE)
	check(t.origin.is_equal_approx(near_base) and t.basis.get_scale().is_equal_approx(
		Vector3(WS.BEAM_WIDTH, WS.BEAM_HEIGHT, WS.BEAM_WIDTH)), "rayon proche : à sa place")
	for far_base: Vector3 in [Vector3(1500.5, 64.0, 400.5), Vector3(-700.5, 90.0, 1900.5), Vector3(100.5, 40.0, 640.5)]:
		var top := far_base + Vector3.UP * WS.BEAM_HEIGHT
		t = WaystoneBeams.placement(eye, far_base, WS.BEAM_HEIGHT, WS.BEAM_WIDTH, WS.BEAM_PROXY_DISTANCE)
		var drawn_top := t.origin + t.basis.y
		var k := (t.origin - eye).length() / (far_base - eye).length()
		check(k < 1.0 and (t.origin - eye).normalized().dot((far_base - eye).normalized()) > 0.999999
			and (drawn_top - eye).normalized().dot((top - eye).normalized()) > 0.999999,
			"rayon lointain %s : même direction (pied et sommet)" % far_base)
		check(is_equal_approx(t.basis.x.length() / (t.origin - eye).length(), WS.BEAM_WIDTH / (far_base - eye).length())
			and is_equal_approx(t.basis.y.length() / (t.origin - eye).length(), WS.BEAM_HEIGHT / (far_base - eye).length()),
			"rayon lointain %s : même taille à l'écran" % far_base)
		check(maxf((t.origin - eye).length(), (drawn_top - eye).length()) <= WS.BEAM_PROXY_DISTANCE + 0.01,
			"rayon lointain %s : dessiné en deçà de la portée" % far_base)
	# Allumage : la spirale, puis le rayon.
	check(WaystoneBeams.ignition(0.0) == Vector2.ZERO and WaystoneBeams.ignition(-1.0) == Vector2.ZERO, "allumage : rien")
	check(WaystoneBeams.ignition(WS.IGNITE_SPIRAL_SECONDS / 2.0).is_equal_approx(Vector2(0.5, 0.0)), "la spirale monte")
	check(WaystoneBeams.ignition(WS.IGNITE_SPIRAL_SECONDS + WS.IGNITE_BEAM_SECONDS / 2.0).is_equal_approx(Vector2(1.0, 0.5)),
		"puis le rayon")
	check(WaystoneBeams.ignition(WS.IGNITE_SPIRAL_SECONDS + WS.IGNITE_BEAM_SECONDS + 5.0) == Vector2.ONE, "allumée")
	# Rayons de la copie des pierres : pierres rallumées et Mère embrasée.
	var copy := Waystones.from_network({"stones": [
		{"key": "waystone:stone.1_1", "pos": Vector3i(300, 40, 300), "lit": true},
		{"key": "waystone:stone.0_1", "pos": Vector3i(20, 50, 300), "lit": false}],
		"mother": {"pos": Vector3i(10, 40, 10), "lit": true}})
	var beams := WaystoneBeams.beams_of(copy)
	check(beams.size() == 2 and beams[0]["cell"] == Vector3i(300, 40 + WS.WAYSTONE_HEIGHT - 1, 300)
		and beams[0]["color"] == WS.WAYSTONE_LIGHT_COLOR and beams[0]["always"] == false
		and is_equal_approx(beams[0]["width"], WS.BEAM_WIDTH), "rayon de la pierre rallumée seulement")
	check(beams[1]["cell"] == copy.mother.heart() and beams[1]["always"] == true
		and beams[1]["color"] == WS.MOTHER_LIGHT_COLOR and is_equal_approx(beams[1]["width"], WS.MOTHER_BEAM_WIDTH),
		"rayon doré de la Mère embrasée")
	copy.mother.lit = false
	check(WaystoneBeams.beams_of(copy).size() == 1 and WaystoneBeams.beams_of(null).is_empty()
		and WaystoneBeams.beams_of(Waystones.from_network(null)).is_empty(), "Mère endormie, copie vide : pas de rayon")
	var prism := WaystoneBeams.prism_mesh()
	var pb := prism.get_aabb()
	check(prism.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3 == WS.BEAM_SIDES * 2
		and is_equal_approx(pb.position.y, 0.0) and is_equal_approx(pb.end.y, 1.0) and pb.size.x <= 1.0 + 0.001,
		"prisme ouvert de %d pans, de hauteur 1" % WS.BEAM_SIDES)

	# Habillages : triangles bornés, débord borné, cubes de la colonne
	# enveloppés (collisions et visée restent les cubes).
	check(PropMeshes.dress_kind(Blocks.DRESS_WAYSTONE) == PropMeshes.Kind.WAYSTONE_DRESS
		and PropMeshes.dress_kind(Blocks.DRESS_MOTHER) == PropMeshes.Kind.MOTHER_DRESS
		and PropMeshes.dress_kind("monpack:obelisque") == -1, "une sorte d'élément par habillage")
	check(Blocks.dressed_blocks() == ([Blocks.WAYSTONE_DORMANT, Blocks.WAYSTONE_LIT, Blocks.MOTHER_DORMANT,
		Blocks.MOTHER_LIT] as Array[int]) and Blocks.is_dress_base(Blocks.WAYSTONE_FOOT) and not Blocks.is_dress_base(Blocks.STONE)
		and not Blocks.is_dress_base(WS.BLOCK_ID_MAX), "blocs habillés, socle")
	check(Blocks.dress_span(Blocks.DRESS_WAYSTONE) == WS.WAYSTONE_HEIGHT and Blocks.dress_span(Blocks.DRESS_MOTHER) == WS.MOTHER_SHAPE[WS.MOTHER_SHAPE.size() - 1].y
		and Blocks.dress_span("monpack:obelisque") == 1, "hauteur des habillages")
	# Couleurs du menhir (cuit une fois par habillage, PropMeshes) : celles
	# des blocs (Blocks.DEFS), les mêmes pour tous les blocs d'un habillage
	# et pour tous les socles.
	for id: int in Blocks.dressed_blocks():
		check(Blocks.get_def(id)["color"] == Blocks.dress_color(Blocks.dress_of(id)),
			"habillage %s : couleur de son bloc %d" % [Blocks.dress_of(id), id])
	for id in Blocks.COUNT:
		if Blocks.is_dress_base(id):
			check(Blocks.get_def(id)["color"] == Blocks.dress_base_color(), "socle %d : couleur du socle des habillages" % id)
	check(Blocks.dress_color("monpack:obelisque") == Color.BLACK, "habillage sans bloc : noir")
	var limits := {PropMeshes.Kind.WAYSTONE_DRESS: WS.DRESS_WAYSTONE_TRIANGLES_MAX,
		PropMeshes.Kind.MOTHER_DRESS: WS.DRESS_MOTHER_TRIANGLES_MAX}
	for kind: int in limits:
		var span := Blocks.dress_span(Blocks.DRESS_WAYSTONE if kind == PropMeshes.Kind.WAYSTONE_DRESS else Blocks.DRESS_MOTHER)
		var tris := PropMeshes.triangle_count(kind)
		check(tris > 0 and tris <= limits[kind], "habillage %d : %d triangles (au plus %d)" % [kind, tris, limits[kind]])
		var arrays := PropMeshes.get_mesh(kind).surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		# Débord : la colonne à DRESS_OVERHANG au plus des cubes ; les éclats de
		# la Mère sur son socle 3 × 3, sous son cœur.
		var over := 0
		for v in verts:
			var column := absf(v.x) <= 0.5 + WS.DRESS_OVERHANG and absf(v.z) <= 0.5 + WS.DRESS_OVERHANG
			var on_base := kind == PropMeshes.Kind.MOTHER_DRESS and absf(v.x) <= 1.5 and absf(v.z) <= 1.5 and v.y <= 0.0
			if v.y < 1.0 - span - WS.DRESS_OVERHANG or v.y > 1.0 + WS.DRESS_OVERHANG or not (column or on_base):
				over += 1
		check(over == 0, "habillage %d : débord borné (%d sommets au-delà)" % [kind, over])
		# Chaque coin de chaque cube de la colonne est dedans (nombre impair de
		# faces traversées, dans trois directions).
		var outside := 0
		for y in range(1 - span, 1):
			for corner: Vector3 in [Vector3(-0.499, 0.001, -0.499), Vector3(0.499, 0.999, -0.499),
					Vector3(0.499, 0.001, 0.499), Vector3(-0.499, 0.999, 0.499), Vector3(0.0, 0.5, 0.0)]:
				var p := corner + Vector3(0.0, y, 0.0)
				for dir: Vector3 in [Vector3(1.0, 0.0001, 0.0002), Vector3(-0.0001, 1.0, 0.0003), Vector3(0.0002, 0.0001, -1.0)]:
					var hits := 0
					for i in range(0, idx.size(), 3):
						if Geometry3D.ray_intersects_triangle(p, dir, verts[idx[i]], verts[idx[i + 1]], verts[idx[i + 2]]) != null:
							hits += 1
					if hits % 2 == 0:
						outside += 1
		check(outside == 0, "habillage %d : cubes de la colonne enveloppés (%d coins dehors)" % [kind, outside])
		# Lichen (UV.y : rang de la tache, montrée ou non par dress.gdshader
		# selon la pierre) : quelques petites taches au ras du sol, aux
		# teintes sourdes ; tout le reste est de la pierre (UV.y = 0). Aucun
		# sur la Mère (son pied est dans son socle).
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var ranks := {}
		var lichen_ok := true
		var lichen_tris := 0
		for i in range(0, idx.size(), 3):
			var rank := uvs[idx[i]].y
			if rank == 0.0:
				continue
			lichen_tris += 1
			ranks[rank] = true
			for m in 3:
				var v := verts[idx[i + m]]
				var c := colors[idx[i + m]].linear_to_srgb()
				lichen_ok = lichen_ok and uvs[idx[i + m]].y == rank and v.y <= 1.0 - span + PropMeshes.DRESS_LICHEN_HEIGHT.y \
					and c.s < 0.3 and c.v < Blocks.dress_base_color().v
		var want_ranks := 0 if kind == PropMeshes.Kind.MOTHER_DRESS else 4
		check(lichen_ok and ranks.size() == want_ranks and lichen_tris <= want_ranks * 3
			and ranks.keys().all(func(r: float) -> bool: return r == floorf(r) and r >= 1.0 and r <= 4.0),
			"habillage %d : lichen en %d petites taches au ras du sol, teintes sourdes (%d triangles)" % [kind, ranks.size(), lichen_tris])

	# Plan : une colonne posée (par le serveur, dans les modifications) porte
	# un menhir, allumée il luit ; socle remplacé ou haut retiré : plus rien
	# (on voit les cubes). En l'air, sur un plateau posé pour le test.
	var shape := WorldShape.new(TEST_SEED)
	var edits := ChunkEdits.new()
	var prop_seed := WorldShape.derive_seed(TEST_SEED, WS.PROPS_SEED_SALT)
	var spawn := shape.find_spawn_point()
	var foot := Vector3i(floori(spawn.x), WS.WORLD_HEIGHT - 12, floori(spawn.z))
	var top := foot + Vector3i.UP
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			edits.set_block(foot + Vector3i(dx, -1, dz), Blocks.STONE, Blocks.AIR)
	edits.set_block(foot, Blocks.WAYSTONE_FOOT, Blocks.AIR)
	edits.set_block(top, Blocks.WAYSTONE_DORMANT, Blocks.AIR)
	var key := SurfaceProps.chunk_key(top.x, top.z)
	var dress_of := func() -> PackedFloat32Array:
		return SurfaceProps.plan_chunk(shape, edits, prop_seed, key).get(PropMeshes.Kind.WAYSTONE_DRESS, PackedFloat32Array())
	var buf: PackedFloat32Array = dress_of.call()
	var n := SurfaceProps.FLOATS_PER_INSTANCE
	check(buf.size() == n and Vector3(buf[3], buf[7], buf[11]).is_equal_approx(Vector3(top.x + 0.5, top.y, top.z + 0.5)),
		"pierre posée : un menhir, au pied de son haut")
	var dormant_code := int(buf[n - 1])
	check(dormant_code % 2 == 0 and dormant_code / 2 - 1 == BlockLibrary.STYLE_MARKS.keys().find("spiral")
		and Color(buf[n - 4], buf[n - 3], buf[n - 2]).is_equal_approx(Blocks.mark_color(Blocks.WAYSTONE_DORMANT).srgb_to_linear()),
		"endormie : spirale éteinte, sans lueur")
	check(SurfaceProps.plan_chunk(shape, edits, prop_seed, key) == SurfaceProps.plan_chunk(shape, edits, prop_seed, key),
		"habillage déterministe")
	edits.set_block(top, Blocks.WAYSTONE_LIT, Blocks.AIR)
	buf = dress_of.call()
	var lit_code := int(buf[n - 1]) if buf.size() == n else 0
	check(buf.size() == n and lit_code % 2 == 1 and lit_code / 2 - 1 == BlockLibrary.STYLE_MARKS.keys().find("spiral_lit")
		and Color(buf[n - 4], buf[n - 3], buf[n - 2]).is_equal_approx(WS.WAYSTONE_LIGHT_COLOR.srgb_to_linear()),
		"rallumée : spirale pleine (une autre forme), qui luit")
	# Pierres tombées : sur un côté de plain-pied ; un bloc posé à côté la retire.
	var parts := SurfaceProps.plan_dress(shape, edits, prop_seed, top)
	var rocks := parts.filter(func(e: Dictionary) -> bool: return e["kind"] == PropMeshes.Kind.ROCK)
	var placed_ok := true
	for r: Dictionary in rocks:
		var o: Vector3 = (r["transform"] as Transform3D).origin
		placed_ok = placed_ok and absf(o.y - foot.y) < 0.001 and absf(
			Vector2(o.x - top.x - 0.5, o.z - top.z - 0.5).length() - WS.DRESS_DEBRIS_DISTANCE) < 0.001
	check(parts.size() == rocks.size() + 1 and rocks.size() <= 4 and placed_ok, "pierres tombées au pied (%d)" % rocks.size())
	var other_seed := prop_seed
	var tries := 0
	while rocks.is_empty() and tries < 50:
		other_seed += 1
		tries += 1
		rocks = SurfaceProps.plan_dress(shape, edits, other_seed, top).filter(
			func(e: Dictionary) -> bool: return e["kind"] == PropMeshes.Kind.ROCK)
	if not rocks.is_empty():
		var o: Vector3 = (rocks[0]["transform"] as Transform3D).origin
		var side := Vector3i(floori(o.x), foot.y, floori(o.z))
		edits.set_block(side, Blocks.PLANKS, Blocks.AIR)
		check(SurfaceProps.plan_dress(shape, edits, other_seed, top).size() == rocks.size(), "côté bâti : pas de pierre tombée")
		edits.set_block(side, Blocks.AIR, Blocks.AIR)
	edits.set_block(foot, Blocks.STONE, Blocks.AIR)
	check(dress_of.call().is_empty(), "socle remplacé : plus de menhir (les cubes)")
	edits.set_block(foot, Blocks.WAYSTONE_FOOT, Blocks.AIR)
	edits.set_block(top, Blocks.AIR, Blocks.AIR)
	check(dress_of.call().is_empty(), "haut retiré : plus de menhir")
	# Pierre-Mère : cœur sur deux socles ; un seul : rien.
	edits.set_block(foot + Vector3i.UP, Blocks.WAYSTONE_FOOT, Blocks.AIR)
	var heart := foot + Vector3i(0, 2, 0)
	edits.set_block(heart, Blocks.MOTHER_LIT, Blocks.AIR)
	var plan := SurfaceProps.plan_chunk(shape, edits, prop_seed, key)
	var mb: PackedFloat32Array = plan.get(PropMeshes.Kind.MOTHER_DRESS, PackedFloat32Array())
	check(mb.size() == n and Vector3(mb[3], mb[7], mb[11]).is_equal_approx(Vector3(heart.x + 0.5, heart.y, heart.z + 0.5))
		and int(mb[n - 1]) % 2 == 1 and not plan.has(PropMeshes.Kind.WAYSTONE_DRESS), "Pierre-Mère : son habillage, qui luit")
	edits.set_block(foot, Blocks.AIR, Blocks.AIR)
	check(not SurfaceProps.plan_chunk(shape, edits, prop_seed, key).has(PropMeshes.Kind.MOTHER_DRESS),
		"Pierre-Mère sur un seul socle : les cubes")
	# Signes de l'habillage : spirale éteinte et pleine, deux formes ;
	# lueur qui suit le jour et la nuit, un seul matériau.
	var marks := MidPolyStyle.mark_texture().get_image()
	var d := BlockLibrary.STYLE_DESIGN_PX
	var keys := BlockLibrary.STYLE_MARKS.keys()
	check(marks.get_width() == d * keys.size() and marks.get_height() == d, "une tuile par signe")
	var ray: Rect2i = BlockLibrary.STYLE_MARKS["spiral_lit"][7]
	var lit_tile := keys.find("spiral_lit") * d
	var dormant_tile := keys.find("spiral") * d
	check(marks.get_pixel(lit_tile + ray.position.x, ray.position.y).r > 0.5
		and marks.get_pixel(dormant_tile + ray.position.x, ray.position.y).r < 0.5, "habillage : rayons sur l'allumée seulement")
	var mat := MidPolyStyle.dress_material()
	var params := MidPolyStyle.night_param_count()
	check(MidPolyStyle.dress_material() == mat and MidPolyStyle.night_param_count() == params, "un seul matériau d'habillage")
	MidPolyStyle.set_night_factor(1.0)
	var night_glow := float(mat.get_shader_parameter("glow_energy"))
	MidPolyStyle.set_night_factor(0.0)
	check(is_equal_approx(night_glow, WS.DRESS_GLOW_NIGHT_ENERGY)
		and is_equal_approx(float(mat.get_shader_parameter("glow_energy")), WS.DRESS_GLOW_DAY_ENERGY), "lueur de jour et de nuit")
	check(int(MidPolyStyle.dress_custom(Blocks.WAYSTONE_FOOT).a) == 0 and int(MidPolyStyle.dress_custom(Blocks.MOTHER_DORMANT).a) % 2 == 0
		and int(MidPolyStyle.dress_custom(Blocks.MOTHER_LIT).a) % 2 == 1, "lueur par le réglage emissive")
	MidPolyStyle.set_dress_ignition(Vector3(300.5, 41.0, 300.5), 0.4)
	MidPolyStyle.clear_dress_ignition()
	check(mat.get_shader_parameter("ignite_origin") == MidPolyStyle.DRESS_NO_IGNITION
		and is_equal_approx(float(mat.get_shader_parameter("ignite_progress")), 1.0), "habillage : allumage effacé")


## Rayons et allumage hors d'une partie, nœud seul (sans SurfaceProps) :
## en mid-poly, l'allumage règle le matériau de l'habillage, qu'une fin de
## partie (nœud retiré) remet ; en style blocs (et sous Compatibility, qui le
## prend), il n'y touche pas et les rayons sont dessinés quand même ; une
## caméra dans la colonne d'un rayon ne le voit pas.
func _test_waystone_beams_styles() -> void:
	var saved := [VisualSettings._known, VisualSettings._midpoly, VisualSettings._quality, VisualSettings._quality_explicit]
	var mat := MidPolyStyle.dress_material()
	MidPolyStyle.clear_dress_ignition()
	var copy := Waystones.from_network({"stones": [{"key": "waystone:stone.1_1", "pos": Vector3i(300, 40, 300), "lit": true}],
		"mother": {"pos": Vector3i(10, 40, 10), "lit": true}})
	var top := (copy.stones["waystone:stone.1_1"] as Waystones.Stone).top()
	var cam := Camera3D.new()
	cam.position = Vector3(top.x + 8.5, top.y + 3.0, top.z + 0.5)
	root.add_child(cam)
	cam.current = true
	var beams := WaystoneBeams.new()
	beams.waystones = copy
	# Mid-poly : la spirale qui monte règle le matériau ; nœud retiré au
	# milieu (retour au menu, déconnexion) : remis.
	VisualSettings.configure(true, str(saved[2]))
	root.add_child(beams)
	beams.ignite(top)
	beams.freeze_elapsed = WS.IGNITE_SPIRAL_SECONDS * 0.4
	for i in 2:
		await process_frame
	check(mat.get_shader_parameter("ignite_origin") == Vector3(top.x + 0.5, top.y, top.z + 0.5)
		and is_equal_approx(float(mat.get_shader_parameter("ignite_progress")), 0.4), "mid-poly : l'habillage s'allume")
	root.remove_child(beams)
	check(mat.get_shader_parameter("ignite_origin") == MidPolyStyle.DRESS_NO_IGNITION
		and is_equal_approx(float(mat.get_shader_parameter("ignite_progress")), 1.0),
		"fin de partie pendant l'allumage : l'habillage remis (pas de menhir à moitié éteint ensuite)")
	# Style blocs : le même allumage ne touche pas au matériau ; rayons
	# dessinés (la nuit, sans ciel) sans habillage ni SurfaceProps.
	VisualSettings.configure(false, str(saved[2]))
	root.add_child(beams)
	for i in 2:
		await process_frame
	check(mat.get_shader_parameter("ignite_origin") == MidPolyStyle.DRESS_NO_IGNITION, "style blocs : habillage non touché")
	beams.freeze_elapsed = WS.IGNITE_SPIRAL_SECONDS + WS.IGNITE_BEAM_SECONDS
	await process_frame
	beams.freeze_elapsed = -1.0
	await process_frame
	check(not beams.is_igniting(top) and beams.get_drawn_count() == 2, "style blocs : rayons de la pierre et de la Mère (%d)"
		% beams.get_drawn_count())
	# Œil dans la colonne du rayon, sur la pierre : il n'est plus dessiné.
	cam.position = Vector3(top.x + 0.5, top.y + 1.0 + WS.PLAYER_EYE_HEIGHT, top.z + 0.6)
	await process_frame
	var at_stone := false
	for i in beams.get_drawn_count():
		if (beams.get_drawn(i)["transform"] as Transform3D).origin.is_equal_approx(Vector3(top.x + 0.5, top.y + 1.0, top.z + 0.5)):
			at_stone = true
	check(beams.get_drawn_count() == 1 and not at_stone, "œil dans le rayon : seul celui de la Mère")
	beams.queue_free()
	cam.queue_free()
	await process_frame
	VisualSettings._known = saved[0]
	VisualSettings._midpoly = saved[1]
	VisualSettings._quality = saved[2]
	VisualSettings._quality_explicit = saved[3]

# --- Pierres de chemin : emplacements (jalon 9, étape 2) ----------------------------

## Graines du contrôle des emplacements : celles des autres tests, puis des
## graines tirées d'un texte (grandes, négatives).
static func _waystone_test_seeds(count := WAYSTONE_SITES_SEEDS) -> Array[int]:
	var seeds: Array[int] = [TEST_SEED, 1, -999, 42, 7, 2026, 123, 424242]
	var i := 0
	while seeds.size() < count:
		seeds.append(SeedUtil.hash_text("pierres-%d" % i))
		i += 1
	return seeds


## Problème d'un site (texte vide s'il n'y en a pas), vérifié avec
## WorldShape.block_at, la vérité du terrain : bord, eau, sol, place pour la
## colonne, volume protégé sans bloc généré, pente, distance, carré, contrée.
static func _waystone_site_problem(shape: WorldShape, spawn: Vector2i, site: Dictionary, slope_bonus: int) -> String:
	var p: Vector3i = site["pos"]
	var at := "%s en %s" % [site.get("key", "?"), p]
	if not WorldShape.is_inside(p.x, p.z) or WorldShape.edge_factor(p.x, p.z) < 1.0:
		return "%s : au bord du monde" % at
	var col := shape.column(p.x, p.z)
	var biome: int = site["biome"]
	if col.x != p.y or col.y != biome or not Biomes.LAND.has(biome):
		return "%s : colonne %s (biome %d attendu)" % [at, col, biome]
	var ground := shape.block_at(p.x, p.y - 1, p.z)
	if ground != col.z or not Blocks.is_solid(ground) or ground == Blocks.LOG or ground == Blocks.LEAVES:
		return "%s : sol %s" % [at, Blocks.text_key(ground)]
	if p.y - 1 < WS.SEA_LEVEL + WS.WAYSTONE_MIN_ABOVE_SEA:
		return "%s : trop près de la mer" % at
	for y in [p.y, WaystoneSites.stone_top_y(p.y)]:
		if shape.block_at(p.x, y, p.z) != Blocks.AIR:
			return "%s : pas de place en y=%d (%s)" % [at, y, Blocks.text_key(shape.block_at(p.x, y, p.z))]
	var g := WS.WAYSTONE_GUARD_HALF
	var slope := WaystoneSites.max_slope(biome, slope_bonus)
	for dz in range(-g, g + 1):
		for dx in range(-g, g + 1):
			var hc := shape.surface_height(p.x + dx, p.z + dz)
			if absi(hc - p.y) > slope:
				return "%s : pente %d à côté" % [at, hc - p.y]
			for y in range(maxi(p.y, hc), WaystoneSites.stone_guard_top_y(p.y) + 1):
				var b := shape.block_at(p.x + dx, y, p.z + dz)
				if Blocks.is_solid(b):
					return "%s : %s généré dans la zone protégée (%d, %d, %d)" % [at, Blocks.text_key(b), p.x + dx, y, p.z + dz]
	var k := WS.WAYSTONE_SLOPE_PROBE
	for d: Vector2i in [Vector2i(k, 0), Vector2i(-k, 0), Vector2i(0, k), Vector2i(0, -k)]:
		if absi(shape.surface_height(p.x + d.x, p.z + d.y) - p.y) > slope:
			return "%s : pente vers %s" % [at, d]
	var dist := Vector2(p.x - spawn.x, p.z - spawn.y).length()
	if dist <= WS.WAYSTONE_SPAWN_CLEARANCE or absf(dist - float(site["distance"])) > 0.01:
		return "%s : distance %.1f (notée %.1f)" % [at, dist, site["distance"]]
	if site["cell"] != Vector2i(WorldFeatures.cell_of(p.x, WS.WAYSTONE_CELL), WorldFeatures.cell_of(p.z, WS.WAYSTONE_CELL)):
		return "%s : hors de son carré %s" % [at, site["cell"]]
	var region: String = site["region"]
	var c := shape.continentalness(p.x, p.z)
	if region != Journal.region_of(biome, c, float(p.y), p.y) or region.is_empty():
		return "%s : contrée %s" % [at, region]
	return ""


## Calcule et contrôle les pierres de la graine report["seed"] (dans un fil :
## aucun check ici ; chaque critère reçoit un texte, vide s'il est respecté).
static func _waystone_seed_report(report: Dictionary) -> void:
	var s: int = report["seed"]
	var shape := WorldShape.new(s)
	var sp := shape.find_spawn_point()
	var sc := WaystoneSites.spawn_column(sp)
	var t0 := Time.get_ticks_usec()
	var stones := WaystoneSites.plan(shape, sp)
	var mothers := WaystoneSites.mother_candidates(shape, sp)
	report["ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	var errors := {}
	# Nombre, équilibre, proximité.
	var n := stones.size()
	errors["nombre"] = "" if n >= 25 and n <= 32 else "%d pierres" % n
	var per := {}
	for st: Dictionary in stones:
		per[st["biome"]] = per.get(st["biome"], 0) + 1
	var low: Array = []
	var far: Array = []
	for b: int in Biomes.LAND:
		if per.get(b, 0) < WS.WAYSTONE_MIN_PER_BIOME:
			low.append("%s : %d" % [Biomes.get_display_name(b), per.get(b, 0)])
		# Proches, et proches « tenues » : la pierre et tous ses sites de repli
		# (une place de repli ne doit pas l'emporter au loin ni sur un îlot).
		var near := 0
		var firm := 0
		for st: Dictionary in stones:
			if st["biome"] != b:
				continue
			var all_near := true
			for site: Dictionary in st["sites"]:
				var q: Vector3i = site["pos"]
				all_near = all_near and Vector2(q.x - sc.x, q.z - sc.y).length() <= WS.BIOME_MAX_TRAVEL \
					and (b != Biomes.BEACH or site["region"] == WaystoneSites.biome_key(Biomes.BEACH))
			var p: Vector3i = st["pos"]
			if Vector2(p.x - sc.x, p.z - sc.y).length() <= WS.BIOME_MAX_TRAVEL \
					and (b != Biomes.BEACH or st["region"] == WaystoneSites.biome_key(Biomes.BEACH)):
				near += 1
				if all_near:
					firm += 1
		if near < WS.WAYSTONE_NEAR_MIN or near != WaystoneSites.near_count(stones, b) or firm < WS.WAYSTONE_NEAR_MIN:
			far.append("%s : %d (%d avec tous leurs sites de repli)" % [Biomes.get_display_name(b), near, firm])
	errors["par biome"] = ", ".join(low)
	errors["proches"] = ", ".join(far)
	report["per_biome"] = per
	# Sites (premier et repli) : tous valides, du même biome et du même carré.
	var bad := ""
	var keys := {}
	var cells := {}
	for st: Dictionary in stones:
		var sites: Array = st["sites"]
		if sites.is_empty() or sites[0]["pos"] != st["pos"] or sites[0]["key"] != st["key"]:
			bad = "%s : premier site différent de la pierre" % st["key"]
		var coast_done := false
		for site: Dictionary in sites:
			var problem := _waystone_site_problem(shape, sc, site, 1 if st["rescue"] else 0)
			if problem.is_empty() and (site["biome"] != st["biome"] or site["cell"] != st["cell"]):
				problem = "%s : site de repli d'un autre biome ou carré" % st["key"]
			if problem.is_empty() and st["biome"] == Biomes.BEACH:
				var coast := WaystoneSites.is_coastal_beach(site)
				if coast and coast_done:
					problem = "%s : plage de côte après un îlot" % st["key"]
				coast_done = coast_done or not coast
			if not problem.is_empty() and bad.is_empty():
				bad = problem
		if sites.size() > (2 if st["biome"] == Biomes.BEACH else 1) * WS.WAYSTONE_SITES_KEPT:
			bad = "%s : %d sites gardés" % [st["key"], sites.size()]
		if keys.has(st["key"]):
			bad = "clé en double : %s" % st["key"]
		keys[st["key"]] = true
		if not st["rescue"]:
			if cells.has(st["cell"]):
				errors["un par carré"] = "deux pierres dans le carré %s" % [st["cell"]]
			cells[st["cell"]] = true
			if st["key"] != WaystoneSites.cell_key(st["cell"]):
				bad = "%s : clé d'un autre carré" % st["key"]
		elif not str(st["key"]).begins_with(WaystoneSites.cell_key(st["cell"])):
			bad = "%s : clé de secours" % st["key"]
	errors["sites"] = bad
	if not errors.has("un par carré"):
		errors["un par carré"] = ""
	# Offrandes : d'un autre biome, chaque ressource au moins 3 fois ; quantités
	# dans [4, 8] (Balade et Voyage), une de moins pour les ressources rares.
	var offers := {}
	# Table locale : Blocks.id_of remplit un cache statique sans verrou, et
	# cette fonction tourne dans plusieurs fils à la fois.
	var ids := Blocks.name_table()
	var bad_offer := ""
	var bad_amount := ""
	var balade := WorldRules.with_preset(WS.RULES_BALADE).offering_range()
	var voyage := WorldRules.with_preset(WS.RULES_VOYAGE).offering_range()
	for st: Dictionary in stones:
		var o: String = st["offering"]
		offers[o] = offers.get(o, 0) + 1
		var own := Blocks.text_key(Biomes.resource_of(st["biome"]))
		var oid: int = ids.get(o, -1)
		if o == own or not WaystoneSites.offerings_for(st["biome"]).has(o) or oid < 0 or oid >= Blocks.WAYSTONE_FOOT:
			bad_offer = "%s (%s) demande %s" % [st["key"], Biomes.get_display_name(st["biome"]), o]
		var rare: int = WS.OFFERING_RARITY.get(o, 0)
		for r: Vector2i in [balade, voyage]:
			var a := WaystoneSites.amount_of(s, st["key"], o, r)
			if a < WS.WAYSTONE_OFFERING_FLOOR or a > WS.WAYSTONE_OFFERING_CEIL \
					or a < maxi(r.x + rare, WS.WAYSTONE_OFFERING_FLOOR) or a > r.y + rare:
				bad_amount = "%s : %d × %s pour %s" % [st["key"], a, o, r]
	errors["offrandes"] = bad_offer
	errors["quantités"] = bad_amount
	var few: Array = []
	for b: int in Biomes.LAND:
		var res := Blocks.text_key(Biomes.resource_of(b))
		if offers.get(res, 0) < 3:
			few.append("%s : %d" % [res, offers.get(res, 0)])
	errors["ressources"] = ", ".join(few)
	report["offers"] = offers
	# Pierre-Mère : dans l'anneau (secours jusqu'à MOTHER_FALLBACK_MAX), loin
	# de la colonne d'arrivée, socle sur la terre ferme, volume protégé libre.
	var mother_bad := ""
	if mothers.is_empty():
		mother_bad = "aucune place"
	var any_flat_ring := false
	for m: Dictionary in mothers:
		if m["flat"] and m["leaves"] == 0 and m["ring"] <= WS.MOTHER_RING_MAX:
			any_flat_ring = true
	for i in mini(3, mothers.size()):
		var m: Dictionary = mothers[i]
		var p: Vector3i = m["pos"]
		var ring := maxi(absi(p.x - sc.x), absi(p.z - sc.y))
		if ring != m["ring"] or ring < WS.MOTHER_RING_MIN or ring > WS.MOTHER_FALLBACK_MAX:
			mother_bad = "place %d à %d du départ" % [i, ring]
		if i == 0 and (ring > WS.MOTHER_RING_MAX or not m["flat"]) and any_flat_ring:
			mother_bad = "secours pris alors que l'anneau a une place plate"
		var g := WS.MOTHER_GUARD_HALF
		if absi(p.x - sc.x) <= g and absi(p.z - sc.y) <= g:
			mother_bad = "zone sur la colonne d'arrivée"
		var foot := 0
		var lo := 1 << 30
		var hi := 0
		for dz in range(-g, g + 1):
			for dx in range(-g, g + 1):
				var c := shape.column(p.x + dx, p.z + dz)
				lo = mini(lo, c.x)
				hi = maxi(hi, c.x)
				if absi(dx) <= 1 and absi(dz) <= 1:
					foot = maxi(foot, c.x)
					if not Biomes.LAND.has(c.y) or c.x - 1 < WS.SEA_LEVEL + WS.WAYSTONE_MIN_ABOVE_SEA:
						mother_bad = "socle %d dans l'eau ou hors des terres" % i
		if foot != p.y or hi - lo != m["spread"] or m["flat"] != (hi - lo <= WS.MOTHER_MAX_SLOPE):
			mother_bad = "place %d : socle en %d (%d), écart %d (%d)" % [i, p.y, foot, m["spread"], hi - lo]
		var top: int = p.y + WS.MOTHER_SHAPE[WS.MOTHER_SHAPE.size() - 1].y + WS.WAYSTONE_GUARD_ABOVE
		var leaves := 0
		for dz in range(-g, g + 1):
			for dx in range(-g, g + 1):
				for y in range(maxi(p.y, shape.surface_height(p.x + dx, p.z + dz)), top + 1):
					var bb := shape.block_at(p.x + dx, y, p.z + dz)
					if not Blocks.is_solid(bb):
						continue
					leaves += 1
					if bb != Blocks.LEAVES or (absi(dx) <= 1 and absi(dz) <= 1):
						mother_bad = "place %d : %s généré au-dessus du socle" % [i, Blocks.text_key(bb)]
		if leaves != m["leaves"]:
			mother_bad = "place %d : %d feuilles dans la zone (%d notées)" % [i, leaves, m["leaves"]]
		if i == 0 and m["leaves"] > 0 and mothers.any(func(o: Dictionary) -> bool: return o["leaves"] == 0):
			mother_bad = "feuillage pris alors qu'une place dégagée existe"
	errors["Mère"] = mother_bad
	report["mother_leaves"] = mothers[0]["leaves"] if not mothers.is_empty() else -1
	report["errors"] = errors
	report["stones"] = stones


## Emplacements purs : deux WorldShape, deux appels, un autre fil = même
## résultat ; valeurs figées pour TEST_SEED ; banc (algorithme complet).
func _test_waystone_sites_pure() -> void:
	var a := WorldShape.new(TEST_SEED)
	var b := WorldShape.new(TEST_SEED)
	var sp := a.find_spawn_point()
	var t0 := Time.get_ticks_usec()
	var plan_a := WaystoneSites.plan(a, sp)
	var mother_a := WaystoneSites.mother_candidates(a, sp)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var plan_b := WaystoneSites.plan(b, sp)
	check(plan_a == plan_b and WaystoneSites.mother_candidates(b, sp) == mother_a, "deux WorldShape : même plan")
	check(WaystoneSites.plan(a, sp) == plan_a, "deux appels : même plan")
	var out := {}
	var task := WorkerThreadPool.add_task(func() -> void:
		var shape := WorldShape.new(TEST_SEED)
		out["plan"] = WaystoneSites.plan(shape, sp)
		out["mother"] = WaystoneSites.mother_candidates(shape, sp))
	WorkerThreadPool.wait_for_task_completion(task)
	check(out.get("plan") == plan_a and out.get("mother") == mother_a, "dans un autre fil : même plan")
	check(WaystoneSites.plan(WorldShape.new(TEST_SEED + 1), WorldShape.new(TEST_SEED + 1).find_spawn_point()) != plan_a,
		"autre seed : autre plan")
	# Valeurs figées (tout changement de l'algorithme les change : les mondes
	# déjà servis gardent leurs pierres, sauvegardées, mais le signaler).
	var firsts: Array = []
	for i in mini(3, plan_a.size()):
		firsts.append([plan_a[i]["key"], plan_a[i]["pos"], plan_a[i]["biome"], plan_a[i]["offering"]])
	print("    (pierres de TEST_SEED : %d, %s ; Mère %s)" % [plan_a.size(), firsts, mother_a[0]["pos"] if not mother_a.is_empty() else null])
	check(plan_a.size() == WAYSTONE_FROZEN_COUNT, "valeurs figées : %d pierres" % plan_a.size())
	check(str(firsts) == WAYSTONE_FROZEN_FIRSTS, "valeurs figées : premières pierres %s" % [firsts])
	check(not mother_a.is_empty() and mother_a[0]["pos"] == WAYSTONE_FROZEN_MOTHER, "valeurs figées : Mère")
	# Banc : plan et places de la Mère, volume protégé et repli compris.
	print("    (emplacements de TEST_SEED : %.0f ms ; visé : moins de 1 s)" % ms)
	if ms > 1000.0:
		print("    ATTENTION : emplacements plus lents que 1 s (%.0f ms)" % ms)
	check(ms < WAYSTONE_SITES_BENCH_MAX_MS, "emplacements trop lents : %.0f ms" % ms)


## Les emplacements sur WAYSTONE_SITES_SEEDS graines, calculées en parallèle.
func _test_waystone_sites_seeds() -> void:
	var reports: Array = []
	for s in _waystone_test_seeds():
		reports.append({"seed": s})
	var t0 := Time.get_ticks_msec()
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void: _waystone_seed_report(reports[i]), reports.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	var slowest := 0.0
	var fewest := {}
	var leafy := 0
	for r: Dictionary in reports:
		slowest = maxf(slowest, r.get("ms", 0.0))
		if r.get("mother_leaves", 0) > 0:
			leafy += 1
		var errors: Dictionary = r.get("errors", {"calcul": "rien calculé"})
		for crit: String in errors:
			check((errors[crit] as String).is_empty(), "seed %d, %s : %s" % [r["seed"], crit, errors[crit]])
		for b: int in Biomes.LAND:
			fewest[b] = mini(fewest.get(b, 99), r.get("per_biome", {}).get(b, 0))
	var seeds := _waystone_test_seeds()
	check(reports.size() == WAYSTONE_SITES_SEEDS and seeds.has(TEST_SEED) and seeds.has(1) and seeds.has(-999),
		"%d graines contrôlées, dont TEST_SEED, 1 et -999" % reports.size())
	print("    (%d graines en %d ms en parallèle, la plus lente %.0f ms ; minimum par biome %s ; Mère dans le feuillage : %d)"
		% [reports.size(), Time.get_ticks_msec() - t0, slowest, fewest, leafy])


## Secours : un biome retiré à la main des sites possibles garde ses pierres
## proches, par la pente relâchée ou par la spirale (clés « ….s<n> »).
func _test_waystone_sites_rescue() -> void:
	var shape := WorldShape.new(TEST_SEED)
	var sp := shape.find_spawn_point()
	var sc := WaystoneSites.spawn_column(sp)
	var cells := WaystoneSites.all_candidates(shape, sc)
	check(WaystoneSites.plan_from(shape, sc, cells).all(func(st: Dictionary) -> bool: return not st["rescue"]),
		"TEST_SEED : aucun secours sans retrait")
	for removed: int in [Biomes.MOUNTAINS, Biomes.BEACH]:
		var name := Biomes.get_display_name(removed)
		var stripped := cells.duplicate(true)
		for cell: Vector2i in stripped:
			stripped[cell].erase(removed)
		for relax: bool in [true, false]:
			var stones := WaystoneSites.plan_from(shape, sc, stripped, relax)
			check(stones.size() <= WS.WAYSTONE_TARGET,
				"%s retirée : le secours reste dans WAYSTONE_TARGET (%d pierres)" % [name, stones.size()])
			var rescued := stones.filter(func(st: Dictionary) -> bool: return st["biome"] == removed)
			check(WaystoneSites.near_count(stones, removed) >= WS.WAYSTONE_NEAR_MIN
				and rescued.size() >= WS.WAYSTONE_NEAR_MIN and rescued.all(func(st: Dictionary) -> bool: return st["rescue"]),
				"%s retirée (pente relâchée : %s) : %d pierres de secours" % [name, relax, rescued.size()])
			for st: Dictionary in rescued:
				var problem := _waystone_site_problem(shape, sc, st, 1 if relax else 0)
				check(problem.is_empty(), "secours : %s" % problem)
				if not relax:
					var key: String = st["key"]
					check(key.begins_with(WaystoneSites.cell_key(st["cell"]) + WS.WAYSTONE_RESCUE_SUFFIX),
						"spirale : clé de secours (%s)" % key)
					for other: Dictionary in stones:
						var p: Vector3i = st["pos"]
						var q: Vector3i = other["pos"]
						if other != st:
							check(Vector2(p.x - q.x, p.z - q.z).length() > WS.WAYSTONE_CELL / 2.0,
								"spirale : %s trop près de %s" % [key, other["key"]])
			for b: int in Biomes.LAND:
				check(WaystoneSites.near_count(stones, b) >= WS.WAYSTONE_NEAR_MIN,
					"%s retirée : %s garde ses pierres proches" % [name, Biomes.get_display_name(b)])
	var keys := {}
	for st: Dictionary in WaystoneSites.plan_from(shape, sc, {}, false):
		keys[st["key"]] = true
	check(keys.size() == Biomes.LAND.size() * WS.WAYSTONE_NEAR_MIN, "aucun site connu : la spirale trouve tout (%d)" % keys.size())


## Pierre-Mère et zone floue : bornes des constantes (zones de base, cibles
## du test réseau), forme, zone floue stable qui contient la pierre.
func _test_waystone_mother_and_hint() -> void:
	var net_peer: GDScript = load("res://tests/net_peer.gd")
	var unknown_offset: Vector3i = net_peer.get_script_constant_map()["UNKNOWN_OFFSET"]
	check(WS.MOTHER_FALLBACK_MAX + WS.MOTHER_GUARD_HALF <= WS.BASE_SPAWN_CLEARANCE,
		"la Mère et sa zone ne touchent aucune zone de base")
	check(WS.MOTHER_RING_MIN - WS.MOTHER_GUARD_HALF > maxi(absi(unknown_offset.x), absi(unknown_offset.z))
		and WS.MOTHER_RING_MIN - WS.MOTHER_GUARD_HALF > 1, "la zone de la Mère évite les cibles du test réseau")
	check(WS.MOTHER_RING_MIN <= WS.MOTHER_RING_MAX and WS.MOTHER_RING_MAX <= WS.MOTHER_FALLBACK_MAX, "anneaux ordonnés")
	var socle := 0
	for o: Vector3i in WS.MOTHER_SHAPE:
		check(absi(o.x) <= 1 and absi(o.z) <= 1 and o.y >= 0, "forme de la Mère : %s dans le socle 3 × 3" % o)
		if o.y == 0:
			socle += 1
	var heart: Vector3i = WS.MOTHER_SHAPE[WS.MOTHER_SHAPE.size() - 1]
	check(socle == 9 and heart == Vector3i(0, 3, 0), "socle 3 × 3, cœur en dernier, au-dessus du centre")
	check(WS.WAYSTONE_SPAWN_CLEARANCE > WS.MOTHER_FALLBACK_MAX + WS.MOTHER_GUARD_HALF + WS.WAYSTONE_GUARD_HALF,
		"les pierres de chemin restent loin de la Mère")
	check(WS.WAYSTONE_SALT == 12 and WaystoneSites.salt_seed(TEST_SEED) == WorldShape.derive_seed(TEST_SEED, 12)
		and WaystoneSites.salt_seed(TEST_SEED) != WorldShape.new(TEST_SEED).tree_seed, "sel propre aux pierres")
	check(WaystoneSites.cell_key(Vector2i(3, 5)) == "waystone:stone.3_5", "clé d'une pierre : son carré")
	check(WaystoneSites.biome_key(Biomes.MARSH) == "waystone:marsh" and WS.MOTHER_KEY == "waystone:mother", "clés texte")
	check(not WaystoneSites.offerings_for(Biomes.BEACH).has("waystone:sand")
		and str(WaystoneSites.offerings_for(Biomes.FOREST)) == str(["waystone:clay", "waystone:glowmoss", "waystone:coal_ore", "waystone:sand"])
		and WaystoneSites.offerings_for(Biomes.MARSH).has("waystone:log"),
		"offrandes : les ressources des autres biomes (bois = tronc)")
	check(WaystoneSites.amount_of(1, "waystone:stone.1_1", "waystone:glowmoss", Vector2i(4, 4)) == 4
		and WaystoneSites.amount_of(1, "waystone:stone.1_1", "waystone:clay", Vector2i(9, 20)) == 8
		and WaystoneSites.amount_of(1, "waystone:stone.1_1", "waystone:clay", Vector2i(0, 1)) == 4,
		"quantité toujours dans [4, 8], jamais sous 4")
	# Zone floue : la pierre est dedans, jamais au milieu, toujours au même endroit.
	var shape := WorldShape.new(TEST_SEED)
	var stones := WaystoneSites.plan(shape, shape.find_spawn_point())
	var dirs := {}
	for st: Dictionary in stones:
		var p: Vector3i = st["pos"]
		var c := WaystoneSites.hint_center(TEST_SEED, st["key"], p)
		var d := c.distance_to(Vector2(p.x + 0.5, p.z + 0.5))
		check(d < WS.WAYSTONE_HINT_RADIUS and d <= WS.WAYSTONE_HINT_OFFSET * WS.WAYSTONE_HINT_RADIUS + 0.01
			and d >= WS.WAYSTONE_HINT_OFFSET_MIN * WS.WAYSTONE_HINT_RADIUS - 0.01,
			"zone floue de %s : pierre à %.1f du centre" % [st["key"], d])
		check(WaystoneSites.hint_center(TEST_SEED, st["key"], p) == c, "zone floue stable")
		dirs[snappedf((c - Vector2(p.x + 0.5, p.z + 0.5)).angle(), 0.1)] = true
	check(dirs.size() > stones.size() / 2, "zones floues décalées dans des directions variées (%d)" % dirs.size())
	check(WaystoneSites.hint_center(TEST_SEED + 1, "waystone:stone.3_5", Vector3i(800, 70, 1300))
		!= WaystoneSites.hint_center(TEST_SEED, "waystone:stone.3_5", Vector3i(800, 70, 1300)), "zone floue : dépend de la seed")


# --- Bêtes : données et troupeaux tirés de la seed (jalon 10, étape 1) ---------------

## Graines du contrôle des troupeaux (les mêmes que les pierres ; 50 avec
## tools/herd_sites_check.gd).
static func _herd_test_seeds(count := HERD_SITES_SEEDS) -> Array[int]:
	return _waystone_test_seeds(count)


## Problème d'un troupeau (texte vide s'il n'y en a pas), vérifié avec
## WorldShape.block_at, la vérité du terrain : espèce, cellule, bord, contrée,
## taille, laisse, départ, sol, eau, pente, place pour le corps.
static func _herd_problem(shape: WorldShape, sc: Vector2i, h: Dictionary, reg: Dictionary) -> String:
	var a: Vector3i = h["anchor"]
	var at := "%s (%s) en %s" % [h["key"], h["species"], a]
	var def := Animals.species(h["species"], reg)
	if not def["known"]:
		return "%s : espèce inconnue" % at
	var p := Vector2i(a.x, a.z)
	if not HerdSites.inside_margin(p):
		return "%s : au bord du monde" % at
	if h["cell"] != HerdSites.cell_of(a.x, a.z) or h["key"] != HerdSites.cell_key(h["cell"]):
		return "%s : hors de sa cellule %s" % [at, h["cell"]]
	var col := shape.column(a.x, a.z)
	var region := Journal.region_of(col.y, shape.continentalness(a.x, a.z), float(col.x), col.x)
	if region != h["region"] or not (def["regions"] as Array).has(region):
		return "%s : contrée %s (notée %s)" % [at, region, h["region"]]
	var range_n: Vector2i = def["herd"]
	if h["size"] < range_n.x or h["size"] > range_n.y:
		return "%s : %d bêtes" % [at, h["size"]]
	var leash: int = mini(def["radius"], WS.ANIMAL_WELCOME_LEASH) if h["welcome"] else def["radius"]
	if h["leash"] != leash:
		return "%s : laisse %d" % [at, h["leash"]]
	var cheb := HerdSites.chebyshev(p, sc)
	var dist := Vector2(a.x - sc.x, a.z - sc.y).length()
	if absf(dist - float(h["distance"])) > 0.01:
		return "%s : distance %.1f (notée %.1f)" % [at, dist, h["distance"]]
	if not h["welcome"] and cheb <= WS.ANIMAL_SPAWN_CLEARANCE:
		return "%s : ancre ordinaire à %d (Tchebychev) du départ" % [at, cheb]
	if h["welcome"] and (cheb <= WS.ANIMAL_SPAWN_KEEP_OUT or dist > WS.ANIMAL_WELCOME_FALLBACK_MAX + 1
			or (not h["fallback"] and (dist < WS.ANIMAL_WELCOME_MIN - 1 or dist > WS.ANIMAL_WELCOME_MAX + 1))):
		return "%s : troupeau d'accueil à %.1f du départ" % [at, dist]
	if def["moves"] == "swim":
		if a.y != WS.SEA_LEVEL - WS.ANIMAL_SWIM_DROP:
			return "%s : nage à y=%d" % [at, a.y]
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				for k in range(1, WS.ANIMAL_SWIM_MIN_DEPTH + 1):
					if shape.block_at(a.x + dx, WS.SEA_LEVEL - k, a.z + dz) != Blocks.WATER:
						return "%s : moins de %d blocs d'eau" % [at, WS.ANIMAL_SWIM_MIN_DEPTH]
		return ""
	return _herd_spot_problem(shape, at, def, a, true)


## Problème d'une place au sol (ancre ou place de réveil) d'une bête qui ne
## nage pas : sol plein d'origine, ni tronc ni feuillage, eau qui convient à
## l'allure, corps libre ; `slope` : pente des 8 voisines aussi.
static func _herd_spot_problem(shape: WorldShape, at: String, def: Dictionary, a: Vector3i, slope: bool) -> String:
	if a.y != shape.surface_height(a.x, a.z):
		return "%s : pieds en %d, sol en %d" % [at, a.y, shape.surface_height(a.x, a.z)]
	var ground := shape.block_at(a.x, a.y - 1, a.z)
	if not Blocks.is_solid(ground) or ground == Blocks.LOG or ground == Blocks.LEAVES:
		return "%s : sol %s" % [at, Blocks.text_key(ground)]
	var water := 0
	for k in Animals.body_blocks(def):
		var b := shape.block_at(a.x, a.y + k, a.z)
		if b == Blocks.WATER:
			water += 1
		elif b != Blocks.AIR:
			return "%s : %s dans le corps (y=%d)" % [at, Blocks.text_key(b), a.y + k]
	var depth := 0
	while shape.block_at(a.x, a.y + depth, a.z) == Blocks.WATER:
		depth += 1
	if def["moves"] == "wade" and depth > WS.ANIMAL_WADE_MAX_DEPTH:
		return "%s : %d blocs d'eau pour une bête qui patauge" % [at, depth]
	if def["moves"] != "wade" and depth > 0:
		return "%s : dans l'eau" % at
	if slope:
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if absi(shape.surface_height(a.x + dx, a.z + dz) - a.y) > WS.ANIMAL_MAX_SLOPE:
					return "%s : pente vers (%d, %d)" % [at, dx, dz]
	return ""


## Calcule et contrôle les troupeaux de la graine report["seed"] avec le
## registre report["registry"] (dans un fil : aucun check ici ; chaque critère
## reçoit un texte, vide s'il est respecté).
static func _herd_seed_report(report: Dictionary) -> void:
	var s: int = report["seed"]
	var reg: Dictionary = report["registry"]
	var shape := WorldShape.new(s)
	var sp := shape.find_spawn_point()
	var sc := HerdSites.spawn_column(sp)
	var t0 := Time.get_ticks_usec()
	var herds := HerdSites.all_herds(shape, sp, reg)
	report["ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	var errors := {}
	var per := {}
	var nearest := {}
	var bad := ""
	var keys := {}
	var welcome := {}
	for h: Dictionary in herds:
		per[h["region"]] = per.get(h["region"], 0) + 1
		nearest[h["region"]] = minf(nearest.get(h["region"], INF), h["distance"])
		if keys.has(h["key"]) and bad.is_empty():
			bad = "deux troupeaux dans la cellule %s" % h["key"]
		keys[h["key"]] = true
		if h["welcome"]:
			welcome = h
		var problem := _herd_problem(shape, sc, h, reg)
		if not problem.is_empty() and bad.is_empty():
			bad = problem
	errors["troupeaux"] = bad
	report["count"] = herds.size()
	report["per_region"] = per
	report["nearest"] = nearest
	# Troupeau d'accueil : le même par welcome_herd, à sa cellule, doux si
	# possible ; au réveil (quatre jours), une bête au moins à
	# ANIMAL_WELCOME_SEEN ou moins du départ, aucune dans la garde du départ,
	# toutes dans la laisse et sur une place valable.
	var w := HerdSites.welcome_herd(shape, sp, reg)
	report["welcome"] = w
	var wbad := ""
	if w.is_empty():
		wbad = "aucun troupeau d'accueil"
	elif w != welcome:
		wbad = "welcome_herd diffère du troupeau d'accueil de all_herds"
	elif HerdSites.herd_in_cell(shape, sp, w["cell"].x, w["cell"].y, reg, w) != w \
			or HerdSites.herd_in_cell(shape, sp, w["cell"].x, w["cell"].y, reg) != w:
		wbad = "herd_in_cell ne rend pas le troupeau d'accueil à sa cellule"
	report["seen"] = false
	var min_cheb := 1 << 30
	if wbad.is_empty():
		var def := Animals.species(w["species"], reg)
		var a: Vector3i = w["anchor"]
		var seen_all := true
		for day in 4:
			var seen := false
			for rank in w["size"]:
				var spot := HerdSites.wake_spot(shape, sp, w, rank, day, reg)
				var q := Vector2i(spot.x, spot.z)
				min_cheb = mini(min_cheb, HerdSites.chebyshev(q, sc))
				if Vector2(spot.x - sp.x, spot.z - sp.z).length() <= WS.ANIMAL_WELCOME_SEEN:
					seen = true
				var off := q - Vector2i(a.x, a.z)
				if off.length_squared() > w["leash"] * w["leash"]:
					wbad = "bête %d hors de la laisse (%s)" % [rank, off]
				var at := "%s/%d le jour %d en %s" % [w["key"], rank, day, spot]
				var problem := "" if def["moves"] == "swim" else _herd_spot_problem(shape, at, def, spot, false)
				if not problem.is_empty():
					wbad = problem
			seen_all = seen_all and seen
		report["seen"] = seen_all
		if min_cheb <= WS.ANIMAL_SPAWN_KEEP_OUT:
			wbad = "une bête à %d (Tchebychev) du départ" % min_cheb
	report["min_cheb"] = min_cheb
	errors["accueil"] = wbad
	report["errors"] = errors


## Données : le fichier du jeu de base (complet, sans avertissement, les huit
## bêtes du plan), puis un fichier faux (défauts et avertissements), des
## fichiers illisibles ou absents (registre vide, aucun troupeau), le
## registre figé et les espèces inconnues.
func _test_animals_data() -> void:
	var warnings: Array = []
	var reg := Animals.load_path(WS.ANIMALS_CONTENT_PATH, warnings)
	check(warnings.is_empty(), "animals.json sans avertissement : %s" % [warnings])
	# Contrée, tempérament, allure, corps, troupeau, présent (jours), heures : §3.1.
	var expected := {
		"waystone:moss_deer": [["waystone:forest"], "waystone:shy", "walk", "waystone:quadruped", Vector2i(2, 4), "waystone:shed_antler", 3, "day"],
		"waystone:bustard": [["waystone:plains"], "waystone:curious", "walk", "waystone:walker_bird", Vector2i(3, 6), "waystone:egg", 1, "day"],
		"waystone:glow_frog": [["waystone:marsh"], "waystone:placid", "wade", "waystone:hopper", Vector2i(3, 6), "", 0, "night"],
		"waystone:crest_goat": [["waystone:mountains"], "waystone:curious", "walk", "waystone:quadruped", Vector2i(2, 5), "waystone:fleece", 2, "always"],
		"waystone:sand_crab": [["waystone:beach"], "waystone:placid", "walk", "waystone:crawler", Vector2i(2, 5), "waystone:crab_shell", 2, "always"],
		"waystone:tern": [["waystone:islets"], "waystone:shy", "walk", "waystone:walker_bird", Vector2i(3, 6), "waystone:feather", 1, "day"],
		"waystone:ptarmigan": [["waystone:peaks", "waystone:mountains"], "waystone:shy", "walk", "waystone:walker_bird", Vector2i(2, 3), "waystone:feather", 2, "day"],
		"waystone:porpoise": [["waystone:open_sea"], "waystone:curious", "swim", "waystone:swimmer", Vector2i(2, 4), "", 0, "always"],
	}
	check(Animals.keys(reg) == Animals.keys(expected), "les huit bêtes du plan : %s" % [Animals.keys(reg)])
	var regions := {}
	var names := {}
	for key in Animals.keys(reg):
		var d: Dictionary = reg[key]
		check(Animals.is_namespaced(key) and key.begins_with(WS.BASE_NAMESPACE) and d["key"] == key, "%s : clé avec espace de noms" % key)
		check(not names.has(d["name"]) and not (d["name"] as String).is_empty() and d["name"] != CarnetContent.generic_name(key),
			"%s : nom propre et unique (%s)" % [key, d["name"]])
		names[d["name"]] = true
		check(d["key_hash"] == HerdSites.key_hash(key) and d["known"], "%s : hachage de la clé" % key)
		for r: String in d["regions"]:
			check(Animals.known_regions().has(r), "%s : contrée connue %s" % [key, r])
			regions[r] = true
		check(WS.ANIMAL_TEMPERS.has(d["temper"]) and WS.ANIMAL_MOVES.has(d["moves"]) and WS.ANIMAL_BODIES.has(d["body"])
			and WS.ANIMAL_ACTIVE.has(d["active"]), "%s : tempérament, allure, corps et heures connus" % key)
		var herd: Vector2i = d["herd"]
		check(herd.x >= 1 and herd.x <= herd.y and herd.y <= WS.ANIMAL_HERD_MAX, "%s : troupeau %s" % [key, herd])
		check(d["density"] > 0 and d["density"] <= WS.ANIMAL_DENSITY_MAX, "%s : densité %d" % [key, d["density"]])
		check(d["radius"] >= WS.ANIMAL_RADIUS_MIN and d["radius"] <= WS.ANIMAL_RADIUS_MAX, "%s : laisse %d" % [key, d["radius"]])
		var size: Vector3 = d["size"]
		check(size.x > 0.0 and size.y > 0.0 and size.z > 0.0, "%s : taille %s" % [key, size])
		var speed: Dictionary = d["speed"]
		check(speed["walk"] >= WS.ANIMAL_SPEED_MIN and speed["run"] > speed["walk"] and speed["run"] < WS.PLAYER_SPRINT_SPEED,
			"%s : vitesses %s (la fuite reste plus lente que la course du Passeur)" % [key, speed])
		var gift: Dictionary = d["gift"]
		if not gift.is_empty():
			check(gift["days"] >= 1 and gift["days"] <= WS.ANIMAL_GIFT_DAYS_MAX and gift["n"] >= 1
				and Animals.is_namespaced(gift["item"]), "%s : présent %s" % [key, gift])
		var look: Dictionary = d["look"]
		var gf: String = look["gift_feature"]
		check(gf.is_empty() or (look["features"] as Array).has(gf), "%s : élément du présent dans les éléments" % key)
		check(gf.is_empty() == gift.is_empty(), "%s : élément du présent seulement avec un présent" % key)
		check(not (look["features"] as Array).is_empty(), "%s : au moins un élément dessiné" % key)
		var e: Array = expected.get(key, [])
		if e.is_empty():
			continue
		check(d["regions"] == e[0] and d["temper"] == e[1] and d["moves"] == e[2] and d["body"] == e[3] and d["herd"] == e[4]
			and gift.get("item", "") == e[5] and gift.get("days", 0) == e[6] and d["active"] == e[7], "%s : comme au plan (§3.1)" % key)
		# La lueur est un réglage (seule la rainette en a un), jamais un « si c'est la rainette ».
		check((look["glow"] as Dictionary).is_empty() == (key != "waystone:glow_frog"), "%s : lueur" % key)
	for r in Animals.known_regions():
		check(regions.has(r), "une bête au moins dans la contrée %s" % r)
	check(Animals.for_region("waystone:mountains", reg).map(func(d: Dictionary) -> String: return d["key"])
		== ["waystone:crest_goat", "waystone:ptarmigan"], "espèces d'une contrée, par clé")
	check(Animals.body_blocks(reg["waystone:moss_deer"]) == 2 and Animals.body_blocks(reg["waystone:sand_crab"]) == 1,
		"place du corps : deux blocs pour le daguet, un pour le crabe")
	check(Animals.is_gentle(reg["waystone:bustard"]) and Animals.is_gentle(reg["waystone:sand_crab"])
		and not Animals.is_gentle(reg["waystone:moss_deer"]), "curieux et placides sont doux")
	# L'ordre du fichier ne compte pas.
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WS.ANIMALS_CONTENT_PATH))
	var species: Dictionary = raw["species"]
	var reversed := {}
	var src_keys: Array = species.keys()
	src_keys.reverse()
	for k: String in src_keys:
		reversed[k] = species[k]
	raw["species"] = reversed
	check(Animals.parse(JSON.stringify(raw), []) == reg, "fichier dans un autre ordre : même registre")

	# Fichier faux : chaque valeur inconnue ou mal formée prend son défaut,
	# avec un avertissement ; espèces sans espace de noms ou mal formées ignorées.
	var odd_text := '{"version": 1, "species": {' \
		+ '"pack:odd": {"name": 3, "regions": ["waystone:forest", "pack:caves", 7], "density": 5000, "herd": [9, 0],' \
		+ ' "radius": 99, "temper": "pack:grumpy", "senses": {"flee": 80, "bump": 40}, "active": "dusk", "moves": "fly",' \
		+ ' "speed": {"walk": 0, "run": "vite"}, "size": [0, 1, 2], "gift": {"item": "pas une clé", "n": 2},' \
		+ ' "likes": ["pack:moss", 4], "body": "pack:dragon", "look": {"coat": "pas une couleur", "proportions": {"legs": 9},' \
		+ ' "features": ["waystone:antlers", "pack:wings"], "gift_feature": "pack:wings", "glow": 3}},' \
		+ '"sans_espace": {"density": 10}, "pack:not_dict": 4, "pack:minimal": {},' \
		+ '"pack:shy": {"temper": "waystone:shy", "senses": {"flee": 20}, "gift": {"item": "pack:pearl", "n": 9, "days": 40}}}}'
	warnings.clear()
	var odd := Animals.parse(odd_text, warnings)
	check(Animals.keys(odd) == ["pack:minimal", "pack:odd", "pack:shy"], "fichier faux : espèces gardées %s" % [Animals.keys(odd)])
	check(warnings.size() >= 15, "fichier faux : un avertissement par valeur fausse (%d)" % warnings.size())
	check(not warnings.any(func(w: String) -> bool: return w.contains("pack:minimal")), "réglages absents : défauts sans avertissement")
	if odd.has("pack:odd"):
		var o: Dictionary = odd["pack:odd"]
		check(o["name"] == "Odd" and o["regions"] == ["waystone:forest"] and o["density"] == WS.ANIMAL_DENSITY_MAX
			and o["herd"] == Vector2i(1, WS.ANIMAL_HERD_MAX) and o["radius"] == WS.ANIMAL_RADIUS_MAX, "fichier faux : nom, contrées, densité, troupeau, laisse")
		check(o["temper"] == WS.ANIMAL_TEMPER_DEFAULT and o["senses"] == {"bump": WS.ANIMAL_SENSE_MAX} and o["active"] == "always"
			and o["moves"] == "walk" and o["body"] == "waystone:quadruped", "fichier faux : tempérament, sens, heures, allure, corps par défaut")
		check(is_equal_approx(o["speed"]["walk"], WS.ANIMAL_SPEED_MIN) and is_equal_approx(o["speed"]["run"], WS.ANIMAL_RUN_SPEED_DEFAULT)
			and o["size"] == Vector3(WS.ANIMAL_SIZE_MIN, 1.0, 2.0), "fichier faux : vitesses et taille bornées")
		check((o["gift"] as Dictionary).is_empty() and o["likes"] == ["pack:moss"], "fichier faux : présent illisible, goûts gardés")
		var look: Dictionary = o["look"]
		check(look["coat"] == WS.ANIMAL_COLOR_DEFAULT and is_equal_approx(look["proportions"]["legs"], WS.ANIMAL_PROPORTION_MAX)
			and look["features"] == ["waystone:antlers"] and look["gift_feature"] == "" and (look["glow"] as Dictionary).is_empty(),
			"fichier faux : couleur, proportions, éléments inconnus ignorés")
	if odd.has("pack:minimal"):
		var m: Dictionary = odd["pack:minimal"]
		check(m["regions"].is_empty() and m["density"] == 0 and m["herd"] == Vector2i.ONE and m["radius"] == WS.ANIMAL_RADIUS_DEFAULT
			and m["size"] == WS.ANIMAL_SIZE_DEFAULT and (m["gift"] as Dictionary).is_empty() and m["name"] == "Minimal"
			and m["senses"] == WS.ANIMAL_TEMPERS[WS.ANIMAL_TEMPER_DEFAULT], "espèce vide : tous les défauts")
	if odd.has("pack:shy"):
		var sh: Dictionary = odd["pack:shy"]
		check(is_equal_approx(sh["senses"]["flee"], 20.0) and is_equal_approx(sh["senses"]["alarm"], WS.ANIMAL_TEMPERS["waystone:shy"]["alarm"])
			and sh["gift"] == {"item": "pack:pearl", "n": WS.ANIMAL_GIFT_COUNT_MAX, "days": WS.ANIMAL_GIFT_DAYS_MAX},
			"sens remplacés un à un ; présent borné")
	# Illisibles ou absents : registre vide, aucun troupeau, aucune erreur.
	for text: String in ["", "{", "[]", "{\"species\": 3}", "{\"version\": 1}"]:
		warnings.clear()
		check(Animals.parse(text, warnings).is_empty() and not warnings.is_empty(), "illisible : %s" % text)
	check(Animals.load_path("res://content/waystone/__absent.json").is_empty(), "fichier absent : registre vide")
	var shape := WorldShape.new(TEST_SEED)
	var sp := shape.find_spawn_point()
	check(HerdSites.all_herds(shape, sp, {}).is_empty() and HerdSites.welcome_herd(shape, sp, {}).is_empty()
		and HerdSites.herd_in_cell(shape, sp, 16, 16, {}).is_empty() and HerdSites.herds_near(shape, sp, sp, 500.0, {}).is_empty()
		and HerdSites.ordinary_herd(shape, sp, Vector2i(16, 16), {}).is_empty(), "registre vide : aucun troupeau")
	# Registre du jeu : lu une fois, figé jusque dans les réglages.
	var game := Animals.registry()
	check(is_same(game, Animals.registry()) and game == reg, "registre du jeu : lu une fois, le même à chaque appel")
	check(game.is_read_only() and (game["waystone:moss_deer"] as Dictionary).is_read_only()
		and (game["waystone:moss_deer"]["look"] as Dictionary).is_read_only()
		and (game["waystone:moss_deer"]["look"]["features"] as Array).is_read_only(), "registre figé, jusque dans les réglages")
	# Espèce inconnue (pack absent) : jamais une erreur, définition neutre.
	var unknown := Animals.species("pack:absent")
	check(not Animals.is_known("pack:absent") and Animals.is_known("waystone:tern") and not unknown["known"]
		and unknown["name"] == "Absent" and unknown["body"] == WS.ANIMAL_BODIES[0] and unknown["regions"].is_empty()
		and unknown["density"] == 0, "espèce inconnue : neutre, sans troupeau")
	check(Animals.species("waystone:tern")["name"] == "Sterne des îlots", "espèce connue")
	# Définition neutre faite une fois par clé, figée comme le registre, la
	# même depuis plusieurs fils ; au plus WS.ANIMAL_UNKNOWN_CACHE_MAX clés.
	check(is_same(Animals.species("pack:absent"), unknown) and is_same(Animals.unknown_species("pack:absent"), unknown)
		and unknown.is_read_only() and (unknown["look"] as Dictionary).is_read_only()
		and (unknown["look"]["features"] as Array).is_read_only() and (unknown["regions"] as Array).is_read_only(),
		"espèce inconnue : définition gardée, figée jusque dans les réglages")
	var threads := {}
	var mutex := Mutex.new()
	var ask := func(i: int) -> void:
		var got: Array = []
		for k in 40:
			got.append(Animals.species("pack:fil_%d" % (k % 10)))
		mutex.lock()
		threads[i] = got
		mutex.unlock()
	var unknown_task := WorkerThreadPool.add_group_task(ask, 8)
	WorkerThreadPool.wait_for_group_task_completion(unknown_task)
	var threads_ok := threads.size() == 8
	for i: int in threads:
		for k in 40:
			var got: Dictionary = threads[i][k]
			threads_ok = threads_ok and is_same(got, Animals.species("pack:fil_%d" % (k % 10))) and got.is_read_only() \
				and not got["known"] and got["key"] == "pack:fil_%d" % (k % 10)
	check(threads_ok, "espèces inconnues demandées depuis plusieurs fils : une seule définition par clé")
	for k in WS.ANIMAL_UNKNOWN_CACHE_MAX + 5:
		Animals.species("pack:beaucoup_%d" % k)
	check(Animals._unknown.size() <= WS.ANIMAL_UNKNOWN_CACHE_MAX and not Animals.species("pack:absent")["known"]
		and Animals.species("pack:absent") == unknown, "espèces inconnues gardées : au plus %d clés" % WS.ANIMAL_UNKNOWN_CACHE_MAX)


## Troupeaux purs : FNV-1a figé, mêmes troupeaux à chaque appel, d'une
## WorldShape à l'autre et dans un autre fil ; valeurs figées pour la seed
## 123 ; banc ; tirage par rendez-vous (registre réordonné, espèce ajoutée ou
## retirée) ; places de réveil dans la laisse.
func _test_herd_sites_pure() -> void:
	# FNV-1a 32 bits (référence : « a » → 0xe40c292c), UTF-8 compris.
	check(HerdSites.key_hash("") == 0x811C9DC5 and HerdSites.key_hash("a") == 0xE40C292C, "FNV-1a 32 bits conforme")
	check(HerdSites.key_hash("waystone:moss_deer") == 2311470728 and HerdSites.key_hash("waystone:porpoise") == 4192139998
		and HerdSites.key_hash("waystone:chèvre") == 3919846456, "valeurs figées de key_hash")
	check(HerdSites.cell_key(Vector2i(12, 30)) == "waystone:herd.12_30" and HerdSites.beast_key("waystone:herd.12_30", 2)
		== "waystone:herd.12_30/2", "clés d'un troupeau et d'une bête")
	check(HerdSites.cells_per_side() == 32 and HerdSites.cells_per_side() * WS.ANIMAL_CELL == WS.WORLD_SIZE, "1 024 cellules")
	for cell: Vector2i in [Vector2i(0, 0), Vector2i(16, 7), Vector2i(31, 31)]:
		var cands := HerdSites.candidates(TEST_SEED, cell)
		check(cands.size() == WS.ANIMAL_SITE_TRIES and cands == HerdSites.candidates(TEST_SEED, cell), "candidates de %s" % cell)
		for p in cands:
			var lp := p - cell * WS.ANIMAL_CELL
			check(lp.x >= WS.ANIMAL_CELL_MARGIN and lp.y >= WS.ANIMAL_CELL_MARGIN and lp.x < WS.ANIMAL_CELL - WS.ANIMAL_CELL_MARGIN
				and lp.y < WS.ANIMAL_CELL - WS.ANIMAL_CELL_MARGIN, "candidate %s à la marge de sa cellule" % p)
	var reg := Animals.registry()
	var a := WorldShape.new(TEST_SEED)
	var b := WorldShape.new(TEST_SEED)
	var sp := a.find_spawn_point()
	var t0 := Time.get_ticks_usec()
	var herds_a := HerdSites.all_herds(a, sp)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	check(not herds_a.is_empty() and HerdSites.all_herds(b, sp) == herds_a and HerdSites.all_herds(a, sp, reg) == herds_a,
		"deux WorldShape, deux appels : mêmes troupeaux")
	var out := {}
	var task := WorkerThreadPool.add_task(func() -> void: out["herds"] = HerdSites.all_herds(WorldShape.new(TEST_SEED), sp, reg))
	WorkerThreadPool.wait_for_task_completion(task)
	check(out.get("herds") == herds_a, "dans un autre fil : mêmes troupeaux")
	check(HerdSites.all_herds(WorldShape.new(TEST_SEED + 1), sp) != herds_a, "autre seed : autres troupeaux")
	var near := HerdSites.herds_near(a, sp, sp, 300.0)
	var expect_near := herds_a.filter(func(h: Dictionary) -> bool:
		return Vector2(h["anchor"].x - sp.x, h["anchor"].z - sp.z).length() <= 300.0)
	check(near.size() == expect_near.size() and near.all(func(h: Dictionary) -> bool: return expect_near.has(h)),
		"troupeaux proches : ceux de all_herds à 300 blocs (%d)" % near.size())
	var sorted_ok := true
	for i in range(1, near.size()):
		var d0 := Vector2(near[i - 1]["anchor"].x - sp.x, near[i - 1]["anchor"].z - sp.z).length()
		var d1 := Vector2(near[i]["anchor"].x - sp.x, near[i]["anchor"].z - sp.z).length()
		sorted_ok = sorted_ok and d0 <= d1
	check(sorted_ok, "troupeaux proches : du plus proche au plus loin")
	print("    (troupeaux de TEST_SEED : %d en %.0f ms)" % [herds_a.size(), ms])
	check(ms < HERD_SITES_BENCH_MAX_MS, "troupeaux trop lents : %.0f ms" % ms)
	# Valeurs figées pour la seed 123 (tout changement de l'algorithme ou des
	# données les change : les troupeaux ne sont pas sauvegardés, ils
	# bougeraient dans les mondes existants).
	var s123 := WorldShape.new(123)
	var sp123 := s123.find_spawn_point()
	var frozen: Array = []
	for cell: Vector2i in HERD_FROZEN_CELLS:
		var h := HerdSites.herd_in_cell(s123, sp123, cell.x, cell.y)
		frozen.append([h.get("key"), h.get("species"), h.get("anchor"), h.get("size")])
	var w := HerdSites.welcome_herd(s123, sp123)
	frozen.append([w.get("key"), w.get("species"), w.get("anchor"), w.get("size")])
	print("    (troupeaux figés de la seed 123 : %s)" % [frozen])
	check(str(frozen) == HERD_FROZEN_123, "valeurs figées de la seed 123 : %s" % [frozen])

	# Rendez-vous : l'ordre du registre ne compte pas ; une espèce ajoutée ne
	# change que les cellules qu'elle prend, une espèce retirée que celles
	# qu'elle avait (troupeaux ordinaires des 1 024 cellules). L'espèce
	# ajoutée qui nage (forêt, plaine, marais) gagne souvent le tirage sans
	# pouvoir s'ancrer sur la terre : la suivante du tirage garde la cellule
	# (avec une gagnante fixée avant l'ancre, la cellule changerait).
	var reordered := {}
	var keys := Animals.keys(reg)
	keys.reverse()
	for k in keys:
		reordered[k] = reg[k]
	var added := reg.duplicate()
	added["test:hare"] = Animals.species_def("test:hare", {"regions": ["waystone:forest", "waystone:plains"], "density": 600,
		"temper": "waystone:curious", "herd": [2, 3], "size": [0.4, 0.5, 0.6]}, [])
	var swim_added := reg.duplicate()
	swim_added["test:newt"] = Animals.species_def("test:newt", {"regions": ["waystone:forest", "waystone:plains",
		"waystone:marsh"], "density": WS.ANIMAL_DENSITY_MAX, "temper": "waystone:curious", "herd": [2, 3], "moves": "swim"}, [])
	var swim_regions := HerdSites.by_region(swim_added)
	var removed := reg.duplicate()
	removed.erase("waystone:moss_deer")
	var base := _ordinary_herds(a, sp, reg)
	var same := 0
	var won := 0
	var lost := 0
	var outranked := 0
	var bad_add := ""
	var bad_swim := ""
	var bad_remove := ""
	var other := _ordinary_herds(a, sp, reordered)
	var with_hare := _ordinary_herds(a, sp, added)
	var with_newt := _ordinary_herds(a, sp, swim_added)
	var without_deer := _ordinary_herds(a, sp, removed)
	var n := HerdSites.cells_per_side()
	for i in base.size():
		if other[i] == base[i]:
			same += 1
		if with_hare[i] != base[i]:
			if with_hare[i].get("species") == "test:hare":
				won += 1
			elif bad_add.is_empty():
				bad_add = "%s : %s → %s" % [i, base[i].get("species"), with_hare[i].get("species")]
		if with_newt[i] != base[i]:
			if with_newt[i].get("species") != "test:newt" and bad_swim.is_empty():
				bad_swim = "%s : %s → %s" % [i, base[i].get("species"), with_newt[i].get("species")]
		elif not base[i].is_empty() and swim_regions.has(base[i]["region"]):
			var ranked := HerdSites.claimants(HerdSites.cell_hash(TEST_SEED, Vector2i(i % n, i / n)),
				swim_regions[base[i]["region"]])
			if ranked[0]["key"] == "test:newt":
				outranked += 1
		if without_deer[i] != base[i]:
			if base[i].get("species") == "waystone:moss_deer":
				lost += 1
			elif bad_remove.is_empty():
				bad_remove = "%s : %s → %s" % [i, base[i].get("species"), without_deer[i].get("species")]
	check(base.size() == 1024 and same == base.size(), "registre réordonné : les %d cellules identiques (%d)" % [base.size(), same])
	check(bad_add.is_empty() and won > 0, "espèce ajoutée : seules changent les %d cellules qu'elle prend %s" % [won, bad_add])
	check(bad_swim.is_empty() and outranked > 0, ("espèce ajoutée qui nage : aucune autre cellule ne change, même les %d où"
		+ " elle gagne le tirage sans pouvoir s'ancrer %s") % [outranked, bad_swim])
	check(bad_remove.is_empty() and lost > 0, "espèce retirée : seules changent les %d cellules qu'elle avait %s" % [lost, bad_remove])

	# Places de réveil : dans le disque de la laisse, entiers, le jour compte.
	var moved := 0
	for leash in [0, 1, 4, WS.ANIMAL_WELCOME_LEASH, WS.ANIMAL_RADIUS_MAX]:
		for rank in 6:
			for day in 5:
				var off := HerdSites.scatter(TEST_SEED, "waystone:herd.3_4", rank, day, leash)
				check(off.length_squared() <= leash * leash, "place de réveil dans la laisse %d : %s" % [leash, off])
				check(off == HerdSites.scatter(TEST_SEED, "waystone:herd.3_4", rank, day, leash), "place de réveil stable")
				if off != HerdSites.scatter(TEST_SEED, "waystone:herd.3_4", rank, day + 1, leash):
					moved += 1
	check(moved > 60, "d'un jour à l'autre, le troupeau change de place (%d)" % moved)


## Troupeaux ordinaires des 1 024 cellules (ligne par ligne), {} sans troupeau.
static func _ordinary_herds(shape: WorldShape, spawn: Vector3, reg: Dictionary) -> Array:
	var out: Array = []
	for cz in HerdSites.cells_per_side():
		for cx in HerdSites.cells_per_side():
			out.append(HerdSites.ordinary_herd(shape, spawn, Vector2i(cx, cz), reg))
	return out


## Les troupeaux sur HERD_SITES_SEEDS graines, calculés en parallèle.
func _test_herd_sites_seeds() -> void:
	var reg := Animals.registry()
	var reports: Array = []
	for s in _herd_test_seeds():
		reports.append({"seed": s, "registry": reg})
	var t0 := Time.get_ticks_msec()
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void: _herd_seed_report(reports[i]), reports.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	var slowest := 0.0
	var fewest := {}
	var welcome_far := 0.0
	for r: Dictionary in reports:
		slowest = maxf(slowest, r.get("ms", 0.0))
		var errors: Dictionary = r.get("errors", {"calcul": "rien calculé"})
		for crit: String in errors:
			check((errors[crit] as String).is_empty(), "seed %d, %s : %s" % [r["seed"], crit, errors[crit]])
		var w: Dictionary = r.get("welcome", {})
		check(r.get("seen", false) and not w.get("fallback", true), "seed %d : troupeau d'accueil vu dès l'arrivée (%s)"
			% [r["seed"], w.get("anchor")])
		check(Animals.is_gentle(Animals.species(w.get("species", ""), reg)), "seed %d : troupeau d'accueil doux (%s)"
			% [r["seed"], w.get("species")])
		welcome_far = maxf(welcome_far, w.get("distance", 0.0))
		check(r.get("count", 0) >= 200 and r.get("count", 0) <= 600, "seed %d : %d troupeaux" % [r["seed"], r.get("count", 0)])
		for region: String in WS.JOURNAL_LAND_REGIONS:
			fewest[region] = mini(fewest.get(region, 1 << 30), r.get("per_region", {}).get(region, 0))
	for region: String in WS.JOURNAL_LAND_REGIONS:
		check(fewest[region] > 0, "chaque contrée terrestre a des troupeaux (%s : au moins %d)" % [region, fewest[region]])
	check(reports.size() == HERD_SITES_SEEDS, "%d graines contrôlées" % reports.size())
	print("    (%d graines en %d ms en parallèle, la plus lente %.0f ms ; minimum par contrée %s ; accueil au plus à %.1f)"
		% [reports.size(), Time.get_ticks_msec() - t0, slowest, fewest, welcome_far])


## Points des anneaux du troupeau d'accueil (welcome_herd) dans l'ordre où
## ils sont essayés, de WS.ANIMAL_WELCOME_MIN à WS.ANIMAL_WELCOME_FALLBACK_MAX :
## colonne → [rang, rayon] (premier passage).
static func _welcome_ring_order(world_seed: int, sc: Vector2i) -> Dictionary:
	var out := {}
	var start := HerdSites.ring_start(world_seed)
	var i := 0
	var radius := WS.ANIMAL_WELCOME_MIN
	while radius <= WS.ANIMAL_WELCOME_FALLBACK_MAX:
		for p in HerdSites.ring_points(sc, radius, start):
			if not out.has(p):
				out[p] = [i, radius]
			i += 1
		radius += WS.ANIMAL_WELCOME_RING_STEP
	return out


## Monde existant (`accept` : bases, constructions, zones des pierres, vérifiées
## au réveil par le serveur) : une ancre refusée passe à la candidate suivante
## de la cellule, l'anneau du troupeau d'accueil est parcouru dans le même
## ordre ; tout le disque refusé : repli au-delà de WS.ANIMAL_WELCOME_MAX
## (« fallback »), même d'une bête craintive ; aucune espèce douce dans le
## disque : la première ancre valable d'une autre espèce.
func _test_herd_accept_and_fallback() -> void:
	var reg := Animals.registry()
	var shape := WorldShape.new(TEST_SEED)
	var sp := shape.find_spawn_point()
	var sc := HerdSites.spawn_column(sp)
	var refuse_all := func(_a: Vector3i) -> bool: return false
	var asked: Array = []
	var record := func(a: Vector3i) -> bool:
		asked.append(a)
		return true
	var refused := {"column": Vector2i(-1, -1)}
	var refuse_column := func(a: Vector3i) -> bool: return Vector2i(a.x, a.z) != refused["column"]
	# Troupeaux ordinaires : `accept` reçoit l'ancre telle qu'elle serait
	# rendue ; refusée, une candidate suivante (jamais une précédente) ; tout
	# refusé, rien.
	var moved := 0
	var gone := 0
	var bad := ""
	for cz in HerdSites.cells_per_side():
		for cx in HerdSites.cells_per_side():
			var cell := Vector2i(cx, cz)
			var h := HerdSites.ordinary_herd(shape, sp, cell, reg)
			if h.is_empty():
				continue
			var at := "%s (%s)" % [h["key"], h["species"]]
			asked.clear()
			if HerdSites.ordinary_herd(shape, sp, cell, reg, record) != h or asked != [h["anchor"]]:
				bad = "%s : tout accepté, autre troupeau ou autre ancre demandée %s" % [at, asked]
			if not HerdSites.ordinary_herd(shape, sp, cell, reg, refuse_all).is_empty():
				bad = "%s : tout refusé, un troupeau quand même" % at
			refused["column"] = Vector2i(h["anchor"].x, h["anchor"].z)
			var h2 := HerdSites.ordinary_herd(shape, sp, cell, reg, refuse_column)
			if h2.is_empty():
				gone += 1
				continue
			moved += 1
			var cands := HerdSites.candidates(TEST_SEED, cell)
			if cands.find(Vector2i(h2["anchor"].x, h2["anchor"].z)) <= cands.find(refused["column"]):
				bad = "%s : ancre refusée, puis %s, qui n'est pas une candidate suivante" % [at, h2["anchor"]]
			var problem := _herd_problem(shape, sc, h2, reg)
			if not problem.is_empty():
				bad = problem
	check(bad.is_empty() and moved > 0, "monde existant : ancre refusée, la candidate suivante (%d troupeaux déplacés, %d sans place) %s"
		% [moved, gone, bad])

	# Troupeau d'accueil : l'anneau parcouru dans le même ordre fixe.
	var order := _welcome_ring_order(TEST_SEED, sc)
	var w := HerdSites.welcome_herd(shape, sp, reg)
	var iw: int = order[Vector2i(w["anchor"].x, w["anchor"].z)][0]
	var limit := {"rank": iw}
	var from_rank := func(a: Vector3i) -> bool: return order[Vector2i(a.x, a.z)][0] >= limit["rank"]
	check(HerdSites.welcome_herd(shape, sp, reg, from_rank) == w, "accueil : points d'avant refusés, le même troupeau")
	limit["rank"] = iw + 1
	var w2 := HerdSites.welcome_herd(shape, sp, reg, from_rank)
	check(not w2.is_empty() and order[Vector2i(w2["anchor"].x, w2["anchor"].z)][0] > iw and w2["welcome"] and not w2["fallback"]
		and _herd_problem(shape, sc, w2, reg).is_empty(), "accueil : ancre refusée, un point suivant de l'anneau (%s → %s)"
		% [w["anchor"], w2.get("anchor")])
	check(HerdSites.welcome_herd(shape, sp, reg, refuse_all).is_empty(), "accueil : tout refusé, aucun troupeau")

	# Repli : tout le disque refusé, la première ancre valable au-delà, sur
	# les anneaux suivants jusqu'à WS.ANIMAL_WELCOME_FALLBACK_MAX, de
	# n'importe quel tempérament (toutes craintives : la même place).
	var shy := {}
	for k in Animals.keys(reg):
		var d: Dictionary = (reg[k] as Dictionary).duplicate(true)
		d["temper"] = "waystone:shy"
		shy[k] = d
	var beyond_disk := func(a: Vector3i) -> bool: return order[Vector2i(a.x, a.z)][1] > WS.ANIMAL_WELCOME_MAX
	var far := HerdSites.welcome_herd(shape, sp, reg, beyond_disk)
	var shy_far := HerdSites.welcome_herd(shape, sp, shy, beyond_disk)
	check(not far.is_empty() and far["fallback"] and far["welcome"] and order[Vector2i(far["anchor"].x, far["anchor"].z)][1]
		> WS.ANIMAL_WELCOME_MAX and far["distance"] > WS.ANIMAL_WELCOME_MAX and far["distance"] <= WS.ANIMAL_WELCOME_FALLBACK_MAX + 1
		and _herd_problem(shape, sc, far, reg).is_empty()
		and HerdSites.herd_in_cell(shape, sp, far["cell"].x, far["cell"].y, reg, far) == far,
		"repli : tout le disque refusé, %s à %.1f blocs (au plus %d)" % [far.get("species"), far.get("distance", -1.0),
		WS.ANIMAL_WELCOME_FALLBACK_MAX])
	check(not shy_far.is_empty() and shy_far["fallback"] and not Animals.is_gentle(shy[shy_far["species"]])
		and Vector2i(shy_far["anchor"].x, shy_far["anchor"].z) == Vector2i(far["anchor"].x, far["anchor"].z)
		and _herd_problem(shape, sc, shy_far, shy).is_empty(), "repli : une bête craintive aussi, à la même place")

	# Aucune espèce douce dans le disque : la première ancre valable d'une
	# autre espèce, sans repli, même si une douce a une place plus loin. Une
	# seule espèce douce : elle dans le disque, sinon la craintive.
	var ws := HerdSites.welcome_herd(shape, sp, shy)
	var kept := 0
	var bad_kept := ""
	for k in Animals.keys(reg):
		var mixed := shy.duplicate()
		var gentle: Dictionary = (shy[k] as Dictionary).duplicate()
		gentle["temper"] = "waystone:curious"
		mixed[k] = gentle
		var wk := HerdSites.welcome_herd(shape, sp, mixed)
		if wk == ws:
			if ws["species"] != k:
				kept += 1
		elif wk.is_empty() or wk["species"] != k or wk["fallback"] \
				or order[Vector2i(wk["anchor"].x, wk["anchor"].z)][1] > WS.ANIMAL_WELCOME_MAX:
			bad_kept = "seule douce %s : %s en %s" % [k, wk.get("species"), wk.get("anchor")]
	check(not ws.is_empty() and not ws["fallback"] and bad_kept.is_empty() and kept > 0,
		"une seule espèce douce : elle dans le disque, sinon la craintive du disque (%d fois) %s" % [kept, bad_kept])
	# Graine 1 : un daguet (craintif) passe avant la rainette de l'accueil ;
	# avec des bêtes toutes craintives, c'est lui.
	var s1 := WorldShape.new(1)
	var sp1 := s1.find_spawn_point()
	var sc1 := HerdSites.spawn_column(sp1)
	var order1 := _welcome_ring_order(1, sc1)
	var w1 := HerdSites.welcome_herd(s1, sp1, reg)
	var ws1 := HerdSites.welcome_herd(s1, sp1, shy)
	check(not w1.is_empty() and Animals.is_gentle(reg[w1["species"]]) and not ws1.is_empty()
		and not Animals.is_gentle(shy[ws1["species"]]) and ws1["welcome"] and not ws1["fallback"]
		and order1[Vector2i(ws1["anchor"].x, ws1["anchor"].z)][0] < order1[Vector2i(w1["anchor"].x, w1["anchor"].z)][0]
		and _herd_problem(s1, sc1, ws1, shy).is_empty()
		and HerdSites.herd_in_cell(s1, sp1, ws1["cell"].x, ws1["cell"].y, shy, ws1) == ws1,
		"sans espèce douce : la première ancre valable du disque (%s en %s, avant %s en %s)"
		% [ws1.get("species"), ws1.get("anchor"), w1.get("species"), w1.get("anchor")])


## Sels libres, relief inchangé : les bêtes ne touchent ni au générateur ni à
## l'empreinte ; bornes des constantes des emplacements.
func _test_herd_salts_and_relief() -> void:
	var taken := [1, 2, 3, 4, 5, 6, 10, 11, WS.WAYSTONE_SALT, WS.PROPS_SEED_SALT, WS.PROPS_DENSITY_SALT, WS.DRESS_SALT]
	check(WS.ANIMAL_SALT == 13 and WS.GLEAN_SALT == 14 and WS.ANIMAL_SALT != WS.GLEAN_SALT
		and not taken.has(WS.ANIMAL_SALT) and not taken.has(WS.GLEAN_SALT), "sels des bêtes et du glanage libres")
	check(HerdSites.salt_seed(TEST_SEED) == WorldShape.derive_seed(TEST_SEED, 13)
		and HerdSites.salt_seed(TEST_SEED) != WaystoneSites.salt_seed(TEST_SEED), "graine propre aux troupeaux")
	check(WS.WORLDGEN_VERSION == 2, "WORLDGEN_VERSION inchangé")
	check(WorldShape.new(TEST_SEED).fingerprint() == RELIEF_FINGERPRINT_J9, "empreinte du relief identique au jalon 9")
	check(WS.ANIMAL_WELCOME_MAX + WS.ANIMAL_WELCOME_LEASH <= WS.ANIMAL_WELCOME_SEEN
		and WS.ANIMAL_WELCOME_MIN <= WS.ANIMAL_WELCOME_MAX and WS.ANIMAL_WELCOME_MAX < WS.ANIMAL_WELCOME_FALLBACK_MAX,
		"troupeau d'accueil : ses bêtes restent à %d blocs ou moins du départ" % WS.ANIMAL_WELCOME_SEEN)
	check(float(WS.ANIMAL_WELCOME_MIN) / sqrt(2.0) > WS.ANIMAL_SPAWN_KEEP_OUT
		and WS.ANIMAL_SPAWN_CLEARANCE - WS.ANIMAL_RADIUS_MAX > WS.ANIMAL_SPAWN_KEEP_OUT, "ancres hors de la garde du départ")
	check(WS.MOTHER_FALLBACK_MAX + WS.MOTHER_GUARD_HALF <= WS.ANIMAL_SPAWN_KEEP_OUT, "la Pierre-Mère et sa zone dans la garde du départ")
	check(WS.ANIMAL_RADIUS_MIN <= WS.ANIMAL_RADIUS_DEFAULT and WS.ANIMAL_RADIUS_DEFAULT <= WS.ANIMAL_RADIUS_MAX
		and WS.ANIMAL_WELCOME_LEASH <= WS.ANIMAL_RADIUS_MAX and 2 * WS.ANIMAL_CELL_MARGIN < WS.ANIMAL_CELL
		and WS.WORLD_SIZE % WS.ANIMAL_CELL == 0, "bornes des laisses et des cellules")
	check(WS.ANIMAL_WADE_MAX_DEPTH < WS.ANIMAL_SWIM_MIN_DEPTH and WS.ANIMAL_SWIM_DROP < WS.ANIMAL_SWIM_MIN_DEPTH,
		"pataugeuses et nageuses ne se confondent pas")
	check(360 % WS.ANIMAL_WELCOME_ANGLE_STEP == 0 and WS.ANIMAL_DENSITY_MAX == 1000, "angles de l'anneau, densité pour mille")


# --- Bêtes : simulation côté serveur (jalon 10, étape 3) ------------------------------

const DEER := "waystone:moss_deer"
const BUSTARD := "waystone:bustard"
const CRAB := "waystone:sand_crab"
const BEAST_FRAME := 1.0 / 60.0
## Midi et minuit (phase du jour).
const NOON := 0.5
const MIDNIGHT := 0.0


static func _seen(key: String, pos: Vector3, speed: float, wary := false, chased := false) -> Dictionary:
	return {"key": key, "pos": pos, "speed": speed, "wary": wary, "chased": chased}


## Enchaîne les décisions pures d'une bête sur un terrain libre (un pas de
## 0,5 s à la fois) : renvoie [bête, activités vues, distance maximale à
## l'ancre]. `near_at` : Callable(secondes) -> joueurs proches.
func _brain_run(beast: Dictionary, def: Dictionary, near_at: Callable, anchor: Vector2, leash: float, phase: float,
		seconds: float) -> Array:
	var seen: Array = []
	var far := 0.0
	var t := 0.0
	var n := 0
	while t < seconds:
		n += 1
		var d := AnimalBrain.decide(beast, def, near_at.call(t), anchor, leash, phase, WorldFeatures.hash2(77, 5, n))
		var pos := Vector2(beast["pos"].x, beast["pos"].z).move_toward(d["goal"], float(d["speed"]) * 0.5)
		beast = {"pos": Vector3(pos.x, beast["pos"].y, pos.y), "rank": beast["rank"], "activity": d["activity"],
			"goal": d["goal"], "hold": d["hold"] - 0.5,
			"alert": maxf(d["alert"] - 0.5, 0.0) if d["alert"] >= 0.0 else AnimalBrain.ALERT_NONE,
			"startle": maxf(beast["startle"] - 0.5, 0.0), "flee": maxf(d["flee"] - 0.5, 0.0), "threat": d["threat"],
			"threat_pos": d["threat_pos"], "alarm": "", "stuck": false}
		if not seen.has(d["activity"]):
			seen.append(d["activity"])
		far = maxf(far, pos.distance_to(anchor))
		t += 0.5
	return [beast, seen, far]


func _test_animal_brain() -> void:
	var A := AnimalBrain.Activity
	var reg := Animals.registry()
	var deer: Dictionary = reg[DEER]
	var bustard: Dictionary = reg[BUSTARD]
	var crab: Dictionary = reg[CRAB]
	var here := Vector3(100.5, 70, 100.5)
	var anchor := Vector2(100.5, 100.5)
	var walk := WS.PLAYER_WALK_SPEED
	var sprint := WS.PLAYER_SPRINT_SPEED
	check(AnimalBrain.is_calm(walk) and not AnimalBrain.is_calm(sprint) and WS.ANIMAL_CALM_SPEED > WS.RAFT_SPEED
		and WS.ANIMAL_CALM_SPEED > walk and WS.ANIMAL_CALM_SPEED < sprint, "calme au pas et sur un radeau, pas en courant")
	check(A.REST == 0 and A.WALK == 1 and A.RUN == 2 and A.GRAZE == 3 and A.ALERT == 4 and A.LOOK == 5 and A.LIE == 6
		and A.SWIM == 7 and A.HOP == 8 and A.STARTLE == 9 and A.HAPPY == 10 and A.EAT == 11, "activités figées (4 bits)")

	# Craintive : un joueur qui court à 10 blocs, alerte puis fuite.
	var b := AnimalBrain.new_beast(here)
	var runner := [_seen("a", here + Vector3(10, 0, 0), sprint)]
	var d := AnimalBrain.decide(b, deer, runner, anchor, 14.0, NOON, 1)
	check(d["activity"] == A.ALERT and d["speed"] == 0.0 and d["alert"] == WS.ANIMAL_ALERT_SECONDS and d["threat"] == "a"
		and d["face"] == Vector2(110.5, 100.5), "un coureur à 10 blocs : figée, tournée vers lui (%s)" % [d])
	b["alert"] = 0.0
	d = AnimalBrain.decide(b, deer, runner, anchor, 14.0, NOON, 2)
	check(d["activity"] == A.RUN and d["speed"] == deer["speed"]["run"] and d["flee"] == WS.ANIMAL_FLEE_SECONDS
		and (d["goal"] as Vector2).x < here.x - 10.0, "puis en fuite, à l'opposé (%s)" % [d])
	b["alert"] = 0.25
	check(AnimalBrain.decide(b, deer, [], anchor, 14.0, NOON, 2)["activity"] == A.ALERT, "le coureur s'arrête : elle finit de guetter")
	b["alert"] = AnimalBrain.ALERT_NONE
	d = AnimalBrain.decide(b, deer, [_seen("a", here + Vector3(3.5, 0, 0), sprint)], anchor, 14.0, NOON, 3)
	check(d["activity"] == A.RUN, "un coureur à moins de « alarm » : elle fuit sans se figer")
	check(AnimalBrain.decide(b, deer, [_seen("a", here + Vector3(12.5, 0, 0), sprint)], anchor, 14.0, NOON, 3)["threat"] == "",
		"un coureur au-delà de « flee » : rien")
	d = AnimalBrain.decide(b, deer, [_seen("a", here + Vector3(3, 0, 0), walk)], anchor, 14.0, NOON, 4)
	check(d["activity"] == A.GRAZE and d["speed"] == 0.0, "approchée au pas à 3 blocs : elle reste et broute (%s)" % [d])
	var run := _brain_run(AnimalBrain.new_beast(here), deer, func(_t: float) -> Array: return runner, anchor, 14.0, NOON, 20.0)
	check(run[1].slice(0, 2) == [A.ALERT, A.RUN] and run[2] <= 14.0 * WS.ANIMAL_FLEE_LEASH_FACTOR and run[2] > 14.0,
		"fuite : alerte, course, au plus 1,6 fois la laisse (%.1f)" % run[2])
	run = _brain_run(run[0], deer, func(_t: float) -> Array: return [], anchor, 14.0, NOON, 60.0)
	var back := Vector2(run[0]["pos"].x, run[0]["pos"].z)
	check(back.distance_to(anchor) <= 14.0, "la menace partie, elle rentre dans sa laisse (%.1f)" % back.distance_to(anchor))
	# L'alarme d'une autre : elle craint ce joueur-là, plus loin que « flee ».
	b = AnimalBrain.new_beast(here)
	b["alarm"] = "a"
	d = AnimalBrain.decide(b, deer, [_seen("a", here + Vector3(18, 0, 0), sprint), _seen("b", here + Vector3(5, 0, 0), walk)],
		anchor, 14.0, NOON, 5)
	check(d["activity"] == A.ALERT and d["threat"] == "a", "alarmée par une autre : devant le même joueur")

	# Curieuse : s'approche d'un joueur calme et s'arrête à « stop ».
	var visitor := here + Vector3(9, 0, 0)
	for rank in 6:
		run = _brain_run(AnimalBrain.new_beast(here, rank), bustard, func(_t: float) -> Array: return [_seen("a", visitor, 0.0)],
			anchor, 12.0, NOON, 20.0)
		var gap: float = (run[0]["pos"] as Vector3).distance_to(visitor)
		check(run[0]["activity"] == A.LOOK and absf(gap - float(bustard["senses"]["stop"])) <= 1.0,
			"curieuse de rang %d : arrêtée à %.1f blocs, elle regarde" % [rank, gap])
	d = AnimalBrain.decide(AnimalBrain.new_beast(here), bustard, [_seen("a", visitor, sprint)], anchor, 12.0, NOON, 6)
	check(d["activity"] != A.LOOK and d["face"] == AnimalBrain.NOWHERE, "un coureur n'attire pas la curieuse")
	run = _brain_run(AnimalBrain.new_beast(here), bustard, func(t: float) -> Array:
		return [_seen("a", here + Vector3(4.0 + t, 0, 0), 1.0)], anchor, 12.0, NOON, 30.0)
	check(run[2] <= 12.0, "elle ne le suit pas hors de sa laisse (%.1f)" % run[2])

	# Placide : ignore les joueurs, s'écarte à « bump ».
	d = AnimalBrain.decide(AnimalBrain.new_beast(here), crab, [_seen("a", here + Vector3(1.4, 0, 0), sprint)], anchor, 8.0, NOON, 7)
	check(d["activity"] == A.WALK and (d["goal"] as Vector2).x < here.x - 1.0, "bousculée à 1,4 bloc : elle s'écarte (%s)" % [d])
	var alone := AnimalBrain.decide(AnimalBrain.new_beast(here), crab, [], anchor, 8.0, NOON, 7)
	d = AnimalBrain.decide(AnimalBrain.new_beast(here), crab, [_seen("a", here + Vector3(1.8, 0, 0), sprint)], anchor, 8.0, NOON, 7)
	check(d == alone, "à 1,8 bloc : ignoré, même en courant")

	# Hors de ses heures : couchée près de l'ancre, mêmes fuites.
	check(AnimalBrain.awake_hours(deer, NOON) and not AnimalBrain.awake_hours(deer, MIDNIGHT)
		and AnimalBrain.awake_hours(reg["waystone:glow_frog"], MIDNIGHT) and not AnimalBrain.awake_hours(reg["waystone:glow_frog"], NOON)
		and AnimalBrain.awake_hours(crab, NOON) and AnimalBrain.awake_hours(crab, MIDNIGHT), "heures : jour, nuit, toujours")
	for rank in 6:
		run = _brain_run(AnimalBrain.new_beast(here + Vector3(9, 0, 4), rank), deer, func(_t: float) -> Array: return [], anchor, 14.0,
			MIDNIGHT, 30.0)
		back = Vector2(run[0]["pos"].x, run[0]["pos"].z)
		check(run[0]["activity"] == A.LIE and back.distance_to(anchor) <= AnimalBrain.BED_RADIUS + 1.0,
			"la nuit, le daguet de rang %d est couché près de l'ancre (%.1f)" % [rank, back.distance_to(anchor)])
	var same := true
	for speed: float in [0.0, walk, sprint]:
		for dist: float in [2.0, 3.9, 8.0, 11.9, 12.1, 23.0]:
			for flags: Array in [[false, false], [true, false], [false, true]]:
				for alert: float in [AnimalBrain.ALERT_NONE, 0.3, 0.0]:
					var day := AnimalBrain.new_beast(here)
					day["alert"] = alert
					var night := day.duplicate()
					night["activity"] = A.LIE
					var who := [_seen("a", here + Vector3(0, 0, dist), speed, flags[0], flags[1])]
					var dd := AnimalBrain.decide(day, deer, who, anchor, 14.0, NOON, 8)
					var dn := AnimalBrain.decide(night, deer, who, anchor, 14.0, MIDNIGHT, 8)
					var threatened: bool = dd["threat"] != "" or alert > 0.0
					same = same and dd["threat"] == dn["threat"] and dd["flee"] == dn["flee"] and (not threatened or dd == dn)
	check(same, "couchée, elle fuit exactement comme le jour")
	d = AnimalBrain.decide(AnimalBrain.new_beast(here), bustard, [_seen("a", visitor, 0.0)], anchor, 12.0, MIDNIGHT, 9)
	check(d == AnimalBrain.decide(AnimalBrain.new_beast(here), bustard, [_seen("a", visitor, 0.0)], anchor, 12.0, NOON, 9),
		"couchée, la curieuse s'approche comme le jour")

	# Méfiance et chasse, par joueur.
	var calm := _seen("a", here + Vector3(8, 0, 0), walk, true)
	check(AnimalBrain.decide(AnimalBrain.new_beast(here), deer, [calm], anchor, 14.0, NOON, 10)["threat"] == "a",
		"craintive méfiante : elle fuit ce joueur même au pas")
	d = AnimalBrain.decide(AnimalBrain.new_beast(here), bustard, [calm], anchor, 12.0, NOON, 10)
	check(d["threat"] == "" and d["face"] == AnimalBrain.NOWHERE, "curieuse méfiante : elle ne s'approche plus")
	calm["pos"] = here + Vector3(5, 0, 0)
	d = AnimalBrain.decide(AnimalBrain.new_beast(here), bustard, [calm], anchor, 12.0, NOON, 10)
	check(d["threat"] == "a" and d["activity"] == A.RUN, "curieuse méfiante : elle garde ses distances")
	d = AnimalBrain.decide(AnimalBrain.new_beast(here), bustard, [calm, _seen("b", here + Vector3(-7, 0, 0), walk)], anchor, 12.0,
		NOON, 10)
	check(d["threat"] == "a", "un autre joueur ne la rassure pas sur celui-là")
	for def: Dictionary in [deer, bustard, crab]:
		d = AnimalBrain.decide(AnimalBrain.new_beast(here), def, [_seen("a", here + Vector3(23.5, 0, 0), 0.0, false, true)], anchor,
			12.0, NOON, 11)
		check(d["threat"] == "a" and d["activity"] == A.RUN, "%s chassée : elle fuit ce joueur dès 24 blocs, immobile" % def["key"])
		check(AnimalBrain.decide(AnimalBrain.new_beast(here), def, [_seen("a", here + Vector3(24.5, 0, 0), sprint, false, true)],
			anchor, 12.0, NOON, 11)["threat"] == "", "au-delà : rien")
	# Touchée : sursaut, puis fuite.
	b = AnimalBrain.new_beast(here)
	b.merge({"startle": 0.4, "flee": 6.4, "threat": "a", "threat_pos": Vector2(101.5, 100.5)}, true)
	d = AnimalBrain.decide(b, crab, [], anchor, 8.0, NOON, 12)
	check(d["activity"] == A.STARTLE and d["speed"] == 0.0 and d["flee"] == 6.4 and d["threat"] == "a", "touchée : elle sursaute")
	b["startle"] = 0.0
	d = AnimalBrain.decide(b, crab, [], anchor, 8.0, NOON, 12)
	check(d["activity"] == A.RUN and (d["goal"] as Vector2).x < here.x, "puis fuit, même sans plus voir le frappeur")
	# Bloquée : un autre but. Nageuse, sauteuse : activités.
	b["goal"] = d["goal"]
	b["stuck"] = true
	check(AnimalBrain.decide(b, crab, [], anchor, 8.0, NOON, 12)["goal"] != d["goal"], "bloquée en fuyant : un autre but")
	# Hors de sa laisse sans pouvoir y rentrer (une base sur son ancre) : elle
	# n'essaie plus sans cesse.
	b = AnimalBrain.new_beast(here + Vector3(18, 0, 0))
	check(AnimalBrain.decide(b, deer, [], anchor, 14.0, MIDNIGHT, 3)["activity"] == A.WALK, "hors de sa laisse : elle rentre")
	b["stuck"] = true
	d = AnimalBrain.decide(b, deer, [], anchor, 14.0, MIDNIGHT, 3)
	check(d["activity"] == A.LIE, "bloquée la nuit : elle se couche où elle est")
	b["stuck"] = false
	b["activity"] = d["activity"]
	check(AnimalBrain.decide(b, deer, [], anchor, 14.0, MIDNIGHT, 4)["activity"] == A.LIE, "et le reste jusqu'au jour")
	check(AnimalBrain.decide(b, deer, [], anchor, 14.0, NOON, 4)["activity"] == A.WALK, "le jour venu, elle essaie de rentrer")
	b.merge({"activity": A.GRAZE, "hold": 3.0}, true)
	check(AnimalBrain.decide(b, deer, [], anchor, 14.0, NOON, 4)["activity"] == A.GRAZE, "bloquée le jour : elle broute un moment d'abord")
	var fish: Dictionary = reg["waystone:porpoise"]
	var acts := {}
	for i in 60:
		acts[AnimalBrain.decide(AnimalBrain.new_beast(here), fish, [], anchor, 16.0, NOON, WorldFeatures.hash2(3, 3, i))["activity"]] = true
	check(acts.keys() == [A.SWIM], "le marsouin ne fait que nager")
	# Occupations : toutes vues, buts dans la laisse ; mêmes entrées, même décision.
	acts = {}
	var in_leash := true
	var twice := true
	for i in 200:
		var h := WorldFeatures.hash2(9, 9, i)
		var x := AnimalBrain.decide(AnimalBrain.new_beast(here), deer, [], anchor, 14.0, NOON, h)
		twice = twice and x == AnimalBrain.decide(AnimalBrain.new_beast(here), deer, [], anchor, 14.0, NOON, h)
		acts[x["activity"]] = acts.get(x["activity"], 0) + 1
		in_leash = in_leash and anchor.distance_to(x["goal"]) <= 14.0
	check(acts.size() == 3 and acts.get(A.GRAZE, 0) > 40 and acts.get(A.REST, 0) > 20 and acts.get(A.WALK, 0) > 30 and in_leash and twice,
		"au calme : broute, repos, flâne dans sa laisse ; mêmes entrées, même décision (%s)" % [acts])


func _test_ground_speed() -> void:
	var p := ServerPlayer.new(5, "Vitesse", "")
	p.position = Vector3(500, 80, 500)
	p.start_tracking(1000)
	check(p.ground_speed(1000) == 0.0, "à l'entrée : immobile")
	var now := 1000
	for speed: float in [WS.PLAYER_WALK_SPEED, WS.PLAYER_SPRINT_SPEED, WS.RAFT_SPEED, WS.PLAYER_WALK_SPEED]:
		for i in 20:
			now += 100
			p.accept_reported_position(p.position + Vector3(speed * 0.06, -3.0 if i == 9 else 0.0, speed * 0.08), now)
		check(absf(p.ground_speed(now) - speed) < 0.05, "%.1f blocs/s mesurés %.2f (la hauteur ne compte pas)" % [speed, p.ground_speed(now)])
	# Rapports retenus 400 ms par le réseau, puis arrivés d'un coup.
	var worst := 0.0
	for late in [200, 300, 400]:
		now += late
		for i in late / 100:
			p.accept_reported_position(p.position + Vector3(WS.PLAYER_WALK_SPEED * 0.1, 0, 0), now)
			worst = maxf(worst, p.ground_speed(now))
		for i in 12:
			now += 100
			p.accept_reported_position(p.position + Vector3(WS.PLAYER_WALK_SPEED * 0.1, 0, 0), now)
			worst = maxf(worst, p.ground_speed(now))
	check(worst <= WS.PLAYER_WALK_SPEED + 0.05 and AnimalBrain.is_calm(worst), "rapports en retard : jamais une fausse course (%.2f)" % worst)
	check(p.ground_speed(now + 4000) < 1.0, "sans nouvelle position : la vitesse retombe")
	# Latence qui varie : au pas ou sur un radeau, jamais une fausse course ; un
	# coureur est vu comme tel presque tout le temps.
	for jitter: int in [40, 80, 120, 150]:
		for speed: float in [WS.PLAYER_WALK_SPEED, WS.RAFT_SPEED, WS.PLAYER_SPRINT_SPEED]:
			var r := _jittered_speeds(speed, jitter)
			check(r[1] == 1.0 if speed < WS.PLAYER_SPRINT_SPEED else r[1] < 0.1,
				"%.1f blocs/s, latence variable de %d ms : au plus %.2f, calme %.1f %% du temps" % [speed, jitter, r[0], r[1] * 100.0])
			# Moins d'un intervalle de retard : aucun rapport perdu, mesure exacte.
			if jitter < 1000.0 / WS.POSITION_REPORT_RATE:
				check(r[0] <= speed + 0.05, "%.1f blocs/s, rapports resserrés (%d ms) : jamais plus vite que le vrai (%.2f)" % [speed, jitter, r[0]])
	for i in 5:
		now += 100
		p.accept_reported_position(p.position + Vector3(WS.PLAYER_SPRINT_SPEED * 0.1, 0, 0), now)
	p.position += Vector3(300, 0, 0)
	p.start_tracking(now)
	check(p.ground_speed(now) == 0.0, "déplacé par le serveur : pas une course")
	check(not p.to_dict().has("speed") and p.to_dict().keys() == ServerPlayer.new(6, "Vitesse", "").to_dict().keys(), "jamais sauvegardée")


## WorldShape qui compte ses calculs de colonne.
class CountingShape extends WorldShape:
	var calls := 0

	func column(x: int, z: int) -> Vector3i:
		calls += 1
		return super(x, z)


## Pose `id` en `pos` dans `edits` et prévient le sol, comme World.
static func _lay(ground: AnimalGround, pos: Vector3i, id: int) -> void:
	ground.edits.set_block(pos, id, ground.shape.block_at(pos.x, pos.y, pos.z))
	ground.block_changed(pos, Blocks.shown(id))


## Première colonne près de `center` (carrés de plus en plus grands) qui
## convient à `ok` (Callable(Vector2i) -> bool), ou (-1, -1).
static func _beast_column(center: Vector2i, ok: Callable, reach := 400) -> Vector2i:
	for r in range(0, reach):
		for i in range(-r, r + 1):
			for c: Vector2i in [center + Vector2i(i, -r), center + Vector2i(i, r), center + Vector2i(-r, i), center + Vector2i(r, i)]:
				if ok.call(c):
					return c
	return Vector2i(-1, -1)


## Vrai si les colonnes à `r` blocs de `c` sont au sec, à la même hauteur et
## sans arbre.
static func _is_flat(shape: WorldShape, c: Vector2i, r: int) -> bool:
	var h := shape.surface_height(c.x, c.y)
	if h <= WS.SEA_LEVEL + 1:
		return false
	for x in range(c.x - r, c.x + r + 1):
		for z in range(c.y - r, c.y + r + 1):
			if shape.surface_height(x, z) != h or WorldFeatures.tree_span(shape, x, z, h) != WorldFeatures.EMPTY_TREE:
				return false
	return true


## Vitesse mesurée ([la plus haute, part du temps où il paraît calme], lue
## soixante fois par seconde après la première seconde) d'un joueur qui avance
## à `speed` blocs/s et envoie dix positions par seconde, reçues avec un retard
## qui varie de 0 à `jitter` ms (hachage) ; un paquet doublé par le suivant est
## jeté, comme par ENet (unreliable_ordered). Deux minutes.
func _jittered_speeds(speed: float, jitter: int) -> Array[float]:
	var p := ServerPlayer.new(5, "Gigue", "")
	p.position = Vector3(500, 80, 500)
	p.start_tracking(0)
	var arrivals: Array[Vector2i] = [] # (heure d'arrivée, numéro)
	for i in range(1, 1200):
		arrivals.append(Vector2i(i * 100 + WorldFeatures.hash2(31, jitter, i) % (jitter + 1), i))
	arrivals.sort()
	var highest := 0.0
	var calm := 0
	var reads := 0
	var next := 0
	var last := 0
	for ms in range(0, 118000, 16):
		while next < arrivals.size() and arrivals[next].x <= ms:
			var i := arrivals[next].y
			next += 1
			if i > last:
				last = i
				p.accept_reported_position(Vector3(500 + speed * i * 0.1, 80, 500), ms)
		if ms > 1000 + jitter:
			reads += 1
			calm += int(AnimalBrain.is_calm(p.ground_speed(ms)))
			highest = maxf(highest, p.ground_speed(ms))
	return [highest, float(calm) / reads]


func _test_animal_ground() -> void:
	var shape := CountingShape.new(TEST_SEED)
	var spawn := shape.find_spawn_point()
	var sc := HerdSites.spawn_column(spawn)
	var W := AnimalGround.Moves.WALK
	var ground := AnimalGround.new(shape, ChunkEdits.new(), spawn)
	# Un seul column() par colonne (plus le tronc de chaque cellule d'arbre), lue deux fois.
	shape.calls = 0
	var cells := {}
	for pass_i in 2:
		for x in 24:
			for z in 24:
				var c := sc + Vector2i(60 + x, 60 + z)
				cells[AnimalGround._tree_cell_of(c)] = true
				ground.begin_frame()
				ground.column(c)
	check(ground.columns_computed == 576 and shape.calls == 576 + cells.size() and ground.shape_calls == shape.calls
		and ground.cached_count() == 576, "un seul column() par colonne, un par cellule d'arbre (%d appels)" % shape.calls)
	# Budget d'une image.
	ground = AnimalGround.new(shape, ChunkEdits.new(), spawn)
	ground.begin_frame()
	shape.calls = 0
	var known := 0
	for x in 100:
		if ground.column(sc + Vector2i(-50 + x, 80)) != AnimalGround.PENDING:
			known += 1
	check(shape.calls <= WS.ANIMAL_GROUND_NEW_PER_FRAME and shape.calls >= WS.ANIMAL_GROUND_NEW_PER_FRAME - 1
		and known == ground.columns_computed and known < 100, "au plus %d calculs par image (%d, %d colonnes)"
		% [WS.ANIMAL_GROUND_NEW_PER_FRAME, shape.calls, known])
	check(ground.column(sc + Vector2i(49, 80)) == AnimalGround.PENDING and ground.column(sc + Vector2i(49, 80), true) >= 0,
		"budget épuisé : la colonne attend (sauf forcée)")
	ground.begin_frame()
	check(ground.column(sc + Vector2i(48, 80)) >= 0, "image suivante : calculée")
	# Même vérité que WorldShape.block_at, arbres compris.
	var bad := ""
	var crowns := 0
	var trunks := 0
	for i in 3000:
		var c := Vector2i(HerdSites.key_hash("x%d" % i) % WS.WORLD_SIZE, HerdSites.key_hash("z%d" % i) % WS.WORLD_SIZE)
		var v := ground.column(c, true)
		var h := shape.surface_height(c.x, c.y)
		for body: int in [1, 2]:
			var free := h >= WS.SEA_LEVEL
			for y in body:
				free = free and not Blocks.is_solid(shape.block_at(c.x, h + y, c.y))
			if (AnimalGround.feet_on(v, W, body) == h) != free:
				bad = "colonne %s, corps %d" % [c, body]
		if AnimalGround.water_depth(v) != mini(maxi(WS.SEA_LEVEL - h, 0), 15):
			bad = "eau en %s" % c
		var tree := WorldFeatures.tree_span(shape, c.x, c.y, h)
		if tree.y > 0:
			trunks += 1
			if AnimalGround.feet_on(v, W, 1) != AnimalGround.CLOSED:
				bad = "tronc ouvert en %s" % c
		elif tree.w > 0 and tree.z >= h + 2:
			crowns += 1
			if AnimalGround.feet_on(v, W, 2) != h:
				bad = "sous la couronne en %s : fermée" % c
	check(bad.is_empty() and crowns > 5 and trunks > 0, "sol = block_at : %d sous une couronne (ouvertes), %d troncs (fermés) %s"
		% [crowns, trunks, bad])
	# Blocs posés et cassés.
	var flat := _beast_column(sc + Vector2i(60, 0), func(c: Vector2i) -> bool: return _is_flat(shape, c, 2))
	var h0 := shape.surface_height(flat.x, flat.y)
	var version := ground.version
	check(AnimalGround.feet_on(ground.column(flat, true), W, 2) == h0, "au départ : le sol d'origine")
	_lay(ground, Vector3i(flat.x, h0, flat.y), Blocks.STONE)
	shape.calls = 0
	check(AnimalGround.feet_on(ground.column(flat, true), W, 2) == h0 + 1 and ground.version > version and shape.calls == 0,
		"un bloc posé : un bloc plus haut, relief pas recalculé (%d)" % shape.calls)
	_lay(ground, Vector3i(flat.x, h0 + 1, flat.y), Blocks.STONE)
	check(AnimalGround.feet_on(ground.column(flat, true), W, 2) == h0 + 2, "un mur de deux blocs : deux plus haut")
	_lay(ground, Vector3i(flat.x, h0, flat.y), Blocks.AIR)
	_lay(ground, Vector3i(flat.x, h0 + 1, flat.y), Blocks.AIR)
	for depth in [1, 2, 3]:
		_lay(ground, Vector3i(flat.x, h0 - depth, flat.y), Blocks.AIR)
		check(AnimalGround.feet_on(ground.column(flat, true), W, 2) == h0 - depth, "trou de %d : le sol suit" % depth)
	for y in range(h0 - WS.ANIMAL_GROUND_PROBE - 1, h0):
		_lay(ground, Vector3i(flat.x, y, flat.y), Blocks.AIR)
	check(AnimalGround.feet_on(ground.column(flat, true), W, 1) == AnimalGround.CLOSED, "puits plus profond que la sonde : fermée")
	# Bloc inconnu (id d'un pack absent) : un mur, jamais de l'air.
	var side := flat + Vector2i(1, 0)
	ground.column(side, true)
	_lay(ground, Vector3i(side.x, h0, side.y), Blocks.COUNT + 40)
	_lay(ground, Vector3i(side.x, h0 + 1, side.y), 1500)
	check(AnimalGround.feet_on(ground.column(side, true), W, 1) == h0 + 2 and AnimalGround.walk_y(ground.column(side, true)) == h0 + 2,
		"deux blocs inconnus : un mur de deux")
	# Tronc coupé, feuillage bas cassé : la colonne s'ouvre.
	var trunk := _beast_column(sc + Vector2i(60, 0), func(c: Vector2i) -> bool:
		return WorldFeatures.tree_span(shape, c.x, c.y, shape.surface_height(c.x, c.y)).y > 0)
	var th := shape.surface_height(trunk.x, trunk.y)
	check(AnimalGround.feet_on(ground.column(trunk, true), W, 1) == AnimalGround.CLOSED, "tronc : fermée")
	_lay(ground, Vector3i(trunk.x, th, trunk.y), Blocks.AIR)
	_lay(ground, Vector3i(trunk.x, th + 1, trunk.y), Blocks.AIR)
	check(AnimalGround.feet_on(ground.column(trunk, true), W, 2) == th, "deux blocs du tronc coupés : ouverte dessous")
	# Eau : marche, patauge, nage ; un bloc posé dans l'eau.
	for depth: int in [1, 2, 3, 8]:
		var wet := _beast_column(sc, func(c: Vector2i) -> bool: return shape.surface_height(c.x, c.y) == WS.SEA_LEVEL - depth, 900)
		var v := ground.column(wet, true)
		check(AnimalGround.water_depth(v) == depth and AnimalGround.feet_on(v, W, 1) == AnimalGround.CLOSED
			and (AnimalGround.feet_on(v, AnimalGround.Moves.WADE, 1) == WS.SEA_LEVEL - depth) == (depth <= WS.ANIMAL_WADE_MAX_DEPTH)
			and (AnimalGround.feet_on(v, AnimalGround.Moves.SWIM, 1) == WS.SEA_LEVEL - WS.ANIMAL_SWIM_DROP)
			== (depth >= WS.ANIMAL_SWIM_MIN_DEPTH), "%d bloc(s) d'eau en %s : marche non, patauge jusqu'à 1, nage dès 3" % [depth, wet])
		if depth == 8:
			_lay(ground, Vector3i(wet.x, WS.SEA_LEVEL - 2, wet.y), Blocks.STONE)
			check(AnimalGround.feet_on(ground.column(wet, true), AnimalGround.Moves.SWIM, 1) == AnimalGround.CLOSED,
				"un bloc posé sous la surface : la nageuse le contourne")
	# Garde du départ, hors du monde.
	check(AnimalGround.in_zone(ground.column(sc + Vector2i(WS.ANIMAL_SPAWN_KEEP_OUT, -3), true))
		and not AnimalGround.in_zone(ground.column(sc + Vector2i(WS.ANIMAL_SPAWN_KEEP_OUT + 1, -3), true)), "garde du départ : 16 blocs")
	check(AnimalGround.feet_on(ground.column(Vector2i(-1, 40)), W, 1) == AnimalGround.CLOSED
		and AnimalGround.feet_on(ground.column(Vector2i(40, WS.WORLD_SIZE)), AnimalGround.Moves.SWIM, 1) == AnimalGround.CLOSED,
		"hors du monde : fermée")
	# Radeaux : seul celui qui a bougé est relevé ; une colonne couverte par
	# deux reste couverte quand l'un part.
	var fleet := VehicleManager.new(null)
	for i in 3:
		var raft := VehicleManager.RaftData.new()
		raft.id = 7 + i
		raft.position = Vector3(400.5 + 40.0 * i, Raft.float_height(), 400.5)
		fleet.rafts[raft.id] = raft
	ground.update_rafts(fleet)
	check(ground.rafts_read == 3 and ground.under_raft(Vector2i(400, 400)) and ground.under_raft(Vector2i(480, 401))
		and not ground.under_raft(Vector2i(404, 400)), "trois radeaux relevés")
	ground.update_rafts(fleet)
	check(ground.rafts_read == 3, "à l'arrêt : pas relus")
	(fleet.rafts[7] as VehicleManager.RaftData).position.x = 438.5
	ground.update_rafts(fleet)
	check(ground.rafts_read == 4 and not ground.under_raft(Vector2i(400, 400)) and ground.under_raft(Vector2i(438, 400))
		and ground.under_raft(Vector2i(440, 400)), "un seul bouge : lui seul est relu")
	fleet.rafts.erase(7)
	ground.update_rafts(fleet)
	check(ground.rafts_read == 4 and not ground.under_raft(Vector2i(437, 400)) and ground.under_raft(Vector2i(440, 400)),
		"parti : ses colonnes sont rendues, pas celles de son voisin")
	# Cache : libéré autour d'un troupeau endormi, plafonné.
	ground = AnimalGround.new(shape, ChunkEdits.new(), spawn)
	for x in 40:
		for z in 40:
			ground.column(sc + Vector2i(x, 100 + z), true)
	ground.free_around(sc + Vector2i(20, 120), 10)
	check(ground.cached_count() == 1600 - 441, "un troupeau s'endort : ses colonnes sont oubliées (%d)" % ground.cached_count())
	check(ground.column(sc + Vector2i(20, 120), true) >= 0, "et recalculées au besoin")
	ground._natural.clear()
	for i in WS.ANIMAL_GROUND_CACHE_MAX:
		ground._natural[Vector2i(-i - 1, -5)] = 70
	ground.column(sc + Vector2i(0, 90), true)
	check(ground.cached_count() == WS.ANIMAL_GROUND_CACHE_MAX - WS.ANIMAL_GROUND_EVICT + 1 and ground._natural.has(sc + Vector2i(0, 90)),
		"cache plein : les plus anciennes partent (%d)" % ground.cached_count())


# --- Bêtes : gardien, sur un vrai serveur sans affichage --------------------------------

var _beast_ms := 0


## Serveur de test avec ses bêtes, à midi ; le temps n'avance que par _live.
func _start_beasts(preset := WS.RULES_DEFAULT) -> GameServer:
	var server := _start_server_only(preset, false, true)
	server.set_physics_process(false)
	server.world_time = 0.5
	_beast_ms = 100000
	return server


## Joueur de test posé en `pos` (sans RPC).
func _beast_player(server: GameServer, id: int, nickname: String, pos: Vector3) -> ServerPlayer:
	var p := ServerPlayer.new(id, nickname, "")
	p.position = pos
	p.start_tracking(_beast_ms)
	server.players[id] = p
	return p


## Fait vivre les bêtes `seconds` secondes. `velocity` : {id du joueur ->
## Vector3 (blocs/s), ou Callable() -> Vector3} ; les autres ne bougent pas.
## `each` (facultatif) est appelé dix fois par seconde.
func _live(server: GameServer, seconds: float, velocity := {}, each := Callable()) -> void:
	for f in roundi(seconds / BEAST_FRAME):
		_beast_ms += 17 if f % 3 != 0 else 16
		if f % 6 == 0:
			for id: int in server.players:
				var p: ServerPlayer = server.players[id]
				var v: Variant = velocity.get(id, Vector3.ZERO)
				var by: Vector3 = v.call() if v is Callable else v
				p.accept_reported_position(p.position + by * 0.1, _beast_ms)
		server.animal_keeper.step(BEAST_FRAME, _beast_ms)
		if each.is_valid() and f % 6 == 0:
			each.call()


## Réveille un troupeau d'essai de l'espèce, à l'ancre `a` (colonne).
func _test_herd(server: GameServer, species: String, a: Vector2i, size: int, leash := 12) -> AnimalKeeper.Herd:
	var k := server.animal_keeper
	var def := Animals.species(species)
	var v := k.ground.column(a, true)
	var y := AnimalGround.feet_on(v, AnimalGround.moves_of(def), Animals.body_blocks(def))
	var cell := HerdSites.cell_of(a.x, a.y)
	if k.herds.has(HerdSites.cell_key(cell)):
		k._sleep(k.herds[HerdSites.cell_key(cell)])
	var data := {"key": HerdSites.cell_key(cell), "cell": cell, "species": species, "anchor": Vector3i(a.x, y, a.y), "size": size,
		"leash": leash, "region": "", "distance": 0.0, "welcome": false, "fallback": false}
	k._proposals[cell] = data
	k._wake(data)
	return k.herds[data["key"]]


## Problème d'une bête éveillée ("" : aucun) : dans un bloc, en l'air, dans une
## eau qui ne lui convient pas, dans une zone interdite, sous un radeau, hors
## de sa laisse de fuite. D'après le monde lui-même (World.get_block).
func _beast_problem(server: GameServer, b: AnimalKeeper.Beast) -> String:
	var world := server.world
	var at := "%s (%s) en %s" % [b.key, b.herd.def["key"], b.pos]
	for c: Vector2i in [b.column, b.next]:
		var y := b.feet if c == b.column else b.next_feet
		if server.animal_keeper.ground.under_raft(c):
			return at + " : sous un radeau"
		if server.bases.base_at(c.x, c.y) != null:
			return at + " : dans une base"
		if HerdSites.chebyshev(c, HerdSites.spawn_column(server.spawn_point)) <= WS.ANIMAL_SPAWN_KEEP_OUT:
			return at + " : dans la garde du départ"
		if not server.waystone_keeper.build_refusal(Vector3i(c.x, y, c.y)).is_empty():
			return at + " : dans la zone d'une pierre"
		if b.moves == AnimalGround.Moves.SWIM:
			for i in WS.ANIMAL_SWIM_MIN_DEPTH:
				if world.get_block(Vector3i(c.x, WS.SEA_LEVEL - 1 - i, c.y)) != Blocks.WATER:
					return at + " : pas assez d'eau"
			continue
		if not Blocks.is_solid(world.get_block(Vector3i(c.x, y - 1, c.y))):
			return at + " : en l'air"
		for i in b.body:
			if Blocks.is_solid(world.get_block(Vector3i(c.x, y + i, c.y))):
				return at + " : dans un bloc"
		var depth := 0
		while world.get_block(Vector3i(c.x, y + depth, c.y)) == Blocks.WATER:
			depth += 1
		if depth > (WS.ANIMAL_WADE_MAX_DEPTH if b.moves == AnimalGround.Moves.WADE else 0):
			return at + " : dans l'eau"
	if b.moving and (b.next_feet - b.feet > WS.ANIMAL_MAX_STEP_UP or b.feet - b.next_feet > WS.ANIMAL_MAX_DROP
			or absi(b.next.x - b.column.x) > 1 or absi(b.next.y - b.column.y) > 1):
		return at + " : pas interdit"
	if Vector2(b.pos.x, b.pos.z).distance_to(b.herd.center) > b.herd.leash * WS.ANIMAL_FLEE_LEASH_FACTOR + 1.5:
		return at + " : hors de sa laisse"
	return ""


func _test_animal_steps() -> void:
	_cleanup_test_world()
	var server := _start_beasts()
	var k := server.animal_keeper
	var world := server.world
	var shape := world.shape
	var sc := HerdSites.spawn_column(server.spawn_point)
	check(k.enabled and k.get_parent() == server, "gardien des bêtes en marche")
	k.frozen = true
	var flat := _beast_column(sc + Vector2i(70, 0), func(c: Vector2i) -> bool:
		return _is_flat(shape, c, 3) and server.waystone_keeper.build_refusal(Vector3i(c.x, shape.surface_height(c.x, c.y), c.y)).is_empty())
	var h := shape.surface_height(flat.x, flat.y)
	var herd := _test_herd(server, DEER, flat, 1)
	var b := herd.beasts[0]
	k._put(b, flat, h)
	var yes := AnimalKeeper.Step.YES
	var east := flat + Vector2i(1, 0)
	check(k._passable(b, east) == yes, "à plat : oui")
	var put := func(c: Vector2i, dy: int, id: int) -> void: world.apply_block_change(Vector3i(c.x, h + dy, c.y), id)
	put.call(east, 0, Blocks.STONE)
	check(k._passable(b, east) == yes and b.next_feet == h + 1, "un bloc plus haut : oui")
	put.call(east, 1, Blocks.STONE)
	check(k._passable(b, east) == AnimalKeeper.Step.NO, "un mur de deux blocs : non, dès qu'il est posé")
	put.call(east, 1, Blocks.AIR)
	put.call(east, 0, Blocks.AIR)
	put.call(east, -1, Blocks.AIR)
	put.call(east, -2, Blocks.AIR)
	check(k._passable(b, east) == yes and b.next_feet == h - 2, "deux blocs plus bas : oui")
	put.call(east, -3, Blocks.AIR)
	check(k._passable(b, east) == AnimalKeeper.Step.NO, "trois blocs plus bas : non")
	for dy in [-3, -2, -1]:
		put.call(east, dy, Blocks.DIRT)
	check(k._passable(b, east) == yes, "rebouché : oui")
	put.call(east, 0, Blocks.COUNT + 7)
	put.call(east, 1, 1500)
	check(k._passable(b, east) == AnimalKeeper.Step.NO, "deux blocs d'un pack absent : un mur")
	# En diagonale : jamais en coupant le coin d'un mur.
	b.goal_column = flat + Vector2i(3, 3)
	b.previous = flat
	k._choose_step(b)
	check(b.next != flat + Vector2i(1, 1) and b.next != east, "le coin du mur n'est pas coupé (elle va en %s)" % (b.next - flat))
	put.call(east, 0, Blocks.AIR)
	put.call(east, 1, Blocks.AIR)
	check(k._choose_step(b) == yes and b.next == flat + Vector2i(1, 1), "sans mur : en diagonale")
	# Un tronc sur le chemin : elle le contourne et arrive.
	var trunk := _beast_column(sc + Vector2i(70, 0), func(c: Vector2i) -> bool:
		if WorldFeatures.tree_span(shape, c.x, c.y, shape.surface_height(c.x, c.y)).y == 0 or HerdSites.chebyshev(c, sc) < 40:
			return false
		var th := shape.surface_height(c.x, c.y)
		for x in range(-3, 4):
			for z in range(-2, 3):
				if absi(shape.surface_height(c.x + x, c.y + z) - th) > 0:
					return false
				if Vector2i(x, z) != Vector2i.ZERO and WorldFeatures.tree_span(shape, c.x + x, c.y + z, th).y > 0:
					return false
		return true)
	k.frozen = false
	herd = _test_herd(server, DEER, trunk + Vector2i(-3, 0), 1, 14)
	b = herd.beasts[0]
	k._put(b, trunk + Vector2i(-3, 0), shape.surface_height(trunk.x, trunk.y))
	check(k._passable(b, trunk) == AnimalKeeper.Step.NO, "tronc : non")
	k._head_for(b, Vector2(trunk.x + 3.5, trunk.y + 0.5), 1.4)
	for i in 200:
		k.ground.begin_frame()
		k._move(b, 0.1)
	check(b.column == trunk + Vector2i(3, 0), "tronc contourné : arrivée en %s" % (b.column - trunk))
	# Eau : le crabe n'y entre pas, la rainette dans un bloc d'eau, le marsouin
	# n'en sort pas.
	for sp: String in ["waystone:sand_crab", "waystone:glow_frog", "waystone:porpoise"]:
		var def := Animals.species(sp)
		var moves := AnimalGround.moves_of(def)
		var seen := {}
		for i in 4000:
			var c := Vector2i(200 + HerdSites.key_hash("a%d" % i) % 1600, 200 + HerdSites.key_hash("b%d" % i) % 1600)
			var depth := WS.SEA_LEVEL - shape.surface_height(c.x, c.y)
			if depth < -1 or depth > 5:
				continue
			var feet := AnimalGround.feet_on(k.ground.column(c, true), moves, 1)
			var fits := depth <= 0 if moves == AnimalGround.Moves.WALK else \
				(depth <= 1 if moves == AnimalGround.Moves.WADE else depth >= 3)
			if (feet >= 0) != fits and WorldFeatures.tree_span(shape, c.x, c.y, WS.SEA_LEVEL - depth) == WorldFeatures.EMPTY_TREE:
				seen["erreur"] = "%s à %d d'eau" % [c, depth]
			seen[depth] = true
		check(not seen.has("erreur") and seen.size() >= 5, "%s : eau qui lui convient seulement (%s)" % [sp, seen])
	# Radeau échoué sur le sable, puis parti.
	var beach := _beast_column(sc, func(c: Vector2i) -> bool:
		return _is_flat_beach(shape, c, 3) and HerdSites.chebyshev(c, sc) > 40, 900)
	herd = _test_herd(server, CRAB, beach, 3, 8)
	for c in herd.beasts:
		k._put(c, beach, shape.surface_height(beach.x, beach.y))
	var raft := VehicleManager.RaftData.new()
	raft.id = 9101
	raft.position = Vector3(beach.x + 0.5, Raft.float_height() + 2.0, beach.y + 0.5)
	server.vehicles.rafts[raft.id] = raft
	_beast_player(server, 41, "Naufragé", Vector3(beach.x + 5.5, raft.position.y, beach.y + 0.5))
	_live(server, 0.2)
	var out := true
	for c in herd.beasts:
		out = out and not k.ground.under_raft(c.column) and HerdSites.chebyshev(c.column, beach) <= WS.ANIMAL_UNSTICK_RADIUS
	check(k.herds.has(herd.key) and out and k.ground.under_raft(beach), "radeau échoué sur elles : à côté au pas suivant")
	var under := 0
	for i in 60:
		_live(server, 1.0)
		for c in herd.beasts:
			under += int(k.ground.under_raft(c.column) or k.ground.under_raft(c.next))
	check(under == 0 and herd.beasts.size() == 3, "aucune bête sur ses colonnes pendant une minute")
	server.vehicles.rafts.erase(raft.id)
	_live(server, 0.1)
	check(not k.ground.under_raft(beach), "radeau parti : colonnes rendues")
	_stop_server_only()
	_cleanup_test_world()


static func _is_flat_beach(shape: WorldShape, c: Vector2i, r: int) -> bool:
	var h := shape.surface_height(c.x, c.y)
	if h < WS.SEA_LEVEL or h > WS.SEA_LEVEL + 3:
		return false
	for x in range(-r, r + 1):
		for z in range(-r, r + 1):
			var col := shape.column(c.x + x, c.y + z)
			if col.x < WS.SEA_LEVEL or absi(col.x - h) > 1 or col.y != Biomes.BEACH:
				return false
	return true


## Troupeau de l'espèce proposé par la seed, réveillé près d'un joueur, loin
## des autres (ancre plate autour) : [troupeau, joueur A], A à `gap` blocs.
func _wake_real_herd(server: GameServer, species: String, id: int, nickname: String, gap: float) -> Array:
	for data in HerdSites.all_herds(server.world.shape, server.spawn_point):
		if data["species"] != species or data["welcome"]:
			continue
		var a: Vector3i = data["anchor"]
		var p := _beast_player(server, id, nickname, Vector3(a.x + 0.5 + gap, a.y, a.z + 0.5))
		_live(server, 4.0)
		if server.animal_keeper.herds.has(data["key"]):
			return [server.animal_keeper.herds[data["key"]], p]
		server.players.erase(id)
	return []


func _herd_gap(h: AnimalKeeper.Herd, p: ServerPlayer) -> float:
	var best := INF
	for b in h.beasts:
		best = minf(best, b.pos.distance_to(p.position))
	return best


func _test_animal_moods() -> void:
	_cleanup_test_world()
	var server := _start_beasts()
	var k := server.animal_keeper
	var A := AnimalBrain.Activity
	# Un coureur vers un troupeau craintif : alerte, puis fuite, puis retour.
	var got := _wake_real_herd(server, DEER, 21, "Ana", 40.0)
	check(not got.is_empty(), "un troupeau de daguets se réveille")
	if got.is_empty():
		_stop_server_only()
		return
	var herd: AnimalKeeper.Herd = got[0]
	var ana: ServerPlayer = got[1]
	var toward := func() -> Vector3:
		var to := Vector3(herd.center.x, ana.position.y, herd.center.y) - ana.position
		return to.normalized() * (WS.PLAYER_SPRINT_SPEED if to.length() > 2.0 else 0.0)
	var seen := {}
	var order: Array = []
	var watch := func() -> void:
		for b in herd.beasts:
			if not seen.has([b.key, b.activity]):
				seen[[b.key, b.activity]] = true
				if b.activity == A.ALERT or b.activity == A.RUN:
					order.append([b.key, b.activity])
	_live(server, 8.0, {21: toward}, watch)
	var alerted := 0
	var ran := 0
	for b in herd.beasts:
		alerted += int(order.has([b.key, A.ALERT]))
		ran += int(order.has([b.key, A.RUN]))
	check(ran == herd.beasts.size() and alerted >= 1, "un coureur arrive : tout le troupeau s'enfuit (%d alertes, %d fuites sur %d)"
		% [alerted, ran, herd.beasts.size()])
	check(order.size() > 0 and order[0][1] == A.ALERT, "la première s'est figée avant de fuir")
	check(_herd_gap(herd, ana) > 6.0, "elles s'éloignent de lui (la plus proche à %.1f)" % _herd_gap(herd, ana))
	_live(server, 40.0)
	var home := 0
	for b in herd.beasts:
		home += int(Vector2(b.pos.x, b.pos.z).distance_to(herd.center) <= herd.leash + 1.0)
	check(home == herd.beasts.size(), "lui immobile, elles reviennent dans leur laisse (%d sur %d)" % [home, herd.beasts.size()])
	# Au pas, jusqu'à la toucher : acceptée.
	var b0 := herd.beasts[0]
	var stroll := func() -> Vector3:
		var to := b0.pos - ana.position
		to.y = 0.0
		return to.normalized() * (WS.PLAYER_WALK_SPEED if to.length() > 1.5 else 0.0) + Vector3(0, b0.pos.y - ana.position.y, 0) * 5.0
	var fled := [0]
	_live(server, 20.0, {21: stroll}, func() -> void: fled[0] += int(b0.activity == A.RUN or b0.activity == A.ALERT))
	check(fled[0] == 0 and b0.pos.distance_to(ana.position) < 3.0, "approchée au pas : elle reste (à %.1f)" % b0.pos.distance_to(ana.position))
	# Assis par émote ou immobile : même décision (l'émote ne compte pas).
	var decide_as := func() -> Array:
		var keep := [b0.decisions, b0.think_at, b0.wanted, b0.goal, b0.speed, b0.hold_until]
		k._think(b0)
		var out := [b0.wanted, b0.goal, b0.speed, b0.threat, b0.hold_until]
		b0.decisions = keep[0]
		b0.think_at = keep[1]
		b0.wanted = keep[2]
		k._head_for(b0, keep[3], keep[4])
		b0.hold_until = keep[5]
		return out
	var standing: Array = decide_as.call()
	ana.start_emote("waystone:sit", _beast_ms)
	check(ana.emote == "waystone:sit" and decide_as.call() == standing, "assis par une émote : même décision qu'immobile")
	ana.clear_emote()
	# Un coup : sursaut, fuite, méfiance du troupeau envers Ana seulement.
	var ben := _beast_player(server, 22, "Ben", ana.position + Vector3(0, 0, 40))
	_live(server, 1.0)
	check(not k.strike(ana, b0) and b0.activity == A.STARTLE and k.is_wary(b0, ana.key) and not k.is_wary(b0, ben.key)
		and k.is_wary(herd.beasts[-1], ana.key), "un coup : sursaut, tout le troupeau se méfie de ce joueur, pas des autres")
	_live(server, WS.ANIMAL_EVENT_HOLD * 0.5)
	check(b0.activity == A.STARTLE, "le sursaut se voit un moment")
	var gap := b0.pos.distance_to(ana.position)
	_live(server, 4.0)
	check(b0.pos.distance_to(ana.position) > gap + 4.0, "puis elle fuit loin de lui (%.1f, puis %.1f)" % [gap, b0.pos.distance_to(ana.position)])
	_live(server, 10.0)
	fled[0] = 0
	_live(server, 12.0, {21: stroll}, func() -> void: fled[0] += int(b0.threat == ana.key))
	check(fled[0] > 0, "méfiante : elle fuit Ana même au pas")
	server.players.erase(21)
	k.player_left(ana)
	_live(server, 20.0)
	var stroll_ben := func() -> Vector3:
		var to := b0.pos - ben.position
		to.y = 0.0
		return to.normalized() * (WS.PLAYER_WALK_SPEED if to.length() > 1.5 else 0.0) + Vector3(0, b0.pos.y - ben.position.y, 0) * 5.0
	fled[0] = 0
	_live(server, 20.0, {22: stroll_ben}, func() -> void: fled[0] += int(b0.threat == ben.key))
	check(fled[0] == 0 and b0.pos.distance_to(ben.position) < 3.0, "Ben, au pas, est toujours accepté (à %.1f)" % b0.pos.distance_to(ben.position))
	# Trois coups d'Ana : chassée, jusqu'au lendemain ; pas par Ben.
	server.players[21] = ana
	ana.position = b0.pos + Vector3(1, 0, 0)
	ana.start_tracking(_beast_ms)
	_live(server, 0.1)
	check(not k.strike(ana, b0) and not k.is_chased(b0, ana.key), "premier coup : pas chassée")
	_live(server, 0.5)
	check(not k.strike(ana, b0) and not k.is_chased(b0, ana.key), "deuxième coup : toujours pas")
	_live(server, 0.5)
	check(k.strike(ana, b0) and k.is_chased(b0, ana.key), "troisième coup en 30 s : chassée")
	check(not k.is_chased(b0, ben.key) and not k.is_chased(herd.beasts[-1], ana.key), "par lui seul, et elle seule")
	server.players.erase(22)
	k.player_left(ben)
	_live(server, WS.ANIMAL_WARY_SECONDS + 5.0)
	check(not k.is_wary(b0, ana.key) and k.is_chased(b0, ana.key), "une minute après : plus de méfiance, toujours chassée")
	# Ana se déconnecte et revient sous un autre numéro : toujours évitée.
	# (Entre-temps, plus personne : le troupeau s'est endormi.)
	server.players.erase(21)
	k.player_left(ana)
	_live(server, 5.0)
	check(k.herds.is_empty(), "plus de joueur : le troupeau dort")
	var again := _beast_player(server, 77, "Ana", Vector3(herd.center.x + 60.0, ana.position.y, herd.center.y))
	_live(server, 4.0)
	check(k.herds.has(herd.key), "Ana revient : il se réveille")
	if not k.herds.has(herd.key):
		_stop_server_only()
		return
	herd = k.herds[herd.key]
	b0 = herd.beasts[0]
	again.position = b0.pos + Vector3(20, 0, 0)
	again.start_tracking(_beast_ms)
	_live(server, 3.0)
	check(again.key == ana.key and b0.threat == ana.key and b0.pos.distance_to(again.position) > 21.0,
		"revenue immobile à 20 blocs, sous un autre numéro : elle s'éloigne (%.1f)" % b0.pos.distance_to(again.position))
	# L'heure recule : un jour noté dans le futur ne compte plus. Le lendemain : pardonné.
	server.world_time += 1.0
	k._chased[b0.key] = {ana.key: DayCycle.day_number(server.world_time) + 1}
	_live(server, 1.1)
	check(not k.is_chased(b0, ana.key), "un jour noté plus tard qu'aujourd'hui (l'heure a reculé) : plus chassée")
	k._chased[b0.key] = {ana.key: DayCycle.day_number(server.world_time)}
	server.world_time += 1.0
	_live(server, 10.0)
	check(not k.is_chased(b0, ana.key) and k._chased.is_empty() and k._hits.is_empty() and k._wary.is_empty(),
		"le lendemain : elle a oublié, mémoire vidée")
	again.position = b0.pos + Vector3(8, 0, 0)
	again.start_tracking(_beast_ms)
	fled[0] = 0
	_live(server, 5.0, {}, func() -> void: fled[0] += int(b0.threat != ""))
	check(fled[0] == 0, "Ana est de nouveau acceptée")
	# Trois coups trop espacés : méfiance, pas de chasse.
	for i in 3:
		check(not k.strike(again, b0), "coup espacé %d : pas de chasse" % i)
		_live(server, WS.ANIMAL_HIT_MEMORY / 2.0 + 1.0)
	# Une curieuse vient voir un joueur immobile, et s'arrête.
	server.players.clear()
	got = _wake_real_herd(server, BUSTARD, 23, "Cléo", 14.0)
	check(not got.is_empty(), "un troupeau d'outardes se réveille")
	if not got.is_empty():
		var cleo: ServerPlayer = got[1]
		var closest := [INF]
		_live(server, 25.0, {}, func() -> void: closest[0] = minf(closest[0], _herd_gap(got[0], cleo)))
		var looks: int = (got[0] as AnimalKeeper.Herd).beasts.filter(func(b: AnimalKeeper.Beast) -> bool: return b.activity == A.LOOK).size()
		check(looks >= 1 and closest[0] >= 1.0, "les curieuses s'approchent et regardent (%d, la plus proche à %.1f)" % [looks, closest[0]])
	_stop_server_only()
	_cleanup_test_world()


func _test_animal_zones() -> void:
	_cleanup_test_world()
	var server := _start_beasts()
	var k := server.animal_keeper
	var world := server.world
	var shape := world.shape
	var sc := HerdSites.spawn_column(server.spawn_point)
	# Zones : colonnes interdites.
	var stone_key: String = server.waystone_keeper.state.stones.keys()[0]
	var stone: Vector3i = server.waystone_keeper.state.stones[stone_key].pos
	check(AnimalGround.in_zone(k.ground.column(Vector2i(stone.x + 1, stone.z - 1), true))
		and not AnimalGround.in_zone(k.ground.column(Vector2i(stone.x + 3, stone.z), true)), "zone protégée d'une pierre : interdite")
	check(AnimalGround.in_zone(k.ground.column(sc, true)), "garde du départ : interdite")
	# Un totem posé au milieu d'un troupeau : elles sortent, puis n'y rentrent plus.
	var got := _wake_real_herd(server, BUSTARD, 31, "Dora", 12.0)
	check(not got.is_empty(), "un troupeau d'outardes")
	if got.is_empty():
		_stop_server_only()
		return
	var herd: AnimalKeeper.Herd = got[0]
	var dora: ServerPlayer = got[1]
	var b := herd.beasts[0]
	var edge := Vector2i(b.column.x + WS.BASE_ZONE_HALF - 3, b.column.y)
	var totem := Vector3i(edge.x, shape.surface_height(edge.x, edge.y), edge.y)
	k.ground.column(b.column, true)
	var base := server.bases.create(dora, totem)
	k.zones_changed(BaseZone.rect(totem))
	dora.position = Vector3(totem) + Vector3(30, 0, 30)
	dora.start_tracking(_beast_ms)
	check(AnimalGround.in_zone(k.ground.column(b.column, true)), "base fondée : interdictions relues")
	_live(server, 10.0)
	var inside := 0
	for x in herd.beasts:
		inside += int(BaseZone.contains(totem, x.column.x, x.column.y))
	check(inside == 0 and k.herds.get(herd.key) == herd and herd.beasts.size() == int(herd.data["size"]),
		"elles sont sorties de la zone, toujours éveillées (%d dedans, %d bêtes sur %d)" % [inside, herd.beasts.size(),
		herd.data["size"]])
	var entered := [0]
	_live(server, 60.0, {}, func() -> void:
		for x in k.all_beasts():
			entered[0] += int(BaseZone.contains(totem, x.column.x, x.column.y) or BaseZone.contains(totem, x.next.x, x.next.y)))
	check(entered[0] == 0, "aucune n'y rentre")
	server.bases.remove(base.id)
	k.zones_changed(BaseZone.rect(totem))
	check(not AnimalGround.in_zone(k.ground.column(edge, true)), "base retirée : colonnes rendues")
	# Bloc posé sur une bête.
	var flat := _beast_column(sc + Vector2i(80, 40), func(c: Vector2i) -> bool:
		return _is_flat(shape, c, 4) and HerdSites.chebyshev(c, sc) > 40 and k.accepts(Vector3i(c.x, shape.surface_height(c.x, c.y), c.y)))
	var h := shape.surface_height(flat.x, flat.y)
	server.players.clear()
	_beast_player(server, 32, "Emil", Vector3(flat.x + 30.5, h, flat.y + 0.5))
	_live(server, 0.1)
	herd = _test_herd(server, DEER, flat, 1)
	b = herd.beasts[0]
	k._put(b, flat, h)
	for dy in 3:
		world.apply_block_change(Vector3i(flat.x, h + dy, flat.y), Blocks.PLANKS)
	_live(server, 0.1)
	check(b.column != flat and HerdSites.chebyshev(b.column, flat) <= WS.ANIMAL_UNSTICK_RADIUS and _beast_problem(server, b).is_empty(),
		"trois blocs posés sur elle : à côté au pas suivant (%s) %s" % [b.column - flat, _beast_problem(server, b)])
	k._put(b, flat + Vector2i(2, 2), h)
	world.apply_block_change(Vector3i(flat.x + 2, h, flat.y + 2), Blocks.PLANKS)
	_live(server, 0.1)
	check(_beast_problem(server, b).is_empty(), "un bloc posé à ses pieds : jamais dans le bloc %s" % _beast_problem(server, b))
	k._put(b, flat + Vector2i(-2, 0), h)
	for dy in [1, 2]:
		world.apply_block_change(Vector3i(flat.x - 2, h - dy, flat.y), Blocks.AIR)
	_live(server, 0.1)
	check(_beast_problem(server, b).is_empty(), "un trou de deux blocs creusé sous elle : elle suit %s" % _beast_problem(server, b))
	k._put(b, flat + Vector2i(0, -2), h)
	for dy in range(1, 6):
		world.apply_block_change(Vector3i(flat.x, h - dy, flat.y - 2), Blocks.AIR)
	_live(server, 0.1)
	check(b.column != flat + Vector2i(0, -2) and _beast_problem(server, b).is_empty(), "un puits : à côté, sans tomber %s" % _beast_problem(server, b))
	# Aucune place à 3 blocs : le troupeau se rendort.
	k._put(b, flat, h + 3)
	for x in range(-4, 5):
		for z in range(-4, 5):
			for dy in range(0, 8):
				world.edits.set_block(Vector3i(flat.x + x, h + dy, flat.y + z), Blocks.STONE, Blocks.AIR)
			k.ground.block_changed(Vector3i(flat.x + x, h, flat.y + z), Blocks.STONE)
	_live(server, 0.15)
	check(not k.herds.has(herd.key) and k.awake_count() == k.all_beasts().size(), "murée : son troupeau se rendort")
	# Ancre près d'une construction : la candidate suivante, ou rien.
	server.players.clear()
	_live(server, 1.1)
	check(k.herds.is_empty(), "plus de joueur : tout dort")
	var moved := 0
	var gone := 0
	var wrong := ""
	for data in HerdSites.all_herds(shape, server.spawn_point).slice(40, 100):
		if data["welcome"]:
			continue
		var a: Vector3i = data["anchor"]
		if not k.accepts(a):
			continue
		world.edits.set_block(a + Vector3i(WS.ANIMAL_CLEAR_RADIUS, 0, 0), Blocks.PLANKS, Blocks.AIR)
		if k.accepts(a):
			wrong = "ancre acceptée à 4 blocs d'une construction en %s" % a
		k._replaced.clear()
		k._wake_one(data)
		var r: Dictionary = k._replaced.get(data["cell"], {})
		if k.herds.has(data["key"]):
			wrong = "réveillé malgré la construction en %s" % a
		elif r.is_empty():
			gone += 1
		else:
			moved += 1
			if r["anchor"] == a or not k.accepts(r["anchor"]) or r["cell"] != data["cell"]:
				wrong = "candidate suivante %s" % r["anchor"]
			k._wake_one(r)
			if not k.herds.has(data["key"]) or (k.herds[data["key"]] as AnimalKeeper.Herd).data != r:
				wrong = "candidate suivante pas réveillée"
	check(wrong.is_empty() and moved > 5, "construction à l'ancre : candidate suivante (%d), sinon personne (%d) %s" % [moved, gone, wrong])
	_stop_server_only()
	_cleanup_test_world()

	# Troupeau d'accueil d'un monde existant dont l'anneau est habité : la
	# place suivante, jamais dans la base.
	server = _start_beasts()
	var pure := HerdSites.welcome_herd(shape, server.spawn_point)
	check(server.animal_keeper._welcome == pure, "monde neuf : le troupeau d'accueil de la seed")
	var w: Vector3i = pure["anchor"]
	var out := Vector2(w.x - sc.x, w.z - sc.y).normalized() * 14.0
	var at := Vector2i(w.x + roundi(out.x), w.z + roundi(out.y))
	totem = Vector3i(at.x, server.world.standing_y(at.x, at.y), at.y)
	server.world.apply_block_change(totem, Blocks.TOTEM)
	server.bases.create(ServerPlayer.new(33, "Fleur", ""), totem)
	check(BaseZone.contains(totem, w.x, w.z), "une base sur sa place")
	_stop_server_only()
	server = _start_beasts()
	k = server.animal_keeper
	var next: Dictionary = k._welcome
	check(not next.is_empty() and next["anchor"] != w and not BaseZone.contains(totem, next["anchor"].x, next["anchor"].z)
		and next["welcome"] and k.accepts(next["anchor"]), "base déjà là : l'accueil à la place suivante (%s, %s)" % [next.get("species"),
		next.get("anchor")])
	_beast_player(server, 34, "Gabi", server.spawn_point)
	_live(server, 3.0)
	check(k.herds.has(next["key"]) and (k.herds[next["key"]] as AnimalKeeper.Herd).data["welcome"], "il se réveille à l'arrivée")
	var trespass := [0]
	_live(server, 30.0, {}, func() -> void:
		for x in k.all_beasts():
			trespass[0] += int(server.bases.base_at(x.column.x, x.column.y) != null))
	check(trespass[0] == 0, "aucune bête dans la base")
	_stop_server_only()
	_cleanup_test_world()


## Pose une maison : murs de deux blocs autour de `half` colonnes de chaque
## côté de `c`, et toit plat à trois blocs du sol de hauteur `h`.
func _build_hut(world: World, c: Vector2i, h: int, half: int) -> void:
	for x in range(-half, half + 1):
		for z in range(-half, half + 1):
			if maxi(absi(x), absi(z)) == half:
				for dy in 3:
					world.apply_block_change(Vector3i(c.x + x, h + dy, c.y + z), Blocks.PLANKS)
			world.apply_block_change(Vector3i(c.x + x, h + 3, c.y + z), Blocks.PLANKS)


## Un totem dont la zone touche la garde du départ, posé sur une bête : elle en
## sort par un autre côté, sans jamais entrer dans la garde.
func _test_animal_zone_exit() -> void:
	_cleanup_test_world()
	var server := _start_beasts()
	var k := server.animal_keeper
	var shape := server.world.shape
	var sc := HerdSites.spawn_column(server.spawn_point)
	var founder := _beast_player(server, 35, "Hugo", server.spawn_point + Vector3(0, 0, 70))
	var guard := WS.ANIMAL_SPAWN_KEEP_OUT
	var tried := 0
	var intrusions := 0
	var lost := 0
	var stayed := 0
	for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		for along: int in [-9, 0, 9]:
			var across := Vector2i(dir.y, dir.x)
			var at := sc + dir * (guard + 1 + WS.BASE_ZONE_HALF) + across * along
			var totem := Vector3i(at.x, shape.surface_height(at.x, at.y), at.y)
			var c := sc + dir * (guard + 2) + across * along
			# Place de la bête : sur l'herbe, à pied sec, avec de quoi partir.
			if not server.bases.creation_refusal(founder, totem).is_empty() \
					or AnimalGround.feet_on(k.ground.column(c, true), AnimalGround.Moves.WALK, 2) < 0 \
					or AnimalGround.in_zone(k.ground.column(c, true)):
				continue
			var herd := _test_herd(server, DEER, c, 1)
			var b := herd.beasts[0]
			k._put(b, c, AnimalGround.walk_y(k.ground.column(c, true)))
			tried += 1
			var base := server.bases.create(founder, totem)
			k.zones_changed(BaseZone.rect(totem))
			k._welcome = {} # le troupeau d'essai garde sa cellule
			var inside := [0]
			_live(server, 12.0, {}, func() -> void:
				if HerdSites.chebyshev(Vector2i(floori(b.pos.x), floori(b.pos.z)), sc) <= guard:
					inside[0] += 1)
			intrusions += int(inside[0] > 0)
			lost += int(k.herds.get(herd.key) != herd)
			stayed += int(k.herds.get(herd.key) == herd and BaseZone.contains(totem, b.column.x, b.column.y))
			server.bases.remove(base.id)
			k.zones_changed(BaseZone.rect(totem))
	check(tried >= 4 and intrusions == 0, "base contre la garde du départ : %d essais, %d entrées dans la garde" % [tried, intrusions])
	check(lost == 0 and stayed == 0, "elles sortent par un autre côté (%d troupeaux rendormis, %d restées)" % [lost, stayed])
	# Base d'un vieux monde qui recouvrirait la garde : la garde reste fermée.
	# Bloquée juste avant que la base naisse : elle cherche quand même à sortir.
	var ground := k.ground
	var pick := _beast_column(sc + Vector2i(guard + 1, 0), func(c: Vector2i) -> bool:
		return HerdSites.chebyshev(c, sc) == guard + 1 and _is_flat(shape, c, 1) and not AnimalGround.in_zone(ground.column(c, true)), 40)
	var inward := pick - Vector2i(signi(pick.x - sc.x) if absi(pick.x - sc.x) > guard else 0,
		signi(pick.y - sc.y) if absi(pick.y - sc.y) > guard else 0)
	var last := _test_herd(server, DEER, pick, 1)
	var x := last.beasts[0]
	k._put(x, pick, AnimalGround.walk_y(ground.column(pick, true)))
	x.blocked = true
	x.blocked_count = WS.ANIMAL_BLOCKED_MAX - 1
	var outward := pick - inward
	var home := pick + outward * (WS.BASE_ZONE_HALF - 2)
	var aside := Vector2i(outward.y, outward.x)
	var next_door := home + aside * (2 * WS.BASE_ZONE_HALF + 1)
	for c: Vector2i in [home, next_door]:
		server.bases.create(founder, Vector3i(c.x, x.feet, c.y))
		k.zones_changed(BaseZone.rect(Vector3i(c.x, x.feet, c.y)))
	k._look_at_zone(x)
	k._think(x)
	check(x.in_zone and k._passable(x, inward) == AnimalKeeper.Step.NO and k._passable(x, pick + outward) == AnimalKeeper.Step.YES,
		"dans une base qui touche la garde : jamais vers la garde, permis ailleurs")
	check(x.zone_side >= 0 and not AnimalGround.in_zone(ground.column(AnimalKeeper._exits(BaseZone.rect(Vector3i(home.x, 0, home.y)),
		pick)[x.zone_side], true)), "la sortie la plus proche donne sur la garde : une autre")
	var edge := home + aside * WS.BASE_ZONE_HALF
	k._put(x, edge, AnimalGround.walk_y(ground.column(edge, true)))
	check(k._forbids(x, edge + aside, ground.column(edge + aside, true)) and not k._forbids(x, edge - aside, ground.column(edge - aside, true)),
		"ni vers la base voisine")
	_stop_server_only()
	_cleanup_test_world()


## Une maison sans totem bâtie sur la place de réveil d'une bête, l'ancre
## restant valable : aucune ne naît à WS.ANIMAL_CLEAR_RADIUS blocs ou moins
## d'une construction (ni sur le toit, ni contre un mur).
func _test_animal_wake_clear() -> void:
	_cleanup_test_world()
	var server := _start_beasts()
	var k := server.animal_keeper
	k.frozen = true
	var world := server.world
	var shape := world.shape
	var day := DayCycle.day_number(server.world_time)
	var houses := 0
	var beasts := 0
	var close := {}
	for data in HerdSites.all_herds(shape, server.spawn_point):
		if houses >= 12 or data["welcome"] or Animals.species(data["species"])["moves"] == "swim":
			continue
		var a: Vector3i = data["anchor"]
		var spot := HerdSites.wake_spot(shape, server.spawn_point, data, 0, day)
		if not k.accepts(a) or HerdSites.chebyshev(Vector2i(spot.x, spot.z), Vector2i(a.x, a.z)) <= WS.ANIMAL_CLEAR_RADIUS + 2:
			continue
		_build_hut(world, Vector2i(spot.x, spot.z), spot.y, 2)
		if not k.accepts(a):
			continue
		houses += 1
		k._wake(data)
		var herd: AnimalKeeper.Herd = k.herds[data["key"]]
		beasts += herd.beasts.size()
		for b in herd.beasts:
			if world.edits.has_edits_near(Vector3i(b.column.x, b.feet, b.column.y), WS.ANIMAL_CLEAR_RADIUS):
				close["%s en %s" % [b.key, b.pos]] = true
			var e := _beast_problem(server, b)
			if not e.is_empty():
				close[e] = true
	check(houses == 12 and beasts >= 24 and close.is_empty(), "%d maisons sur une place de réveil, %d bêtes, trop près : %d %s"
		% [houses, beasts, close.size(), close.keys().slice(0, 3)])
	_stop_server_only()
	_cleanup_test_world()


## Devant un obstacle plus large qu'un tronc, une bête en fait le tour ou
## renonce (elle change de but) : elle ne va jamais et vient sans fin. La nuit,
## elle se couche même si sa place est prise par une cabane ou par une base.
func _test_animal_detours() -> void:
	_cleanup_test_world()
	var server := _start_beasts()
	var k := server.animal_keeper
	var world := server.world
	var shape := world.shape
	var A := AnimalBrain.Activity
	var sc := HerdSites.spawn_column(server.spawn_point)
	server.world_time = 1.0 # minuit
	var flat := _beast_column(sc + Vector2i(80, 40), func(c: Vector2i) -> bool:
		return _is_flat(shape, c, 5) and HerdSites.chebyshev(c, sc) > 40 and k.accepts(Vector3i(c.x, shape.surface_height(c.x, c.y), c.y)))
	var h := shape.surface_height(flat.x, flat.y)
	_beast_player(server, 36, "Inès", Vector3(flat.x + 60.5, h, flat.y + 0.5))
	# Une cabane de 3 × 3 sur la place où elle se couche.
	var herd := _test_herd(server, DEER, flat, 1)
	var b := herd.beasts[0]
	var bed := AnimalBrain.bed_of({"rank": 0}, herd.center)
	_build_hut(world, Vector2i(bed.floor()), h, 1)
	k._put(b, flat + Vector2i(-4, 0), h)
	_live(server, 30.0)
	var walking := [0, 0]
	_live(server, 30.0, {}, func() -> void:
		walking[0] += int(b.activity == A.WALK)
		walking[1] += 1)
	check(b.activity == A.LIE and walking[0] == 0, "cabane sur sa place de couchage : couchée à côté (%d relevés en marche sur %d)"
		% [walking[0], walking[1]])
	k._sleep(herd)
	# Un mur de sept blocs en travers : elle en fait le tour.
	var span := _beast_column(sc + Vector2i(120, 40), func(c: Vector2i) -> bool:
		return _is_flat(shape, c, 6) and HerdSites.chebyshev(c, flat) > 20 and k.accepts(Vector3i(c.x, shape.surface_height(c.x, c.y), c.y)))
	h = shape.surface_height(span.x, span.y)
	herd = _test_herd(server, DEER, span, 1, 14)
	b = herd.beasts[0]
	for z in range(-2, 3):
		for dy in 2:
			world.apply_block_change(Vector3i(span.x, h + dy, span.y + z), Blocks.PLANKS)
	k._put(b, span + Vector2i(-3, 0), h)
	k._head_for(b, Vector2(span.x + 5.5, span.y + 0.5), 1.4)
	for i in 200:
		k.ground.begin_frame()
		k._move(b, 0.1)
	check(b.column == span + Vector2i(5, 0), "un mur de cinq blocs en travers : contourné (%s)" % (b.column - span))
	# Enfermée derrière des murs, un but de l'autre côté : elle renonce.
	for x in range(-3, 4):
		for z in range(-3, 4):
			if maxi(absi(x), absi(z)) == 3:
				for dy in 2:
					world.apply_block_change(Vector3i(span.x + x, h + dy, span.y + z), Blocks.PLANKS)
	k._put(b, span + Vector2i(-2, 0), h)
	k._head_for(b, Vector2(span.x - 8.5, span.y + 0.5), 1.4)
	var steps := 0
	for i in 300:
		k.ground.begin_frame()
		var was := b.column
		k._move(b, 0.1)
		steps += int(b.column != was)
	check(b.blocked and steps <= WS.ANIMAL_DETOUR_MAX + 1, "enfermée : elle renonce après %d pas" % steps)
	# Sa place de couchage est de l'autre côté du mur : bloquée trois décisions
	# de suite, elle se couche où elle est.
	_beast_player(server, 36, "Inès", Vector3(span.x + 60.5, h, span.y + 0.5))
	b.moved_at = k._clock
	b.think_at = k._clock
	var most := [0]
	_live(server, 15.0, {}, func() -> void: most[0] = maxi(most[0], b.blocked_count))
	check(most[0] == WS.ANIMAL_BLOCKED_MAX - 1 and b.activity == A.LIE and b.column.x < span.x,
		"bloquée trois décisions de suite : elle change de but (la nuit : couchée)")
	k._sleep(herd)
	# Une base fondée sur l'ancre de troupeaux de la seed : la nuit, tous se couchent au bord.
	server.players.clear()
	_live(server, 1.1)
	var up := 0
	var lying := 0
	var herds := 0
	for data in HerdSites.all_herds(shape, server.spawn_point):
		var a: Vector3i = data["anchor"]
		if herds >= 8 or data["welcome"] or not [DEER, BUSTARD].has(data["species"]) or not k.accepts(a):
			continue
		var p := _beast_player(server, 37, "Jules", Vector3(a.x + 100.5, a.y, a.z + 0.5))
		var totem := Vector3i(a.x + 12, shape.surface_height(a.x + 12, a.z), a.z)
		if not server.bases.creation_refusal(p, totem).is_empty():
			continue
		herds += 1
		k._wake(data)
		_live(server, 2.0)
		var base := server.bases.create(p, totem)
		k.zones_changed(BaseZone.rect(totem))
		_live(server, 45.0)
		var mine: AnimalKeeper.Herd = k.herds.get(data["key"])
		if mine != null:
			for x in mine.beasts:
				lying += int(x.activity == A.LIE)
				up += int(x.activity != A.LIE)
		server.bases.remove(base.id)
		server.players.clear()
		_live(server, 1.1)
		k._replaced.clear()
	check(herds == 8 and lying >= 16 and up == 0, "base sur leur place de couchage : %d couchées, %d encore debout" % [lying, up])
	_stop_server_only()
	_cleanup_test_world()


## La position d'une bête est-elle dans un bloc plein ?
func _is_in_block(server: GameServer, b: AnimalKeeper.Beast) -> bool:
	return Blocks.is_solid(server.world.get_block(Vector3i((b.pos + Vector3.UP * 0.05).floor())))


## Ce qui arrive à une bête entre deux colonnes : un bloc posé sur celle qu'elle
## quitte ou sur celle où elle va, un nouveau but au milieu d'une descente de
## deux blocs, un sol qui change d'un côté.
func _test_animal_mid_step() -> void:
	_cleanup_test_world()
	var server := _start_beasts()
	var k := server.animal_keeper
	var world := server.world
	var shape := world.shape
	var sc := HerdSites.spawn_column(server.spawn_point)
	var flat := _beast_column(sc + Vector2i(80, 40), func(c: Vector2i) -> bool:
		return _is_flat(shape, c, 4) and HerdSites.chebyshev(c, sc) > 40 and k.accepts(Vector3i(c.x, shape.surface_height(c.x, c.y), c.y)))
	var h := shape.surface_height(flat.x, flat.y)
	_beast_player(server, 38, "Katia", Vector3(flat.x + 60.5, h, flat.y + 0.5))
	_live(server, 0.1)
	var herd := _test_herd(server, DEER, flat, 1)
	var b := herd.beasts[0]
	# La bête a fait `part` du chemin vers la voisine de décalage `by`.
	var walk := func(by: Vector2i, part: float) -> void:
		k._put(b, flat, h)
		k._head_for(b, Vector2(flat + by * 4) + Vector2(0.5, 0.5), 1.4)
		b.next = flat + by
		b.next_feet = AnimalGround.walk_y(k.ground.column(b.next, true))
		b.moving = true
		b.length = Vector2(by).length()
		b.progress = part
		b.wanted = AnimalBrain.Activity.WALK
		b.think_at = k._clock + 100.0
		k._place(b)
	for by: Vector2i in [Vector2i(1, 0), Vector2i(1, 1)]:
		for part: float in [0.1, 0.4, 0.6, 0.9]:
			for on: Vector2i in [flat, flat + by]:
				walk.call(by, part)
				for dy in 3:
					world.apply_block_change(Vector3i(on.x, h + dy, on.y), Blocks.PLANKS)
				_live(server, 0.1)
				var stuck := [int(_is_in_block(server, b))]
				_live(server, 1.5, {}, func() -> void: stuck[0] += int(_is_in_block(server, b)))
				check(stuck[0] == 0 and k.herds.has(herd.key), "à %.0f %% d'un pas %s, bloc posé en %s : jamais dedans (%d relevés)"
					% [part * 100.0, by, on - flat, stuck[0]])
				for dy in 3:
					world.apply_block_change(Vector3i(on.x, h + dy, on.y), Blocks.AIR)
	# Au milieu d'une descente de deux blocs, son but passe derrière elle : elle
	# finit de descendre (deux blocs ne se remontent pas).
	var east := flat + Vector2i(1, 0)
	for dy in [1, 2]:
		world.apply_block_change(Vector3i(east.x, h - dy, east.y), Blocks.AIR)
	walk.call(Vector2i(1, 0), 0.3)
	b.ground_version = k.ground.version
	k._head_for(b, Vector2(flat.x - 3.5, flat.y + 0.5), 1.4)
	check(b.column == flat and b.next == east and b.next_feet == h - 2, "descente de deux blocs : pas de demi-tour")
	world.apply_block_change(Vector3i(east.x, h - 2, east.y), Blocks.DIRT)
	walk.call(Vector2i(1, 0), 0.3)
	b.ground_version = k.ground.version
	k._head_for(b, Vector2(flat.x - 3.5, flat.y + 0.5), 1.4)
	check(b.column == east and b.next == flat and _beast_problem(server, b).is_empty(), "d'un bloc : demi-tour %s" % _beast_problem(server, b))
	# Descente d'un bloc, puis deux blocs de moins à l'arrivée : la marche n'est
	# plus permise, elle reste du côté où elle est.
	for part: float in [0.3, 0.7]:
		walk.call(Vector2i(1, 0), part)
		for dy in [2, 3]:
			world.apply_block_change(Vector3i(east.x, h - dy, east.y), Blocks.AIR)
		_live(server, 0.1)
		check(_beast_problem(server, b).is_empty() and (b.column == flat) == (part < 0.5),
			"à %.0f %%, le sol d'arrivée baisse de deux : %s %s" % [part * 100.0, b.column - flat, _beast_problem(server, b)])
		for dy in [3, 2]:
			world.apply_block_change(Vector3i(east.x, h - dy, east.y), Blocks.DIRT)
	_stop_server_only()
	_cleanup_test_world()


func _test_animal_waking() -> void:
	_cleanup_test_world()
	var server := _start_beasts()
	var k := server.animal_keeper
	var shape := server.world.shape
	var all := HerdSites.all_herds(shape, server.spawn_point)
	_live(server, 2.0)
	check(k.herds.is_empty() and k.awake_count() == 0, "sans joueur : aucune bête")
	k.frozen = true
	var p := _beast_player(server, 51, "Hana", server.spawn_point)
	_live(server, 4.0)
	var expect := {}
	for h in all:
		var a: Vector3i = h["anchor"]
		if Vector2(a.x + 0.5 - p.position.x, a.z + 0.5 - p.position.z).length() <= WS.ANIMAL_WAKE_RADIUS and k.accepts(a):
			expect[h["key"]] = h
	var missing := 0
	for key: String in expect:
		missing += int(not k.herds.has(key))
	check(missing == 0 and k.herds.size() >= expect.size() and expect.size() >= 2,
		"éveillés : les %d troupeaux à moins de 128 blocs (%d)" % [expect.size(), k.herds.size()])
	# Places du jour : celles de HerdSites, hors de la garde du départ.
	var day := DayCycle.day_number(server.world_time)
	var bad := ""
	for b in k.all_beasts():
		var spot := HerdSites.wake_spot(shape, server.spawn_point, b.herd.data, b.rank, day)
		if server.world.edits.has_edits_near(spot, WS.ANIMAL_CLEAR_RADIUS):
			spot = b.herd.data["anchor"] # près d'une pierre de chemin
		if b.column != Vector2i(spot.x, spot.z) or b.feet != spot.y:
			if server.waystone_keeper.build_refusal(spot).is_empty():
				bad = "%s en %s, attendue en %s" % [b.key, b.pos, spot]
		if not _beast_problem(server, b).is_empty():
			bad = _beast_problem(server, b)
	check(bad.is_empty(), "places au réveil : celles du jour, permises %s" % bad)
	var places := {}
	for b in k.all_beasts():
		places[b.key] = b.pos
	_live(server, 5.0)
	check(k.all_beasts().all(func(b: AnimalKeeper.Beast) -> bool: return places[b.key] == b.pos), "figées (frozen) : personne ne bouge")
	# Numéros, générations, grille.
	var ids := {}
	for b in k.all_beasts():
		ids[b.net_id] = b.generation
	check(ids.size() == k.awake_count() and not ids.has(0), "un numéro par bête")
	var first := k.all_beasts()[0]
	check(k.beast_of(first.net_id, first.generation) == first and k.beast_of(first.net_id, first.generation + 1) == null, "bête par numéro et génération")
	var near := k.beasts_near(p.position, 70.0)
	var brute := k.all_beasts().filter(func(b: AnimalKeeper.Beast) -> bool:
		return Vector2(b.pos.x - p.position.x, b.pos.z - p.position.z).length() <= 70.0)
	var sorted_ok := true
	for i in range(1, near.size()):
		sorted_ok = sorted_ok and Vector2(near[i - 1].pos.x - p.position.x, near[i - 1].pos.z - p.position.z).length() \
			<= Vector2(near[i].pos.x - p.position.x, near[i].pos.z - p.position.z).length()
	check(near.size() == brute.size() and near.size() > 0 and sorted_ok, "grille : les bêtes à 70 blocs, par distance (%d)" % near.size())
	# Sommeil au-delà de 160, réveil aux mêmes places le même jour, ailleurs le lendemain.
	var stay: AnimalKeeper.Herd = k.herds[expect.keys()[0]]
	for gap: float in [WS.ANIMAL_WAKE_RADIUS + 2.0, WS.ANIMAL_SLEEP_RADIUS - 2.0]:
		p.position = Vector3(stay.center.x + gap, server.spawn_point.y, stay.center.y)
		p.start_tracking(_beast_ms)
		_live(server, 3.0)
		check(k.herds.get(stay.key) == stay, "éveillé, un troupeau le reste à %.0f blocs du joueur" % gap)
	p.position.x = stay.center.x + WS.ANIMAL_SLEEP_RADIUS + 2.0
	p.start_tracking(_beast_ms)
	_live(server, 3.0)
	check(not k.herds.has(stay.key), "à plus de 160 blocs, il s'endort")
	p.position = server.spawn_point + Vector3(155, 0, 0)
	p.start_tracking(_beast_ms)
	_live(server, 3.0)
	var too_far := 0
	for key: String in k.herds:
		var c: Vector2 = (k.herds[key] as AnimalKeeper.Herd).center
		too_far += int(c.distance_to(Vector2(p.position.x, p.position.z)) > WS.ANIMAL_SLEEP_RADIUS)
	check(too_far == 0, "aucun troupeau éveillé à plus de 160 blocs")
	p.position = server.spawn_point + Vector3(600, 0, 0)
	p.start_tracking(_beast_ms)
	_live(server, 3.0)
	check(expect.keys().all(func(key: String) -> bool: return not k.herds.has(key)), "joueur parti : ils dorment")
	p.position = server.spawn_point
	p.start_tracking(_beast_ms)
	_live(server, 4.0)
	var same := 0
	for b in k.all_beasts():
		same += int(places.get(b.key) == b.pos)
	check(same == places.size(), "réveillés le même jour : mêmes places (%d sur %d)" % [same, places.size()])
	check(k.all_beasts().any(func(b: AnimalKeeper.Beast) -> bool: return b.generation > 0), "numéro repris : autre génération")
	server.players.clear()
	_live(server, 1.1)
	server.world_time += 1.0
	server.players[51] = p
	_live(server, 4.0)
	same = 0
	for b in k.all_beasts():
		same += int(places.get(b.key) == b.pos)
	check(same < places.size() / 2, "le lendemain : ailleurs dans leur laisse (%d mêmes places)" % same)
	# Plafond : les plus proches d'abord.
	server.players.clear()
	_live(server, 1.1)
	k.awake_max = 12
	server.players[51] = p
	_live(server, 4.0)
	var awake_far := 0.0
	for key: String in k.herds:
		awake_far = maxf(awake_far, (k.herds[key] as AnimalKeeper.Herd).center.distance_to(Vector2(p.position.x, p.position.z)))
	var nearer_asleep := 0
	var total := 0
	for key: String in expect:
		var a: Vector3i = expect[key]["anchor"]
		var d := Vector2(a.x + 0.5 - p.position.x, a.z + 0.5 - p.position.z).length()
		nearer_asleep += int(d < awake_far and not k.herds.has(key))
		total += int(expect[key]["size"])
	check(k.awake_count() <= 12 and k.awake_count() > 0 and total > 12 and nearer_asleep == 0,
		"plafond de 12 : %d éveillées (sur %d), les troupeaux les plus proches" % [k.awake_count(), total])
	check(WS.ANIMAL_WAKE_RADIUS < WS.ANIMAL_SLEEP_RADIUS and WS.ANIMAL_AWAKE_MAX > 0 and WS.ANIMAL_SHOO_DISTANCE <= WS.ANIMAL_SENSE_MAX
		and WS.ANIMAL_GROUND_PROBE > WS.ANIMAL_MAX_DROP and WS.ANIMAL_SWIM_MIN_DEPTH <= 15, "bornes de la simulation")
	_stop_server_only()
	_cleanup_test_world()


## Joueurs qui courent, marchent et s'arrêtent parmi les bêtes, six minutes de
## jeu (le jour, puis la nuit) : à chaque relevé, chaque bête est à une place
## permise ; rien de nouveau dans le dossier du monde.
func _test_animal_life() -> void:
	_cleanup_test_world()
	var server := _start_beasts()
	server.save_all()
	var dir := WorldSave.world_dir(TEST_WORLD)
	var files := _tree_of(dir)
	var k := server.animal_keeper
	var shape := server.world.shape
	var problems := {}
	var acts := {}
	var species := {}
	var checked := [0]
	var searched := [0, 0]
	var look := func() -> void:
		for b in k.all_beasts():
			checked[0] += 1
			acts[b.activity] = acts.get(b.activity, 0) + 1
			species[b.herd.def["key"]] = true
			if (checked[0] + b.rank) % 7 == 0:
				var e := _beast_problem(server, b)
				if not e.is_empty():
					problems[e] = true
				# Au bord d'une recherche, même au milieu d'un pas : la grille
				# ne l'oublie pas.
				for side: float in [-1.0, 1.0]:
					searched[0] += 2
					searched[1] += int(not k.beasts_near(b.pos + Vector3(side * 5.95, 0, 0), 6.0).has(b))
					searched[1] += int(not k.beasts_near(b.pos + Vector3(0, 0, side * 1.95), 2.0).has(b))
	var starts: Array[Vector3] = [server.spawn_point]
	var wanted := Animals.keys()
	for h in HerdSites.all_herds(shape, server.spawn_point):
		if wanted.has(h["species"]) and starts.size() < WS.MAX_PLAYERS:
			wanted.erase(h["species"])
			starts.append(Vector3(h["anchor"]) + Vector3(5.5, 0, 0.5))
	for i in starts.size():
		_beast_player(server, 60 + i, "Marcheur %d" % i, starts[i])
	for leg in 24:
		if leg == 12:
			server.world_time = 1.0 # minuit
		var velocity := {}
		for i in starts.size():
			var h := WorldFeatures.hash2(4242, i, leg)
			var home := starts[i] - (server.players[60 + i] as ServerPlayer).position
			home.y = 0.0
			var pace: float = [WS.PLAYER_WALK_SPEED, WS.PLAYER_SPRINT_SPEED, 0.0][(leg + i) % 3]
			var dir3 := Vector3(cos(h % 360 * TAU / 360.0), 0, sin(h % 360 * TAU / 360.0))
			velocity[60 + i] = (home.normalized() if home.length() > 30.0 else dir3) * pace
		_live(server, 15.0, velocity, look)
	check(problems.is_empty(), "%d places relevées, %d interdites %s" % [checked[0], problems.size(), problems.keys().slice(0, 4)])
	check(searched[0] > 1000 and searched[1] == 0, "grille : %d oubliées sur %d recherches au bord" % [searched[1], searched[0]])
	check(species.size() >= 6, "espèces vues vivre : %s" % [species.keys()])
	var A := AnimalBrain.Activity
	check([A.REST, A.WALK, A.RUN, A.GRAZE, A.ALERT, A.LOOK, A.LIE].all(func(a: int) -> bool: return acts.get(a, 0) > 0),
		"toutes les activités de cette étape (%s)" % [acts])
	check(k.awake_count() <= WS.ANIMAL_AWAKE_MAX, "plafond respecté (%d)" % k.awake_count())
	server.players.clear()
	server.save_all()
	check(_tree_of(dir) == files, "aucun fichier nouveau dans le dossier du monde (%s)" % [_tree_of(dir)])
	_stop_server_only()
	_cleanup_test_world()


## Fichiers d'un dossier, sous-dossiers compris, triés.
func _tree_of(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		out.append(f)
	for sub in DirAccess.get_directories_at(dir):
		for f in _tree_of(dir.path_join(sub)):
			out.append(sub.path_join(f))
	out.sort()
	return out


func _test_animal_degraded() -> void:
	# Règle : préréglages, réglage explicite, de session, mal typé.
	for preset: String in WS.RULES_PRESETS:
		check(WorldRules.with_preset(preset).animals_enabled(), "%s : des bêtes" % preset)
	var r := WorldRules.from_dict({"preset": WS.RULES_BALADE, "overrides": {WS.RULE_ANIMALS: false}})
	check(not r.animals_enabled(), "réglage explicite faux : un monde sans bêtes")
	r.session_overrides = {WS.RULE_ANIMALS: true}
	check(r.animals_enabled() and r.to_network()["values"][WS.RULE_ANIMALS] == true, "réglage de session : prime, envoyé aux joueurs")
	check(r.to_dict() == {"preset": WS.RULES_BALADE, "overrides": {WS.RULE_ANIMALS: false}}, "jamais écrit (%s)" % [r.to_dict()])
	r.session_overrides = {WS.RULE_ANIMALS: "non"}
	check(r.animals_enabled(), "valeur qui n'est pas un booléen : celle du préréglage")
	check(not WorldRules.from_network({"preset": WS.RULES_BALADE, "values": {WS.RULE_ANIMALS: false}}).animals_enabled(),
		"le client suit le serveur")
	# Session « sans bêtes » sur un monde existant, puis sans le réglage.
	_cleanup_test_world()
	var server := _start_server_only()
	_beast_player(server, 71, "Ivo", server.spawn_point)
	server.set_physics_process(false)
	_beast_ms = 100000
	_live(server, 5.0)
	check(not server.animal_keeper.enabled and server.animal_keeper.herds.is_empty() and server.rules().session_overrides == {WS.RULE_ANIMALS: false},
		"session sans bêtes : aucune")
	server.players.clear()
	server.save_all()
	_stop_server_only()
	var text := FileAccess.get_file_as_string(WorldSave.world_dir(TEST_WORLD).path_join("world.json"))
	check(text.length() > 0 and not text.contains(WS.RULE_ANIMALS) and not text.contains("session"), "world.json : aucune trace du réglage")
	server = _start_beasts()
	_beast_player(server, 71, "Ivo", server.spawn_point)
	_live(server, 4.0)
	check(server.animal_keeper.enabled and server.animal_keeper.awake_count() > 0 and server.rules().session_overrides.is_empty(),
		"relancé sans le réglage : des bêtes (%d)" % server.animal_keeper.awake_count())
	server.players.clear()
	_stop_server_only()
	# Registre vide : rien, sans erreur.
	_ws_world = World.new()
	_ws_server = GameServer.new()
	_ws_server.world = _ws_world
	root.add_child(_ws_server)
	_ws_server.start(TEST_WORLD, TEST_SEED)
	_ws_server.set_physics_process(false)
	var k := AnimalKeeper.new()
	k.server = _ws_server
	k.registry = {}
	_ws_server.add_child(k)
	k.setup()
	k.step(BEAST_FRAME, 0)
	k.zones_changed(Rect2i(0, 0, 4, 4))
	k.player_left(ServerPlayer.new(1, "Personne", ""))
	check(not k.enabled and k.herds.is_empty(), "registre vide : aucun troupeau")
	_stop_server_only()
	# bases.json illisible : zones inconnues, donc aucune bête ; rien d'écrit.
	_ws_store_file("{ pas du json", "bases.json")
	server = _start_beasts()
	_beast_player(server, 72, "Jade", server.spawn_point)
	_live(server, 4.0)
	check(server._bases_unreadable and not server.animal_keeper.enabled and server.animal_keeper.herds.is_empty(),
		"bases.json illisible : aucune bête dans cette partie")
	server.players.clear()
	_stop_server_only()
	DirAccess.remove_absolute(WorldSave.world_dir(TEST_WORLD).path_join("bases.json"))
	DirAccess.remove_absolute(WorldSave.world_dir(TEST_WORLD).path_join("bases.json.corrompu"))
	# waystones.json illisible : zones inconnues, les bêtes vivent, aucune
	# ancre près d'un bloc de pierre.
	_ws_store_file("{ pas du json")
	server = _start_beasts()
	k = server.animal_keeper
	check(server.waystone_keeper.state == null and k.enabled, "waystones.json illisible : les bêtes vivent quand même")
	var ids: Array[int] = [Blocks.WAYSTONE_DORMANT, Blocks.WAYSTONE_LIT, Blocks.MOTHER_DORMANT, Blocks.MOTHER_LIT]
	var stones := server.world.edits.find_blocks_of(ids)
	check(stones.size() > 10, "les blocs des pierres sont là")
	var refused := true
	for s in stones:
		refused = refused and not k.accepts(s + Vector3i(WS.WAYSTONE_CLEAR_RADIUS, 0, -2))
	check(refused, "aucune ancre à 4 blocs ou moins d'un bloc de pierre")
	var p := _beast_player(server, 73, "Kim", server.spawn_point)
	for i in 6:
		_live(server, 5.0)
		p.position += Vector3(60, 0, 20)
		p.start_tracking(_beast_ms)
	check(k.wakes > 0, "aucun plantage (%d réveils)" % k.wakes)
	server.players.clear()
	_stop_server_only()
	_cleanup_test_world()


# --- Bêtes : ce que chaque joueur en voit ----------------------------------------------

func _snapshot_state(net_id: int, pos: Vector3, yaw := 0.0, activity := 0, flags := 0, species := 0,
		generation := 0) -> AnimalSnapshot.State:
	var s := AnimalSnapshot.State.new()
	s.net_id = net_id
	s.generation = generation
	s.species = species
	s.pos = pos
	s.yaw = yaw
	s.activity = activity
	s.flags = flags
	return s


func _test_animal_snapshot() -> void:
	var worst := Vector3.ZERO
	var worst_yaw := 0.0
	var same := true
	var states: Array[AnimalSnapshot.State] = []
	for i in WS.ANIMAL_SNAPSHOT_MAX:
		var h := WorldFeatures.hash2(TEST_SEED, i, 5)
		states.append(_snapshot_state(1 + i * 680, Vector3((h % 204790) / 100.0, (h >> 8) % 25500 / 100.0,
			(h >> 4) % 204790 / 100.0), wrapf(i * 0.37, -PI, PI), i % AnimalBrain.Activity.size(), i % 8, i % WS.ANIMAL_SPECIES_MAX, i * 2))
	var data := AnimalSnapshot.encode(states, 70000)
	check(data.size() == WS.ANIMAL_SNAPSHOT_HEADER_BYTES + WS.ANIMAL_SNAPSHOT_MAX * WS.ANIMAL_SNAPSHOT_ENTRY_BYTES
		and data.size() == 1156, "%d bêtes : %d octets, sous la MTU" % [WS.ANIMAL_SNAPSHOT_MAX, data.size()])
	var read := AnimalSnapshot.decode(data)
	check(read["packet"] == 70000 - 65536 and (read["states"] as Array).size() == states.size(), "en-tête : numéro et nombre")
	for i in states.size():
		var a := states[i]
		var b: AnimalSnapshot.State = read["states"][i]
		same = same and a.net_id == b.net_id and a.generation == b.generation and a.species == b.species \
			and a.activity == b.activity and a.flags & AnimalSnapshot.FLAGS_KNOWN == b.flags
		worst = worst.max((a.pos - b.pos).abs())
		worst_yaw = maxf(worst_yaw, absf(angle_difference(a.yaw, b.yaw)))
	check(same, "numéro, génération, espèce, activité, drapeaux")
	check(worst.x <= 0.5 / WS.ANIMAL_POS_SCALE + 0.001 and worst.z <= 0.5 / WS.ANIMAL_POS_SCALE + 0.001
		and worst.y <= 0.5 / WS.ANIMAL_Y_SCALE + 0.001 and worst_yaw <= PI / 256.0 + 0.001,
		"aller-retour : 1/16 de bloc en x et z, 1/64 en y, 256 caps (écarts %s, %.4f)" % [worst, worst_yaw])
	check(AnimalSnapshot.encode([], 3).size() == WS.ANIMAL_SNAPSHOT_HEADER_BYTES
		and AnimalSnapshot.encode([_snapshot_state(1, Vector3.ONE)], 3).size() == 16, "4 octets, puis 12 par bête")
	# Bords du monde : entiers non signés, bornés.
	for pos: Vector3 in [Vector3(2047.9, 255.9, 2047.9), Vector3(0, 0, 0), Vector3(2048, 256, 1024.03)]:
		var back: Vector3 = AnimalSnapshot.decode(AnimalSnapshot.encode([_snapshot_state(1, pos)], 0))["states"][0].pos
		check(back.distance_to(pos) < 0.1, "bord du monde %s : %s" % [pos, back])
	var out: Vector3 = AnimalSnapshot.decode(AnimalSnapshot.encode([_snapshot_state(1, Vector3(-3, -2, 9999))], 0))["states"][0].pos
	check(out.x == 0.0 and out.y == 0.0 and out.z < 4096.0 and out.z > 2048.0, "hors du monde : borné, pas de débordement (%s)" % out)
	check(WS.WORLD_SIZE * WS.ANIMAL_POS_SCALE <= 0xFFFF and WS.WORLD_HEIGHT * WS.ANIMAL_Y_SCALE <= 0xFFFF
		and WS.WORLD_SIZE * WS.ANIMAL_POS_SCALE > 0x7FFF, "le monde tient dans 2 octets non signés (pas signés)")
	# Espèce ou numéro hors du format : refusés ; bit réservé jamais envoyé.
	var odd: Array[AnimalSnapshot.State] = [_snapshot_state(5, Vector3.ONE, 0, 0, 0, 256), _snapshot_state(6, Vector3.ONE, 0, 0, 0, -1),
		_snapshot_state(70000, Vector3.ONE), _snapshot_state(0, Vector3.ONE), _snapshot_state(7, Vector3.ONE, 0, 2, 15)]
	var kept: Array = AnimalSnapshot.decode(AnimalSnapshot.encode(odd, 1))["states"]
	check(kept.size() == 1 and kept[0].net_id == 7 and kept[0].flags == 7 and kept[0].activity == 2,
		"espèce au-delà de 255, numéro hors bornes : refusés")
	var many: Array[AnimalSnapshot.State] = []
	for i in 130:
		many.append(_snapshot_state(i + 1, Vector3.ONE))
	check(AnimalSnapshot.decode(AnimalSnapshot.encode(many, 1))["states"].size() == WS.ANIMAL_SNAPSHOT_MAX, "jamais plus de 96 par paquet")
	check(AnimalBrain.Activity.size() <= AnimalSnapshot.ACTIVITY_MASK + 1, "les activités tiennent dans 4 bits")
	# Octets mal formés : rien.
	var bad := data.duplicate()
	bad[0] = 2
	var short := data.slice(0, data.size() - 1)
	var count := data.duplicate()
	count[1] = 97
	check(AnimalSnapshot.decode(bad).is_empty() and AnimalSnapshot.decode(short).is_empty() and AnimalSnapshot.decode(count).is_empty()
		and AnimalSnapshot.decode(PackedByteArray()).is_empty() and AnimalSnapshot.decode(PackedByteArray([1])).is_empty(),
		"autre format, tronqué, vide : ignoré")
	check(AnimalSnapshot.is_newer_generation(1, 0) and AnimalSnapshot.is_newer_generation(2, 250) and not AnimalSnapshot.is_newer_generation(0, 1)
		and not AnimalSnapshot.is_newer_generation(9, 9) and AnimalSnapshot.is_newer_packet(3, 65530)
		and not AnimalSnapshot.is_newer_packet(65530, 3), "générations et paquets repassent par zéro")
	# Table des espèces : triée, au plus 255.
	var big := {}
	for i in 300:
		big["test:%03d" % i] = {}
	var table := AnimalSnapshot.species_table(big)
	check(table.size() == WS.ANIMAL_SPECIES_MAX and table[0] == "test:000" and table[254] == "test:254", "table des espèces : 255 au plus, triée")
	# Bornes de l'envoi.
	var farthest := 0.0
	var nearest := INF
	for level in WS.QUALITY_LEVELS:
		farthest = maxf(farthest, WS.QUALITY_PRESETS[level]["animal_distance"])
		nearest = minf(nearest, WS.QUALITY_PRESETS[level]["animal_distance"])
	check(WS.ANIMAL_SEND_RADIUS >= farthest + WS.PHOTO_MAX_DISTANCE and WS.ANIMAL_SEND_RADIUS < WS.ANIMAL_WAKE_RADIUS,
		"rayon d'envoi : au moins la distance de dessin et le mode photo, moins que le réveil")
	check(nearest >= WS.ANIMAL_WELCOME_MAX + WS.ANIMAL_WELCOME_LEASH and nearest >= WS.ANIMAL_WELCOME_SEEN,
		"troupeau d'accueil visible du départ en qualité basse")
	var rounds := ceili(float(WS.ANIMAL_AWAKE_MAX - WS.ANIMAL_SNAPSHOT_NEAR) / (WS.ANIMAL_SNAPSHOT_MAX - WS.ANIMAL_SNAPSHOT_NEAR))
	check(rounds / WS.ANIMAL_SYNC_RATE < WS.ANIMAL_STALE_SECONDS and WS.ANIMAL_EVENT_HOLD * WS.ANIMAL_SYNC_RATE >= 2.99,
		"tour de rôle (%d paquets) plus court que l'effacement, événement gardé trois paquets" % rounds)
	# Le message : sur son propre canal, non fiable et ordonné, du serveur seul.
	var rpc: Dictionary = (load("res://scenes/game.gd") as Script).get_rpc_config().get(&"receive_animals_state", {})
	check(rpc.get("channel") == WS.ANIMAL_CHANNEL and WS.ANIMAL_CHANNEL != 0
		and rpc.get("transfer_mode") == MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
		and rpc.get("rpc_mode") == MultiplayerAPI.RPC_MODE_AUTHORITY and rpc.get("call_local") == true,
		"receive_animals_state : canal %d (%s)" % [WS.ANIMAL_CHANNEL, rpc])


## États lus dans le prochain instantané d'un joueur : numéro -> State.
func _feed_of(k: AnimalKeeper, p: ServerPlayer) -> Dictionary:
	var out := {}
	var data := k.snapshot_for(p)
	if data.is_empty():
		return out
	for s: AnimalSnapshot.State in AnimalSnapshot.decode(data)["states"]:
		out[s.net_id] = s
	return out


func _test_animal_feed() -> void:
	_cleanup_test_world()
	var server := _start_beasts()
	var k := server.animal_keeper
	var A := AnimalBrain.Activity
	var ana := _beast_player(server, 61, "Ana", server.spawn_point)
	_live(server, 5.0)
	# Rayon, ordre, contenu.
	var data := k.snapshot_for(ana)
	var states: Array = AnimalSnapshot.decode(data)["states"]
	var expected := {}
	for b in k.all_beasts():
		if Vector2(b.pos.x - ana.position.x, b.pos.z - ana.position.z).length() <= WS.ANIMAL_SEND_RADIUS:
			expected[b.net_id] = b
	var sorted_ok := true
	var last := 0.0
	var close := true
	var table: Array = k.network_info()["species"]
	for s: AnimalSnapshot.State in states:
		var d := Vector2(s.pos.x - ana.position.x, s.pos.z - ana.position.z).length()
		sorted_ok = sorted_ok and d >= last - 0.2
		last = d
		var b: AnimalKeeper.Beast = expected.get(s.net_id)
		close = close and b != null and b.generation == s.generation and b.pos.distance_to(s.pos) < 0.1 \
			and table[s.species] == b.herd.def["key"] and absf(angle_difference(b.yaw, s.yaw)) < 0.02
	check(states.size() == expected.size() and states.size() > 0 and states.size() < k.awake_count() + 1 and sorted_ok and close,
		"les %d bêtes à 112 blocs ou moins (%d éveillées), les plus proches d'abord" % [states.size(), k.awake_count()])
	check(k.network_info()["enabled"] and table == Animals.keys() and server.world_info_for(ana, [])["animals"] == k.network_info(),
		"world_info : des bêtes, et la table des espèces")
	var packet: int = AnimalSnapshot.decode(k.snapshot_for(ana))["packet"]
	check(packet == int(AnimalSnapshot.decode(data)["packet"]) + 1, "paquets numérotés, joueur par joueur")
	# La méfiance de l'un ne se voit jamais chez l'autre.
	var bob := _beast_player(server, 62, "Bob", server.spawn_point + Vector3(2, 0, 0))
	_live(server, 0.2)
	var hit := k.beasts_near(ana.position, WS.ANIMAL_SEND_RADIUS)[0]
	k.strike(ana, hit)
	var for_ana := _feed_of(k, ana)
	var for_bob := _feed_of(k, bob)
	var wary_ana := 0
	var others := 0
	for id: int in for_ana:
		var b := k.beast_of(id, for_ana[id].generation)
		var is_wary: bool = for_ana[id].flags & AnimalSnapshot.FLAG_WARY != 0
		wary_ana += int(is_wary and b.herd == hit.herd)
		others += int(is_wary and b.herd != hit.herd)
	check(wary_ana == hit.herd.beasts.size() and others == 0, "frappée par Ana : son troupeau se méfie d'elle (%d)" % wary_ana)
	check(for_bob.has(hit.net_id) and for_bob.values().all(func(s: AnimalSnapshot.State) -> bool:
			return s.flags & AnimalSnapshot.FLAG_WARY == 0),
		"Bob n'en voit rien")
	check(for_ana[hit.net_id].activity == A.STARTLE and for_bob[hit.net_id].activity == A.STARTLE, "tous deux la voient sursauter")
	# Le sursaut est dans trois paquets de suite (0,6 s), puis elle fuit.
	var startled := 1
	for i in 5:
		_live(server, 1.0 / WS.ANIMAL_SYNC_RATE)
		startled += int(_feed_of(k, bob)[hit.net_id].activity == A.STARTLE)
	check(startled >= 3 and startled <= 4 and _feed_of(k, bob)[hit.net_id].activity != A.STARTLE, "sursaut gardé trois paquets (%d)" % startled)
	# Un événement sans décision derrière lui (contentement, repas) : pareil.
	k.show_event(hit, A.HAPPY)
	var happy := 0
	for i in 5:
		happy += int(_feed_of(k, bob)[hit.net_id].activity == A.HAPPY)
		_live(server, 1.0 / WS.ANIMAL_SYNC_RATE)
	check(happy >= 3 and happy <= 4 and hit.activity != A.HAPPY, "contentement gardé trois paquets (%d)" % happy)
	for i in WS.ANIMAL_HITS_TO_CHASE - 1:
		k.strike(ana, hit)
	_live(server, WS.ANIMAL_WARY_SECONDS + 1.0)
	for_ana = _feed_of(k, ana)
	check(k.is_chased(hit, ana.key) and not k.is_wary(hit, ana.key) and for_ana[hit.net_id].flags & AnimalSnapshot.FLAG_WARY != 0
		and _feed_of(k, bob)[hit.net_id].flags & AnimalSnapshot.FLAG_WARY == 0, "chassée par Ana : elle s'en méfie encore, pas de Bob")
	# Loin de toute bête : aucun paquet.
	bob.position = Vector3(6, 90, 6)
	bob.start_tracking(_beast_ms)
	check(k.snapshot_for(bob).is_empty(), "loin de toute bête : pas de paquet")
	server.players.erase(62)
	k.player_left(bob)
	check(not k._feeds.has(bob.key) and k._feeds.has(ana.key), "joueur parti : oublié")
	# Figées de nuit (captures) : couchées hors de leurs heures.
	k.frozen = true
	server.world_time = 0.0
	server.players.clear()
	_live(server, 1.1)
	server.players[61] = ana
	_live(server, 4.0)
	var lying := 0
	var day_beasts := 0
	for b in k.all_beasts():
		var sleeps: bool = b.herd.def["active"] == "day" and b.moves != AnimalGround.Moves.SWIM
		day_beasts += int(sleeps)
		lying += int(sleeps and k.shown_activity(b) == A.LIE)
	check(day_beasts > 0 and lying == day_beasts, "figées à minuit : les bêtes du jour sont couchées (%d)" % lying)
	server.players.clear()
	_stop_server_only()
	_cleanup_test_world()
	# Trop de bêtes : les plus proches toujours, les autres à tour de rôle.
	var crowd: Array[AnimalKeeper.Beast] = []
	for i in WS.ANIMAL_AWAKE_MAX:
		var b := AnimalKeeper.Beast.new()
		b.net_id = i + 1
		crowd.append(b)
	var feed := AnimalKeeper.Feed.new()
	var seen := {}
	var longest := 0
	var near_ok := true
	for n in range(1, 31):
		feed.packet = n
		if n == 15: # deux bêtes échangent leur rang
			var swap := crowd[10]
			crowd[10] = crowd[150]
			crowd[150] = swap
		var out := AnimalKeeper._take_turns(feed, crowd)
		near_ok = near_ok and out.size() == WS.ANIMAL_SNAPSHOT_MAX and out.slice(0, WS.ANIMAL_SNAPSHOT_NEAR) == crowd.slice(0, WS.ANIMAL_SNAPSHOT_NEAR)
		for b in out:
			longest = maxi(longest, n - int(seen.get(b.net_id, 0)))
			seen[b.net_id] = n
	check(near_ok and seen.size() == crowd.size() and longest <= 3 and longest / WS.ANIMAL_SYNC_RATE < WS.ANIMAL_STALE_SECONDS,
		"160 bêtes : 96 par paquet, chacune au moins tous les %d paquets" % longest)


## Affichage des bêtes, sans partie ni serveur : l'AnimalField nourri d'octets.
func _test_animal_field() -> void:
	var field := AnimalField.new()
	root.add_child(field)
	field.set_process(false)
	var at := Vector3(100.5, 70, 200.5)
	var one := func(s: AnimalSnapshot.State, packet: int) -> void:
		field.receive(AnimalSnapshot.encode([s], packet))
	# Avant le monde, ou sans bêtes : rien.
	one.call(_snapshot_state(3, at), 1)
	for info: Variant in [null, {}, {"enabled": false, "species": []}, {"enabled": true}, "oui"]:
		field.setup(info, null)
		one.call(_snapshot_state(3, at), 1)
	check(not field.enabled and field.views.is_empty() and field.packets_received == 0, "sans bêtes dans la partie : tout est ignoré")
	field.setup({"enabled": true, "species": [DEER, "monpack:griffon"]}, null)
	one.call(_snapshot_state(3, at, 1.0, AnimalBrain.Activity.GRAZE, AnimalSnapshot.FLAG_WARY, 0, 5), 10)
	var v := field.view_of(3, 5)
	check(v != null and v.position.distance_to(at) < 0.05 and v.species_key == DEER and v.is_wary() and v.pose == AnimalView.Pose.GRAZE,
		"premier état : la bête apparaît, à sa place")
	field.advance(0.1)
	check(v.visible and v.transparency > 0.5, "elle apparaît en fondu")
	field.advance(0.4)
	check(v.visible and v.transparency == 0.0 and field.drawn_count() == 1, "puis tout à fait")
	# Lissage, sans dépasser ; saut au loin.
	one.call(_snapshot_state(3, at + Vector3(1, 0, 0), 1.0, AnimalBrain.Activity.WALK, 0, 0, 5), 11)
	field.advance(1.0 / 60.0)
	var x := v.position.x - at.x
	check(x > 0.02 and x < 0.5 and not v.is_wary() and v.pose == AnimalView.Pose.STAND, "elle suit en douceur (%.2f)" % x)
	for i in 50:
		field.advance(1.0 / 60.0)
	check(absf(v.position.x - at.x - 1.0) < 0.05 and field.view_of(3, 5) == v, "jusqu'à sa place")
	one.call(_snapshot_state(3, at + Vector3(20, 0, 0), 1.0, 0, 0, 0, 5), 12)
	check(v.position.distance_to(at + Vector3(20, 0, 0)) < 0.05, "saut de 20 blocs : d'un coup")
	# Paquet en retard, octets mal formés, génération passée : ignorés.
	one.call(_snapshot_state(3, at, 0.0, 0, 0, 0, 5), 11)
	field.receive(PackedByteArray([9, 9, 9, 9]))
	one.call(_snapshot_state(3, at, 0.0, 0, 0, 0, 4), 13)
	check(v.target.distance_to(at + Vector3(20, 0, 0)) < 0.05 and field.packets_ignored == 2 and field.views.size() == 1,
		"paquet en retard, mal formé, génération passée : ignorés")
	# Numéro repris : l'ancienne s'efface, la nouvelle apparaît.
	one.call(_snapshot_state(3, at, 0.0, 0, 0, 1, 6), 14)
	var w := field.view_of(3, 6)
	check(w != null and w != v and field.view_of(3, 5) == null and v.leaving, "génération suivante : une autre bête")
	# Espèce inconnue de ce jeu, rang hors de la table : silhouette neutre.
	check(w.species_key == "monpack:griffon" and w.def["known"] == false and w.mesh.get_surface_count() == 1
		and w.mesh.get_aabb().size.y > 0.3, "espèce inconnue : silhouette neutre")
	one.call(_snapshot_state(9, at, 0.0, 15, 0, 200, 0), 15)
	check(field.view_of(9, 0) != null and field.view_of(9, 0).species_key == WS.ANIMAL_UNKNOWN_KEY and not Animals.is_known(WS.ANIMAL_UNKNOWN_KEY)
		and field.view_of(9, 0).activity < AnimalBrain.Activity.size(), "rang et activité hors bornes : pareil, sans erreur")
	for i in 3:
		field.advance(0.2)
	check(field._leaving.is_empty() and field.views.size() == 2, "la précédente a fini de s'effacer")
	# Sans nouvelles : effacée après ANIMAL_STALE_SECONDS, en fondu.
	var clock := 0.0
	field.receive(AnimalSnapshot.encode([_snapshot_state(3, at, 0, 0, 0, 1, 6), _snapshot_state(9, at, 0, 0, 0, 1, 0)], 16))
	while clock < WS.ANIMAL_STALE_SECONDS - 0.05:
		field.advance(0.05)
		clock += 0.05
	check(field.views.size() == 2 and not w.leaving, "sans nouvelles depuis moins d'une seconde : toujours là")
	while not field.views.is_empty() and clock < 5.0:
		field.advance(0.05)
		clock += 0.05
	check(clock > WS.ANIMAL_STALE_SECONDS and clock <= WS.ANIMAL_STALE_SECONDS + 0.5, "puis effacée (%.2f s)" % clock)
	# Longue absence de bêtes : les numéros de paquet recommencent sans gêne.
	one.call(_snapshot_state(3, at, 0, 0, 0, 0, 7), 4)
	check(field.view_of(3, 7) != null, "après un long silence, le premier paquet compte")
	# Une très longue image ne fait clignoter personne.
	field.advance(4.0)
	check(field.view_of(3, 7) != null and field.view_of(3, 7).visible and not field.view_of(3, 7).leaving, "image de quatre secondes : toujours là")
	field.clear()
	check(field.views.is_empty(), "tout effacé")
	field.free()
	# Sol trouvé : le plus proche de la hauteur reçue, NAN en l'air ou enterrée.
	var ground := func(top: int) -> float:
		return AnimalView.find_ground(Vector3i(0, 70, 0), func(p: Vector3i) -> bool: return p.y < top)
	check(ground.call(70) == 70.0 and ground.call(71) == 71.0 and ground.call(68) == 68.0 and ground.call(72) == 72.0
		and is_nan(ground.call(60)) and is_nan(ground.call(90)), "pieds recollés au sol, à deux blocs au plus")
	# Une pente d'un bloc par colonne (la plus raide qu'elle monte), montée tout
	# droit ou de biais, puis descendue, au pas, à la course et à la vitesse la
	# plus grande : jamais dans le sol de plus d'ANIMAL_FOOT_SINK bloc, ni bien
	# au-dessus ; à l'arrêt, juste dessus.
	for speed: float in [WS.ANIMAL_WALK_SPEED_DEFAULT, float(Animals.species(DEER)["speed"]["run"]), WS.ANIMAL_SPEED_MAX]:
		for way: Vector2i in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(-1, 0)]:
			var run := _run_on_stairs(speed, way)
			var limit := WS.ANIMAL_MAX_STEP_UP + 0.05
			check(run["low"] >= -WS.ANIMAL_FOOT_SINK - 0.001 and run["high"] <= limit and run["mean"] >= -0.05 and run["mean"] <= 0.5
				and run["rest"] < 0.05, "pente vers %s à %.1f blocs/s : pieds de %.2f à %.2f du sol, %.2f en moyenne, %.2f à l'arrêt"
				% [way, speed, run["low"], run["high"], run["mean"], run["rest"]])
	# Un bloc posé sous elle, puis cassé : le sol est cherché de nouveau. Un mur
	# de deux blocs dont elle coupe le coin : elle n'y monte pas. Saut : le sol
	# d'avant est oublié.
	var stairs := StairsWorld.new()
	stairs.slope = 0
	var on_stairs := AnimalField.new()
	root.add_child(on_stairs)
	on_stairs.set_process(false)
	on_stairs.setup({"enabled": true, "species": [DEER]}, stairs)
	var spot := Vector3(20.5, StairsWorld.BASE, 20.5)
	var settle := func(p: Vector3, packet: int) -> float:
		on_stairs.receive(AnimalSnapshot.encode([_snapshot_state(3, p)], packet))
		for i in 40:
			on_stairs.advance(1.0 / 60.0)
		return on_stairs.view_of(3, 0).position.y - StairsWorld.BASE
	check(absf(settle.call(spot, 1)) < 0.05, "à plat : au sol")
	stairs.change(Vector3i(spot), Blocks.STONE)
	check(absf(settle.call(spot, 2) - 1.0) < 0.05, "bloc posé sous elle : elle monte dessus")
	stairs.change(Vector3i(spot), Blocks.AIR)
	check(absf(settle.call(spot, 3)) < 0.05, "bloc cassé : elle redescend")
	for y in 2:
		stairs.change(Vector3i(spot) + Vector3i(1, y, 0), Blocks.STONE)
	on_stairs.receive(AnimalSnapshot.encode([_snapshot_state(3, spot + Vector3(2, 0, 1))], 4))
	var top := 0.0
	for i in 60:
		on_stairs.advance(1.0 / 60.0)
		top = maxf(top, on_stairs.view_of(3, 0).position.y - StairsWorld.BASE)
	check(top < 0.05 and on_stairs.view_of(3, 0).position.distance_to(spot + Vector3(2, 0, 1)) < 0.05,
		"coin d'un mur de deux blocs coupé : elle reste au sol (%.2f)" % top)
	stairs.slope = 1
	var up := Vector3(40.5, StairsWorld.BASE + 40, 20.5)
	on_stairs.receive(AnimalSnapshot.encode([_snapshot_state(3, up)], 5))
	on_stairs.advance(1.0 / 60.0)
	check(on_stairs.view_of(3, 0).position.distance_to(up) < 0.05, "saut loin et haut : au sol d'arrivée tout de suite")
	# Hors de la distance d'affichage : le sol d'avant est oublié (elle est à la
	# hauteur reçue, pas à celle de l'endroit où on l'a perdue de vue) ; de
	# retour, elle est recollée au sol d'où elle est.
	stairs.slope = 0
	settle.call(spot, 6)
	var away := on_stairs.view_of(3, 0)
	var ledge := spot + Vector3(3, 5, 0)
	stairs.change(Vector3i(ledge) + Vector3i.DOWN, Blocks.STONE)
	for i in 30:
		away.advance(1.0 / 60.0, false)
	check(not away.visible, "trop loin : elle s'efface")
	away.set_state(_snapshot_state(3, ledge + Vector3(0, 0.25, 0)))
	for i in 120:
		away.advance(1.0 / 60.0, false)
	check(not away.visible and away.position.distance_to(ledge + Vector3(0, 0.25, 0)) < 0.05,
		"au loin, cinq blocs plus haut : à la hauteur reçue (%.2f)" % (away.position.y - ledge.y))
	for i in 40:
		away.advance(1.0 / 60.0, true)
	check(away.visible and away.position.distance_to(ledge) < 0.05, "de retour : recollée au sol (%.2f)" % (away.position.y - ledge.y))
	on_stairs.free()
	stairs.free()
	# Corps provisoires : chaque espèce, chaque attitude, dans sa taille.
	var bad := ""
	for key in Animals.keys():
		var def := Animals.species(key)
		var size: Vector3 = def["size"]
		for pose: AnimalView.Pose in AnimalView.Pose.values():
			var box := AnimalView.pose_mesh(def, pose).get_aabb()
			if box.position.y < -0.02 or box.end.y > size.y * 1.35 or box.size.z > size.z * 2.0 or box.size.x > size.x * 1.6 \
					or box.size.y < size.y * 0.3:
				bad = "%s, attitude %d : %s pour %s" % [key, pose, box, size]
	check(bad.is_empty(), "corps en boîtes à la taille de chaque espèce %s" % bad)
	check(AnimalView.pose_mesh(Animals.species(DEER), AnimalView.Pose.LIE).get_aabb().size.y
		< AnimalView.pose_mesh(Animals.species(DEER), AnimalView.Pose.STAND).get_aabb().size.y * 0.8, "couchée : plus basse")


## Faux monde des tests d'affichage : un escalier de `slope` blocs par colonne
## vers l'est (x), et les blocs changés à la main.
class StairsWorld extends World:
	const BASE := 100
	var slope := 1
	var changed := {}

	func is_ready_for_play() -> bool:
		return true

	func get_block(p: Vector3i) -> int:
		return changed.get(p, Blocks.STONE if p.y < BASE + p.x * slope else Blocks.AIR)

	func change(p: Vector3i, block_id: int) -> void:
		changed[p] = block_id
		block_changed.emit(p, block_id)


## Une bête avance de colonne en colonne sur un escalier, comme le serveur la
## déplace (hauteur interpolée d'un centre à l'autre), vue à 60 images par
## seconde d'après les états envoyés à ANIMAL_SYNC_RATE. Rend l'écart des pieds
## au sol de sa colonne : le plus bas, le plus haut, en moyenne, puis à l'arrêt.
func _run_on_stairs(speed: float, way: Vector2i) -> Dictionary:
	var stairs := StairsWorld.new()
	var v := AnimalView.new()
	root.add_child(v)
	v.setup(1, 0, DEER, stairs)
	var out := {"low": INF, "high": -INF, "mean": 0.0, "rest": INF}
	var length := Vector2(way).length()
	var columns := ceili(4.0 * speed / length)
	var start := Vector2i(columns + 5, columns + 5)
	var frames := roundi(columns * length / speed * 60.0)
	var per_state := roundi(60.0 / WS.ANIMAL_SYNC_RATE)
	for i in frames + 120:
		if i % per_state == 0:
			var done := minf(i / 60.0 * speed / length, columns)
			var from := start + way * floori(done)
			var part := done - floorf(done)
			var x := lerpf(from.x, from.x + way.x, part)
			v.set_state(_snapshot_state(1, Vector3(x + 0.5, StairsWorld.BASE + x, lerpf(from.y, from.y + way.y, part) + 0.5)))
		v.advance(1.0 / 60.0, true)
		var gap := v.position.y - StairsWorld.BASE - floorf(v.position.x)
		if i < frames:
			out["low"] = minf(out["low"], gap)
			out["high"] = maxf(out["high"], gap)
			out["mean"] += gap / frames
		else:
			out["rest"] = absf(gap)
	v.free()
	stairs.free()
	return out


## Partie solo avec ses bêtes : éveillées autour du joueur, jamais dans la
## garde du départ, endormies au loin ; rien de nouveau dans le dossier.
func _test_solo_animals() -> void:
	_stop_game()
	await process_frame
	_remove_world(TEST_WORLD_BEASTS)
	var player: Player = await _start_game(TEST_WORLD_BEASTS, WS.RULES_DEFAULT, true)
	check(player != null, "partie avec des bêtes lancée")
	if player == null:
		return
	var server: GameServer = _game.server
	var k := server.animal_keeper
	server.set_world_time(NOON)
	var t := Time.get_ticks_msec()
	while k.herds.size() < 2 and Time.get_ticks_msec() - t < 10000:
		await physics_frame
	await _frames(60)
	check(k.enabled and k.awake_count() > 0 and k._welcome_awake(), "des bêtes autour du joueur, le troupeau d'accueil compris (%d)" % k.awake_count())
	check(_game.world_rules.animals_enabled(), "le client sait qu'il y a des bêtes")
	var sc := HerdSites.spawn_column(server.spawn_point)
	var bad := ""
	for i in 30:
		await _frames(10)
		for b in k.all_beasts():
			if HerdSites.chebyshev(b.column, sc) <= WS.ANIMAL_SPAWN_KEEP_OUT:
				bad = "%s dans la garde du départ" % b.key
			var e := _beast_problem(server, b)
			if not e.is_empty():
				bad = e
	check(bad.is_empty(), "cinq secondes de vie : %s" % bad)
	check(k.all_beasts().any(func(b: AnimalKeeper.Beast) -> bool:
		return Vector2(b.pos.x - server.spawn_point.x, b.pos.z - server.spawn_point.z).length() <= WS.ANIMAL_WELCOME_SEEN + 12.0),
		"une bête visible du départ")
	# Affichées chez lui d'après les instantanés, à leur place, au sol.
	var field: AnimalField = _game.animal_field
	# On les fige quand l'une d'elles, assez près pour être dessinée, est à
	# l'arrêt au sol (elle sert plus bas).
	var still: AnimalKeeper.Beast = null
	t = Time.get_ticks_msec()
	while still == null and Time.get_ticks_msec() - t < 30000:
		await physics_frame
		for b in k.beasts_near(player.global_position, field.draw_distance * 0.75):
			if b.moves != AnimalGround.Moves.SWIM and not b.moving:
				still = b
				break
	k.frozen = true
	await _frames(90)
	var lost := ""
	var shown := 0
	for b in k.beasts_near(player.global_position, WS.ANIMAL_SEND_RADIUS - 4.0):
		var v := field.view_of(b.net_id, b.generation)
		if v == null or v.position.distance_to(b.pos) > 1.0 or v.species_key != b.herd.def["key"]:
			lost = "%s en %s, vue en %s" % [b.key, b.pos, v.position if v != null else Vector3.INF]
		shown += 1
	check(lost.is_empty() and shown > 0 and field.views.size() >= shown, "les %d bêtes proches affichées à leur place %s" % [shown, lost])
	check(field.enabled and field.species == Animals.keys() and field.packets_received > 10 and field.packets_ignored == 0
		and field.largest_packet <= 1156, "instantanés reçus en solo (%s)" % field.debug_text())
	check(_game.hud._debug_text().contains("Bêtes : "), "compte des bêtes dans F3")
	var draw := field.draw_distance
	field.draw_distance = 0.0
	await _frames(40)
	check(field.drawn_count() == 0 and field.views.size() >= shown, "au-delà de la distance d'affichage : pas dessinées")
	field.draw_distance = draw
	# Un bloc posé sous l'une d'elles chez ce client, puis cassé : le sol est
	# cherché de nouveau.
	check(still != null and not still.moving, "une bête à l'arrêt près du joueur")
	if still != null:
		var feet := Vector3i(still.column.x, still.feet, still.column.y)
		var before: int = _game.world.get_block(feet)
		var heights: Array[float] = []
		for block_id: int in [before, Blocks.STONE, before]:
			_game.world.apply_block_change(feet, block_id)
			await _frames(60)
			var v := field.view_of(still.net_id, still.generation)
			heights.append(v.position.y - still.feet if v != null else INF)
		check(absf(heights[0]) < 0.1 and absf(heights[1] - 1.0) < 0.1 and absf(heights[2]) < 0.1,
			"bloc posé sous elle, puis cassé : elle monte dessus et redescend (%s)" % [heights])
	await _touch_a_beast(player)
	k.frozen = false
	# Le joueur s'en va au loin : elles dorment.
	var here := k.herds.keys()
	var home := player.global_position
	_teleport(player, home + Vector3(2.0 * WS.ANIMAL_SLEEP_RADIUS + 100.0, 40, 0))
	t = Time.get_ticks_msec()
	while here.any(func(key: String) -> bool: return k.herds.has(key)) and Time.get_ticks_msec() - t < 10000:
		await physics_frame
	check(here.size() >= 2 and not here.any(func(key: String) -> bool: return k.herds.has(key)), "joueur au loin : les %d troupeaux du départ dorment"
		% here.size())
	await _frames(roundi((WS.ANIMAL_STALE_SECONDS + 0.5) * Engine.physics_ticks_per_second))
	var far_away := 0
	for id: int in field.views:
		var v: AnimalView = field.views[id]
		far_away += int(Vector2(v.target.x - player.global_position.x, v.target.z - player.global_position.z).length() > WS.ANIMAL_SEND_RADIUS + 8.0)
	check(far_away == 0, "celles du départ ne sont plus affichées (%d affichées ici)" % field.views.size())
	server.save_all()
	var names := _tree_of(WorldSave.world_dir(TEST_WORLD_BEASTS))
	check(names.all(func(f: String) -> bool: return not f.contains("animal") and not f.contains("herd") and not f.contains("bete"))
		and names.filter(func(f: String) -> bool: return not f.contains("/")).all(func(f: String) -> bool:
			return ["world.json", "rafts.json", "bases.json", "waystones.json"].has(f)), "aucun fichier des bêtes (%s)" % [names])
	_stop_game()
	await process_frame
	_remove_world(TEST_WORLD_BEASTS)
	player = await _start_game()
	check(player != null and not _game.server.animal_keeper.enabled and not _game.world_rules.animals_enabled(), "les autres parties de test : sans bêtes")


# --- Bêtes : viser, approcher la main, frapper (étape 6) ------------------------------

## Ce que le serveur de test envoie, sans réseau : une fausse partie (les
## fonctions que le serveur appelle chez les joueurs) dont les RPC sont notés
## au lieu de partir. Un par appel : {peer, method, args}.
class StubGame:
	extends Node

	func receive_message(_text: String) -> void:
		pass

	func receive_inventory(_data: Dictionary) -> void:
		pass

	func receive_player_gesture(_peer_id: int, _gesture: int) -> void:
		pass

	func receive_player_emote(_peer_id: int, _key: String) -> void:
		pass

	func receive_journal_entry(_category: String, _key: String, _entry: Dictionary) -> void:
		pass

	func receive_discovery(_category: String, _key: String, _by: String, _day: int) -> void:
		pass


class RpcLog:
	extends MultiplayerAPIExtension

	var calls: Array[Dictionary] = []

	func _rpc(peer: int, _object: Object, method: StringName, args: Array) -> Error:
		calls.append({"peer": peer, "method": str(method), "args": args})
		return OK

	func _poll() -> Error:
		return OK

	func _get_unique_id() -> int:
		return WS.SERVER_PEER_ID

	func _get_peer_ids() -> PackedInt32Array:
		return PackedInt32Array()

	func _get_remote_sender_id() -> int:
		return 0

	func _get_multiplayer_peer() -> MultiplayerPeer:
		return null

	func _set_multiplayer_peer(_peer: MultiplayerPeer) -> void:
		pass

	func _object_configuration_add(_object: Object, _configuration: Variant) -> Error:
		return OK

	func _object_configuration_remove(_object: Object, _configuration: Variant) -> Error:
		return OK

	## Appels depuis le dernier take, et repart de zéro.
	func take() -> Array[Dictionary]:
		var out := calls.duplicate()
		calls.clear()
		return out

	## Ceux de `method`, réduits à [joueur, argument…].
	static func of(list: Array[Dictionary], method: String) -> Array:
		return list.filter(func(c: Dictionary) -> bool: return c["method"] == method) \
			.map(func(c: Dictionary) -> Array: return [c["peer"]] + (c["args"] as Array))


## Donne une fausse partie au serveur de test ; à retirer par _drop_stub_game.
func _give_stub_game(server: GameServer) -> RpcLog:
	var stub := StubGame.new()
	stub.name = "FaussePartie"
	root.add_child(stub)
	var log := RpcLog.new()
	set_multiplayer(log, stub.get_path())
	server.game = stub
	return log


func _drop_stub_game(server: GameServer) -> void:
	var stub: Node = server.game
	server.game = null
	set_multiplayer(null, stub.get_path())
	stub.free()


func _test_animal_aim() -> void:
	var size := Vector3(0.6, 1.0, 2.0)
	var feet := Vector3(10, 64, 20)
	var chest := feet + Vector3(0, 0.5, 0)
	# De face (l'avant vers -z), de côté, de dessus.
	check(is_equal_approx(AnimalAim.ray_distance(chest + Vector3(0, 0, -5), Vector3.BACK, feet, 0.0, size), 4.0)
		and is_equal_approx(AnimalAim.ray_distance(chest + Vector3(5, 0, 0), Vector3.LEFT, feet, 0.0, size), 4.7)
		and is_equal_approx(AnimalAim.ray_distance(chest + Vector3(0, 5, 0), Vector3.DOWN, feet, 0.0, size), 4.5), "de face, de côté, de dessus")
	# Le cap tourne la boîte : un quart de tour échange largeur et longueur.
	check(absf(AnimalAim.ray_distance(chest + Vector3(5, 0, 0), Vector3.LEFT, feet, PI / 2.0, size) - 4.0) < 1e-4
		and absf(AnimalAim.ray_distance(chest + Vector3(0, 0, -5), Vector3.BACK, feet, -PI / 2.0, size) - 4.7) < 1e-4, "le cap compte")
	var diagonal := AnimalAim.ray_distance(chest + Vector3(0.8, 0, -5), Vector3.BACK, feet, 0.0, size)
	var turned := AnimalAim.ray_distance(chest + Vector3(0.8, 0, -5), Vector3.BACK, feet, -PI / 4.0, size)
	var other_way := AnimalAim.ray_distance(chest + Vector3(0.8, 0, -5), Vector3.BACK, feet, PI / 4.0, size)
	check(diagonal == INF and turned < 5.0 and other_way > turned, "en biais : le bon côté (%.2f, %.2f)" % [turned, other_way])
	# Derrière, à côté, au-dessus, rayon parallèle à une face, depuis dedans.
	check(AnimalAim.ray_distance(chest + Vector3(0, 0, -5), Vector3.FORWARD, feet, 0.0, size) == INF
		and AnimalAim.ray_distance(chest + Vector3(0.31, 0, -5), Vector3.BACK, feet, 0.0, size) == INF
		and AnimalAim.ray_distance(feet + Vector3(0, 1.01, -5), Vector3.BACK, feet, 0.0, size) == INF, "dans le dos, à côté, au-dessus : manquée")
	check(AnimalAim.ray_distance(chest, Vector3.UP, feet, 0.7, size) == 0.0 and AnimalAim.distance_to(chest, feet, 0.7, size) == 0.0,
		"depuis dedans : 0")
	check(is_equal_approx(AnimalAim.distance_to(feet + Vector3(3.3, 0.5, 0), feet, 0.0, size), 3.0)
		and absf(AnimalAim.distance_to(feet + Vector3(3.3, 0.5, 0), feet, PI / 2.0, size) - 2.3) < 1e-4
		and is_equal_approx(AnimalAim.distance_to(feet + Vector3(0, 4.0, 0), feet, 0.0, size), 3.0), "distance au point le plus proche")
	# Le long d'un rayon quelconque, le point touché est sur la boîte.
	var fine := true
	for i in 200:
		var from := feet + Vector3(sin(i * 1.7), 0.3 + 0.5 * sin(i * 0.9), cos(i * 1.7)) * 5.0
		var dir := (feet + Vector3(0.2 * sin(i * 3.1), 0.5, 0.6 * cos(i * 2.3)) - from).normalized()
		var d := AnimalAim.ray_distance(from, dir, feet, i * 0.37, size)
		fine = fine and (d == INF or AnimalAim.distance_to(from + dir * d, feet, i * 0.37, size) < 1e-3)
	check(fine, "le rayon s'arrête sur la boîte")
	check(BlockInteraction.block_distance(Vector3(0.5, 0.5, -3), Vector3.BACK, Vector3i.ZERO) == 3.0
		and BlockInteraction.block_distance(Vector3(1.5, 0.5, -3), Vector3.BACK, Vector3i.ZERO) == INF, "distance d'un bloc le long du rayon")
	# Bêtes affichées : la plus proche du rayon, ni cachée ni en train de s'effacer.
	var field := AnimalField.new()
	root.add_child(field)
	field.set_process(false)
	field.setup({"enabled": true, "species": [DEER, BUSTARD]}, null)
	var near := _snapshot_state(1, Vector3(10, 64, 16))
	var far := _snapshot_state(2, Vector3(10, 64, 13), 0.0, 0, 0, 1)
	var aside := _snapshot_state(3, Vector3(14, 64, 16))
	field.receive(AnimalSnapshot.encode([near, far, aside], 1))
	var eye := Vector3(10, 64.6, 20)
	check(field.ray_hit(eye, Vector3.FORWARD, WS.PLAYER_REACH).is_empty(), "pas encore dessinées : rien à viser")
	field.advance(0.4)
	field.advance(0.4)
	var hit := field.ray_hit(eye, Vector3.FORWARD, 10.0)
	check(not hit.is_empty() and hit["view"] == field.view_of(1, 0)
		and absf(hit["distance"] - (4.0 - field.view_of(1, 0).def["size"].z / 2.0)) < 0.05, "la plus proche des deux (%s)" % [hit])
	check(field.ray_hit(eye, Vector3.FORWARD, 2.0).is_empty() and field.ray_hit(eye, Vector3.BACK, 10.0).is_empty(), "hors de portée, dans le dos : rien")
	field.view_of(1, 0).leaving = true
	check(field.ray_hit(eye, Vector3.FORWARD, 10.0).get("view") == field.view_of(2, 0), "elle s'efface : celle de derrière")
	# Visée : un voile par bête, le matériau du corps reste partagé.
	var v := field.view_of(2, 0)
	v.set_aimed(true)
	check(v.material_overlay != null and v.material_override == field.view_of(3, 0).material_override
		and field.view_of(3, 0).material_overlay == null, "visée : elle seule s'éclaircit")
	v.set_aimed(false)
	check(v.material_overlay == null, "plus visée : comme avant")
	# Bouffée : une par coup, même quand le serveur répond ; une pour le coup
	# d'un autre ; elle disparaît seule.
	var A := AnimalBrain.Activity
	field.puff(v)
	far.activity = A.STARTLE
	field.receive(AnimalSnapshot.encode([far], 2))
	check(field.puffs_made == 1, "son propre coup : le sursaut reçu ne fait pas de seconde bouffée")
	for i in 20:
		field.advance(0.1)
		far.activity = A.RUN
		field.receive(AnimalSnapshot.encode([far], 3 + i))
	check(field.puffs.is_empty() and field.get_children().all(func(n: Node) -> bool: return n is AnimalView or n.is_queued_for_deletion()), "la bouffée s'efface")
	far.activity = A.STARTLE
	field.receive(AnimalSnapshot.encode([far], 40))
	field.receive(AnimalSnapshot.encode([far], 41))
	check(field.puffs_made == 2, "frappée par un autre joueur : une bouffée aussi (%d)" % field.puffs_made)
	field.free()
	# Brins : aux couleurs du pelage (jamais autre chose), bornés, au-dessus du
	# sol, disparus à la fin, toujours les mêmes pour une bouffée donnée.
	var neat := true
	for key in Animals.keys():
		var def := Animals.species(key)
		for i in AnimalPuff.PIECES:
			neat = neat and [def["look"]["coat"], def["look"]["belly"]].has(AnimalPuff.piece_color(def, i))
			for t: float in [0.0, 0.3, 0.7, AnimalPuff.LIFE]:
				var piece := AnimalPuff.piece(def, 7, i, t)
				neat = neat and piece.is_finite() and piece.origin.y > 0.0 and piece.origin.length() < 3.0 \
					and piece == AnimalPuff.piece(def, 7, i, t)
			neat = neat and AnimalPuff.piece(def, 7, i, AnimalPuff.LIFE).basis.get_scale().length() < 1.01 \
				and AnimalPuff.piece(def, 7, i, AnimalPuff.LIFE).basis.y.length() < 0.001
	check(neat, "bouffée : couleurs du pelage, brins bornés, disparus à la fin")


## Présents d'un joueur (core/animal_gifts.gd), logique pure.
func _test_animal_gifts() -> void:
	var g := AnimalGifts.new()
	var one := "waystone:herd.12_30/2"
	check(g.to_save() == null and g.is_ready(one, DEER, 3, 41), "jamais reçu : prêt, rien à sauvegarder")
	g.note(one, DEER, 41)
	check(not g.is_ready(one, DEER, 3, 41) and not g.is_ready(one, DEER, 3, 43) and g.is_ready(one, DEER, 3, 44)
		and g.is_ready("waystone:herd.12_30/1", DEER, 3, 41), "de nouveau trois jours plus tard ; les autres bêtes sont à part")
	check(g.is_ready(one, BUSTARD, 3, 41), "la cellule a changé d'espèce : prêt")
	check(g.is_ready(one, DEER, 3, 40), "noté plus tard qu'aujourd'hui (l'heure a reculé) : prêt")
	check(g.to_save() == {one: {"day": 41, "species": DEER}}, "sauvegarde : jour et espèce (%s)" % [g.to_save()])
	# Aller et retour par le fichier (JSON : nombres à virgule).
	var again := AnimalGifts.new()
	again.load_save(JSON.parse_string(JSON.stringify(g.to_save())))
	check(again.to_save() == g.to_save() and not again.is_ready(one, DEER, 3, 42), "relu à l'identique")
	# Oubli, dans un sens et dans l'autre.
	again.note("waystone:herd.1_1/0", DEER, 41 + WS.ANIMAL_GIFT_MEMORY_DAYS)
	check((again.to_save() as Dictionary).size() == 2, "%d jours : encore retenu" % WS.ANIMAL_GIFT_MEMORY_DAYS)
	again.note("waystone:herd.1_1/0", DEER, 42 + WS.ANIMAL_GIFT_MEMORY_DAYS)
	check((again.to_save() as Dictionary).keys() == ["waystone:herd.1_1/0"], "au-delà : oublié")
	again.prune(1)
	check(again.to_save() == null, "l'heure a beaucoup reculé : oublié aussi")
	check(WS.ANIMAL_GIFT_MEMORY_DAYS >= WS.ANIMAL_GIFT_DAYS_MAX, "jamais oublié avant d'être de nouveau prêt")
	# Valeurs illisibles : gardées telles quelles, elles ne bloquent rien.
	var odd := {one: {"day": "mardi", "species": DEER}, "b": 7, "c": {"day": 3}, "d": {"day": 2.5, "species": DEER}, "e": null,
		"pack:nid/1": {"day": 40, "species": "pack:griffon", "mood": "ravi"}}
	g.load_save(odd)
	check(g.is_ready(one, DEER, 3, 41) and g.is_ready("b", DEER, 3, 41) and g.is_ready("c", DEER, 3, 41) and g.to_save() == odd,
		"valeurs mal formées : prêtes, réécrites telles quelles (%s)" % [g.to_save()])
	check(not g.is_ready("pack:nid/1", "pack:griffon", 2, 41), "bête d'un pack absent : retenue, champ inconnu compris")
	g.note(one, DEER, 41)
	check(not g.is_ready(one, DEER, 3, 41) and (g.to_save() as Dictionary)[one] == odd[one], "un présent donné depuis : un seul, la valeur illisible reste")
	for whole: Variant in [["liste"], "texte", 12]:
		g.load_save(whole)
		g.note(one, DEER, 41)
		check(g.to_save() == whole and not g.is_ready(one, DEER, 3, 41), "champ entier illisible (%s) : gardé tel quel" % [whole])
	# Fichier du joueur : absent tant qu'il n'y a rien ; à côté de l'inventaire.
	var p := ServerPlayer.new(5, "Ana", "")
	check(not p.to_dict().has("animal_gifts") and ServerPlayer.KNOWN_KEYS.has("animal_gifts"), "aucun présent : pas de champ")
	p.animal_gifts.note(one, DEER, 41)
	var back := ServerPlayer.new(5, "Ana", "")
	back.load_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	check(p.to_dict()["animal_gifts"] == {one: {"day": 41, "species": DEER}} and not back.animal_gifts.is_ready(one, DEER, 3, 42),
		"présents dans le fichier du joueur")


## Textes dits au joueur (section « betes » de carnet.json, AnimalTexts).
func _test_animal_texts() -> void:
	var have := CarnetContent.keys_of(Journal.BETES)
	have.sort()
	check(have == Animals.keys(), "textes pour les espèces du jeu, et elles seules (%s)" % [have])
	var fine := true
	for key in Animals.keys():
		var gift: Dictionary = Animals.species(key)["gift"]
		var said := [AnimalTexts.shoo(key)]
		if not gift.is_empty():
			var given := AnimalTexts.gift(key, gift["item"], gift["n"])
			fine = fine and given.begins_with(Hud.item_notice(gift["item"], gift["n"]) + ",") and given.contains("présent")
			said.append_array([given, AnimalTexts.empty(key)])
		for field: String in [CarnetContent.FIELD_SHOO_LOG] + ([] if gift.is_empty() else [CarnetContent.FIELD_GIFT_LOG, CarnetContent.FIELD_EMPTY_LOG]):
			fine = fine and not CarnetContent.field_of(Journal.BETES, key, field).is_empty()
		for text: String in said:
			fine = fine and not text.contains("{") and not text.contains("}")
	check(fine, "chaque espèce a ses textes, gabarits remplis")
	check(AnimalTexts.gift(BUSTARD, "waystone:egg", 1) == "+ 1 Œuf, présent de l'outarde"
		and AnimalTexts.empty(DEER) == "Le daguet moussu n'a rien pour toi aujourd'hui."
		and AnimalTexts.shoo(DEER) == "Le daguet moussu s'enfuit loin de toi. Il t'évitera jusqu'à demain.", "textes du plan")
	var pack := {"pack:griffon": Animals.species_def("pack:griffon", {"name": "Griffon"}, [])}
	check(AnimalTexts.gift("pack:griffon", "waystone:egg", 2, pack) == "+ 2 Œuf, présent (Griffon)"
		and AnimalTexts.empty("pack:griffon", pack) == "Griffon : rien pour toi aujourd'hui."
		and AnimalTexts.shoo("pack:griffon", pack).begins_with("Griffon : ") and AnimalTexts.shoo("pack:rien").begins_with("Rien : "),
		"espèce sans texte : gabarit commun")


## Place un joueur de test tout près de la bête `b`, sans que ce saut compte
## comme une course.
func _stand_by(p: ServerPlayer, b: AnimalKeeper.Beast, away := Vector3(1.5, 0, 0)) -> void:
	p.position = b.pos + away
	p.start_tracking(_beast_ms)


## Frapper : contrôles du serveur, ce que chacun reçoit, jamais rien gagné.
func _test_animal_hit() -> void:
	_cleanup_test_world()
	var server := _start_beasts()
	var k := server.animal_keeper
	var log := _give_stub_game(server)
	var got := _wake_real_herd(server, DEER, 21, "Ana", 30.0)
	check(not got.is_empty(), "un troupeau de daguets se réveille")
	if got.is_empty():
		_drop_stub_game(server)
		_stop_server_only()
		return
	k.frozen = true # elles décident quand on les frappe, sans changer de place
	var ana: ServerPlayer = got[1]
	var ben := _beast_player(server, 22, "Ben", ana.position + Vector3(0, 0, 3))
	var herd: AnimalKeeper.Herd = got[0]
	var b0 := herd.beasts[0]
	var b1 := herd.beasts[1]
	var bag := ana.to_dict()
	var count := k.awake_count()
	var actions: Array = []
	server.animal_action.connect(func(id: int, action: String, beast: String, refusal: String) -> void:
		actions.append([id, action, beast, refusal]))
	log.take()
	# Refusés, sans un mot ni un geste.
	_stand_by(ana, b0, Vector3(12, 0, 0))
	check(server.handle_hit_animal(21, b0.net_id, b0.generation) == AnimalKeeper.REFUSAL_TOO_FAR, "à 12 blocs : trop loin")
	var limit := WS.PLAYER_REACH + WS.REACH_TOLERANCE + WS.ANIMAL_REACH_TOLERANCE
	_stand_by(ana, b0)
	check(server.handle_hit_animal(21, b0.net_id, (b0.generation + 1) & 0xff) == AnimalKeeper.REFUSAL_GONE
		and server.handle_hit_animal(21, 9999, 0) == AnimalKeeper.REFUSAL_GONE
		and server.handle_hit_animal(4242, b0.net_id, b0.generation) == AnimalKeeper.REFUSAL_GONE, "autre génération, numéro ou joueur inconnu : rien")
	check(log.take().is_empty() and k.shown_activity(b0) != AnimalBrain.Activity.STARTLE and not k.is_wary(b0, ana.key)
		and actions.size() == 4, "refus muets, la bête n'a rien senti")
	# Accepté : geste aux autres, sursaut, méfiance de ce joueur seul.
	check(server.handle_hit_animal(21, b0.net_id, b0.generation) == "", "à portée : le coup porte")
	var sent := log.take()
	check(RpcLog.of(sent, "receive_player_gesture") == [[22, 21, WS.GESTURE_DIG]] and sent.size() == 1, "geste aux autres seulement, aucun message (%s)" % [sent])
	check(k.shown_activity(b0) == AnimalBrain.Activity.STARTLE and k.is_wary(b0, ana.key) and k.is_wary(b1, ana.key) and not k.is_wary(b0, ben.key)
		and _clock_of(k) < b0.flee_until, "elle sursaute puis fuit ; son troupeau se méfie d'Ana, pas de Ben")
	# Cadence, à la gigue près.
	check(server.handle_hit_animal(21, b0.net_id, b0.generation) == AnimalKeeper.REFUSAL_TOO_SOON, "aussitôt : ignoré")
	_live(server, 0.2)
	check(server.handle_hit_animal(21, b0.net_id, b0.generation) == AnimalKeeper.REFUSAL_TOO_SOON and log.take().is_empty(), "0,2 s après : ignoré, sans geste")
	_live(server, WS.ANIMAL_HIT_INTERVAL - WS.ANIMAL_INTERVAL_TOLERANCE - 0.2 + BEAST_FRAME)
	check(server.handle_hit_animal(21, b0.net_id, b0.generation) == "" and k._hits[b0.key][ana.key].size() == 2, "un peu avant 0,4 s (gigue du réseau) : accepté")
	log.take()
	# Troisième en 30 s : chassée, dit à lui seul, au carnet une fois.
	_live(server, 1.0)
	check(server.handle_hit_animal(21, b0.net_id, b0.generation) == "", "troisième coup")
	sent = log.take()
	check(k.is_chased(b0, ana.key) and not k.is_chased(b0, ben.key) and not k.is_chased(b1, ana.key), "chassée par Ana, elle seule")
	check(RpcLog.of(sent, "receive_message") == [[21, "Le daguet moussu s'enfuit loin de toi. Il t'évitera jusqu'à demain."]], "message à Ana seule (%s)" % [sent])
	check(ana.journal.has(Journal.SAVOIR_FAIRE, Journal.SHOO_ANIMAL) and not ben.journal.has(Journal.SAVOIR_FAIRE, Journal.SHOO_ANIMAL),
		"savoir-faire « Chasser une bête » pour Ana")
	for i in WS.ANIMAL_HITS_TO_CHASE:
		_live(server, 1.0)
		check(server.handle_hit_animal(21, b0.net_id, b0.generation) == "", "déjà chassée, frappée encore (%d)" % i)
	check(RpcLog.of(log.take(), "receive_message").is_empty(), "déjà chassée : pas redit")
	# Trois coups en plus de 30 s : méfiance, pas de chasse.
	_live(server, 1.0)
	_stand_by(ana, b1)
	for i in WS.ANIMAL_HITS_TO_CHASE:
		check(server.handle_hit_animal(21, b1.net_id, b1.generation) == "", "coup espacé %d" % i)
		_live(server, 20.0)
	check(not k.is_chased(b1, ana.key), "trois coups en 40 s : pas chassée")
	# L'émote en boucle prend fin, même pour un coup refusé.
	log.take()
	ana.start_emote("waystone:sit", _beast_ms)
	_stand_by(ana, b0, Vector3(12, 0, 0))
	server.handle_hit_animal(21, b0.net_id, b0.generation)
	check(ana.emote == "" and RpcLog.of(log.take(), "receive_player_emote") == [[22, 21, ""]], "assis : il se lève, les autres le voient")
	# Rien gagné, personne de mort ni de blessé.
	var after := ana.to_dict()
	for d: Dictionary in [bag, after]:
		for f: String in ["journal", "position"]:
			d.erase(f)
	check(after == bag and not after.has("animal_gifts"), "frapper ne rapporte rien (%s)" % [after])
	check(k.awake_count() == count and k.beast_of(b0.net_id, b0.generation) == b0 and k.beast_of(b1.net_id, b1.generation) == b1,
		"aucune bête ne meurt")
	# La portée : au point le plus proche de la boîte, un bloc de plus que
	# pour un bloc.
	var size: Vector3 = b0.herd.def["size"]
	var side := Vector3.RIGHT.rotated(Vector3.UP, b0.yaw)
	for off: float in [-0.05, 0.05]:
		var eye := b0.pos + side * (size.x * 0.5 + limit + off) + Vector3.UP * size.y * 0.5
		ana.position += eye - ana.eye_position()
		check((AnimalKeeper.touch_refusal(ana, b0) == "") == (off < 0.0), "portée : %.2f blocs du flanc" % (limit + off))
	_drop_stub_game(server)
	_stop_server_only()
	_cleanup_test_world()


func _clock_of(k: AnimalKeeper) -> float:
	return k._clock


## Approcher la main : caresse, présent (par bête et par joueur), refus, sac
## plein, espèce sans présent, sauvegarde.
func _test_animal_tend() -> void:
	_cleanup_test_world()
	var server := _start_beasts()
	var k := server.animal_keeper
	var log := _give_stub_game(server)
	var got := _wake_real_herd(server, DEER, 21, "Ana", 30.0)
	check(not got.is_empty(), "un troupeau de daguets se réveille")
	if got.is_empty():
		_drop_stub_game(server)
		_stop_server_only()
		return
	k.frozen = true
	server.world_time = 10.5
	_live(server, 1.1)
	var ana: ServerPlayer = got[1]
	var ben := _beast_player(server, 22, "Ben", ana.position)
	var herd: AnimalKeeper.Herd = got[0]
	var b := herd.beasts[0]
	var item := "waystone:shed_antler"
	var gift := AnimalSnapshot.FLAG_GIFT
	_stand_by(ana, b)
	_stand_by(ben, b, Vector3(0, 0, 2))
	var tend := func(id: int) -> String: return server.handle_tend_animal(id, b.net_id, b.generation)
	log.take()
	check(k.flags_for(b, ana) == gift and k.flags_for(b, ben) == gift, "un présent prêt pour chacun")
	# Refus muets.
	_stand_by(ana, b, Vector3(12, 0, 0))
	check(tend.call(21) == AnimalKeeper.REFUSAL_TOO_FAR and server.handle_tend_animal(21, b.net_id, (b.generation + 1) & 0xff) == AnimalKeeper.REFUSAL_GONE
		and log.take().is_empty(), "trop loin, autre génération : rien, sans un mot")
	_stand_by(ana, b)
	# Le présent d'Ana.
	check(tend.call(21) == "", "main approchée")
	var sent := log.take()
	check(ana.inventory.get_item(item) == 1 and ben.inventory.get_item(item) == 0, "un bois de mue pour Ana")
	check(RpcLog.of(sent, "receive_player_gesture") == [[22, 21, WS.GESTURE_TEND]], "geste aux autres")
	check(RpcLog.of(sent, "receive_message") == [[21, "+ 1 Bois de mue, présent du daguet moussu"]]
		and RpcLog.of(sent, "receive_inventory").size() == 1 and RpcLog.of(sent, "receive_inventory")[0][0] == 21, "dit à Ana seule, son inventaire avec (%s)" % [sent])
	var order := sent.map(func(c: Dictionary) -> String: return c["method"])
	check(order.find("receive_inventory") < order.find("receive_message"), "l'inventaire d'abord : le message complète l'annonce de l'objet")
	check(ana.journal.has(Journal.MATIERES, item) and ana.journal.has(Journal.SAVOIR_FAIRE, Journal.TEND_ANIMAL)
		and not ben.journal.has(Journal.MATIERES, item), "au carnet d'Ana : la matière et le savoir-faire")
	check(k.shown_activity(b) == AnimalBrain.Activity.HAPPY, "elle est contente")
	check(k.flags_for(b, ana) == 0 and k.flags_for(b, ben) == gift and k.flags_for(herd.beasts[1], ana) == gift,
		"plus de présent pour Ana, toujours pour Ben, et ceux des autres bêtes")
	# Cadence, puis une caresse sans présent, dite une fois par minute.
	check(tend.call(21) == AnimalKeeper.REFUSAL_TOO_SOON and log.take().is_empty(), "aussitôt : ignorée")
	var nothing := [[21, "Le daguet moussu n'a rien pour toi aujourd'hui."]]
	for i in 3:
		_live(server, WS.ANIMAL_TEND_INTERVAL + BEAST_FRAME)
		check(tend.call(21) == "", "caresse %d" % i)
		sent = log.take()
		check(RpcLog.of(sent, "receive_player_gesture").size() == 1 and RpcLog.of(sent, "receive_inventory").is_empty()
			and RpcLog.of(sent, "receive_message") == (nothing if i == 0 else []), "caresse sans présent, dit une seule fois (%d : %s)" % [i, sent])
	_live(server, WS.ANIMAL_EMPTY_NOTE_SECONDS)
	tend.call(21)
	check(RpcLog.of(log.take(), "receive_message") == nothing and ana.inventory.get_item(item) == 1, "une minute après : redit, toujours rien")
	# Ben, le même jour : le sien.
	check(tend.call(22) == "" and ben.inventory.get_item(item) == 1 and RpcLog.of(log.take(), "receive_player_gesture") == [[21, 22, WS.GESTURE_TEND]],
		"Ben reçoit le sien le même jour")
	# Sauvegardé avec l'inventaire ; un joueur qui revient ne le reçoit pas deux fois.
	var saved := ServerPlayer.new(23, "Ana", "")
	saved.load_dict(JSON.parse_string(JSON.stringify(ana.to_dict())))
	check(saved.inventory.get_item(item) == 1 and not k.has_gift_for(b, saved), "relu du fichier : l'objet et le jour du présent")
	# Trois jours plus tard ; l'heure qui recule ; une autre espèce.
	var day := DayCycle.day_number(server.world_time)
	server.world_time += 2.0
	check(not k.has_gift_for(b, ana), "deux jours après : pas encore")
	server.world_time += 1.0
	check(k.has_gift_for(b, ana), "trois jours après : prêt")
	server.world_time -= 4.0
	check(DayCycle.day_number(server.world_time) == day - 1 and k.has_gift_for(b, ana), "l'heure a reculé : prêt")
	server.world_time += 1.0
	check(not k.has_gift_for(b, ana), "de retour au même jour : non")
	ana.animal_gifts.note(b.key, BUSTARD, day)
	check(k.has_gift_for(b, ana), "noté pour une autre espèce : prêt")
	# Sac plein : la caresse, l'explication, et le présent attend.
	var full := Items.max_of(item)
	ana.inventory.add_item(item, full)
	_live(server, 1.0)
	log.take()
	check(ana.inventory.get_item(item) == full and tend.call(21) == "", "sac plein : caresse acceptée")
	sent = log.take()
	check(RpcLog.of(sent, "receive_message") == [[21, AnimalKeeper.BAG_FULL]] and RpcLog.of(sent, "receive_inventory").is_empty()
		and k.has_gift_for(b, ana), "« %s »" % AnimalKeeper.BAG_FULL)
	ana.inventory.remove_item(item)
	_live(server, 1.0)
	tend.call(21)
	check(ana.inventory.get_item(item) == full and not k.has_gift_for(b, ana), "de la place : elle le donne")
	# Méfiante, elle fuit, chassée : trop farouche (sans geste).
	server.world_time += 5.0
	_live(server, 1.1)
	var count := ana.inventory.get_item(item)
	k.strike(ana, b)
	log.take()
	var wild := [[21, "Trop farouche : approche-la au pas."]]
	check(tend.call(21) == AnimalKeeper.REFUSAL_WILD, "elle vient d'être frappée")
	sent = log.take()
	check(RpcLog.of(sent, "receive_message") == wild and sent.size() == 1, "dit au joueur, sans geste (%s)" % [sent])
	check(tend.call(22) == AnimalKeeper.REFUSAL_WILD, "elle fuit : personne ne l'approche")
	_live(server, WS.ANIMAL_EVENT_HOLD + WS.ANIMAL_FLEE_SECONDS + 1.0)
	check(tend.call(21) == AnimalKeeper.REFUSAL_WILD and tend.call(22) == "", "sa fuite finie : Ben l'approche, Ana pas encore")
	check(k.flags_for(b, ana) == AnimalSnapshot.FLAG_WARY | gift, "méfiante, et un présent qui attend")
	for i in WS.ANIMAL_HITS_TO_CHASE:
		k.strike(ana, b)
	_live(server, WS.ANIMAL_WARY_SECONDS + 1.0)
	check(not k.is_wary(b, ana.key) and tend.call(21) == AnimalKeeper.REFUSAL_WILD and ana.inventory.get_item(item) == count,
		"chassée : trop farouche jusqu'au lendemain")
	server.world_time += 1.0
	_live(server, 1.1)
	ana.inventory.remove_item(item, 10)
	check(tend.call(21) == "" and ana.inventory.get_item(item) == count - 9, "le lendemain : pardonné, et son présent")
	# L'émote en boucle prend fin.
	ana.start_emote("waystone:sit", _beast_ms)
	_live(server, 1.0)
	log.take()
	check(tend.call(21) == "" and ana.emote == "" and RpcLog.of(log.take(), "receive_player_emote") == [[22, 21, ""]], "assis : il se lève pour elle")
	# Une espèce sans présent : caresse, savoir-faire, rien à dire.
	var frogs := _test_herd(server, "waystone:glow_frog", herd.anchor, 1)
	var frog := frogs.beasts[0]
	var cleo := _beast_player(server, 24, "Cléo", frog.pos + Vector3(1, 0, 0))
	_live(server, 0.5)
	log.take()
	check(k.flags_for(frog, cleo) == 0 and server.handle_tend_animal(24, frog.net_id, frog.generation) == ""
		and cleo.journal.has(Journal.SAVOIR_FAIRE, Journal.TEND_ANIMAL), "rainette : elle se laisse caresser")
	sent = log.take()
	check(RpcLog.of(sent, "receive_message").is_empty() and RpcLog.of(sent, "receive_inventory").is_empty()
		and k.shown_activity(frog) == AnimalBrain.Activity.HAPPY, "contente, sans présent ni message")
	_drop_stub_game(server)
	_stop_server_only()
	_cleanup_test_world()


## Chaque espèce à pied sec, en liberté (jamais figée) : un joueur vient à elle
## au pas depuis APPROACH_FROM blocs, et approche la main dès qu'elle est à
## portée : elle n'a ni guetté ni fui, et l'accepte. Au pas de course, une
## craintive part avant.
const APPROACH_FROM := 20.0

func _test_animal_approach() -> void:
	_cleanup_test_world()
	var server := _start_beasts()
	var k := server.animal_keeper
	_give_stub_game(server)
	var tried := 0
	for species: String in Animals.keys():
		var def := Animals.species(species)
		if def["moves"] == "swim":
			continue # au large : personne n'y vient à pied
		var shy: bool = def["temper"] == AnimalBrain.SHY
		for speed: float in ([WS.PLAYER_WALK_SPEED, WS.PLAYER_SPRINT_SPEED] if shy else [WS.PLAYER_WALK_SPEED]):
			server.players.clear()
			server.world_time = 1.0 if def["active"] == "night" else 0.5
			var got := _wake_real_herd(server, species, 40 + tried, "Ana %d" % tried, APPROACH_FROM)
			tried += 1
			check(not got.is_empty(), "%s : un troupeau se réveille" % species)
			if got.is_empty():
				continue
			var ana: ServerPlayer = got[1]
			var b := (got[0] as AnimalKeeper.Herd).beasts[0]
			var from := b.pos.distance_to(ana.position)
			var decided := b.decisions
			var seen := {"afraid": false, "answer": "jamais à portée"}
			var stroll := func() -> Vector3:
				var to := b.pos - ana.position
				to.y = 0.0
				return to.normalized() * (speed if to.length() > 1.5 else 0.0) + Vector3(0, b.pos.y - ana.position.y, 0) * 5.0
			for i in 200: # vingt secondes au plus
				_live(server, 0.1, {ana.peer_id: stroll})
				seen["afraid"] = seen["afraid"] or b.alert_until >= 0.0 or _clock_of(k) < b.flee_until
				if AnimalAim.distance_to(ana.eye_position(), b.pos, b.yaw, def["size"]) <= WS.PLAYER_REACH * 0.5:
					seen["answer"] = server.handle_tend_animal(ana.peer_id, b.net_id, b.generation)
					break
			if speed > WS.ANIMAL_CALM_SPEED:
				check(seen["afraid"] and seen["answer"] != "", "%s, à la course : elle part (%s)" % [species, seen["answer"]])
				continue
			check(not seen["afraid"] and seen["answer"] == "" and b.decisions > decided and from > WS.PLAYER_REACH,
				"%s, au pas depuis %.0f blocs : elle reste et accepte la main (%s, a eu peur : %s)" % [species, from, seen["answer"], seen["afraid"]])
			var gift: Dictionary = def["gift"]
			check(gift.is_empty() or ana.inventory.get_item(gift["item"]) == int(gift["n"]), "%s : son présent, si elle en a un" % species)
	check(tried >= Animals.keys().size() - 1, "toutes les espèces à pied sec (%d approches)" % tried)
	_drop_stub_game(server)
	_stop_server_only()
	_cleanup_test_world()


## Blocs faits avec les présents (ids 27 à 29) : dans les deux atlas, un motif
## propre à chacun ; amorti des chutes ; recettes à l'établi.
func _test_gift_blocks() -> void:
	var ids: Array[int] = [Blocks.FEATHER_CUSHION, Blocks.FELT, Blocks.SHELL_MOSAIC]
	for id in Blocks.COUNT:
		var inlay := Blocks.inlay_of(id)
		if inlay.is_empty():
			continue
		var pattern: Variant = BlockLibrary.INLAY_PATTERNS.get(inlay.get("pattern"))
		var fine := pattern is Array and inlay.get("colors") is Array
		if fine:
			var used := {}
			for piece: Array in pattern:
				used[piece[0]] = true
				fine = fine and piece[0] >= 0 and piece[0] < (inlay["colors"] as Array).size() and piece[1] is Rect2i \
					and Rect2i(0, 0, 32, 32).encloses(piece[1])
			fine = fine and used.size() == (inlay["colors"] as Array).size()
		check(fine, "motif de %s : connu, dans la tuile, toutes ses couleurs servent" % Blocks.get_def(id)["key"])
	check(Blocks.inlay_of(-1).is_empty() and Blocks.inlay_of(WS.BLOCK_ID_MAX).is_empty() and Blocks.inlay_of(Blocks.STONE).is_empty(), "sans motif : rien")
	for id in ids:
		var key: String = Blocks.get_def(id)["key"]
		check(Blocks.is_placeable(id) and Blocks.is_solid(id) and Blocks.is_breakable(id) and Blocks.light_of(id).is_empty()
			and Blocks.look_of(id) == Blocks.LOOK_CRAFTED and not Blocks.inlay_of(id).is_empty() and not Journal.is_material(id),
			"%s : on le pose, on le casse, fabriqué" % key)
		check(Recipes.makes(id) and Recipes.find(key)["station"] == Recipes.STATION_BENCH and Recipes.find(key)["out"] == id, "%s : une recette, à l'établi" % key)
	check(Blocks.cushion_of(Blocks.FEATHER_CUSHION) == 1.0 and Blocks.cushion_of(Blocks.FELT) == 0.5 and Blocks.cushion_of(Blocks.SHELL_MOSAIC) == 0.0,
		"coussin : aucun dégât de chute ; feutre : la moitié ; mosaïque : aucun amorti")
	check(Recipes.find("feather_cushion")["in"] == {"waystone:feather": 4, Blocks.PLANKS: 1} and Recipes.find("feather_cushion")["n"] == 2
		and Recipes.find("felt")["in"] == {"waystone:fleece": 2} and Recipes.find("felt")["n"] == 2
		and Recipes.find("shell_mosaic")["in"] == {"waystone:crab_shell": 2, Blocks.CUT_STONE: 2} and Recipes.find("shell_mosaic")["n"] == 4, "recettes du plan")
	for midpoly: bool in [false, true]:
		var style := "mid-poly" if midpoly else "blocs"
		var atlas := BlockLibrary.build_atlas_image(midpoly)
		var px := atlas.get_width() / BlockLibrary.ATLAS_TILES
		var tiles := {}
		for id: int in Blocks.COUNT:
			tiles[id] = atlas.get_region(Rect2i(BlockLibrary.base_tile(id) * px, Vector2i.ONE * px))
		for id in ids:
			var img: Image = tiles[id]
			var colors: Array = Blocks.inlay_of(id)["colors"]
			var found := {}
			for y in px:
				for x in px:
					for i in colors.size():
						if img.get_pixel(x, y).is_equal_approx(_as_rgba8(colors[i])):
							found[i] = true
			check(found.size() == colors.size(), "style %s : motif de %s peint (%d couleurs sur %d)" % [style, Blocks.get_def(id)["key"], found.size(), colors.size()])
			# Distinct de tous les autres blocs, même en niveaux de gris.
			for other: int in Blocks.COUNT:
				if other == id or not Blocks.is_solid(other):
					continue
				var gap := 0.0
				for y in px:
					for x in px:
						gap += absf(img.get_pixel(x, y).get_luminance() - (tiles[other] as Image).get_pixel(x, y).get_luminance())
				check(gap / (px * px) > 0.02, "style %s : %s et %s se distinguent sans les couleurs (%.3f)"
					% [style, Blocks.get_def(id)["key"], Blocks.get_def(other)["key"], gap / (px * px)])


## La couleur telle qu'une image RGBA8 la rend.
func _as_rgba8(c: Color) -> Color:
	return Color8(roundi(c.r * 255.0), roundi(c.g * 255.0), roundi(c.b * 255.0), roundi(c.a * 255.0))


## Partie solo, bêtes figées : le joueur vise une bête du bout du réticule, en
## approche la main (E), la frappe (clic gauche) ; aide, notices, geste. Un
## radeau est à portée de main tout du long : la bête passe avant sa barre. En
## mode photo on ne la vise plus ; un clic de la roue des émotes l'épargne.
func _touch_a_beast(player: Player) -> void:
	var server: GameServer = _game.server
	var k := server.animal_keeper
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	var field: AnimalField = _game.animal_field
	var interaction := player.interaction
	var hud: Hud = _game.hud
	var home := player.global_position
	var flying := player.flying
	player.flying = true
	# Une bête qui a un présent, vue d'un côté dégagé.
	var b: AnimalKeeper.Beast = null
	for c in k.beasts_near(home, 60.0):
		if b != null:
			break
		if (c.herd.def["gift"] as Dictionary).is_empty() or c.moves == AnimalGround.Moves.SWIM:
			continue
		var size: Vector3 = c.herd.def["size"]
		for side in 8:
			var around := Vector3.FORWARD.rotated(Vector3.UP, side * PI / 4.0) * 2.5
			_teleport(player, c.pos + around)
			_look_toward(player, c.pos + Vector3.UP * size.y * 0.5)
			await _frames(4)
			if interaction.beast() != null and interaction.beast() == field.view_of(c.net_id, c.generation):
				b = c
				break
	check(b != null, "le réticule trouve une bête (%d autour)" % k.beasts_near(home, 60.0).size())
	if b == null:
		player.flying = flying
		_teleport(player, home)
		return
	var v := field.view_of(b.net_id, b.generation)
	var named: String = b.herd.def["name"]
	var item: String = b.herd.def["gift"]["item"]
	var n: int = b.herd.def["gift"]["n"]
	check(interaction.target == null and not interaction._highlight.visible and v.aimed and v.material_overlay != null,
		"la bête visée s'éclaire, pas le bloc derrière elle")
	var key := KeyLabels.of("interact")
	check(v.has_gift() and hud.hint_text() == "%s a quelque chose pour toi — %s : approcher la main" % [named, key], "aide : « %s »" % hud.hint_text())
	# Un bloc devant : c'est lui qu'on vise.
	var eye := player.camera.global_position
	var half: float = (v.def["size"] as Vector3).y * 0.5
	var to := (v.position + Vector3.UP * half - eye).normalized()
	var cell := Vector3i((eye + to * 1.2).floor())
	var before: int = _game.world.get_block(cell)
	_game.world.apply_block_change(cell, Blocks.STONE)
	await _frames(3)
	check(interaction.beast() == null and interaction.target == cell and not v.aimed and v.material_overlay == null, "un bloc devant elle la cache")
	_game.world.apply_block_change(cell, before)
	await _frames(3)
	check(interaction.beast() == v, "le bloc parti, on la vise de nouveau")
	var actions: Array = []
	var on_action := func(_id: int, action: String, beast: String, refusal: String) -> void: actions.append([action, beast, refusal])
	server.animal_action.connect(on_action)
	var gestures: Array[int] = []
	var on_gesture := func(g: int) -> void: gestures.append(g)
	interaction.action_sent.connect(on_gesture)
	# Un radeau à portée de main, dans son dos : l'aide et E restent à la bête
	# (le dos tourné, plus bas, l'aide passe à lui : il est bien à portée).
	var moored := VehicleManager.RaftData.new()
	moored.id = 9903
	moored.position = player.global_position + Vector3(-to.x, 0.0, -to.z).normalized() * (WS.RAFT_BOARD_DISTANCE - 0.5)
	_game.receive_raft_placed(moored.state(), "Voisin")
	await _frames(2)
	check(player.nearest_raft() == _game.rafts[moored.id] and interaction.beast() == v
		and hud.hint_text() == "%s a quelque chose pour toi — %s : approcher la main" % [named, key],
		"un radeau à portée : l'aide parle de la bête (« %s »)" % hud.hint_text())
	# Mode photo : la même vue, la bête reste dessinée, on ne la vise plus.
	player.camera_rig.enter_photo()
	await _frames(3)
	root.push_input(_key(KEY_E))
	await _frames(1)
	check(player.is_photo_mode() and v.visible and interaction.beast() == null and not v.aimed and v.material_overlay == null
		and not interaction.hit_beast() and not interaction.tend_beast() and actions.is_empty() and gestures.is_empty(),
		"mode photo : ni visée, ni éclaircie, ni touchée (%s)" % [actions])
	player.camera_rig.leave_photo()
	await _frames(3)
	check(not player.is_photo_mode() and interaction.beast() == v and v.aimed, "mode photo quitté : visée de nouveau")
	# Roue des émotes : son clic, même gardé après sa fermeture, ne frappe rien.
	var window_size := root.size
	root.size = Vector2i(1280, 720) # rien de l'interface sous le réticule
	await _frames(2)
	var wheel: EmoteWheel = hud.emote_wheel
	var wave := Emotes.keys().find("waystone:wave")
	var part := TAU / Emotes.keys().size()
	player._last_emote_ms = -1
	wheel.open()
	await _frames(1)
	wheel.move_cursor(Vector2(sin(part * wave), -cos(part * wave)) * EmoteWheel.RADIUS * 0.7)
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	await _frames(20)
	check(not wheel.visible and player.avatar.current_emote() == "waystone:wave" and interaction.beast() == v,
		"le clic joue l'émote et ferme la roue, la bête toujours sous le réticule")
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	await _frames(2)
	check(actions.is_empty() and gestures.is_empty(), "clic de la roue : la bête n'est pas frappée (%s)" % [actions])
	player.avatar.stop_emote()
	# E : le geste, le présent, une seule annonce complétée par le message.
	var had := sp.inventory.get_item(item)
	var notices := _count_notifications(Hud.item_notice(item, n))
	player.interact()
	check(actions == [["approcher", b.key, ""]] and gestures == [WS.GESTURE_TEND], "E : main approchée, geste (%s, %s)" % [actions, gestures])
	await _frames(3)
	check(sp.inventory.get_item(item) == had + n, "le présent est dans le sac")
	var said := AnimalTexts.gift(b.herd.def["key"], item, n)
	check(_count_notifications(said) == 1 and _count_notifications(Hud.item_notice(item, n)) == notices + 1, "annoncé une seule fois : « %s »" % said)
	player.interact()
	check(actions.size() == 1 and gestures.size() == 1 and player.driving_raft == null, "aussitôt : E reste à la bête, rien n'est envoyé")
	await _frames(30)
	check(not v.has_gift() and hud.hint_text() == "%s — %s : approcher la main" % [named, key], "présent donné : « %s »" % hud.hint_text())
	# Clic gauche : un coup, même bouton gardé ; le bloc derrière reste.
	var bag := sp.inventory.to_network()
	var puffs := field.puffs_made
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	await _frames(40)
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	await _frames(1)
	root.size = window_size
	check(actions.slice(1) == [["frapper", b.key, ""]] and gestures.slice(1) == [WS.GESTURE_DIG], "un clic gardé : un seul coup (%s)" % [actions])
	check(field.puffs_made == puffs + 1, "une bouffée de poils, une seule")
	await _frames(20)
	check(v.is_wary() and hud.hint_text() == "%s se méfie de toi" % named, "frappée : « %s »" % hud.hint_text())
	check(sp.inventory.to_network() == bag and k.beast_of(b.net_id, b.generation) == b, "rien gagné, elle vit")
	player.interact()
	check(actions[-1] == ["approcher", b.key, AnimalKeeper.REFUSAL_WILD] and _count_notifications(AnimalKeeper.REFUSAL_WILD) >= 1, "E ensuite : trop farouche, dit au joueur")
	# Le dos tourné : plus de bête ; E irait au radeau.
	player.rotation.y += PI
	await _frames(3)
	check(interaction.beast() == null and not v.aimed and not interaction.hit_beast() and not interaction.tend_beast(), "le dos tourné : plus rien")
	check(hud.hint_text() == "%s : prendre la barre du radeau" % key, "l'aide passe au radeau : « %s »" % hud.hint_text())
	(_game.rafts[moored.id] as Raft).queue_free()
	_game.rafts.erase(moored.id)
	server.animal_action.disconnect(on_action)
	interaction.action_sent.disconnect(on_gesture)
	player.head.rotation.x = 0.0
	player.flying = flying
	_teleport(player, home)
	await _frames(2)


func _look_toward(player: Player, at: Vector3) -> void:
	var d := at - player.head.global_position
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


## État des pierres (core/waystones.gd), logique pure : lecture et écriture
## avec tout ce qui est inconnu gardé, zones protégées, réseau, progression.
func _test_waystones_state() -> void:
	var d := {
		"version": 3, "layout_version": 1, "placed_day": 2, "next_fragment": 4,
		"pack_field": {"a": 1, "b": [1, 2.5]},
		"skipped": ["waystone:stone.6_1"],
		"stones": {
			"waystone:stone.3_5": {"pos": [842, 71, 1360], "biome": "waystone:marsh", "region": "waystone:marsh",
				"offering": "waystone:sand", "amount": 5, "revealed": true, "found": true, "found_by": "Tom",
				"found_day": 4, "lit": true, "lit_by": "Tom", "lit_day": 5, "fragment": "waystone:fragment.02",
				"glow": 2},
			"waystone:stone.4_5": {"pos": [1100, 70, 1350], "biome": "waystone:forest", "region": "waystone:forest",
				"offering": "monpack:amber", "amount": 6, "revealed": false, "found": false, "found_by": "",
				"found_day": 0, "lit": false, "lit_by": "", "lit_day": 0, "fragment": ""},
			"monpack:stone.9_9": {"pos": [300, 80, 300], "power": 3},
			"waystone:stone.bad": {"pos": "ici"},
		},
		"mother": {"pos": [1031, 66, 998], "ground": 64, "lit": false, "lit_day": 0, "lit_time": 0.25,
			"participants": [], "absent_keys": ["tom"], "song": "x"},
	}
	var w := Waystones.from_save(d)
	check(w.stones.size() == 2 and w.foreign.size() == 2, "pierres de ce jeu lues, les autres gardées telles quelles")
	var s: Waystones.Stone = w.stones["waystone:stone.3_5"]
	check(s.pos == Vector3i(842, 71, 1360) and s.amount == 5 and s.amount is int and s.lit and s.found_by == "Tom"
		and s.found_day == 4 and s.top() == Vector3i(842, 72, 1360) and s.top_block() == Blocks.WAYSTONE_LIT,
		"pierre relue (entiers en int)")
	check(w.mother.placed and w.mother.pos == Vector3i(1031, 66, 998) and w.mother.ground == 64
		and w.mother.heart() == Vector3i(1031, 69, 998) and w.mother.absent_keys == ["tom"], "Mère relue")
	check(w.next_fragment_index == 4 and w.skipped == ["waystone:stone.6_1"] and w.placed_day == 2, "fil et pierres sans place")
	# Aller-retour à l'identique, inconnus compris ; version jamais rabaissée.
	var again := Waystones.from_save(JSON.parse_string(JSON.stringify(w.to_save()))).to_save()
	check(JSON.stringify(again, "", true) == JSON.stringify(w.to_save(), "", true), "aller-retour stable")
	check(again["pack_field"] == {"a": 1, "b": [1, 2.5]} and again["version"] == 3, "champs inconnus et version gardés")
	check(again["stones"]["monpack:stone.9_9"] == {"pos": [300, 80, 300], "power": 3}
		and again["stones"]["waystone:stone.bad"] == {"pos": "ici"}, "pierres d'un autre espace de noms gardées")
	check(again["stones"]["waystone:stone.3_5"]["glow"] == 2 and again["mother"]["song"] == "x",
		"champs inconnus d'une pierre et de la Mère gardés")
	var unreadable := Waystones.from_save({"stones": "abîmé", "mother": null})
	check(unreadable.to_save()["stones"] == "abîmé" and not unreadable.mother.placed, "« stones » illisible gardé tel quel")
	# « mother », sa position et « skipped » illisibles (version plus récente) :
	# gardés tels quels, jamais remplacés par une Mère vide ni null.
	var odd := Waystones.from_save({"mother": "plus tard", "skipped": {"n": 2}})
	check(not odd.mother.placed and odd.to_save()["mother"] == "plus tard" and odd.to_save()["skipped"] == {"n": 2},
		"« mother » et « skipped » illisibles gardés tels quels")
	odd.mother.lit = true
	check(odd.to_save()["mother"] is Dictionary and odd.to_save()["mother"]["lit"] == true, "Mère changée depuis : écrite")
	var future_pos := {"x": 1031, "y": 66, "z": 998}
	var odd_pos := Waystones.from_save({"mother": {"pos": future_pos, "ground": 64, "aura": 1}})
	var odd_saved := Waystones.from_save(JSON.parse_string(JSON.stringify(odd_pos.to_save()))).to_save()
	check(not odd_pos.mother.placed and odd_pos.guard_rects().is_empty() and odd_saved["mother"]["pos"] == future_pos
		and odd_saved["mother"]["aura"] == 1, "position illisible de la Mère gardée telle quelle (aller-retour)")
	# Zones protégées : 3 × 3 de la pierre, du sol sous le socle au haut + 3 ;
	# 5 × 5 pour la Mère ; celle d'une pierre d'un autre espace de noms aussi.
	var top_guard := s.top().y + WS.WAYSTONE_GUARD_ABOVE
	check(w.guard_contains(s.pos + Vector3i(1, 0, -1)) and w.guard_contains(Vector3i(s.pos.x, s.pos.y - 1, s.pos.z))
		and w.guard_contains(Vector3i(s.pos.x, top_guard, s.pos.z)), "zone d'une pierre")
	check(not w.guard_contains(s.pos + Vector3i(2, 0, 0)) and not w.guard_contains(Vector3i(s.pos.x, s.pos.y - 2, s.pos.z))
		and not w.guard_contains(Vector3i(s.pos.x, top_guard + 1, s.pos.z)), "à 2 blocs : libre")
	check(w.guard_contains(Vector3i(302 - 1, 80, 300)) and not w.guard_contains(Vector3i(302, 80, 300)),
		"pierre d'un autre espace de noms : zone protégée")
	var m := w.mother
	check(w.guard_contains(m.pos + Vector3i(2, 0, -2)) and w.guard_contains(Vector3i(m.pos.x, m.ground, m.pos.z))
		and not w.guard_contains(m.pos + Vector3i(3, 0, 0)) and not w.guard_contains(Vector3i(m.pos.x, m.ground - 1, m.pos.z))
		and w.guard_contains(m.heart() + Vector3i(0, WS.WAYSTONE_GUARD_ABOVE, 0)), "zone de la Mère : 5 × 5")
	check(w.guard_rects().size() == 4 and w.guard_rects().has(Rect2i(841, 1359, 3, 3))
		and w.guard_rects().has(Rect2i(1029, 996, 5, 5)), "colonnes des zones (refus du totem)")
	check(w.stone_at_column(s.pos) == s.key and w.stone_at_column(s.top()) == s.key
		and w.stone_at_column(s.top() + Vector3i.UP) == "" and w.stone_at_column(s.pos + Vector3i(1, 0, 0)) == "",
		"colonne d'une pierre, socle compris")
	check(w.is_mother_block(m.heart()) and w.is_mother_block(m.pos + Vector3i(-1, 0, 1)) and not w.is_mother_block(m.pos + Vector3i(2, 0, 0)),
		"blocs de la Mère")
	# Réseau : ni les pierres d'un autre espace de noms, ni absent_keys ;
	# offrande par id (inconnue : Blocks.UNKNOWN).
	var net := w.to_network()
	check(net["stones"].size() == 2 and net["stones"][0]["key"] == "waystone:stone.3_5", "réseau : pierres de ce jeu seulement")
	check(net["stones"][0]["offering"] == Blocks.SAND and net["stones"][1]["offering"] == Blocks.UNKNOWN
		and net["stones"][0]["pos"] is Vector3i and net["stones"][0]["top"] == s.top(), "réseau : offrande par id")
	check(not net["mother"].has("absent_keys") and net["mother"]["pos"] == m.pos, "réseau : Mère sans absent_keys")
	var client := Waystones.from_network(net)
	check(client.stones.size() == 2 and client.guard_contains(s.pos + Vector3i(1, 0, 1)) and client.mother.placed
		and client.guard_contains(m.pos + Vector3i(2, 0, 2)), "copie du client : mêmes zones")
	check(Waystones.from_network(null).stones.is_empty() and Waystones.from_network({"stones": [1, {"key": 3}]}).stones.is_empty()
		and Waystones.from_network(null).mother == null and not Waystones.from_network(null).guard_contains(s.pos),
		"copie du client : rien de mal formé")
	# Progression : biomes couverts (un îlot compte comme plage), fragments,
	# voisine à révéler.
	var p := Waystones.new()
	var biomes := Waystones.land_biome_keys()
	for i in biomes.size():
		var st := Waystones.Stone.new()
		st.key = "waystone:stone.%d_0" % i
		st.pos = Vector3i(100 * i, 70, 0)
		st.biome = biomes[i]
		st.region = "waystone:islets" if biomes[i] == "waystone:beach" else biomes[i]
		st.lit = i < biomes.size() - 1
		p.stones[st.key] = st
	check(not p.mother_ready(), "quatre biomes : rien")
	(p.stones["waystone:stone.%d_0" % (biomes.size() - 1)] as Waystones.Stone).lit = true
	check(p.mother_ready() and p.regions_lit().has("waystone:islets"), "cinq biomes (îlot = plage) : la Mère est prête")
	p.next_fragment_index = 2
	check(p.next_fragment("waystone:marsh") == "waystone:fragment.02", "fragment k au k-ième rallumage")
	p.next_fragment_index = WS.FRAGMENT_COUNT + 1
	check(p.next_fragment("waystone:marsh") == "waystone:engraving.marsh", "au-delà : la gravure de la contrée")
	var far := Waystones.Stone.new()
	far.key = "waystone:stone.9_9"
	far.pos = Vector3i(1000, 70, 0)
	p.stones[far.key] = far
	var near := Waystones.Stone.new()
	near.key = "waystone:stone.8_8"
	near.pos = Vector3i(50, 70, 30)
	p.stones[near.key] = near
	check(p.neighbor_to_reveal("waystone:stone.0_0") == near.key, "voisine : la plus proche ni révélée, ni trouvée, ni rallumée")
	near.found = true
	check(p.neighbor_to_reveal("waystone:stone.0_0") == far.key, "une pierre trouvée n'est plus à révéler")
	# Zones du départ : une par biome terrestre, la plus proche (plage de côte d'abord).
	var r := Waystones.new()
	for e: Array in [["a", "waystone:beach", "waystone:islets", 10], ["b", "waystone:beach", "waystone:beach", 300],
			["c", "waystone:marsh", "waystone:marsh", 200], ["d", "waystone:marsh", "waystone:marsh", 100]]:
		var st := Waystones.Stone.new()
		st.key = "waystone:stone." + e[0]
		st.biome = e[1]
		st.region = e[2]
		st.pos = Vector3i(e[3], 70, 0)
		r.stones[st.key] = st
	var shown := r.reveal_initial(Vector3.ZERO)
	check(shown == ["waystone:stone.d", "waystone:stone.b"], "zones du départ : une par contrée, la plus proche, de côte (%s)" % [shown])
	check(r.reveal_initial(Vector3.ZERO).is_empty(), "déjà révélées : rien de plus")


## Jalon 9, étape 7 : règles pures du dénouement (biomes qui embrasent la
## Mère, ceux qui étaient du voyage, contrées de l'épilogue, texte de
## l'épilogue, nuit de l'aurore, carte de l'aube, copie du client).
func _test_mother_pure() -> void:
	# Cinq biomes terrestres : un îlot compte comme plage, une cime comme
	# montagne ; deux pierres du même biome ne comptent qu'une fois.
	var w := Waystones.new()
	var rows: Array = [
		["waystone:stone.1_1", "waystone:forest", "waystone:forest", "Tom", 1, "waystone:fragment.01"],
		["waystone:stone.2_1", "waystone:plains", "waystone:plains", "Léa", 2, "waystone:fragment.03"],
		["waystone:stone.3_1", "waystone:marsh", "waystone:marsh", "Tom", 2, "waystone:fragment.02"],
		["waystone:stone.4_1", "waystone:forest", "waystone:forest", "léa", 3, "waystone:fragment.04"],
		["waystone:stone.5_1", "waystone:mountains", "waystone:peaks", "Inès", 3, "waystone:engraving.peaks"],
		["waystone:stone.6_1", "waystone:beach", "waystone:islets", "", 0, ""],
		["waystone:stone.7_1", "monpack:biome", "monpack:region", "Zoé", 4, "waystone:fragment.05"],
	]
	for r: Array in rows:
		var st := Waystones.Stone.new()
		st.key = r[0]
		st.biome = r[1]
		st.region = r[2]
		st.lit_by = r[3]
		st.lit_day = r[4]
		st.fragment = r[5]
		w.stones[st.key] = st
	var lit := func(keys: Array) -> void:
		for k: String in w.stones:
			(w.stones[k] as Waystones.Stone).lit = keys.has(k)
	lit.call(["waystone:stone.1_1", "waystone:stone.2_1", "waystone:stone.3_1", "waystone:stone.5_1"])
	check(not w.mother_ready(), "quatre biomes (une cime pour la montagne) : rien")
	lit.call(["waystone:stone.1_1", "waystone:stone.2_1", "waystone:stone.3_1", "waystone:stone.4_1", "waystone:stone.5_1",
		"waystone:stone.7_1"])
	check(not w.mother_ready(), "deux pierres de la forêt et une d'un pack : toujours quatre biomes")
	lit.call(w.stones.keys())
	check(w.mother_ready(), "l'îlot (plage) : cinq biomes, la Mère est prête")
	# Ceux qui étaient du voyage : sans doublon (casse comprise), dans l'ordre
	# des rallumages (jour, puis fil, puis gravures) ; une pierre adoptée
	# (sans donneur) ne compte pas.
	check(w.participants() == ["Tom", "Léa", "Inès", "Zoé"], "compagnons : %s" % [w.participants()])
	(w.stones["waystone:stone.5_1"] as Waystones.Stone).lit_day = 2
	check(w.participants() == ["Tom", "Léa", "Inès", "Zoé"], "même jour : le fil d'abord, la gravure ensuite")
	check(Waystones.fragment_rank("waystone:fragment.07") == 7 and Waystones.fragment_rank("waystone:engraving.marsh") == WS.FRAGMENT_COUNT + 1
		and Waystones.fragment_rank("") == WS.FRAGMENT_COUNT + 2 and Waystones.fragment_rank("waystone:fragment.xx") == WS.FRAGMENT_COUNT + 2,
		"rang d'un fragment dans le fil")
	check(w.lit_regions() == ["waystone:forest", "waystone:plains", "waystone:marsh", "waystone:islets", "waystone:peaks",
		"monpack:region"] and w.lit_count() == 7, "contrées de l'épilogue dans l'ordre du carnet (%s)" % [w.lit_regions()])

	# Texte de l'épilogue : en contrées, jamais un nombre de pierres.
	var entry := {Journal.ENTRY_DAY: 30, Journal.ENTRY_LIT_DAY: 23, Journal.ENTRY_LIT_COUNT: 17,
		Journal.ENTRY_REGIONS: ["waystone:forest", "waystone:plains", "waystone:marsh", "waystone:mountains", "waystone:beach",
			"waystone:islets"],
		Journal.ENTRY_ON_FOOT: 3210.0, Journal.ENTRY_BY_RAFT: 1400.0, Journal.ENTRY_PARTICIPANTS: ["Léa", "Tom", "Inès"],
		Journal.ENTRY_ABSENT: false}
	var text := JournalPanel.epilogue_text(entry)
	check(text == "Jour 23. La Pierre-Mère s'est embrasée. Les pierres brûlent en forêt, dans les plaines, dans le marais, "
		+ "dans la montagne, sur les plages et sur les îlots. Tu avais marché 3,2 km et navigué 1,4 km. "
		+ "Étaient du voyage : Léa, Tom et Inès. L'île ne s'arrête pas là.", "épilogue à plusieurs : « %s »" % text)
	check(not "17" in text and not "{" in text, "pas de nombre de pierres, gabarits remplis")
	entry[Journal.ENTRY_PARTICIPANTS] = ["Léa"]
	entry[Journal.ENTRY_BY_RAFT] = 0.0
	entry[Journal.ENTRY_ABSENT] = true
	text = JournalPanel.epilogue_text(entry, "Léa")
	check(text.ends_with("Tu avais marché 3,2 km. Tu n'étais pas là ce soir-là ; la lumière, elle, t'attendait. "
		+ "L'île ne s'arrête pas là.") and not "Étaient du voyage" in text and not "navigué" in text,
		"seule, sans radeau, absente ce soir-là : « %s »" % text)
	check(not JournalPanel.epilogue_text(entry, "léa").contains("Étaient du voyage")
		and JournalPanel.epilogue_text(entry, "Tom").contains("Étaient du voyage : Léa."),
		"une seule à avoir rallumé : nommée, sauf pour elle-même")
	entry[Journal.ENTRY_ON_FOOT] = 20.0
	text = JournalPanel.epilogue_text(entry, "Léa")
	check(not "marché" in text and not "navigué" in text and not "0 km" in text,
		"aucune distance : pas de phrase de route (« %s »)" % text)
	entry[Journal.ENTRY_BY_RAFT] = 900.0
	check(JournalPanel.epilogue_text(entry, "Léa").contains("et navigué 0,9 km."),
		"radeau sans marche : la phrase complète")
	check(JournalPanel.epilogue_text({Journal.ENTRY_DAY: 4}).begins_with("Jour 4. ")
		and not "{" in JournalPanel.epilogue_text({Journal.ENTRY_REGIONS: "abîmé", Journal.ENTRY_PARTICIPANTS: [3, "Tom"]}),
		"entrée incomplète ou abîmée : texte quand même")
	var j := Journal.new()
	check(JournalPanel.epilogue_of(j).is_empty() and JournalPanel.epilogue_of(null).is_empty(), "sans l'étape : pas d'épilogue")
	j.note(Journal.ETAPES, Journal.MOTHER_LIT, entry)
	check(JournalPanel.epilogue_of(j, "Léa") == JournalPanel.epilogue_text(entry, "Léa"), "épilogue du carnet")

	# Nuit de l'aurore (horloge du ciel) : embrasée la nuit, de là au lever ;
	# le jour, la nuit suivante ; jamais la nuit d'avant.
	var nf := DayCycle.nightfall_phase()
	var night_lit := 3.0 + (nf + 1.0) / 2.0 # 4e jour, en pleine nuit avant minuit
	check(Aurora.visible_at(night_lit, night_lit) and Aurora.visible_at(4.0 + WS.DAWN_PHASE - 0.001, night_lit)
		and not Aurora.visible_at(4.0 + WS.DAWN_PHASE, night_lit) and not Aurora.visible_at(night_lit - 0.001, night_lit),
		"embrasée de nuit : cette nuit-là, jusqu'au lever")
	var day_lit := 3.5
	check(not Aurora.visible_at(day_lit, day_lit) and not Aurora.visible_at(3.0 + nf - 0.001, day_lit)
		and Aurora.visible_at(3.0 + nf, day_lit) and Aurora.visible_at(4.2, day_lit) and not Aurora.visible_at(4.3, day_lit)
		and not Aurora.visible_at(3.1, day_lit) and not Aurora.visible_at(4.0 + nf, day_lit),
		"embrasée le jour : la nuit suivante, ni celle d'avant ni celle d'après")
	var dawn_lit := 3.1
	check(Aurora.visible_at(3.2, dawn_lit) and not Aurora.visible_at(3.0 + nf, dawn_lit) and Aurora.dawn_day(dawn_lit) == 4,
		"embrasée avant le lever : jusqu'à ce lever-là")
	var just_lit := 3.0 + WS.DAWN_PHASE - WS.AURORA_MIN_NIGHT - 0.001
	var late_lit := 3.0 + WS.DAWN_PHASE - WS.AURORA_MIN_NIGHT / 2.0
	check(Aurora.visible_at(just_lit, just_lit) and Aurora.dawn_day(just_lit) == 4
		and not Aurora.visible_at(late_lit, late_lit) and not Aurora.visible_at(3.0 + WS.DAWN_PHASE - 0.001, late_lit)
		and Aurora.visible_at(3.0 + nf, late_lit) and Aurora.visible_at(4.2, late_lit) and Aurora.dawn_day(late_lit) == 5
		and Aurora.strength(4.0, late_lit) == 1.0, "embrasée moins de %s jour avant le lever : la nuit suivante" % WS.AURORA_MIN_NIGHT)
	check(Aurora.strength(day_lit, day_lit) == 0.0 and Aurora.strength(3.0 + nf, day_lit) == 0.0
		and is_equal_approx(Aurora.strength(3.0 + nf + WS.AURORA_FADE / 2.0, day_lit), 0.5)
		and Aurora.strength(3.95, day_lit) == 1.0 and Aurora.strength(4.0 + WS.DAWN_PHASE, day_lit) == 0.0,
		"force : apparition et effacement en %s jour" % WS.AURORA_FADE)
	check(Aurora.dawn_day(day_lit) == 5 and Aurora.dawn_day(night_lit) == 5, "le lever qui suit : jour 5")
	var m := Waystones.Mother.new()
	m.lit = true
	m.lit_day = 4
	m.lit_time = day_lit
	check(Aurora.dawn_text(m, 5) == Aurora.DAWN_TEXT and Aurora.dawn_text(m, 4) == SkyController.DAWN_TEXT
		and Aurora.dawn_text(m, 6) == SkyController.DAWN_TEXT and Aurora.dawn_text(null, 5) == SkyController.DAWN_TEXT,
		"carte de l'aube : « %s » au lever qui suit l'aurore seulement" % Aurora.DAWN_TEXT)
	m.lit_day = 0
	check(Aurora.dawn_text(m, 5) == SkyController.DAWN_TEXT, "Mère trouvée embrasée (adoptée) : pas d'aurore")
	check(Aurora.replay_envelope(0.0) == 0.0 and is_equal_approx(Aurora.replay_envelope(WS.AURORA_REPLAY_FADE / 2.0), 0.5)
		and Aurora.replay_envelope(WS.AURORA_REPLAY_SECONDS / 2.0) == 1.0 and Aurora.replay_envelope(WS.AURORA_REPLAY_SECONDS) == 0.0
		and Aurora.replay_envelope(-1.0) == 0.0 and WS.AURORA_REPLAY_SECONDS == 30.0, "revoir : 30 s, en fondu")
	# Les voiles : au nord (-Z), dans le ciel, sur la sphère de rayon 1.
	var mesh := Aurora.curtain_mesh()
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var north := true
	for v in verts:
		north = north and v.z < 0.0 and v.y > sin(WS.AURORA_HEIGHT.x / 2.0) and is_equal_approx(v.length(), 1.0)
	check(verts.size() == WS.AURORA_CURTAINS * WS.AURORA_SEGMENTS * 6 and north,
		"voiles au nord, dans le ciel (%d sommets)" % verts.size())

	# Copie du client : la Mère complète (heure de l'embrasement), jamais les
	# absents ; remplacée sur place.
	var srv := Waystones.new()
	srv.mother.placed = true
	srv.mother.pos = Vector3i(100, 70, 100)
	srv.mother.lit = true
	srv.mother.lit_day = 4
	srv.mother.lit_time = day_lit
	srv.mother.participants = ["Tom", "Léa"] as Array[String]
	srv.mother.absent_keys = ["j_ines"] as Array[String]
	var net: Dictionary = srv.to_network()["mother"]
	check(not net.has("absent_keys") and net["lit_time"] == day_lit, "au réseau : l'heure, jamais les absents")
	var client := Waystones.from_network({"stones": [], "mother": {"pos": Vector3i(100, 70, 100), "lit": false}})
	var held := client.mother
	check(client.apply_network_mother(net) and client.mother == held and held.lit and held.lit_day == 4
		and held.lit_time == day_lit and held.participants == ["Tom", "Léa"], "Mère reçue : à jour, sur place")
	check(not client.apply_network_mother("abîmé") and held.lit, "Mère mal formée : ignorée")
	var bad := Waystones.from_network({"stones": [], "mother": {"pos": null, "lit": true, "lit_time": -3}})
	check(bad.mother.lit and bad.mother.lit_time == 0.0 and not bad.mother.placed, "heure illisible : 0 ; Mère sans bloc")
	var none := Waystones.from_network(null)
	check(none.mother == null and none.apply_network_mother(net) and none.mother.lit, "sans Mère reçue : créée")

	# Carnet à l'écran : embrasée, sans l'étape (venu après) : la ligne ; avec : non.
	var ws := Waystones.from_network(srv.to_network())
	var lines := JournalPanel.stone_detail_lines(WS.MOTHER_KEY, Journal.new(), ws, 3)
	check(lines.has("Embrasée le jour 4.") and lines.has(JournalPanel.MOTHER_BEFORE_TEXT), "venu après : « %s »" % "  ".join(lines))
	check(not JournalPanel.stone_detail_lines(WS.MOTHER_KEY, j, ws, 3).has(JournalPanel.MOTHER_BEFORE_TEXT),
		"présent ou absent ce soir-là : pas cette ligne")
	check(JournalPanel.entry_text(Journal.PIERRES, WS.MOTHER_KEY, ws).contains("brûle")
		and JournalPanel.entry_text(Journal.PIERRES, WS.MOTHER_KEY, Waystones.new()).contains("dort"), "texte de la Mère : endormie, embrasée")
	# Embrasée, la Mère est à l'encre même pour qui ne l'a jamais approchée
	# (absent revenu ailleurs, venu après) ; endormie, au crayon.
	var far := Journal.new()
	var mother_row: Dictionary = JournalPanel.stone_entries(far, ws)[0]
	check(mother_row["key"] == WS.MOTHER_KEY and mother_row["noted"] and mother_row["day"] == 0,
		"embrasée, jamais approchée : à l'encre")
	var asleep_row: Dictionary = JournalPanel.stone_entries(far, Waystones.from_network(
		{"stones": [], "mother": {"pos": Vector3i(100, 70, 100)}}))[0]
	check(asleep_row["key"] == WS.MOTHER_KEY and not asleep_row["noted"], "endormie, jamais approchée : au crayon")
	# Le tampon « La Pierre-Mère » : caché à qui ne peut plus l'avoir (venu
	# après) ; montré à qui l'a, et tant qu'elle dort.
	var all_stamps := CarnetContent.keys_of(Journal.ETAPES)
	check(JournalPanel.stamp_keys(far, ws).size() == all_stamps.size() - 1 and not JournalPanel.stamp_keys(far, ws).has(Journal.MOTHER_LIT)
		and JournalPanel.stamp_keys(j, ws) == all_stamps and JournalPanel.stamp_keys(far, Waystones.new()) == all_stamps
		and JournalPanel.stamp_keys(null, null) == all_stamps, "venu après : pas de tampon « La Pierre-Mère » impossible")
	# Inès, absente ce soir-là, revenue sans approcher la Mère : sa page à
	# l'encre, l'épilogue et le bouton ; Espace (le saut) ne lance rien,
	# Entrée oui.
	var ines := Journal.new()
	ines.note(Journal.ETAPES, Journal.MOTHER_LIT, entry)
	var panel := JournalPanel.new()
	root.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.size = Vector2(1280, 720)
	panel.setup(ines, Discoveries.new(), func() -> bool: return false, Vector3(100, 70, 100), "Inès")
	panel.waystones = ws
	panel.open_journal()
	panel.select_tab(JournalPanel.Tab.STONES)
	var page := "\n".join(panel.get_detail_texts())
	check(panel.selected_key() == WS.MOTHER_KEY and page.contains(JournalPanel.EPILOGUE_TITLE) and page.contains("Tu n'étais pas là")
		and page.contains(JournalPanel.AURORA_BUTTON_TEXT) and panel.aurora_button() != null and not page.contains("Page encore blanche")
		and not page.contains(JournalPanel.MOTHER_BEFORE_TEXT), "absente, jamais approchée : l'épilogue et le bouton (%s)" % page)
	var asked := [0]
	panel.aurora_requested.connect(func() -> void: asked[0] += 1)
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	check(InputMap.event_is_action(space, "ui_accept") and not JournalPanel.is_enter_key(space), "Espace est ui_accept, pas Entrée")
	panel._input(space)
	check(asked[0] == 0, "Espace (le saut) : pas d'aurore")
	for code: Key in [KEY_ENTER, KEY_KP_ENTER]:
		var enter := InputEventKey.new()
		enter.physical_keycode = code
		enter.pressed = true
		panel._input(enter)
	check(asked[0] == 2, "Entrée, Entrée du pavé : revoir l'aurore (%d)" % asked[0])
	panel.journal = far
	panel.select_tab(JournalPanel.Tab.TRAVELS)
	var travels := "\n".join(panel.get_detail_texts())
	check(not travels.contains(CarnetContent.hint_of(Journal.ETAPES, Journal.MOTHER_LIT))
		and not travels.contains(CarnetContent.name_of(Journal.ETAPES, Journal.MOTHER_LIT)), "Voyages, venu après : pas ce tampon")
	panel.close_journal()
	panel.free()


## Modifications : y en a-t-il près d'un point (pose dans un monde existant),
## où sont les blocs d'un id (reconstruction).
## Jalon 9, étape 4 : règles pures du rallumage (familles de clés du carnet,
## fil des fragments, textes d'une pierre, distances, copie du client).
func _test_waystone_relight_pure() -> void:
	# Familles : « waystone:stone.3_5 » prend les textes de « waystone:stone ».
	check(CarnetContent.entry_key(Journal.PIERRES, "waystone:stone.3_5") == "waystone:stone"
		and CarnetContent.has_entry(Journal.PIERRES, "waystone:stone.3_5"), "famille : la pierre prend les textes de « waystone:stone »")
	check(CarnetContent.entry_key(Journal.PIERRES, WS.MOTHER_KEY) == WS.MOTHER_KEY, "la Pierre-Mère a sa propre entrée")
	check(not CarnetContent.has_entry(Journal.PIERRES, "monpack:stone.9_9")
		and not CarnetContent.has_entry(Journal.PIERRES, "waystone:autre.1")
		and not CarnetContent.has_entry(Journal.FRAGMENTS, "waystone:stone.3_5"), "pas de famille inventée ni hors de l'espace de noms")
	check(CarnetContent.name_of(Journal.PIERRES, "waystone:stone.3_5") == "Pierre de chemin {de_contree}", "nom de la famille (gabarit)")
	var j := Journal.new()
	j.note(Journal.PIERRES, "waystone:stone.3_5", {Journal.ENTRY_AT: [842, 1360]})
	j.note(Journal.PIERRES, "monpack:stone.9_9")
	j.note(Journal.FRAGMENTS, "waystone:fragment.02", {Journal.ENTRY_STONE: "waystone:stone.3_5"})
	j.note(Journal.FRAGMENTS, "waystone:fragment.99")
	var net: Dictionary = j.to_network()["entries"]
	check((net[Journal.PIERRES] as Dictionary).keys() == ["waystone:stone.3_5"]
		and (net[Journal.FRAGMENTS] as Dictionary).keys() == ["waystone:fragment.02"],
		"au joueur : les pierres (famille) et les fragments connus seulement (%s)" % [net])
	var back := Journal.new()
	back.load_save(JSON.parse_string(JSON.stringify(j.to_save())))
	check(back.has(Journal.FRAGMENTS, "waystone:fragment.99") and back.has(Journal.PIERRES, "monpack:stone.9_9"),
		"une entrée inconnue reste dans la sauvegarde")

	# Fil des fragments : 01 à 15 dans l'ordre, puis la gravure de la contrée.
	var w := Waystones.new()
	var got: Array[String] = []
	for i in WS.FRAGMENT_COUNT + 2:
		got.append(w.take_fragment("waystone:marsh" if i <= WS.FRAGMENT_COUNT else "waystone:peaks"))
	check(got[0] == "waystone:fragment.01" and got[1] == "waystone:fragment.02"
		and got[WS.FRAGMENT_COUNT - 1] == "waystone:fragment.%02d" % WS.FRAGMENT_COUNT, "fragments dans l'ordre (%s)" % [got])
	check(got[WS.FRAGMENT_COUNT] == "waystone:engraving.marsh" and got[WS.FRAGMENT_COUNT + 1] == "waystone:engraving.peaks"
		and w.next_fragment_index == WS.FRAGMENT_COUNT + 3, "ensuite la gravure de la contrée")
	var all_texts := true
	for f in got:
		all_texts = all_texts and CarnetContent.has_entry(Journal.FRAGMENTS, f) \
			and not CarnetContent.text_of(Journal.FRAGMENTS, f).is_empty()
	check(all_texts, "chaque fragment et chaque gravure a son texte")

	# Textes d'une pierre (remplis à l'affichage, jamais des touches).
	var d := {"stones": {
		"waystone:stone.3_5": {"pos": [842, 71, 1360], "biome": "waystone:marsh", "region": "waystone:marsh",
			"offering": "waystone:clay", "amount": 6},
		"waystone:stone.4_5": {"pos": [1100, 70, 1350], "biome": "waystone:forest", "region": "waystone:forest",
			"offering": "monpack:amber", "amount": 5},
	}}
	var ws := Waystones.from_save(d)
	var s: Waystones.Stone = ws.stones["waystone:stone.3_5"]
	var odd: Waystones.Stone = ws.stones["waystone:stone.4_5"]
	check(Waystones.stone_name(s) == "Pierre de chemin du marais" and Waystones.stone_name(odd) == "Pierre de chemin de la forêt",
		"nom : « %s »" % Waystones.stone_name(s))
	check(Waystones.need_text(Blocks.CLAY, 6, 2) == "6 × Argile (tu en as 2) — on en trouve dans les plaines",
		"ce qu'attend la pierre : « %s »" % Waystones.need_text(Blocks.CLAY, 6, 2))
	check(Waystones.where_found(Blocks.STONE) == "ailleurs sur l'île", "bloc de nulle part : ailleurs sur l'île")
	check(Waystones.offering_id(s) == Blocks.CLAY and Waystones.offering_id(odd) == -1, "offrande inconnue de ce jeu : -1")
	var filled := Waystones.fill(CarnetContent.text_of(Journal.PIERRES, s.key), s)
	check(not "{" in filled and "Argile" in filled, "texte de la pierre rempli : « %s »" % filled)
	check(not "{" in Waystones.fill(CarnetContent.text_of(Journal.PIERRES, odd.key), odd), "offrande inconnue : texte rempli quand même")
	var logged := Journal.new()
	logged.note(Journal.PIERRES, s.key, {Journal.ENTRY_DAY: 2})
	logged.note(Journal.PIERRES, "waystone:stone.9_9", {Journal.ENTRY_DAY: 2})
	var log_lines: PackedStringArray = JournalPanel.dated_log_texts(logged, ws)[0]["lines"]
	check(log_lines == PackedStringArray(["Trouvé la pierre de chemin du marais.", "Trouvé la pierre de chemin lointaine."]),
		"journal daté : pierres nommées, même absente de la liste (%s)" % [log_lines])
	var worded := true
	for region: String in WS.JOURNAL_LAND_REGIONS + ["waystone:islets", "waystone:peaks", "waystone:open_sea"]:
		worded = worded and not CarnetContent.field_of(Journal.CONTREES, region, CarnetContent.FIELD_OF).is_empty() \
			and not CarnetContent.field_of(Journal.CONTREES, region, CarnetContent.FIELD_WHERE).is_empty()
	check(worded and Waystones.of_region("waystone:beach") == "de la plage", "chaque contrée : « de… » et « où » écrits")
	check(Waystones.is_stone_block(Blocks.WAYSTONE_DORMANT) and Waystones.is_stone_block(Blocks.MOTHER_DORMANT)
		and not Waystones.is_stone_block(Blocks.STONE), "blocs d'une pierre")
	# Sous le socle de la Mère, au-dessus de son sol : sa fondation possible.
	var mw := Waystones.new()
	mw.mother.placed = true
	mw.mother.pos = Vector3i(100, 70, 100)
	mw.mother.ground = 67
	check(mw.is_under_mother(Vector3i(101, 69, 99)) and mw.is_under_mother(Vector3i(100, 68, 100))
		and not mw.is_under_mother(Vector3i(101, 67, 99)) and not mw.is_under_mother(Vector3i(102, 69, 100))
		and not mw.is_under_mother(Vector3i(100, 70, 100)) and not mw.is_mother_block(Vector3i(101, 69, 99)),
		"fondation de la Mère : sous le socle, au-dessus du sol, pas ailleurs")
	mw.mother.placed = false
	check(not mw.is_under_mother(Vector3i(101, 69, 99)), "Mère sans bloc : pas de fondation")

	# La Pierre-Mère parle en mots, jamais en nombres.
	var quiet := ws.mother_words()
	s.lit = true
	s.biome = "waystone:marsh"
	var some := ws.mother_words()
	var digits := RegEx.create_from_string("[0-9]")
	check(quiet.begins_with("Une pierre froide") and some.begins_with("Brûlent déjà : marais.") and "Dorment encore" in some
		and digits.search(quiet + some) == null, "la Mère : « %s »" % some)
	ws.mother.lit = true
	check(ws.mother_words() == "Elle brûle. Chaque contrée lui a parlé.", "la Mère rallumée")
	s.lit = false

	# « Trouvée » à 20 blocs (horizontaux, depuis le milieu de la colonne), pas à 21.
	var c := Vector3(842.5, 200.0, 1360.5)
	check(ws.stones_within(c + Vector3(WS.WAYSTONE_FOUND_DISTANCE, 0, 0), WS.WAYSTONE_FOUND_DISTANCE) == ["waystone:stone.3_5"]
		and ws.stones_within(c + Vector3(WS.WAYSTONE_FOUND_DISTANCE + 1.0, 0, 0), WS.WAYSTONE_FOUND_DISTANCE).is_empty(),
		"à 20 blocs : vue ; à 21 : non")
	check(WS.WAYSTONE_FOUND_DISTANCE == 20.0 and WS.WAYSTONE_WITNESS_DISTANCE == 32.0, "distances du plan (20 et 32)")

	# Copie du client : une pierre reçue remplace la sienne, sur place.
	var client := Waystones.from_network(ws.to_network())
	s.lit = true
	s.lit_by = "Tom"
	s.fragment = "waystone:fragment.01"
	check(client.apply_network_entry(s.to_network()) == s.key, "pierre reçue")
	var cs: Waystones.Stone = client.stones[s.key]
	check(cs.lit and cs.lit_by == "Tom" and cs.fragment == "waystone:fragment.01" and cs.offering == "waystone:clay", "à jour chez le client")
	var count := client.stones.size()
	check(client.apply_network_entry({"key": 3}) == "" and client.apply_network_entry("abîmé") == ""
		and client.apply_network_entry({"key": "waystone:stone.1_1", "pos": [1, 2, 3]}) == ""
		and client.stones.size() == count, "entrée mal formée : ignorée")


func _test_edits_queries_for_waystones() -> void:
	var e := ChunkEdits.new()
	var shape := WorldShape.new(TEST_SEED)
	var at := Vector3i(500, 60, 500)
	check(not e.has_edits_near(at, 4), "aucune modification")
	e.set_block(at + Vector3i(4, -4, 4), Blocks.PLANKS, shape.block_at(504, 56, 504))
	check(e.has_edits_near(at, 4) and not e.has_edits_near(at, 3), "cube de rayon 4 (Tchebychev)")
	check(e.has_edits_in(at + Vector3i(4, -4, 4), at + Vector3i(9, 9, 9)) and not e.has_edits_in(at + Vector3i(5, -4, 4), at + Vector3i(9, 9, 9)),
		"boîte comprise")
	var far := Vector3i(30, 70, 1900)
	e.set_block(far, Blocks.WAYSTONE_LIT, Blocks.AIR)
	e.set_block(far + Vector3i(0, 0, 1), 3000, Blocks.AIR)
	e.set_block(Vector3i(1800, 3, 20), Blocks.WAYSTONE_DORMANT, Blocks.STONE)
	var ids: Array[int] = [Blocks.WAYSTONE_DORMANT, Blocks.WAYSTONE_LIT]
	var expected: Array[Vector3i] = [far, Vector3i(1800, 3, 20)]
	expected.sort()
	check(e.find_blocks_of(ids) == expected, "blocs d'un id dans tout le monde (%s)" % [e.find_blocks_of(ids)])
	check(e.has_edits_near(far + Vector3i(0, 0, 2), 1), "un id inconnu compte comme une modification")
	# Petites boîtes (chunks de la boîte) et grandes (chunks modifiés) : comme
	# un parcours de toutes les modifications.
	var all: Array[Vector3i] = [at + Vector3i(4, -4, 4), far, far + Vector3i(0, 0, 1), Vector3i(1800, 3, 20)]
	for i in 60:
		var h := WorldFeatures.hash2(6, i, 1)
		var p := Vector3i(700 + h % 90, 40 + (h >> 8) % 60, 700 + (h >> 16) % 90)
		e.set_block(p, Blocks.PLANKS, Blocks.COUNT) # rien ne peut être « d'origine » ici
		all.append(p)
	var wrong := 0
	var yes := 0
	for i in 400:
		var h := WorldFeatures.hash2(7, i, 1)
		var lo := Vector3i(690 + h % 100, 35 + (h >> 8) % 60, 690 + (h >> 16) % 100)
		var hi: Vector3i = lo + Vector3i.ONE * int([0, 3, 8, 40, 90][i % 5])
		var expect := all.any(func(p: Vector3i) -> bool: return p.clamp(lo, hi) == p)
		yes += int(expect)
		wrong += int(e.has_edits_in(lo, hi) != expect)
	check(wrong == 0 and yes > 50 and yes < 350, "boîtes de toutes tailles : %d erreurs sur 400 (%d avec une modification)" % [wrong, yes])


## Bases : un totem dont la zone toucherait une zone protégée est refusé, en
## dernier (le départ garde son message) ; juste au-delà, permis.
func _test_base_waystone_guards() -> void:
	var bm := BaseManager.new()
	bm.set_spawn(Vector3(1000.5, 70, 1000.5))
	var alice := ServerPlayer.new(2, "Alice", "")
	var stone := Vector3i(1200, 70, 1000)
	var rects: Array[Rect2i] = [Rect2i(stone.x - WS.WAYSTONE_GUARD_HALF, stone.z - WS.WAYSTONE_GUARD_HALF,
		2 * WS.WAYSTONE_GUARD_HALF + 1, 2 * WS.WAYSTONE_GUARD_HALF + 1)]
	check(bm.creation_refusal(alice, stone + Vector3i(WS.BASE_ZONE_HALF + WS.WAYSTONE_GUARD_HALF, 0, 0)) == "", "sans zones : permis")
	bm.set_waystone_guards(rects)
	var touching := stone + Vector3i(WS.BASE_ZONE_HALF + WS.WAYSTONE_GUARD_HALF, 0, 0)
	check(bm.creation_refusal(alice, touching) == "trop près d'une pierre de chemin : elle doit rester à tous",
		"zone qui touche celle d'une pierre : refusé (%s)" % bm.creation_refusal(alice, touching))
	check(bm.creation_refusal(alice, touching + Vector3i(1, 0, 0)) == "", "juste au-delà : permis")
	check(bm.creation_refusal(alice, stone - Vector3i(WS.BASE_ZONE_HALF + WS.WAYSTONE_GUARD_HALF, 0, 0)).begins_with("trop près d'une pierre")
		and bm.creation_refusal(alice, stone + Vector3i(0, 0, WS.BASE_ZONE_HALF + WS.WAYSTONE_GUARD_HALF + 1)) == "",
		"de tous les côtés")
	# Près du départ, la zone de la Mère est touchée aussi : le message du départ reste.
	var mother_rects: Array[Rect2i] = [Rect2i(1008, 998, 5, 5)]
	bm.set_waystone_guards(mother_rects)
	check(bm.creation_refusal(alice, Vector3i(1002, 70, 1000)) == "trop près du point de départ du monde",
		"ordre des refus : le départ d'abord")


# --- Pierres de chemin : le serveur les pose (jalon 9, étape 3) ---------------------

var _ws_server: GameServer
var _ws_world: World


## Serveur seul (sans scène ni joueur), sur le monde de test : la pose des
## pierres se fait dans start(). Sans bêtes, sauf `beasts` (réglage de
## session, jamais écrit dans le monde de test).
func _start_server_only(preset := WS.RULES_DEFAULT, without_body := false, beasts := false) -> GameServer:
	_ws_world = World.new()
	_ws_server = GameServer.new()
	_ws_server.world = _ws_world
	root.add_child(_ws_server)
	if _ws_server.start(TEST_WORLD, TEST_SEED, preset, without_body, _beast_overrides(beasts)) != OK:
		check(false, "démarrage du serveur de test")
	return _ws_server


## Arrête le serveur : sa sortie de l'arbre sauvegarde tout (GameServer._exit_tree).
func _stop_server_only() -> void:
	if _ws_server != null and is_instance_valid(_ws_server):
		_ws_server.free()
	if _ws_world != null and is_instance_valid(_ws_world):
		_ws_world.free()
	_ws_server = null
	_ws_world = null


func _ws_file() -> String:
	return WorldSave.world_dir(TEST_WORLD).path_join(WorldSave.WAYSTONES_FILE)


func _ws_store_file(text: String, file := WorldSave.WAYSTONES_FILE) -> void:
	DirAccess.make_dir_recursive_absolute(WorldSave.world_dir(TEST_WORLD))
	var f := FileAccess.open(WorldSave.world_dir(TEST_WORLD).path_join(file), FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _count_stone_blocks(edits: ChunkEdits) -> int:
	var ids: Array[int] = [Blocks.WAYSTONE_DORMANT, Blocks.WAYSTONE_LIT, Blocks.MOTHER_DORMANT, Blocks.MOTHER_LIT]
	return edits.find_blocks_of(ids).size()


## Nouveau monde : les pierres et la Mère sont posées au démarrage, une fois ;
## à la réouverture rien n'est reposé ni déplacé.
func _test_waystones_new_world() -> void:
	_cleanup_test_world()
	var server := _start_server_only()
	var k := server.waystone_keeper
	check(k.status == WaystoneKeeper.Status.ACTIVE and FileAccess.file_exists(_ws_file()), "nouveau monde : pierres posées, fichier écrit")
	var st := k.state
	check(st.stones.size() >= 20 and k.placed_keys.size() == st.stones.size() and k.adopted_keys.is_empty(),
		"pierres posées (%d, %d sans place)" % [st.stones.size(), st.skipped.size()])
	var edits := server.world.edits
	var ok := true
	var amounts_ok := true
	var revealed := {}
	for key: String in st.stones:
		var s: Waystones.Stone = st.stones[key]
		ok = ok and edits.get_raw_block(s.pos) == Blocks.WAYSTONE_FOOT and edits.get_raw_block(s.top()) == Blocks.WAYSTONE_DORMANT \
			and s.pos.y == server.world.shape.surface_height(s.pos.x, s.pos.z) and not s.lit and not s.found
		amounts_ok = amounts_ok and s.amount >= WS.WAYSTONE_OFFERING_FLOOR and s.amount <= 6 \
			and s.amount == WaystoneSites.amount_of(TEST_SEED, key, s.offering, Vector2i(4, 6))
		if s.revealed:
			check(not revealed.has(s.biome), "une zone du départ par biome (%s)" % s.biome)
			revealed[s.biome] = true
	check(ok, "socle et haut endormi posés sur le sol")
	check(amounts_ok, "Balade : offrandes de 4 à 6 (une de moins pour mousse et charbon, jamais sous 4)")
	check(revealed.size() == Biomes.LAND.size(), "zones floues du départ : une par biome terrestre (%d)" % revealed.size())
	var m := st.mother
	check(m.placed and edits.get_raw_block(m.heart()) == Blocks.MOTHER_DORMANT, "Pierre-Mère posée, cœur endormi")
	var ring := maxi(absi(m.pos.x - floori(server.spawn_point.x)), absi(m.pos.z - floori(server.spawn_point.z)))
	check(ring >= WS.MOTHER_RING_MIN and ring <= WS.MOTHER_FALLBACK_MAX, "Mère près de l'arrivée (%d blocs)" % ring)
	var cells_ok := true
	for cell in k.mother_cells(m.pos):
		cells_ok = cells_ok and edits.get_raw_block(cell) == Blocks.WAYSTONE_FOOT
	check(cells_ok and m.ground < m.pos.y, "socle de la Mère (fondation comprise)")
	check(server.bases.waystone_guards.size() == st.stones.size() + 1, "zones protégées données aux bases")
	var info := server.world_info_for(ServerPlayer.new(5, "Zoe", ""), [])
	check(info.has("waystones") and info["waystones"]["stones"].size() == st.stones.size()
		and info["waystones"]["mother"]["pos"] == m.pos, "world_info : pierres et Mère")
	var before := JSON.stringify(st.to_save(), "", true)
	var count := edits.get_edit_count()
	_stop_server_only()
	# Réouverture : rien de reposé, rien de déplacé.
	server = _start_server_only()
	k = server.waystone_keeper
	check(k.placed_keys.is_empty() and k.adopted_keys.is_empty() and k.restored_cells.is_empty() and k.conflict_cells.is_empty(),
		"réouverture : rien de reposé")
	check(JSON.stringify(k.state.to_save(), "", true) == before and server.world.edits.get_edit_count() == count,
		"réouverture : même état, mêmes blocs")
	_stop_server_only()


## Monde existant (d'avant le jalon 9) : aucune pierre dans une base, sur une
## construction, sur un joueur sauvegardé, sur un radeau ni dans un chunk
## verrouillé ; aucun bloc posé n'est écrasé ; la Mère sans place libre n'a
## pas de bloc. Règles Voyage : offrandes de 5 à 8.
func _test_waystones_existing_world() -> void:
	_cleanup_test_world()
	var shape := WorldShape.new(TEST_SEED)
	var spawn := shape.find_spawn_point()
	var plan := WaystoneSites.plan(shape, spawn)
	var save := WorldSave.load_or_create(TEST_WORLD, TEST_SEED, WS.RULES_VOYAGE)
	var edits := ChunkEdits.new()
	var site := func(i: int) -> Vector3i: return plan[i]["sites"][0]["pos"]
	# Base de Tom : totem à 10 blocs de la place de la pierre 0.
	var p0: Vector3i = site.call(0)
	var totem := Vector3i(p0.x + 10, shape.surface_height(p0.x + 10, p0.z), p0.z)
	edits.set_block(totem, Blocks.TOTEM, shape.block_at(totem.x, totem.y, totem.z))
	save.store_bases({"next_id": 2, "bases": [{"id": 1, "owner_key": "tom", "owner_name": "Tom", "name": "Chez Tom",
		"totem": [totem.x, totem.y, totem.z], "guests": []}]})
	# Une maison à côté de la place de la pierre 1.
	var house: Vector3i = site.call(1) + Vector3i(2, 1, 2)
	edits.set_block(house, Blocks.PLANKS, shape.block_at(house.x, house.y, house.z))
	# Un joueur sauvegardé sur la place de la pierre 2.
	var p2: Vector3i = site.call(2)
	var tom := ServerPlayer.new(3, "Tom", "")
	tom.position = Vector3(p2) + Vector3(0.5, 0, 0.5)
	save.store_player(tom.key, tom.to_dict())
	# Un radeau sur la place de la pierre 3 (rien ne les empêche ici).
	var p3: Vector3i = site.call(3)
	save.store_rafts([{"id": 1, "owner_key": "tom", "owner_name": "Tom", "position": [p3.x + 0.5, 0, p3.z + 0.5], "yaw": 0.0}])
	# La Mère : une construction sur chacune de ses places.
	for c: Dictionary in WaystoneSites.mother_candidates(shape, spawn):
		var cell: Vector3i = c["pos"] + Vector3i(0, 1, 0)
		edits.set_block(cell, Blocks.PLANKS, shape.block_at(cell.x, cell.y, cell.z))
	# Le chunk de la place de la pierre 4 : d'une version plus récente.
	var locked := ChunkEdits.chunk_of(site.call(4))
	var expected := {}
	check(save.store_chunk_edits(edits) == OK, "monde existant écrit")
	var locked_path := save.chunks_dir().path_join(ChunkEdits.chunk_key(locked) + ".bin")
	var locked_bytes := PackedByteArray([99, 1, 2, 3])
	var lf := FileAccess.open(locked_path, FileAccess.WRITE)
	lf.store_buffer(locked_bytes)
	lf.close()
	for pos in [totem, house]:
		if ChunkEdits.chunk_of(pos) != locked:
			expected[pos] = edits.get_raw_block(pos)
	for c: Dictionary in WaystoneSites.mother_candidates(shape, spawn):
		var cell: Vector3i = c["pos"] + Vector3i(0, 1, 0)
		if ChunkEdits.chunk_of(cell) != locked:
			expected[cell] = Blocks.PLANKS
	var server := _start_server_only()
	var k := server.waystone_keeper
	var st := k.state
	check(k.status == WaystoneKeeper.Status.ACTIVE and st.stones.size() >= 15, "monde existant : pierres posées (%d)" % st.stones.size())
	var we := server.world.edits
	var kept := true
	for pos: Vector3i in expected:
		kept = kept and we.get_raw_block(pos) == expected[pos]
	check(kept, "aucun bloc posé écrasé")
	check(FileAccess.get_file_as_bytes(locked_path) == locked_bytes, "chunk verrouillé : intact")
	var base_rect := BaseZone.rect(totem)
	var away := true
	var amounts := true
	for key: String in st.stones:
		var s: Waystones.Stone = st.stones[key]
		var g := Waystones.stone_guard(s.pos)
		var rect := Rect2i(g[0].x, g[0].z, g[1].x - g[0].x + 1, g[1].z - g[0].z + 1)
		away = away and not rect.intersects(base_rect)
		away = away and maxi(absi(s.pos.x - house.x), absi(s.pos.z - house.z)) > WS.WAYSTONE_CLEAR_RADIUS
		away = away and not AABB(Vector3(g[0]) - Vector3.ONE * 3, Vector3(g[1] - g[0] + Vector3i.ONE) + Vector3.ONE * 6).has_point(tom.position)
		away = away and not server.vehicles.covers_columns(rect.grow(WS.WAYSTONE_PLAYER_CLEARANCE))
		for cx in range(ChunkEdits.chunk_of(g[0]).x, ChunkEdits.chunk_of(g[1]).x + 1):
			for cy in range(ChunkEdits.chunk_of(g[0]).y, ChunkEdits.chunk_of(g[1]).y + 1):
				for cz in range(ChunkEdits.chunk_of(g[0]).z, ChunkEdits.chunk_of(g[1]).z + 1):
					away = away and Vector3i(cx, cy, cz) != locked
		amounts = amounts and s.amount == WaystoneSites.amount_of(TEST_SEED, key, s.offering, Vector2i(5, 8)) \
			and s.amount >= WS.WAYSTONE_OFFERING_FLOOR and s.amount <= 8 \
			and (s.amount >= 5 or WS.OFFERING_RARITY.has(s.offering))
	check(away, "aucune pierre dans une base, sur une construction, un joueur, un radeau ou un chunk verrouillé")
	for i in 5:
		var key: String = plan[i]["key"]
		check(st.skipped.has(key) or (st.stones.has(key) and (st.stones[key] as Waystones.Stone).pos != site.call(i)),
			"pierre %s : pas sur sa première place, occupée" % key)
	check(amounts, "Voyage : offrandes de 5 à 8 (4 pour mousse et charbon)")
	check(not st.mother.placed and _count_stone_blocks(we) == st.stones.size(), "Mère sans place libre : pas de bloc")
	check(server.world_info_for(tom, [])["waystones"]["mother"]["pos"] == null, "world_info : Mère sans position")
	_stop_server_only()


## Fichiers illisibles : rien n'est posé ni réécrit de la partie.
func _test_waystones_unreadable() -> void:
	# bases.json illisible : la pose est reportée (une pierre ne doit pas
	# tomber dans une base inconnue).
	_cleanup_test_world()
	var save := WorldSave.load_or_create(TEST_WORLD, TEST_SEED)
	_ws_store_file("{abîmé", "bases.json")
	var server := _start_server_only()
	check(server.waystone_keeper.status == WaystoneKeeper.Status.DEFERRED and server.waystone_keeper.state == null,
		"bases.json illisible : pose reportée")
	check(_count_stone_blocks(server.world.edits) == 0 and server.bases.waystone_guards.is_empty()
		and server.world_info_for(ServerPlayer.new(5, "Zoe", ""), [])["waystones"]["stones"].is_empty(), "rien de posé")
	_stop_server_only()
	check(not FileAccess.file_exists(_ws_file()), "pas de waystones.json écrit")
	# bases.json réparé : la pose reportée se fait à l'ouverture suivante, hors
	# de la base retrouvée.
	var shape := WorldShape.new(TEST_SEED)
	var first: Dictionary = WaystoneSites.plan(shape, shape.find_spawn_point())[0]
	var p0: Vector3i = first["sites"][0]["pos"]
	var totem := Vector3i(p0.x + 6, shape.surface_height(p0.x + 6, p0.z), p0.z)
	var edits := save.load_chunk_edits()
	edits.set_block(totem, Blocks.TOTEM, shape.block_at(totem.x, totem.y, totem.z))
	save.store_chunk_edits(edits)
	_ws_store_file(JSON.stringify({"next_id": 2, "bases": [{"id": 1, "owner_key": "tom", "owner_name": "Tom",
		"name": "Chez Tom", "totem": [totem.x, totem.y, totem.z], "guests": []}]}), "bases.json")
	server = _start_server_only()
	var k := server.waystone_keeper
	var outside := true
	for key: String in k.state.stones:
		var g := Waystones.stone_guard((k.state.stones[key] as Waystones.Stone).pos)
		outside = outside and not Rect2i(g[0].x, g[0].z, g[1].x - g[0].x + 1, g[1].z - g[0].z + 1).intersects(BaseZone.rect(totem))
	check(k.status == WaystoneKeeper.Status.ACTIVE and k.placed_keys.size() >= 20 and outside
		and server.bases.bases.size() == 1 and server.bases.waystone_guards.size() == k.state.stones.size() + 1,
		"bases.json réparé : pose reportée faite à l'ouverture suivante, hors de la base")
	_stop_server_only()
	check(FileAccess.file_exists(_ws_file()), "pose reportée : waystones.json écrit")
	# waystones.json illisible : rien posé, rien réécrit, copie .corrompu.
	for text in ["{pas du json", "[1, 2]"]:
		_cleanup_test_world()
		save = WorldSave.load_or_create(TEST_WORLD, TEST_SEED)
		_ws_store_file(text)
		server = _start_server_only()
		check(server.waystone_keeper.status == WaystoneKeeper.Status.UNREADABLE and server.bases.waystone_guards.is_empty()
			and _count_stone_blocks(server.world.edits) == 0 and server.waystone_keeper.build_refusal(Vector3i(1000, 70, 1000)) == "",
			"waystones.json illisible (%s) : rien de posé" % text)
		_stop_server_only()
		check(FileAccess.get_file_as_string(_ws_file()) == text and FileAccess.file_exists(_ws_file() + ".corrompu"),
			"waystones.json illisible : gardé tel quel, copie .corrompu")
	_cleanup_test_world()


## waystones.json perdu, blocs présents : les pierres sont reconstruites
## depuis les blocs (adoptées), jamais reposées en double ; le fil des
## fragments continue. Un .tmp illisible seul : comme un fichier absent.
func _test_waystones_adoption() -> void:
	_cleanup_test_world()
	var server := _start_server_only()
	var st := server.waystone_keeper.state
	var keys := st.stones.keys()
	keys.sort()
	var lit: Waystones.Stone = st.stones[keys[0]]
	server.world.apply_block_change(lit.top(), Blocks.WAYSTONE_LIT)
	var mother_pos := st.mother.pos
	var positions := {}
	for key: String in st.stones:
		positions[key] = (st.stones[key] as Waystones.Stone).pos
	var count := server.world.edits.get_edit_count()
	_stop_server_only()
	DirAccess.remove_absolute(_ws_file())
	_ws_store_file("{coupé", WorldSave.WAYSTONES_FILE + ".tmp")
	server = _start_server_only()
	var k := server.waystone_keeper
	st = k.state
	check(k.status == WaystoneKeeper.Status.ACTIVE and k.placed_keys.is_empty() and k.adopted_keys.size() == positions.size(),
		"pierres reconstruites depuis les blocs, aucune reposée (%d / %d)" % [k.adopted_keys.size(), positions.size()])
	var same := true
	for key: String in positions:
		same = same and st.stones.has(key) and (st.stones[key] as Waystones.Stone).pos == positions[key]
	check(same, "mêmes clés, mêmes places (offrande du plan)")
	check((st.stones[lit.key] as Waystones.Stone).lit and st.next_fragment_index == 2, "pierre rallumée reconnue, fil des fragments continué")
	check(st.mother.placed and st.mother.pos == mother_pos and server.world.edits.get_edit_count() == count, "Mère reconnue, aucun bloc de plus")
	_stop_server_only()
	check(FileAccess.file_exists(_ws_file()), "waystones.json réécrit")
	_cleanup_test_world()


## waystones.json présent : les blocs qui manquent (arrêt brutal entre le
## fichier et les chunks) sont reposés, sans écraser un bloc posé ; une pierre
## dans les découvertes du monde devient trouvée ; les champs inconnus sont
## gardés.
func _test_waystones_reconcile() -> void:
	_cleanup_test_world()
	var server := _start_server_only()
	var st := server.waystone_keeper.state
	var keys := st.stones.keys()
	keys.sort()
	var a: Waystones.Stone = st.stones[keys[0]]
	var b: Waystones.Stone = st.stones[keys[1]]
	var c_key: String = keys[2]
	var u: Waystones.Stone = st.stones[keys[3]]
	var f_key: String = keys[4]
	var heart := st.mother.heart()
	_stop_server_only()
	var save := WorldSave.load_or_create(TEST_WORLD, TEST_SEED)
	var edits := save.load_chunk_edits()
	var shape := WorldShape.new(TEST_SEED)
	for cell: Vector3i in [a.pos, a.top(), heart]:
		edits.set_block(cell, shape.block_at(cell.x, cell.y, cell.z), shape.block_at(cell.x, cell.y, cell.z))
	edits.set_block(b.top(), Blocks.PLANKS, shape.block_at(b.top().x, b.top().y, b.top().z))
	# Un bloc inconnu (version plus récente) posé à la place d'un haut.
	var unknown_id := Blocks.COUNT + 13
	edits.set_block(u.top(), unknown_id, shape.block_at(u.top().x, u.top().y, u.top().z))
	save.store_chunk_edits(edits)
	save.discoveries.claim(Waystones.JOURNAL_CATEGORY, c_key, "Tom", 4)
	save.store_to_disk()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_ws_file()))
	data["pack_field"] = {"x": 1}
	data["stones"][c_key]["glow"] = 3
	data["stones"]["monpack:stone.1"] = {"pos": [10, 80, 10], "power": 2}
	# Trouvée (waystones.json écrit tout de suite), mais arrêt brutal avant
	# la sauvegarde de world.json : la découverte du monde manque.
	data["stones"][f_key]["found"] = true
	data["stones"][f_key]["found_by"] = "Léa"
	data["stones"][f_key]["found_day"] = 3
	_ws_store_file(JSON.stringify(data))
	server = _start_server_only()
	var k := server.waystone_keeper
	var we := server.world.edits
	check(k.restored_cells.size() == 3 and we.get_raw_block(a.pos) == Blocks.WAYSTONE_FOOT
		and we.get_raw_block(a.top()) == Blocks.WAYSTONE_DORMANT and we.get_raw_block(heart) == Blocks.MOTHER_DORMANT,
		"blocs manquants reposés (%d)" % k.restored_cells.size())
	check(k.conflict_cells.size() == 2 and b.top() in k.conflict_cells and u.top() in k.conflict_cells
		and we.get_raw_block(b.top()) == Blocks.PLANKS
		and we.get_raw_block(u.top()) == unknown_id, "bloc posé ou inconnu à la place : gardé (%s)" % [k.conflict_cells])
	# Offrande à une pierre dont le haut porte un autre bloc : refusée, rien
	# d'écrasé (pas même par la fonction interne de rallumage).
	var giver := ServerPlayer.new(5, "Zoé", "")
	var refused_ok := true
	for cs: Waystones.Stone in [k.state.stones[b.key], k.state.stones[u.key]]:
		giver.inventory.add(Waystones.offering_id(cs), cs.amount)
		refused_ok = refused_ok and k.offer_refusal(giver, cs.key) == WaystoneKeeper.OFFER_CONFLICT
		k.relight(cs.key, giver)
		refused_ok = refused_ok and not cs.lit and cs.fragment.is_empty()
	check(refused_ok and we.get_raw_block(b.top()) == Blocks.PLANKS and we.get_raw_block(u.top()) == unknown_id
		and k.state.next_fragment_index == 1, "haut en conflit : offrande refusée, bloc gardé")
	var c: Waystones.Stone = k.state.stones[c_key]
	check(c.found and c.found_by == "Tom" and c.found_day == 4, "découverte du monde : pierre trouvée")
	var disc := server.save.discoveries
	check(disc.by_of(Waystones.JOURNAL_CATEGORY, f_key) == "Léa" and disc.day_of(Waystones.JOURNAL_CATEGORY, f_key) == 3
		and not disc.claim(Waystones.JOURNAL_CATEGORY, f_key, "Zoé", 9), "trouvée dans waystones.json : « trouvée d'abord par » repris")
	check(k.state.guard_contains(Vector3i(10, 80, 10)), "pierre d'un pack absent : toujours protégée")
	_stop_server_only()
	var again: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_ws_file()))
	# Relu du JSON : les nombres sont des flottants.
	check(again["pack_field"] == {"x": 1.0} and again["stones"][c_key]["glow"] == 3 and again["stones"][c_key]["found"] == true
		and again["stones"]["monpack:stone.1"] == {"pos": [10.0, 80.0, 10.0], "power": 2.0}, "champs et pierres inconnus gardés")
	var reread := WorldSave.load_or_create(TEST_WORLD, TEST_SEED)
	check(reread.discoveries.by_of(Waystones.JOURNAL_CATEGORY, f_key) == "Léa"
		and reread.load_chunk_edits().get_raw_block(u.top()) == unknown_id, "world.json et chunks : découverte écrite, bloc inconnu gardé")
	_cleanup_test_world()


## Règle « pierres » fausse : rien n'est posé ; retirée, la pose se fait à
## l'ouverture suivante.
func _test_waystones_rule_off() -> void:
	_cleanup_test_world()
	var save := WorldSave.load_or_create(TEST_WORLD, TEST_SEED)
	save.rules.overrides[WS.RULE_WAYSTONES] = false
	save.store_to_disk()
	var server := _start_server_only()
	check(server.waystone_keeper.status == WaystoneKeeper.Status.DISABLED and _count_stone_blocks(server.world.edits) == 0,
		"règle fausse : pas de pierres")
	_stop_server_only()
	check(not FileAccess.file_exists(_ws_file()), "règle fausse : pas de fichier")
	save = WorldSave.load_or_create(TEST_WORLD, TEST_SEED)
	save.rules.overrides.erase(WS.RULE_WAYSTONES)
	save.store_to_disk()
	server = _start_server_only()
	check(server.waystone_keeper.status == WaystoneKeeper.Status.ACTIVE and server.waystone_keeper.placed_keys.size() > 0,
		"règle retirée : pierres posées à l'ouverture suivante")
	var count := server.waystone_keeper.state.stones.size()
	var some: Waystones.Stone = server.waystone_keeper.state.stones.values()[0]
	_stop_server_only()
	# Puis waystones.json perdu et règle fausse : les pierres déjà là sont
	# reconstruites depuis leurs blocs (toujours protégées), rien n'est posé.
	DirAccess.remove_absolute(_ws_file())
	save = WorldSave.load_or_create(TEST_WORLD, TEST_SEED)
	save.rules.overrides[WS.RULE_WAYSTONES] = false
	save.store_to_disk()
	server = _start_server_only()
	var k := server.waystone_keeper
	check(k.status == WaystoneKeeper.Status.ACTIVE and k.placed_keys.is_empty() and k.adopted_keys.size() == count
		and k.state.mother.placed and server.bases.waystone_guards.size() == count + 1
		and k.build_refusal(some.top() + Vector3i.UP) == WaystoneKeeper.GUARD_REFUSAL
		and server.world_info_for(ServerPlayer.new(5, "Zoe", ""), [])["waystones"]["stones"].size() == count,
		"fichier perdu, règle fausse : pierres reconstruites et protégées, rien de posé")
	_stop_server_only()
	_cleanup_test_world()


## Pierre du plan sans place libre dans son biome : posée dans un autre biome
## du même carré si l'équilibre le permet, jugé sur les pierres réellement
## posées (une pierre sans place ne compte plus pour son biome).
func _test_waystones_other_biome() -> void:
	var shape := WorldShape.new(TEST_SEED)
	var spawn := shape.find_spawn_point()
	var sc := WaystoneSites.spawn_column(spawn)
	var plan := WaystoneSites.plan(shape, spawn)
	var counts := {}
	for st: Dictionary in plan:
		counts[st["biome"]] = int(counts.get(st["biome"], 0)) + 1
	var big := -1
	for b: int in counts:
		if big < 0 or int(counts[b]) > int(counts[big]):
			big = b
	# Les pierres du biome le plus servi dont le carré offre un autre biome.
	var movable: Array[Dictionary] = []
	for st: Dictionary in plan:
		if st["biome"] != big or st["rescue"]:
			continue
		var cands := WaystoneSites.candidates_in_cell(shape, st["cell"], sc)
		if cands.keys().any(func(b: int) -> bool: return b != big and int(counts.get(b, 0)) < int(counts[big])):
			movable.append(st)
	var k_skip: int = int(counts[big]) - WS.WAYSTONE_MIN_PER_BIOME + 1
	check(int(counts[big]) > WS.WAYSTONE_MIN_PER_BIOME and movable.size() >= k_skip,
		"seed de test : un biome assez servi (%d pierres, %d déplaçables)" % [counts[big], movable.size()])
	if movable.size() < k_skip:
		return
	# Toutes les places de `stones` occupées par une construction.
	var start_with_blocked := func(stones: Array) -> GameServer:
		_cleanup_test_world()
		var save := WorldSave.load_or_create(TEST_WORLD, TEST_SEED)
		var edits := ChunkEdits.new()
		for st: Dictionary in stones:
			for site: Dictionary in st["sites"]:
				var cell: Vector3i = site["pos"] + Vector3i(0, 2, 0)
				edits.set_block(cell, Blocks.PLANKS, shape.block_at(cell.x, cell.y, cell.z))
		save.store_chunk_edits(edits)
		return _start_server_only()
	# Une seule pierre sans place : déplacée dans le biome le moins servi de
	# son carré, avec l'offrande suivante de ce biome.
	var one: Dictionary = movable[0]
	var server: GameServer = start_with_blocked.call([one])
	var st := server.waystone_keeper.state
	var moved: Waystones.Stone = st.stones.get(one["key"])
	var ok := moved != null and moved.biome != WaystoneSites.biome_key(big)
	var nb := -1
	if ok:
		for b: int in Biomes.LAND:
			if WaystoneSites.biome_key(b) == moved.biome:
				nb = b
		var cands := WaystoneSites.candidates_in_cell(shape, one["cell"], sc)
		ok = cands.has(nb) and cands[nb].any(func(site: Dictionary) -> bool: return site["pos"] == moved.pos) \
			and int(counts.get(nb, 0)) <= int(counts[big]) - 1 \
			and moved.offering == WaystoneSites.offering_of(TEST_SEED, nb, int(counts.get(nb, 0))) \
			and server.world.edits.get_raw_block(moved.top()) == Blocks.WAYSTONE_DORMANT
	check(ok and not st.skipped.has(one["key"]), "sans place : posée dans un autre biome du même carré (%s)" % [moved.biome if moved != null else "aucune"])
	_stop_server_only()
	# Assez de pierres sans place pour que leur biome tombe sous le minimum :
	# aucune n'est déplacée (avant, les premières l'étaient : le plan comptait
	# encore celles qui n'avaient pas de place).
	var blocked := movable.slice(0, k_skip)
	server = start_with_blocked.call(blocked)
	st = server.waystone_keeper.state
	var all_skipped := true
	for b_st: Dictionary in blocked:
		all_skipped = all_skipped and st.skipped.has(b_st["key"]) and not st.stones.has(b_st["key"])
	var left := 0
	for key: String in st.stones:
		if (st.stones[key] as Waystones.Stone).biome == WaystoneSites.biome_key(big):
			left += 1
	check(all_skipped and left == int(counts[big]) - k_skip, "biome sous le minimum : rien de déplacé (%d restent)" % left)
	_stop_server_only()
	_cleanup_test_world()


## Pierre-Mère posée en forêt dense : le feuillage généré de sa zone protégée
## est retiré, et retiré de nouveau par la réconciliation si un arrêt brutal
## a perdu les chunks (seul waystones.json écrit).
func _test_waystones_mother_leaves() -> void:
	_cleanup_test_world()
	var server := _start_server_only()
	var k := server.waystone_keeper
	var shape := server.world.shape
	# Une place de Mère feuillue, loin des pierres posées : celles d'un
	# « départ » pris en forêt.
	var site := {}
	var step := 48
	for gz in range(step, WS.WORLD_SIZE - step, step):
		for gx in range(step, WS.WORLD_SIZE - step, step):
			if not site.is_empty() or shape.column(gx, gz).y != Biomes.FOREST:
				continue
			for c: Dictionary in WaystoneSites.mother_candidates(shape, Vector3(gx, 0, gz)):
				var p: Vector3i = c["pos"]
				if int(c["leaves"]) > 0 and not server.world.edits.has_edits_in(p - Vector3i(12, 40, 12), p + Vector3i(12, 40, 12)):
					site = c
					break
	check(not site.is_empty(), "seed de test : une place de Mère dans le feuillage")
	if site.is_empty():
		_stop_server_only()
		return
	k.state.mother = Waystones.Mother.new()
	k._place_mother([site])
	var m := k.state.mother
	var edits := server.world.edits
	var guard := Waystones.mother_guard(m.pos, m.ground)
	var leaves := k._generated_cells(guard)
	var structure := k.mother_cells(m.pos)
	structure.append(m.heart())
	var cleared := true
	for cell in leaves:
		var raw := edits.get_raw_block(cell)
		cleared = cleared and (raw == Blocks.AIR or (structure.has(cell) and raw >= 0))
	check(m.placed and m.pos == site["pos"] and leaves.size() > 0 and cleared,
		"Mère dans le feuillage : feuillage de sa zone retiré (%d blocs)" % leaves.size())
	k.store_now()
	_stop_server_only()
	# Arrêt brutal entre waystones.json et les chunks : ni la Mère ni l'air.
	var save := WorldSave.load_or_create(TEST_WORLD, TEST_SEED)
	var saved := save.load_chunk_edits()
	for cell in leaves + structure:
		saved.set_block(cell, shape.block_at(cell.x, cell.y, cell.z), shape.block_at(cell.x, cell.y, cell.z))
	save.store_chunk_edits(saved)
	server = _start_server_only()
	k = server.waystone_keeper
	edits = server.world.edits
	cleared = true
	for cell in leaves:
		cleared = cleared and (edits.get_raw_block(cell) == Blocks.AIR or structure.has(cell))
	check(k.state.mother.pos == m.pos and edits.get_raw_block(m.heart()) == Blocks.MOTHER_DORMANT and cleared
		and k.restored_cells.size() >= leaves.size(), "réconciliation : Mère reposée, feuillage retiré de nouveau")
	_stop_server_only()
	_cleanup_test_world()


## Règles d'une pierre côté serveur : zone protégée refusée (casser, poser),
## refus du totem qui la toucherait, joueur sauvegardé dans une pierre remonté.
func _test_waystones_server_rules() -> void:
	_cleanup_test_world()
	var server := _start_server_only()
	var k := server.waystone_keeper
	var spawn := server.spawn_point
	# La pierre la plus proche du départ hors de sa zone sans bases.
	var best: Waystones.Stone = null
	var far_enough := WS.BASE_SPAWN_CLEARANCE + 3 * WS.BASE_ZONE_HALF
	for key: String in k.state.stones:
		var s: Waystones.Stone = k.state.stones[key]
		var dist := Vector2(s.pos.x - spawn.x, s.pos.z - spawn.z).length()
		if dist > far_enough and (best == null or dist < Vector2(best.pos.x - spawn.x, best.pos.z - spawn.z).length()):
			best = s
	check(k.build_refusal(best.top() + Vector3i(1, 2, -1)) == WaystoneKeeper.GUARD_REFUSAL
		and k.build_refusal(best.pos + Vector3i(0, -1, 0)) == WaystoneKeeper.GUARD_REFUSAL
		and k.build_refusal(best.pos + Vector3i(2, 0, 0)) == "", "zone protégée : refus du serveur")
	var alice := ServerPlayer.new(2, "Alice", "")
	var d := WS.BASE_ZONE_HALF + WS.WAYSTONE_GUARD_HALF
	var near := best.pos + Vector3i(d, 0, 0)
	check(server.bases.creation_refusal(alice, near) == "trop près d'une pierre de chemin : elle doit rester à tous",
		"totem trop près d'une pierre : refusé")
	# Joueur sauvegardé dans le socle d'une pierre posée depuis : remonté.
	var zoe := ServerPlayer.new(5, "Zoe", "")
	zoe.position = Vector3(best.pos) + Vector3(0.5, 0.2, 0.5)
	server.save.store_player(zoe.key, zoe.to_dict())
	var p := server.new_player(5, "", "Zoe", {})
	check(p.position.y >= best.top().y + 1 and absf(p.position.x - zoe.position.x) < 0.01, "joueur dans une pierre : remonté (%s)" % p.position)
	var free := ServerPlayer.new(6, "Libre", "")
	free.position = Vector3(best.pos) + Vector3(3.5, 0, 0.5)
	check(not k.unstick(free), "joueur à côté : pas déplacé")
	_stop_server_only()
	_cleanup_test_world()


## Jalon 9, étape 7 : la Pierre-Mère s'embrase au cinquième biome terrestre,
## une seule fois ; les joueurs déjà venus qui ne sont pas là l'apprennent à
## leur retour (une fois) ; un monde rouvert où chaque biome brûle mais où
## elle dort (arrêt brutal) l'embrase au démarrage ; sans bloc, elle
## s'embrase quand même.
func _test_waystones_mother_server() -> void:
	_cleanup_test_world()
	var server := _start_server_only()
	var k := server.waystone_keeper
	var m := k.state.mother
	# Une joueuse déjà venue dans ce monde (son fichier), absente ce soir-là.
	var ines := ServerPlayer.new(7, "Inès", "")
	server.save.store_player(ines.key, ines.to_dict())
	# Une pierre endormie par biome terrestre, plus une deuxième du premier.
	var by_biome := {}
	var second := ""
	var keys := k.state.stones.keys()
	keys.sort()
	for key: String in keys:
		var s: Waystones.Stone = k.state.stones[key]
		if not k._top_dormant(s):
			continue
		if not by_biome.has(s.biome):
			by_biome[s.biome] = key
		elif second.is_empty() and s.biome == Waystones.land_biome_keys()[0]:
			second = key
	var land := Waystones.land_biome_keys()
	var all_there := not second.is_empty() and m.placed
	for b in land:
		all_there = all_there and by_biome.has(b)
	check(all_there, "monde de test : une pierre par biome terrestre, une deuxième, une Mère posée")
	if not all_there:
		_stop_server_only()
		_cleanup_test_world()
		return
	var fired := [0]
	k.mother_lit.connect(func() -> void: fired[0] += 1)
	var tom := ServerPlayer.new(90, "Tom", "")
	var lea := ServerPlayer.new(91, "Léa", "")
	server.world_time = 3.5
	for i in 4:
		k.relight(by_biome[land[i]], tom if i < 2 else lea)
	check(not m.lit and fired[0] == 0 and server.world.edits.get_raw_block(m.heart()) == Blocks.MOTHER_DORMANT,
		"quatre biomes : elle dort encore")
	k.relight(second, tom)
	check(not m.lit and fired[0] == 0, "une deuxième pierre d'un biome déjà là : rien")
	k.relight(by_biome[land[4]], lea)
	check(m.lit and fired[0] == 1 and m.lit_day == 4 and m.lit_time == 3.5,
		"cinquième biome : elle s'embrase, une fois (jour %d, heure %s)" % [m.lit_day, m.lit_time])
	check(m.participants == ["Tom", "Léa"] and m.absent_keys == [ines.key.validate_filename()],
		"ceux qui étaient du voyage (%s) ; absents : les joueurs déjà venus (%s)" % [m.participants, m.absent_keys])
	check(server.world.edits.get_raw_block(m.heart()) == Blocks.MOTHER_LIT, "le cœur s'embrase")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_ws_file()))
	var sm: Dictionary = saved["mother"]
	check(sm["lit"] == true and int(sm["lit_day"]) == 4 and is_equal_approx(sm["lit_time"], 3.5)
		and sm["participants"] == ["Tom", "Léa"] and sm["absent_keys"] == [ines.key.validate_filename()],
		"waystones.json écrit tout de suite")
	# Une pierre rallumée ensuite : elle brûle, la Mère ne s'embrase pas deux fois.
	var later := ""
	for key: String in keys:
		if k._top_dormant(k.state.stones[key]):
			later = key
			break
	server.world_time = 5.2
	k.relight(later, tom)
	check(not later.is_empty() and (k.state.stones[later] as Waystones.Stone).lit and fired[0] == 1 and m.lit_day == 4
		and m.lit_time == 3.5, "rallumer après : la pierre brûle, la Mère reste comme elle est")
	# L'absente revient (jour 6) : l'étape et son épilogue « absent », datée
	# du jour de l'embrasement (4 : tampon, journal daté et épilogue disent
	# le même jour), une seule fois, sauvegardés tout de suite ; un joueur
	# venu après : rien.
	k.player_entered(ines)
	var e := ines.journal.entry_of(Journal.ETAPES, Journal.MOTHER_LIT)
	check(DayCycle.day_number(server.world_time) == 6 and e.get(Journal.ENTRY_ABSENT) == true
		and e.get(Journal.ENTRY_LIT_DAY) == 4 and Journal.entry_day(e) == 4
		and e.get(Journal.ENTRY_PARTICIPANTS) == ["Tom", "Léa"] and (e.get(Journal.ENTRY_REGIONS) as Array).size() >= 5
		and e.get(Journal.ENTRY_LIT_COUNT) == k.state.lit_count(), "l'absente apprend l'embrasement : %s" % e)
	check(FileAccess.get_file_as_string(WorldSave.world_dir(TEST_WORLD).path_join(WorldSave.player_file(ines.key)))
		.contains(Journal.MOTHER_LIT), "son fichier écrit tout de suite")
	ines.journal.entries[Journal.ETAPES][Journal.MOTHER_LIT][Journal.ENTRY_LIT_DAY] = 99
	k.player_entered(ines)
	check(ines.journal.entry_of(Journal.ETAPES, Journal.MOTHER_LIT).get(Journal.ENTRY_LIT_DAY) == 99,
		"une seule fois (jamais réécrite)")
	var newcomer := ServerPlayer.new(8, "Nouveau", "")
	k.player_entered(newcomer)
	k.player_entered(tom)
	check(not newcomer.journal.has(Journal.ETAPES, Journal.MOTHER_LIT) and not tom.journal.has(Journal.ETAPES, Journal.MOTHER_LIT),
		"venu après ou pas parmi les absents : rien")
	var heart := m.heart()
	_stop_server_only()

	# Réouverture : tout est gardé, rien ne se rejoue.
	server = _start_server_only()
	k = server.waystone_keeper
	m = k.state.mother
	check(m.lit and m.lit_day == 4 and m.lit_time == 3.5 and m.participants == ["Tom", "Léa"]
		and m.absent_keys == [ines.key.validate_filename()] and server.world.edits.get_raw_block(heart) == Blocks.MOTHER_LIT,
		"réouverture : embrasée, jour, heure, compagnons et absents gardés")
	check(not k.check_mother(), "déjà embrasée : rien")
	check(k.network_state()["mother"]["lit_time"] == 3.5 and not (k.network_state()["mother"] as Dictionary).has("absent_keys"),
		"aux joueurs : l'heure, jamais les absents")
	# Arrêt brutal entre deux écritures : chaque biome brûle, la Mère dort
	# encore (fichier et cœur) : elle s'embrase au démarrage, sans personne.
	server._set_block(heart, Blocks.MOTHER_DORMANT)
	server.world_time = 7.6
	_stop_server_only()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_ws_file()))
	data["mother"]["lit"] = false
	data["mother"]["lit_day"] = 0
	data["mother"]["lit_time"] = 0.0
	data["mother"]["participants"] = []
	data["mother"]["absent_keys"] = []
	_ws_store_file(JSON.stringify(data))
	server = _start_server_only()
	k = server.waystone_keeper
	m = k.state.mother
	check(m.lit and m.lit_day == 8 and is_equal_approx(m.lit_time, 7.6) and m.participants == ["Tom", "Léa"]
		and server.world.edits.get_raw_block(heart) == Blocks.MOTHER_LIT,
		"monde rouvert, chaque biome brûle : embrasée au démarrage (jour %d)" % m.lit_day)
	check(m.absent_keys.has(ines.key.validate_filename()) and not m.absent_keys.has(newcomer.key.validate_filename()),
		"au démarrage : tous ceux déjà venus l'apprendront à leur retour (%s)" % [m.absent_keys])
	# Sans bloc (pas de place près de l'arrivée) : elle s'embrase quand même.
	m.lit = false
	m.placed = false
	server._set_block(heart, Blocks.MOTHER_DORMANT)
	check(k.check_mother() and m.lit and server.world.edits.get_raw_block(heart) == Blocks.MOTHER_DORMANT,
		"Mère sans bloc : embrasée, aucun bloc touché")
	_stop_server_only()
	_cleanup_test_world()


func _test_midpoly_materials() -> void:
	# Paramètres par tuile : les côtés d'herbe ondulent, les feuilles et la roche
	# ont leur sorte, les blocs à motif le gardent, les blocs construits sont biseautés.
	var params := MidPolyStyle.build_tile_params()
	check(params.get_width() == BlockLibrary.ATLAS_TILES and params.get_height() == 2 * BlockLibrary.ATLAS_TILES,
		"une texel par tuile, deux grilles")
	var kind_of := func(t: Vector2i) -> int: return roundi(params.get_pixelv(t).b * 255.0)
	check(kind_of.call(BlockLibrary.TILE_GRASS_SIDE) == MidPolyStyle.KIND_GRASS_SIDE, "côté d'herbe")
	check(kind_of.call(BlockLibrary.base_tile(Blocks.LEAVES)) == MidPolyStyle.KIND_LEAVES, "feuillage")
	check(kind_of.call(BlockLibrary.base_tile(Blocks.STONE)) == MidPolyStyle.KIND_ROCK, "roche")
	# Minerai : part des cellules à pierre (canal r) et couleur (grille du bas).
	var coal := BlockLibrary.base_tile(Blocks.COAL_ORE)
	var ore_lin := Blocks.ore_color(Blocks.COAL_ORE).srgb_to_linear()
	check(is_equal_approx(snappedf(params.get_pixelv(coal).r, 1.0 / 255.0), snappedf(WS.ORE_STONE_SHARE, 1.0 / 255.0))
		and _color_gap(params.get_pixelv(coal + Vector2i(0, BlockLibrary.ATLAS_TILES)),
			Color(ore_lin.r, ore_lin.g, ore_lin.b, 1.0)) < 2.0 / 255.0, "le charbon a ses pierres, de sa couleur")
	check(params.get_pixelv(BlockLibrary.base_tile(Blocks.GRASS)).r == 0.0
		and params.get_pixelv(BlockLibrary.base_tile(Blocks.STONE)).r == 0.0, "pas de minerai sur l'herbe ni la pierre")
	check(params.get_pixelv(BlockLibrary.base_tile(Blocks.BRICKS)).g >= 0.5
		and params.get_pixelv(BlockLibrary.base_tile(Blocks.DIRT)).g < 0.5, "biseau : construit partout, relief sur les côtés")
	# Les matériaux du radeau suivent son maillage (pas le monde), sans effacement ;
	# calculés une fois, partagés par tous les radeaux (la liste des réglages
	# jour/nuit ne grandit pas à chaque radeau).
	var structure_first := BlockLibrary.get_structure_materials()
	var night_count := MidPolyStyle.night_param_count()
	var structure_again := BlockLibrary.get_structure_materials()
	check(structure_again == structure_first and structure_again[0] == structure_first[0]
		and MidPolyStyle.night_param_count() == night_count, "radeau : matériaux partagés, rien de plus à suivre")
	for mat in BlockLibrary.get_structure_materials():
		if mat is ShaderMaterial and (mat as ShaderMaterial).shader != MidPolyStyle.WATER_SHADER:
			check((mat as ShaderMaterial).get_shader_parameter("use_model_space") == true
				and (mat as ShaderMaterial).shader != MidPolyStyle.LEAVES_SHADER, "radeau : motif attaché au maillage")
	# Relief lointain (marches estompées) : réglé sur le terrain, il commence
	# bien au-delà de la portée de visée (le proche ne change pas), finit
	# avant la distance de vue, parts entre 0 (exclu : effet coupé) et 1.
	var terrain_mat := BlockLibrary.get_shared_library().models[Blocks.GRASS].get_material_override(0) as ShaderMaterial
	# Les cinq réglages transmis (sans réglage, un uniforme vaut null ici et 0
	# dans le shader : l'effet serait coupé sans bruit).
	var far_params := {"far_start": WS.STYLE_FAR_START, "far_end": WS.STYLE_FAR_END,
		"far_flank_normal": WS.STYLE_FAR_FLANK_NORMAL, "far_grass_side": WS.STYLE_FAR_GRASS_SIDE, "far_ao": WS.STYLE_FAR_AO}
	for name: String in far_params:
		var got: Variant = terrain_mat.get_shader_parameter(name) if terrain_mat != null else null
		check(got is float and is_equal_approx(got, far_params[name]), "relief lointain : %s réglé sur le terrain (%s)" % [name, got])
	check(WS.STYLE_FAR_START > 3.0 * (WS.PLAYER_REACH + WS.REACH_TOLERANCE)
		and WS.STYLE_FAR_START < WS.STYLE_FAR_END and WS.STYLE_FAR_END < WS.VIEW_DISTANCE,
		"relief lointain : loin de la visée, avant l'horizon")
	for part: float in [WS.STYLE_FAR_FLANK_NORMAL, WS.STYLE_FAR_GRASS_SIDE, WS.STYLE_FAR_AO]:
		check(part > 0.0 and part <= 1.0, "relief lointain : part entre 0 (exclu) et 1")
	# Les feuilles effacées près du joueur sont toujours remplacées : la zone
	# effacée (plus une couronne) tient dans les carrés calculés.
	# (Pour chaque réglage de qualité : voir _test_quality_presets.)


## Portée des ombres du soleil enregistrée dans scenes/game.tscn (nœud Sun).
func _scene_sun_shadow_distance() -> float:
	var state := (load("res://scenes/game.tscn") as PackedScene).get_state()
	for i in state.get_node_count():
		if state.get_node_name(i) != &"Sun":
			continue
		for p in state.get_node_property_count(i):
			if state.get_node_property_name(i, p) == &"directional_shadow_max_distance":
				return float(state.get_node_property_value(i, p))
	return -1.0


func _test_quality_presets() -> void:
	# Trois réglages, le défaut en fait partie, chacun complet (ni clé en
	# trop, ni clé manquante).
	check(WS.QUALITY_LEVELS.size() == 3 and WS.QUALITY_LEVELS.has(WS.QUALITY_DEFAULT)
		and WS.QUALITY_DEFAULT == WS.QUALITY_MEDIUM, "trois réglages, moyenne par défaut")
	check(WS.QUALITY_PRESETS.size() == WS.QUALITY_LEVELS.size(), "un réglage par niveau")
	for level in WS.QUALITY_LEVELS:
		var preset: Dictionary = WS.QUALITY_PRESETS.get(level, {})
		var complete := preset.size() == WS.QUALITY_KEYS.size()
		for key in WS.QUALITY_KEYS:
			complete = complete and preset.has(key)
		check(complete, "%s : réglage complet" % level)
	# Ordonnés : chaque valeur coûte au moins autant que celle du réglage
	# précédent (vrai > faux), et au moins une coûte plus.
	for i in range(1, WS.QUALITY_LEVELS.size()):
		var lo: Dictionary = WS.QUALITY_PRESETS[WS.QUALITY_LEVELS[i - 1]]
		var hi: Dictionary = WS.QUALITY_PRESETS[WS.QUALITY_LEVELS[i]]
		var ordered := true
		var dearer := false
		for key in WS.QUALITY_KEYS:
			var a := float(lo[key])
			var b := float(hi[key])
			if a > b:
				ordered = false
				printerr("      %s : %s > %s" % [key, lo[key], hi[key]])
			dearer = dearer or b > a
		check(ordered and dearer, "%s ≤ %s en coût" % [WS.QUALITY_LEVELS[i - 1], WS.QUALITY_LEVELS[i]])
	# Cohérence de chaque réglage : les feuilles effacées sont toujours
	# remplacées (zone effacée plus une couronne dans les carrés calculés,
	# boules visibles au-delà), distances de dessin croissantes, ombres des
	# éléments dans les carrés calculés, passe d'arêtes connue.
	var crown := WS.TREE_CROWN_RADIUS * sqrt(2.0) + 1.0
	for level in WS.QUALITY_LEVELS:
		var q: Dictionary = WS.QUALITY_PRESETS[level]
		check(float(q["leaf_hide_distance"]) + crown <= int(q["props_radius"]) * WS.PROPS_CHUNK,
			"%s : zone effacée < carrés calculés" % level)
		check(float(q["leaf_hide_distance"]) < float(q["props_tree_visibility"])
			and float(q["leaf_hide_distance"]) > WS.LEAF_HIDE_FADE, "%s : boules visibles au-delà de la zone effacée" % level)
		check(float(q["props_small_visibility"]) <= float(q["props_medium_visibility"])
			and float(q["props_medium_visibility"]) <= float(q["props_tree_visibility"])
			and float(q["leaf_lod_distance"]) < float(q["props_tree_visibility"]), "%s : distances de dessin" % level)
		check(int(q["props_shadow_chunks"]) >= 1 and int(q["props_shadow_chunks"]) <= int(q["props_radius"]),
			"%s : ombres des éléments près du joueur" % level)
		check(int(q["props_density"]) > 0 and int(q["props_density"]) <= WS.PER_MILLE, "%s : densité" % level)
		check([0, 4, MidPolyStyle.EDGE_SAMPLES_MAX].has(int(q["edge_samples"])), "%s : passe des arêtes" % level)
		check(int(q["ssao_quality"]) < RenderingServer.ENV_SSAO_QUALITY_ULTRA
			and int(q["soft_shadow_quality"]) <= RenderingServer.SHADOW_QUALITY_SOFT_ULTRA, "%s : SSAO et ombres valides" % level)
		# Le Passeur : ombre seulement de près (jamais plus loin que la version
		# détaillée ni que les ombres du soleil), marge de bascule plus petite.
		check(float(q["avatar_shadow_distance"]) <= float(q["avatar_lod_distance"])
			and float(q["avatar_shadow_distance"]) <= float(q["sun_shadow_distance"])
			and float(q["avatar_shadow_distance"]) > 2.0 * WS.AVATAR_LOD_HYSTERESIS,
			"%s : ombre et version détaillée du Passeur" % level)
	# Le réglage le plus bas coupe les effets plein écran et le halo.
	var low: Dictionary = WS.QUALITY_PRESETS[WS.QUALITY_LOW]
	check(int(low["edge_samples"]) == 0 and int(low["ssao_quality"]) < 0 and not low["halo"] and not low["glow"],
		"basse : ni arêtes, ni SSAO, ni halo, ni lueur")
	# Ombre seule des boules (version simple) : seulement dans les carrés au-delà
	# de props_shadow_chunks où des boules fines peuvent encore être à moins de
	# leaf_lod_distance (centre de leur boîte au plus près : (anneau - 1)
	# carrés moins le débord d'une couronne). Jamais en haute : les ombres
	# détaillées couvrent déjà toute la portée des boules fines.
	var expected_rings := {WS.QUALITY_LOW: [2], WS.QUALITY_MEDIUM: [3], WS.QUALITY_HIGH: []}
	for level in WS.QUALITY_LEVELS:
		var q: Dictionary = WS.QUALITY_PRESETS[level]
		var rings := []
		for ring in range(0, int(q["props_radius"]) + 2):
			if SurfaceProps.shadow_proxy_needed(ring, int(q["props_shadow_chunks"]), float(q["leaf_lod_distance"])):
				rings.append(ring)
		check(rings == expected_rings[level], "%s : ombre seule des boules dans les anneaux %s" % [level, rings])
	# Arguments de lancement : style et qualité ; valeur inconnue ignorée
	# (avertissement), jamais d'erreur.
	var d := VisualSettings.parse_args(PackedStringArray())
	check(d["midpoly"] == WS.MIDPOLY_STYLE and d["quality"] == WS.QUALITY_DEFAULT and d["warnings"].is_empty(),
		"sans argument : style et qualité par défaut")
	var b := VisualSettings.parse_args(PackedStringArray(["--profil=deux", "--style=blocs", "--qualite=basse"]))
	check(b["midpoly"] == false and b["quality"] == WS.QUALITY_LOW and b["warnings"].is_empty(), "--style=blocs --qualite=basse")
	var m := VisualSettings.parse_args(PackedStringArray(["--style=blocs", "--style=midpoly", "--qualite=haute"]))
	check(m["midpoly"] == true and m["quality"] == WS.QUALITY_HIGH, "--style=midpoly --qualite=haute (le dernier gagne)")
	var u := VisualSettings.parse_args(PackedStringArray(["--style=voxel", "--qualite=ultra"]))
	check(u["midpoly"] == WS.MIDPOLY_STYLE and u["quality"] == WS.QUALITY_DEFAULT and u["warnings"].size() == 2,
		"valeurs inconnues : ignorées, avec un avertissement chacune")
	check(not d["quality_explicit"] and b["quality_explicit"] and not u["quality_explicit"],
		"--qualite= donné : réglage explicite (valeur inconnue : non)")
	# Style blocs sans --qualite= : l'ancien aspect (ombres du soleil de
	# scenes/game.tscn, sur 120 blocs ; pastilles d'avant le jalon 7).
	check(VisualSettings.shadows_from_quality(true, false) and VisualSettings.shadows_from_quality(false, true)
		and not VisualSettings.shadows_from_quality(false, false), "style blocs : ombres du réglage seulement si --qualite= est donné")
	check(is_equal_approx(_scene_sun_shadow_distance(), 120.0), "style blocs : ombre du soleil sur 120 blocs par défaut")
	check(Hud.slot_swatch_size(false) == Vector2(32, 24) and BagPanel.swatch_size(false) == Vector2(32, 24)
		and BagPanel.recipe_swatch_size(false) == Vector2(24, 24), "style blocs : pastilles aux anciennes tailles")
	check(Hud.slot_swatch_size(true) == Hud.SLOT_SWATCH_SIZE and BagPanel.swatch_size(true) == BagPanel.SWATCH_SIZE
		and BagPanel.recipe_swatch_size(true) == BagPanel.RECIPE_SWATCH_SIZE, "mid-poly : pastilles carrées")
	var launched := VisualSettings.parse_args(OS.get_cmdline_user_args())
	check(VisualSettings.quality() == launched["quality"] and VisualSettings.midpoly() == launched["midpoly"],
		"réglage du lancement (%s, %s)" % [VisualSettings.quality(), "mid-poly" if VisualSettings.midpoly() else "blocs"])
	# Passe des arêtes et SSAO : Forward+ seulement (sautées ailleurs, sans erreur).
	check(VisualSettings.screen_effects_supported(WS.RENDERER_FORWARD_PLUS)
		and not VisualSettings.screen_effects_supported("mobile")
		and not VisualSettings.screen_effects_supported(WS.RENDERER_COMPATIBILITY), "arêtes et SSAO : Forward+ seulement")
	check(VisualSettings.midpoly_supported(WS.RENDERER_FORWARD_PLUS) and VisualSettings.midpoly_supported("mobile")
		and not VisualSettings.midpoly_supported(WS.RENDERER_COMPATIBILITY), "mid-poly : Forward+ et Mobile, ancien style en Compatibility")
	var expected_edges := int(VisualSettings.get_value("edge_samples")) if VisualSettings.midpoly() and WS.MIDPOLY_EDGES else 0
	check(VisualSettings.edge_samples() == expected_edges, "arêtes : réglage actif (Forward+), aucune en style blocs")
	var edges := MidPolyStyle.make_edge_overlay(4)
	check(int((edges.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter("sample_count")) == 4,
		"arêtes : points lus selon le réglage")
	edges.free()
	# Le feuillage est effacé selon le réglage.
	if VisualSettings.props_enabled():
		var leaves := MidPolyStyle.leaves_material
		check(leaves != null and is_equal_approx(float(leaves.get_shader_parameter("hide_distance")),
			float(VisualSettings.get_value("leaf_hide_distance"))), "feuillage : zone effacée selon le réglage")
	# Densité : un réglage plus bas garde une partie des éléments au sol d'un
	# plus haut (jamais d'autres), environ dans la proportion demandée.
	var shape := WorldShape.new(TEST_SEED)
	var edits := ChunkEdits.new()
	var prop_seed := WorldShape.derive_seed(TEST_SEED, WS.PROPS_SEED_SALT)
	var spawn := shape.find_spawn_point()
	var full := 0
	var kept := 0
	var foreign := 0
	var half := WS.PER_MILLE / 2
	for z in range(floori(spawn.z) - 40, floori(spawn.z) + 40):
		for x in range(floori(spawn.x) - 40, floori(spawn.x) + 40):
			var all := SurfaceProps.plan_column(shape, edits, prop_seed, x, z)
			var some := SurfaceProps.plan_column(shape, edits, prop_seed, x, z, half)
			if not all.is_empty():
				full += 1
			if not some.is_empty():
				kept += 1
				if all.is_empty() or some["kind"] != all["kind"] or some["transform"] != all["transform"]:
					foreign += 1
	check(full > 200 and foreign == 0, "densité : sous-ensemble du réglage plein (%d / %d)" % [kept, full])
	check(absf(float(kept) / full - 0.5) < 0.08, "densité : environ la moitié (%d / %d)" % [kept, full])
	# Les arbres habillés ne sont jamais éclaircis (leurs feuilles sont effacées).
	var key := SurfaceProps.chunk_key(floori(spawn.x), floori(spawn.z))
	var trees_same := true
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var k := key + Vector2i(dx, dz) * 2
			var a := SurfaceProps.plan_chunk(shape, edits, prop_seed, k)
			var c := SurfaceProps.plan_chunk(shape, edits, prop_seed, k, 1)
			for kind: int in SurfaceProps.TREE_KINDS:
				trees_same = trees_same and a.get(kind, PackedFloat32Array()) == c.get(kind, PackedFloat32Array())
	check(trees_same, "densité : arbres habillés gardés")


func _test_avatar_mesh() -> void:
	# Budget de triangles par version, pour toutes les carrures et coupes
	# (avec les couleurs du premier pseudo : elles ne changent pas la forme).
	var base := Appearance.from_nickname("Léa")
	var near_min := 1 << 30
	var near_max := 0
	var far_max := 0
	for build: String in WS.AVATAR_BUILDS:
		for haircut: String in WS.AVATAR_HAIRCUTS:
			var a := base.duplicate()
			a["build"] = build
			a["haircut"] = haircut
			var near := PasseurMesh.triangle_count(a, false)
			var far := PasseurMesh.triangle_count(a, true)
			near_min = mini(near_min, near)
			near_max = maxi(near_max, near)
			far_max = maxi(far_max, far)
			check(far * 2 < near, "%s/%s : la version lointaine est bien plus légère (%d / %d)" % [build, haircut, far, near])
			check(PasseurMesh.parts(a, false).keys() == PasseurMesh.parts(a, true).keys(),
				"%s/%s : mêmes pièces dans les deux versions" % [build, haircut])
	check(near_min >= WS.AVATAR_TRIANGLES_MIN and near_max <= WS.AVATAR_TRIANGLES_MAX,
		"de près : %d à %d triangles (budget %d à %d)" % [near_min, near_max, WS.AVATAR_TRIANGLES_MIN, WS.AVATAR_TRIANGLES_MAX])
	check(far_max <= WS.AVATAR_FAR_TRIANGLES_MAX, "au loin : au plus %d triangles (%d)" % [WS.AVATAR_FAR_TRIANGLES_MAX, far_max])
	check(PasseurMesh.parts(base, false) == PasseurMesh.parts(base, false), "maillages mis en cache (même apparence)")
	# Pièces rigides : toutes les pièces sont rattachées à un pivot connu.
	var joints := ["hips", "oar", "tail_c_s"] + AvatarMotion.JOINTS
	var attached := true
	for joint: String in PasseurMesh.LAYOUT:
		attached = attached and (joint in joints or joint.begins_with("tail_"))
	check(attached, "chaque pièce suit un pivot (pas de peau, pas de squelette)")
	# Bloc tenu : petit, et de la bonne couleur pour chaque bloc posable.
	var held := PasseurMesh.held_mesh(Blocks.PLANKS)
	check(held != null and PasseurMesh.mesh_triangles(held) == PasseurMesh.HELD_TRIANGLES, "bloc tenu : un petit cube")
	check(held.get_aabb().size.x <= WS.AVATAR_HELD_SIZE + 0.001, "bloc tenu : petit (%s)" % held.get_aabb().size)
	check(held.surface_get_material(0) != null and PasseurMesh.held_mesh(Blocks.LANTERN).surface_get_material(0) != null,
		"bloc tenu : avec un matériau (couleurs du bloc, lueur de la lanterne)")
	# Un Passeur monté : triangles affichés selon la version, bloc en main.
	var p := Passeur.new()
	p.setup(base)
	root.add_child(p)
	# Rame (à la barre) et bloc tenu ne s'affichent jamais ensemble : le
	# budget compte les deux (pire cas), l'affichage au repos ni l'un ni l'autre.
	var oar_near := PasseurMesh.mesh_triangles(PasseurMesh.parts(base, false)["oar"])
	var oar_far := PasseurMesh.mesh_triangles(PasseurMesh.parts(base, true)["oar"])
	var near_shown := p.triangle_count()
	check(near_shown == PasseurMesh.triangle_count(base, false) - oar_near - PasseurMesh.HELD_TRIANGLES,
		"affiché de près : %d triangles" % near_shown)
	p.set_far(true)
	check(p.triangle_count() == PasseurMesh.triangle_count(base, true) - oar_far - PasseurMesh.HELD_TRIANGLES,
		"affiché au loin : %d triangles" % p.triangle_count())
	p.set_far(false)
	p.set_held(Blocks.PLANKS)
	p.update_motion(0.016, {})
	check(p.triangle_count() == near_shown + PasseurMesh.HELD_TRIANGLES, "le bloc tenu s'affiche")
	p.set_shadow_mode(GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	check(p.get_shadow_mode() == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "mode d'ombre appliqué")
	# Appels de dessin : pièces d'un même pivot fusionnées ; au loin, moins encore.
	check(p.part_count <= WS.AVATAR_PARTS_MAX, "de près : %d pièces affichées (au plus %d)" % [p.part_count, WS.AVATAR_PARTS_MAX])
	p.set_far(true)
	check(p.part_count <= WS.AVATAR_FAR_PARTS_MAX, "au loin : %d pièces affichées (au plus %d)" % [p.part_count, WS.AVATAR_FAR_PARTS_MAX])
	p.free()
	# Maillages gardés tant qu'un Passeur les utilise, oubliés ensuite.
	var odd := base.duplicate()
	odd["coat"] = "waystone:paille" if base["coat"] != "waystone:paille" else "waystone:ocre"
	var p1 := Passeur.new()
	p1.setup(odd)
	var p2 := Passeur.new()
	p2.setup(odd)
	check(PasseurMesh.is_cached(odd), "maillages d'une apparence utilisée : gardés")
	p1.free()
	check(PasseurMesh.is_cached(odd), "encore utilisée par un autre Passeur : gardés")
	p2.free()
	check(not PasseurMesh.is_cached(odd), "plus utilisée (joueur parti) : oubliés")


func _test_appearance() -> void:
	var a := Appearance.from_nickname("Léa")
	check(a == Appearance.from_nickname("Léa"), "fonction pure du pseudo")
	check(a == Appearance.from_nickname("LÉA") and a == Appearance.from_nickname("léa"), "insensible à la casse")
	check(a.keys() == WS.AVATAR_KEYS, "clés texte connues, dans l'ordre (%s)" % [a.keys()])
	# Valeurs figées : la même apparence d'une version à l'autre (hachage FNV).
	check(Appearance.cache_key(a) == Appearance.cache_key(Appearance.sanitize(a, "Léa")), "apparence valide gardée telle quelle")
	var scarves := {}
	var coats := {}
	var all_valid := true
	var distinct := true
	var nicks := ["Léa", "Berthe", "Ami", "Hôte", "Invité", "Marin", "Zoé", "Paul", "Nina", "Hugo", "Inès", "Jules",
		"Lina", "Tom", "Emma", "Louis", "Chloé", "Noah", "Jade", "Yann"]
	for i in 40:
		nicks.append("Joueur%d" % i)
	for nick: String in nicks:
		var b := Appearance.from_nickname(nick)
		all_valid = all_valid and Appearance.sanitize(b, "autre") == b
		distinct = distinct and b["coat"] != b["scarf"] and b["trousers"] != b["coat"] and b["trousers"] != b["scarf"]
		scarves[b["scarf"]] = true
		coats[b["coat"]] = true
		all_valid = all_valid and WS.AVATAR_SCARF_CHOICES.has(b["scarf"]) and WS.AVATAR_COAT_CHOICES.has(b["coat"]) \
			and WS.AVATAR_TROUSERS_CHOICES.has(b["trousers"])
	check(all_valid, "toujours des choix connus")
	# Clés texte avec espace de noms, jamais d'indice : c'est ce qui sera
	# enregistré dans le profil.
	var namespaced := true
	for nick: String in nicks:
		for v: Variant in Appearance.from_nickname(nick).values():
			namespaced = namespaced and v is String and (v as String).begins_with("waystone:")
	check(namespaced, "toute valeur est une clé texte « waystone:… »")
	# L'écharpe se détache toujours du manteau (teinte ou luminance), pour
	# un grand lot de pseudos ; chaque écharpe garde plusieurs manteaux.
	var contrast := true
	for i in 500:
		var b := Appearance.from_nickname("Passeur%d" % i)
		contrast = contrast and Appearance.contrasts(WS.AVATAR_PALETTE[b["coat"]], WS.AVATAR_PALETTE[b["scarf"]])
	check(contrast, "manteau et écharpe bien distincts (500 pseudos)")
	var choices_ok := true
	for scarf: String in WS.AVATAR_SCARF_CHOICES:
		var n := WS.AVATAR_COAT_CHOICES.filter(func(c: String) -> bool:
			return c != scarf and Appearance.contrasts(WS.AVATAR_PALETTE[c], WS.AVATAR_PALETTE[scarf])).size()
		choices_ok = choices_ok and n >= 3
	check(choices_ok, "au moins 3 manteaux pour chaque écharpe")
	check(not Appearance.contrasts(WS.AVATAR_PALETTE["waystone:marine"], WS.AVATAR_PALETTE["waystone:ciel"]),
		"bleu marine et bleu ciel : trop proches")
	check(distinct, "manteau, écharpe et pantalon de couleurs différentes")
	check(scarves.size() >= 6 and coats.size() >= 6, "des joueurs variés (%d écharpes, %d manteaux)" % [scarves.size(), coats.size()])
	# L'écharpe a la teinte du pseudo (sa couleur sur la carte).
	var hue := Nickname.color_of("Léa").h
	check(Appearance.hue_distance((WS.AVATAR_PALETTE[a["scarf"]] as Color).h, hue) <= 0.125, "écharpe à la couleur du pseudo")
	# Nettoyage : seules les clés et valeurs connues passent.
	var bad := {"build": "géant", "haircut": "waystone:bonnet", "skin": 3, "hair": "waystone:ocre",
		"coat": "waystone:prune", "scarf": "rouge", "trousers": 2.5, "chapeau": 1}
	var s := Appearance.sanitize(bad, "Léa")
	check(s["haircut"] == "waystone:bonnet" and s["coat"] == "waystone:prune", "valeurs valides gardées")
	check(s["build"] == a["build"] and s["skin"] == a["skin"] and s["hair"] == a["hair"] and s["scarf"] == a["scarf"]
		and s["trousers"] == a["trousers"], "valeurs invalides (indices, clés d'un autre choix) remplacées")
	check(not s.has("chapeau") and s.size() == WS.AVATAR_KEYS.size(), "clés inconnues ignorées")
	check(Appearance.sanitize("n'importe quoi", "Léa") == a, "valeur qui n'est pas un dictionnaire")
	var colors := Appearance.colors_of(a)
	check(colors["scarf"] == WS.AVATAR_PALETTE[a["scarf"]] and colors.size() == 5, "couleurs de l'apparence")


func _test_avatar_motion() -> void:
	var S := AvatarMotion.State
	# Allure : fonction pure du mouvement, par priorité (barre, eau, air, vitesse).
	var cases := [
		[0.0, 0.0, true, false, false, S.IDLE],
		[WS.AVATAR_WALK_MIN_SPEED * 0.5, 0.0, true, false, false, S.IDLE],
		[WS.PLAYER_WALK_SPEED, 0.0, true, false, false, S.WALK],
		[WS.AVATAR_RUN_MIN_SPEED + 1.0, 0.0, true, false, false, S.RUN],
		[WS.PLAYER_WALK_SPEED, -5.0, false, false, false, S.AIR],
		[0.0, WS.AVATAR_RISE_MIN_SPEED + 1.0, true, false, false, S.AIR],
		[WS.PLAYER_WALK_SPEED, 0.0, false, true, false, S.SWIM],
		[0.0, 0.0, true, true, false, S.SWIM],
		[3.0, 2.0, false, true, true, S.HELM],
	]
	var ok := true
	for c: Array in cases:
		var got := AvatarMotion.choose_state(c[0], c[1], c[2], c[3], c[4])
		if got != c[5]:
			ok = false
			printerr("      %s -> %s" % [c, got])
	check(ok, "allure déduite de la vitesse, du sol, de l'eau et de la barre")
	# Marge aux seuils : on reste dans l'allure tant qu'on ne repasse pas
	# franchement de l'autre côté.
	var mid_run := (WS.AVATAR_RUN_MIN_SPEED + WS.AVATAR_RUN_STOP_SPEED) * 0.5
	var mid_walk := (WS.AVATAR_WALK_MIN_SPEED + WS.AVATAR_WALK_STOP_SPEED) * 0.5
	check(WS.AVATAR_RUN_STOP_SPEED < WS.AVATAR_RUN_MIN_SPEED and WS.AVATAR_RUN_STOP_SPEED > WS.PLAYER_WALK_SPEED
		and WS.AVATAR_RUN_MIN_SPEED < WS.PLAYER_SPRINT_SPEED and WS.AVATAR_WALK_STOP_SPEED < WS.AVATAR_WALK_MIN_SPEED,
		"seuils : marche < arrêt de la course < course < sprint")
	check(AvatarMotion.choose_state(mid_run, 0.0, true, false, false, S.RUN) == S.RUN
		and AvatarMotion.choose_state(mid_run, 0.0, true, false, false, S.WALK) == S.WALK,
		"entre les deux seuils de course : on garde son allure")
	check(AvatarMotion.choose_state(WS.AVATAR_RUN_STOP_SPEED - 0.1, 0.0, true, false, false, S.RUN) == S.WALK,
		"sous le seuil d'arrêt : on repasse à la marche")
	check(AvatarMotion.choose_state(mid_walk, 0.0, true, false, false, S.WALK) == S.WALK
		and AvatarMotion.choose_state(mid_walk, 0.0, true, false, false, S.IDLE) == S.IDLE,
		"entre les deux seuils de marche : on garde son allure")
	# Corps qui traîne derrière le regard : la tête prend l'écart, le corps
	# ne rattrape qu'au-delà du seuil (ou en marchant), sans jamais laisser la
	# tête tourner plus que Passeur.HEAD_YAW_MAX.
	var small := WS.AVATAR_BODY_TURN_THRESHOLD * 0.6
	var fl := AvatarMotion.follow_look(0.0, small, false, false, 0.016, Passeur.HEAD_YAW_MAX)
	check(fl.x == 0.0 and fl.y == 0.0, "petit regard de côté : le corps ne bouge pas, la tête tourne")
	fl = AvatarMotion.follow_look(0.0, small, true, false, 0.016, Passeur.HEAD_YAW_MAX)
	check(fl.x > 0.0 and fl.y == 1.0, "en marchant : le corps suit le regard")
	var body := 0.0
	var look := WS.AVATAR_BODY_TURN_THRESHOLD + 0.3
	var catching := false
	var gaps_ok := true
	var started := false
	for i in 120:
		var g := AvatarMotion.follow_look(body, look, false, catching, 1.0 / 60.0, Passeur.HEAD_YAW_MAX)
		body = g.x
		catching = g.y > 0.5
		started = started or catching
		gaps_ok = gaps_ok and absf(angle_difference(body, look)) <= Passeur.HEAD_YAW_MAX + 0.0001
	check(started and not catching and absf(angle_difference(body, look)) < WS.AVATAR_BODY_TURN_DONE,
		"grand écart : le corps rattrape le regard, puis s'arrête")
	fl = AvatarMotion.follow_look(0.0, PI * 0.9, false, false, 0.016, Passeur.HEAD_YAW_MAX)
	check(gaps_ok and absf(angle_difference(fl.x, PI * 0.9)) <= Passeur.HEAD_YAW_MAX + 0.0001,
		"la tête ne tourne jamais plus que HEAD_YAW_MAX (demi-tour d'un coup)")
	# Vitesse d'un autre joueur : d'après les positions reçues et leurs heures
	# d'arrivée (un état perdu ne fausse rien), nulle sans état récent.
	var est := RemotePlayer.estimate_velocity([[Vector3.ZERO, 0.0], [Vector3(0.75, 0, 0), 0.1],
		[Vector3(2.25, 0, 0), 0.3]], 0.3)
	check(est.is_equal_approx(Vector3(7.5, 0, 0)), "vitesse : écart sur temps d'arrivée (état perdu) (%s)" % est)
	check(RemotePlayer.estimate_velocity([[Vector3.ZERO, 0.0], [Vector3(1, 0, 0), 0.1]],
		0.1 + WS.AVATAR_SPEED_STALE_TIME + 0.01) == Vector3.ZERO, "sans état récent : arrêté")
	check(RemotePlayer.estimate_velocity([[Vector3.ZERO, 0.0]], 0.0) == Vector3.ZERO, "un seul état : arrêté")
	check(AvatarMotion.stride_of(S.WALK) > 0.0 and AvatarMotion.stride_of(S.RUN) > AvatarMotion.stride_of(S.WALK)
		and AvatarMotion.stride_of(S.IDLE) == 0.0, "longueur des pas")
	# Repère des jambes : droit devant, en crabe (hanches tournées, bornées),
	# à reculons (pas inversés).
	var f: Array = AvatarMotion.stride_frame(Vector3(0, 0, -4))
	check(is_zero_approx(f[0]) and f[1] == 1.0, "droit devant")
	f = AvatarMotion.stride_frame(Vector3(4, 0, 0))
	check(absf(f[0]) == AvatarMotion.STRAFE_MAX and f[1] == 1.0, "de côté : hanches tournées, bornées")
	f = AvatarMotion.stride_frame(Vector3(0, 0, 4))
	check(is_zero_approx(f[0]) and f[1] == -1.0, "à reculons")
	# Poses : finies, pures, jambes et bras opposés en marchant.
	var finite := true
	for s: int in S.values():
		for ph in [0.0, 0.25, 0.5, 0.75]:
			var params := {"phase": ph, "time": 1.3, "speed": 4.0, "vspeed": -3.0, "turn": 0.5, "holding": true}
			var pz := AvatarMotion.pose(s as AvatarMotion.State, params)
			finite = finite and pz == AvatarMotion.pose(s as AvatarMotion.State, params)
			for key: String in pz:
				var v: Vector3 = pz[key]
				finite = finite and v.is_finite()
	check(finite, "poses finies et fonctions pures de leurs entrées")
	var w := AvatarMotion.pose(S.WALK, {"phase": 0.25, "speed": WS.PLAYER_WALK_SPEED})
	check(w["hip_l"].x * w["hip_r"].x < 0.0 and absf(w["hip_l"].x + w["hip_r"].x) < 0.01, "marche : jambes opposées")
	check(w["shoulder_l"].x * w["hip_l"].x < 0.0, "marche : bras opposé à la jambe")
	var r := AvatarMotion.pose(S.RUN, {"phase": 0.25, "speed": 8.0})
	check(absf(r["hip_l"].x) > absf(w["hip_l"].x) and r["spine"].x < w["spine"].x, "course : plus ample, penché en avant")
	var i1 := AvatarMotion.pose(S.IDLE, {"time": 0.0})
	var i2 := AvatarMotion.pose(S.IDLE, {"time": WS.AVATAR_STRIDE_WALK})
	check(i1 != i2, "repos : il respire (la pose bouge)")
	var h := AvatarMotion.pose(S.HELM, {"time": 0.0})
	check(h["root"].y < -0.5 and h["hip_l"].x > 1.5, "barre : assis")
	var sw := AvatarMotion.pose(S.SWIM, {"speed": 3.0, "phase": 0.1})
	check(sw["root_rot"].x < -1.0, "nage : allongé")
	# Mélange : poids 1 = la pose, deux poses à 50 % = la moyenne.
	check(AvatarMotion.blend([w], [1.0]) == w, "mélange d'une seule pose")
	var mix := AvatarMotion.blend([w, r], [0.5, 0.5])
	check(mix["hip_l"].is_equal_approx((w["hip_l"] + r["hip_l"]) * 0.5), "mélange de deux poses")
	# Gestes : présents au milieu, absents au début et à la fin, inconnus ignorés.
	for g: int in WS.GESTURES:
		check(AvatarMotion.gesture_time(g) > 0.0, "geste %d : durée" % g)
		check(AvatarMotion.gesture_pose(g, 0.0, 0.0)["weight"] == 0.0 and AvatarMotion.gesture_pose(g, 1.0, 0.0)["weight"] == 0.0
			and AvatarMotion.gesture_pose(g, 0.5, 0.0)["weight"] > 0.9, "geste %d : fondu d'entrée et de sortie" % g)
	check(AvatarMotion.gesture_time(99) == 0.0 and AvatarMotion.gesture_pose(99, 0.5, 0.0)["weight"] == 0.0, "geste inconnu")
	var dig_up := AvatarMotion.gesture_pose(WS.GESTURE_DIG, AvatarMotion.DIG_KEYS.x, 0.0)
	var dig_down := AvatarMotion.gesture_pose(WS.GESTURE_DIG, AvatarMotion.DIG_KEYS.y, -0.8)
	check(dig_up["shoulder_r"].x > dig_down["shoulder_r"].x, "creuser : le bras monte puis frappe vers le bloc visé")
	# Approcher la main d'une bête : le bras tendu vers elle, penché, le temps
	# d'une caresse ; plus lent que creuser et poser.
	var tend := AvatarMotion.gesture_pose(WS.GESTURE_TEND, 0.5, -0.6)
	check(absf(tend["shoulder_r"].x - (PI / 2.0 - 0.6)) < 0.05 and tend["spine"].x < AvatarMotion.PLACE_LEAN
		and AvatarMotion.tend_reach(0.0) == 0.0 and AvatarMotion.tend_reach(1.0) == 0.0 and AvatarMotion.tend_reach(0.5) == 1.0
		and AvatarMotion.gesture_time(WS.GESTURE_TEND) > 2.0 * AvatarMotion.gesture_time(WS.GESTURE_PLACE),
		"approcher la main : bras tendu vers la bête, penché, sans hâte (%s)" % [tend])
	# Écharpe : pend au repos, se soulève en courant, jamais dans le dos.
	var rest := AvatarMotion.scarf_target(Vector3.ZERO, 0.0, 0.0, 0, 1)
	var run := AvatarMotion.scarf_target(Vector3(0, 0, -8), 0.0, 0.0, 0, 1)
	check(run.x < rest.x - 0.2, "écharpe soulevée par la course (%s / %s)" % [rest, run])
	var any_inside := false
	for t in 40:
		for seg in PasseurMesh.SCARF_SEGMENTS:
			any_inside = any_inside or AvatarMotion.scarf_target(Vector3(1, -3, -6), 0.4, t * 0.1, t % 2, seg).x > 0.0
	check(not any_inside, "écharpe : jamais vers l'avant (dans le corps)")


func _test_avatar_network_rules() -> void:
	check(WS.PROTOCOL_VERSION >= 11, "version du protocole : au moins 11 (position sur un radeau)")
	check(WS.GESTURES == [WS.GESTURE_DIG, WS.GESTURE_PLACE, WS.GESTURE_TEND] and not WS.GESTURES.has(0),
		"gestes connus (0 : aucun)")
	# Serveur : choix du bloc tenu validé, montré seulement s'il l'a.
	var sp := ServerPlayer.new(5, "Essai", "")
	check(sp.network_state().size() == 7 and sp.network_state()[4] == Blocks.AIR and sp.network_state()[5] == 0,
		"état réseau : 7 valeurs, main vide, sur aucun radeau")
	sp.set_held_choice(Blocks.PLANKS)
	check(sp.held_choice == Blocks.PLANKS and sp.held_block() == Blocks.AIR, "bloc choisi mais pas dans l'inventaire : main vide")
	sp.inventory.add(Blocks.PLANKS, 1)
	check(sp.held_block() == Blocks.PLANKS and sp.network_state()[4] == Blocks.PLANKS, "bloc dans l'inventaire : en main")
	sp.inventory.remove(Blocks.PLANKS)
	check(sp.held_block() == Blocks.AIR, "dernier posé : la main se vide")
	sp.set_held_choice(Blocks.TOTEM)
	check(sp.held_block() == Blocks.TOTEM, "totem (illimité) : toujours en main")
	for bad: Variant in [Blocks.WATER, Blocks.COUNT, -3, 1 << 40, "6", null, 6.5]:
		sp.set_held_choice(Blocks.PLANKS)
		sp.set_held_choice(bad)
		check(sp.held_choice == Blocks.AIR, "choix invalide refusé (%s)" % [bad])
	sp.set_held_choice(float(Blocks.SAND))
	check(sp.held_choice == Blocks.SAND, "nombre entier venu en flottant accepté")
	# Client : bloc reçu vérifié avant d'être affiché.
	check(RemotePlayer.is_valid_held(Blocks.AIR) and RemotePlayer.is_valid_held(Blocks.PLANKS)
		and RemotePlayer.is_valid_held(Blocks.TOTEM), "blocs tenus valides")
	check(not RemotePlayer.is_valid_held(Blocks.WATER) and not RemotePlayer.is_valid_held(-1)
		and not RemotePlayer.is_valid_held(Blocks.COUNT), "blocs tenus invalides")
	# Destinataires d'un geste : tous les autres, jamais celui qui agit.
	var server := GameServer.new()
	for id in [1, 7, 9]:
		server.players[id] = ServerPlayer.new(id, "J%d" % id, "")
	var expected: Array[int] = [1, 9]
	check(server.gesture_recipients(7) == expected, "geste : envoyé aux autres joueurs seulement")
	# Position sur un radeau : relayée seulement si elle est sur son pont et
	# près de la position du joueur dans le monde.
	var passenger: ServerPlayer = server.players[7]
	check(not server.raft_position_valid(passenger, 3, Raft.seat_local()), "sans radeaux : refusée")
	server.vehicles = VehicleManager.new(null)
	var data := VehicleManager.RaftData.new()
	data.id = 3
	data.position = Vector3(100, Raft.float_height(), 100)
	data.yaw = 0.7
	server.vehicles.rafts[3] = data
	var on_deck := Vector3(0.6, WS.RAFT_DECK_HEIGHT, -0.9)
	passenger.position = Raft.transform_at(data.position, data.yaw) * on_deck + Vector3(1.5, 0, 0)
	check(server.raft_position_valid(passenger, 3, on_deck), "sur le pont, près de sa position (en retard) : acceptée")
	check(not server.raft_position_valid(passenger, 4, on_deck), "radeau inconnu : refusée")
	check(not server.raft_position_valid(passenger, 3, on_deck + Vector3(0, 2, 0)), "au-dessus du pont : refusée")
	check(not server.raft_position_valid(passenger, 3, Vector3(WS.RAFT_WIDTH, WS.RAFT_DECK_HEIGHT, 0)),
		"hors du pont : refusée")
	check(not server.raft_position_valid(passenger, 3, Vector3(NAN, 1, 0)), "valeur non finie : refusée")
	passenger.position += Vector3(WS.RAFT_PASSENGER_TOLERANCE + 1.0, 0, 0)
	check(not server.raft_position_valid(passenger, 3, on_deck), "loin de sa position : refusée")
	passenger.set_raft_position(3, on_deck)
	check(passenger.network_state()[5] == 3 and passenger.network_state()[6] == on_deck, "relayée dans son état")
	passenger.set_raft_position(0, on_deck)
	check(passenger.network_state()[5] == 0 and passenger.network_state()[6] == Vector3.ZERO, "effacée")
	server.free()


## Mon Passeur : chaque choix a un nom, le nettoyage ne laisse passer que des
## choix connus (quelle que soit la forme reçue), le tirage « Au hasard » reste
## contrasté.
func _test_appearance_choices() -> void:
	var named := true
	for key: String in WS.AVATAR_KEYS:
		check(Appearance.choices_of(key).size() >= 3, "des choix pour « %s »" % key)
		for choice: String in Appearance.choices_of(key):
			var n := Appearance.name_of(choice)
			named = named and WS.AVATAR_CHOICE_NAMES.has(choice) and not n.is_empty() and n != choice
	check(named, "chaque choix a un nom à l'écran")
	var nick := "Léa"
	var base := Appearance.from_nickname(nick)
	var valid := {"build": "waystone:robuste", "haircut": "waystone:queue", "skin": Appearance.choices_of("skin")[5],
		"hair": Appearance.choices_of("hair")[2], "coat": "waystone:prune", "scarf": "waystone:paille",
		"trousers": "waystone:marine", "souvenir": WS.SOUVENIR_GREY_FEATHER}
	var all_known := true
	for key: String in valid:
		all_known = all_known and Appearance.choices_of(key).has(valid[key])
	check(all_known, "apparence d'essai faite de choix connus")
	check(Appearance.sanitize(valid, nick) == valid, "apparence valide : identique")
	var off := valid.duplicate()
	off["coat"] = "waystone:fluo"
	off["skin"] = "waystone:prune" # une couleur de vêtement, pas une peau
	off["build"] = 2
	off["scarf"] = ["waystone:paille"]
	off["chapeau"] = "waystone:haut-de-forme"
	var s := Appearance.sanitize(off, nick)
	check(s.keys() == WS.AVATAR_KEYS, "clé inconnue retirée, clés dans l'ordre")
	check(s["coat"] == base["coat"] and s["skin"] == base["skin"] and s["build"] == base["build"]
		and s["scarf"] == base["scarf"], "hors palette ou mauvais type : allure du pseudo")
	check(s["haircut"] == valid["haircut"] and s["trousers"] == valid["trousers"], "le reste est gardé")
	var forms_ok := true
	for bad: Variant in [null, 7, "waystone:prune", [valid], PackedByteArray([1, 2]), Vector3.ONE]:
		forms_ok = forms_ok and Appearance.sanitize(bad, nick) == base
	check(forms_ok, "pas un dictionnaire : allure du pseudo")
	var giant := {}
	for i in 20000:
		giant["clé%d" % i] = "waystone:prune"
	giant["coat"] = "waystone:prune"
	var g := Appearance.sanitize(giant, nick)
	check(g.size() == WS.AVATAR_KEYS.size() and g["coat"] == "waystone:prune", "dictionnaire géant : seules les clés connues")
	# Au hasard : toujours valide, écharpe toujours visible sur le manteau.
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var random_ok := true
	var coats := {}
	for i in 300:
		var r := Appearance.random_contrasted(rng)
		random_ok = random_ok and Appearance.sanitize(r, "x" + str(i)) == r and Appearance.scarf_visible(r) \
			and r["trousers"] != r["coat"] and r["trousers"] != r["scarf"]
		coats[r["coat"]] = true
	check(random_ok, "au hasard : valide, contrasté (300 tirages)")
	check(coats.size() >= 8, "au hasard : des manteaux variés (%d)" % coats.size())
	var dull := valid.duplicate()
	dull["coat"] = "waystone:marine"
	dull["scarf"] = "waystone:ciel"
	check(not Appearance.scarf_visible(dull) and Appearance.scarf_visible(valid), "écharpe peu visible repérée")


## Émotes (G) : clés texte, refus (inconnue, trop rapprochée, en boucle à la
## barre), poses finies sur toute leur durée, arrêt d'une émote en boucle,
## roue (secteurs), état gardé par le serveur.
func _test_emotes() -> void:
	check(WS.PROTOCOL_VERSION >= 16, "version du protocole : au moins 16 (Mon Passeur, émotes)")
	var keys := Emotes.keys()
	check(keys.size() == 5, "cinq émotes (%d)" % keys.size())
	var keys_ok := true
	for key: String in keys:
		keys_ok = keys_ok and key.begins_with("waystone:") and not Emotes.name_of(key).is_empty() \
			and (Emotes.is_loop(key) or Emotes.duration(key) > 0.0)
	check(keys_ok, "clés « waystone:… », nommées, durée connue")
	check(Emotes.is_loop("waystone:sit") and Emotes.is_loop("waystone:stargaze") and not Emotes.is_loop("waystone:wave"),
		"s'asseoir et regarder les étoiles : en boucle")
	for bad: Variant in ["waystone:inexistante", "", 3, null, ["waystone:wave"]]:
		check(Emotes.refusal(bad, INF, false, WS.EMOTE_MIN_INTERVAL) == Emotes.REFUSAL_UNKNOWN,
			"émote inconnue refusée (%s)" % [bad])
	check(Emotes.refusal("waystone:wave", INF, false, WS.EMOTE_MIN_INTERVAL) == "", "première émote acceptée")
	check(Emotes.refusal("waystone:wave", WS.EMOTE_MIN_INTERVAL * 0.5, false, WS.EMOTE_MIN_INTERVAL)
		== Emotes.REFUSAL_TOO_SOON, "deux émotes trop rapprochées : refusée")
	check(Emotes.refusal("waystone:wave", NAN, false, WS.EMOTE_MIN_INTERVAL) == Emotes.REFUSAL_TOO_SOON,
		"intervalle non fini : refusée")
	check(Emotes.refusal("waystone:wave", WS.EMOTE_MIN_INTERVAL, false, WS.EMOTE_MIN_INTERVAL) == "",
		"après l'intervalle : acceptée")
	check(Emotes.refusal("waystone:sit", INF, true, WS.EMOTE_MIN_INTERVAL) == Emotes.REFUSAL_HELM
		and Emotes.refusal("waystone:stargaze", INF, true, WS.EMOTE_MIN_INTERVAL) == Emotes.REFUSAL_HELM,
		"émote en boucle à la barre : refusée")
	check(Emotes.refusal("waystone:wave", INF, true, WS.EMOTE_MIN_INTERVAL) == "", "saluer à la barre : permis")
	# Poses : finies (aucun NaN), poids entre 0 et 1, bien jouées au milieu.
	var finite := true
	var weights_ok := true
	var full := true
	for key: String in keys:
		var length := 6.0 if Emotes.is_loop(key) else Emotes.duration(key)
		for pitch: float in [-1.4, 0.0, 1.4, NAN]:
			for i in 121:
				var t := length * float(i) / 120.0
				var pose := AvatarMotion.emote_pose(key, t, pitch)
				var w: float = pose["weight"]
				weights_ok = weights_ok and w >= 0.0 and w <= 1.0
				for joint: String in pose:
					var v: Variant = pose[joint]
					finite = finite and ((v is float and is_finite(v)) or (v is Vector3 and (v as Vector3).is_finite()))
		full = full and float(AvatarMotion.emote_pose(key, length * 0.5, 0.0)["weight"]) > 0.9
		finite = finite and float(AvatarMotion.emote_pose(key, NAN, NAN)["weight"]) >= 0.0
	check(finite, "poses des émotes : aucune valeur non finie")
	check(weights_ok and full, "poids entre 0 et 1, pleine au milieu de l'émote")
	check(AvatarMotion.emote_pose("waystone:inexistante", 1.0, 0.0) == {"weight": 0.0}, "émote inconnue : aucune pose")
	check(AvatarMotion.emote_pose("waystone:wave", Emotes.duration("waystone:wave") + 0.5, 0.0)["weight"] == 0.0,
		"émote finie : plus de pose")
	# Arrêt d'une émote en boucle : un pas, un saut, l'eau, la barre.
	check(not AvatarMotion.emote_should_stop(0.0, 0.0, true, false, false), "immobile au sol : elle continue")
	check(AvatarMotion.emote_should_stop(WS.AVATAR_WALK_MIN_SPEED + 0.1, 0.0, true, false, false), "un pas : arrêtée")
	check(AvatarMotion.emote_should_stop(0.0, WS.AVATAR_RISE_MIN_SPEED + 1.0, true, false, false), "un saut : arrêtée")
	check(AvatarMotion.emote_should_stop(0.0, 0.0, false, false, false), "en l'air : arrêtée")
	check(AvatarMotion.emote_should_stop(0.0, 0.0, true, true, false), "dans l'eau : arrêtée")
	check(AvatarMotion.emote_should_stop(0.0, 0.0, true, false, true), "à la barre : arrêtée")
	check(AvatarMotion.emote_should_stop(NAN, 0.0, true, false, false), "vitesse non finie : arrêtée")
	# Roue : centre = annuler, en haut la première, dans le sens des aiguilles.
	check(EmoteWheel.part_at(Vector2(3, 2), 5, EmoteWheel.INNER) == -1, "roue : centre, rien")
	check(EmoteWheel.part_at(Vector2(0, -100), 5, EmoteWheel.INNER) == 0, "roue : en haut, la première")
	check(EmoteWheel.part_at(Vector2(100, -30), 5, EmoteWheel.INNER) == 1, "roue : à droite, la deuxième")
	check(EmoteWheel.part_at(Vector2(-100, -30), 5, EmoteWheel.INNER) == 4, "roue : à gauche, la dernière")
	check(EmoteWheel.part_at(Vector2(NAN, 50), 5, EmoteWheel.INNER) == -1, "roue : curseur non fini, rien")
	check(EmoteWheel.key_at(0) == keys[0] and EmoteWheel.key_at(5) == "" and EmoteWheel.key_at(-1) == "",
		"roue : clé de chaque part")
	# Séparateurs de la roue : de largeur constante (GAP), centrés sur les
	# rayons qui partagent les parts, pareils tout autour.
	var center := Vector2(200, 200)
	var gaps_ok := true
	var count := keys.size()
	for i in count:
		var poly := EmoteWheel.part_polygon(i, count, center)
		var next := EmoteWheel.part_polygon((i + 1) % count, count, center)
		var edge_angle := TAU / count * (i + 0.5)
		var ray := Vector2(sin(edge_angle), -cos(edge_angle))
		var normal := Vector2(-ray.y, ray.x)
		# Le dernier point de l'arc extérieur de la part i, le premier de la
		# suivante : de part et d'autre du rayon, à GAP / 2 chacun.
		var a := poly[EmoteWheel.ARC_POINTS] - center
		var b := next[0] - center
		gaps_ok = gaps_ok and is_equal_approx(absf(a.dot(normal)), EmoteWheel.GAP * 0.5) \
			and is_equal_approx(absf(b.dot(normal)), EmoteWheel.GAP * 0.5) and a.dot(normal) * b.dot(normal) < 0.0
		var inner_a := poly[EmoteWheel.ARC_POINTS + 1] - center
		gaps_ok = gaps_ok and is_equal_approx(absf(inner_a.dot(normal)), EmoteWheel.GAP * 0.5)
	check(gaps_ok, "roue : séparateurs de largeur constante, centrés sur les rayons")
	# Serveur : émote en boucle retenue, effacée après un déplacement ;
	# l'apparence n'est jamais sauvegardée.
	var sp := ServerPlayer.new(5, "Essai", "")
	sp.position = Vector3(10, 20, 30)
	sp.set_appearance({"coat": "waystone:prune", "chapeau": 1})
	check(sp.appearance["coat"] == "waystone:prune" and sp.appearance.size() == WS.AVATAR_KEYS.size(),
		"apparence du joueur nettoyée")
	check(not sp.to_dict().has("appearance") and not sp.to_dict().has("emote"), "apparence et émote jamais sauvegardées")
	sp.start_emote("waystone:wave", 1000)
	check(sp.emote == "" and sp.last_emote_ms == 1000, "émote ponctuelle : rien de retenu")
	sp.start_emote("waystone:sit", 3000)
	var entry := sp.network_entry()
	check(entry["emote"] == "waystone:sit" and entry["appearance"] == sp.appearance and entry["nickname"] == "Essai"
		and entry["id"] == 5, "entrée réseau : apparence et émote en boucle")
	sp.position += Vector3(WS.EMOTE_LOOP_STOP_DISTANCE * 0.5, 0, 0)
	check(not sp.emote_moved(), "bougé un peu : elle continue")
	sp.position += Vector3(WS.EMOTE_LOOP_STOP_DISTANCE, 0, 0)
	check(sp.emote_moved(), "éloigné : elle s'arrête")
	sp.clear_emote()
	check(sp.network_entry()["emote"] == "", "effacée")
	# Sur le pont d'un radeau qui avance : seule la position dans son repère compte.
	sp.set_raft_position(7, Vector3(1, 0, 1))
	sp.start_emote("waystone:sit", 5000)
	sp.position += Vector3(10, 0, 0)
	check(not sp.emote_moved(), "assis sur le radeau qui avance : elle continue")
	sp.set_raft_position(7, Vector3(1, 0, 1) + Vector3(0, 0, WS.EMOTE_LOOP_STOP_DISTANCE + 0.1))
	check(sp.emote_moved(), "déplacé sur le pont : elle s'arrête")
	sp.set_raft_position(7, Vector3(1, 0, 1))
	check(not sp.emote_moved(), "revenu à sa place sur le pont : elle continue")
	sp.set_raft_position(0, Vector3.ZERO)
	check(sp.emote_moved(), "descendu du radeau : elle s'arrête")
	sp.clear_emote()
	# Le Passeur assis ou allongé : rien en main, la tête (et le pseudo) plus bas.
	var pa := Passeur.new()
	pa.setup(Appearance.from_nickname("Essai"))
	pa.set_held(Blocks.STONE)
	for i in 10:
		pa.update_motion(0.1, {})
	check(pa.is_held_shown() and pa.emote_drop() == 0.0, "debout : la pierre en main, la tête à sa hauteur")
	for key: String in ["waystone:sit", "waystone:stargaze"]:
		pa.play_emote(key)
		for i in 20:
			pa.update_motion(0.1, {})
		check(not pa.is_held_shown(), "%s : plus rien en main" % key)
		check(pa.emote_drop() < -0.5, "%s : la tête plus bas (%.2f)" % [key, pa.emote_drop()])
		pa.stop_emote()
		for i in 20:
			pa.update_motion(0.1, {})
		check(pa.is_held_shown() and pa.emote_drop() == 0.0, "%s fini : la pierre de nouveau en main" % key)
	pa.free()


func _test_avatar_oar() -> void:
	var stern := WS.RAFT_LENGTH / 2.0 - WS.RAFT_SEAT_BACK
	var water := WS.RAFT_DRAFT - WS.RAFT_DECK_HEIGHT # surface de l'eau sous le pont (pieds à 0)
	# Une longueur crédible : à peu près la taille d'un adulte (le pont est
	# haut sur l'eau : un peu plus, jamais le double), manche et pale bornés.
	check(is_equal_approx(PasseurMesh.OAR_INBOARD + PasseurMesh.OAR_OUTBOARD, PasseurMesh.OAR_LENGTH)
		and PasseurMesh.OAR_LENGTH >= WS.PLAYER_HEIGHT and PasseurMesh.OAR_LENGTH <= WS.PLAYER_HEIGHT * 1.3,
		"rame à peu près de la taille d'un adulte (%.2f bloc)" % PasseurMesh.OAR_LENGTH)
	check(Passeur.OAR_HAND_R < PasseurMesh.OAR_INBOARD and PasseurMesh.OAR_BLADE.y < PasseurMesh.OAR_OUTBOARD,
		"la prise de la main est sur le manche, la pale sur la partie dans l'eau")
	var hands_ok := true
	var knee_ok := true
	var worst := 0.0
	# Sur le côté : le manche et la main droite restent à droite des épaules
	# (repère des pieds, celui du siège : jamais derrière le dos ni la nuque)
	# et hors de la tête, pour toutes les carrures.
	var clearance := INF
	var head_clearance := INF
	var head_seen := true
	for build: String in WS.AVATAR_BUILDS:
		var p := Passeur.new()
		var look := Appearance.from_nickname("Bastien")
		look["build"] = build
		p.setup(look)
		root.add_child(p)
		var shoulder_half: float = PasseurMesh.SHOULDER.x * float(PasseurMesh.BUILD_WIDTH[build])
		for turn: float in [0.0, 1.0, -1.0, 0.4]:
			for i in 90:
				p.update_motion(1.0 / 60.0, {"at_helm": true, "turn": turn})
			var u := Passeur.oar_direction(turn)
			var rest := Passeur.oar_rest()
			var h := p.joint_transform("hand_r").origin
			var off := h - rest
			var dist := (off - u * off.dot(u)).length()
			worst = maxf(worst, dist)
			# Sur le manche : près de son axe, entre l'appui et son bout.
			hands_ok = hands_ok and dist < 0.05 and off.dot(u) > 0.0 and off.dot(u) < PasseurMesh.OAR_INBOARD
			# La gauche sur le genou gauche, devant le bassin.
			var hl := p.joint_transform("hand_l").origin
			knee_ok = knee_ok and hl.distance_to(p.joint_transform("knee_l").origin + Passeur.KNEE_HAND) < 0.05 \
				and hl.z < p.joint_transform("hips").origin.z
			var head_xf := p.joint_transform("head")
			var head_box := _meshes_aabb(p.get_pivot("head"))
			head_seen = head_seen and head_box.has_volume()
			var points: Array[Vector3] = [h]
			for k in 21:
				points.append(rest + u * PasseurMesh.OAR_INBOARD * k / 20.0)
			for q in points:
				clearance = minf(clearance, q.x - shoulder_half)
				head_clearance = minf(head_clearance, _aabb_distance(head_box, head_xf.affine_inverse() * q))
			if build == WS.AVATAR_BUILDS[0]:
				var oar := p.get_oar()
				var tip := oar.transform * Vector3(0.0, -PasseurMesh.OAR_OUTBOARD, 0.0)
				var blade := oar.transform * Vector3(0.0, -PasseurMesh.OAR_OUTBOARD + PasseurMesh.OAR_BLADE.y * 0.5, 0.0)
				check(oar.visible and tip.z > stern and tip.z < stern + 1.0 and tip.y < water and blade.y < water,
					"virage %.1f : pale juste derrière la poupe (à moins d'un bloc) et dans l'eau (bout %s, milieu %s)"
					% [turn, tip, blade])
				check(oar.transform.origin.is_equal_approx(rest) and is_equal_approx(rest.z, stern) and rest.y > 0.0 and u.y > 0.0,
					"virage %.1f : le manche repose sur la poupe et monte vers les mains (au-dessus du pont)" % turn)
		if build == WS.AVATAR_BUILDS[0]:
			check(p.state == AvatarMotion.State.HELM and not p.get_pivot("hand_r").get_child(0).visible,
				"à la barre : pas de bloc en main")
		p.free()
	check(hands_ok, "main droite sur le manche (écart max %.3f bloc)" % worst)
	check(knee_ok, "main gauche posée sur le genou gauche, devant le corps")
	check(clearance > 0.0, "manche et main droite sur le côté, à droite des épaules (marge %.3f bloc)" % clearance)
	check(head_seen and head_clearance > 0.0, "manche et main droite hors de la tête (cheveux compris, marge %.3f bloc)" % head_clearance)


## Boîte englobant les maillages sous `node` (tête : cheveux, queue…), dans
## son repère.
func _meshes_aabb(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array = [[node, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		for c in (item[0] as Node).get_children():
			if c is Node3D and not c.name.begins_with("tail_"):
				var xf: Transform3D = item[1] * (c as Node3D).transform
				if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
					var b := xf * (c as MeshInstance3D).mesh.get_aabb()
					box = b if first else box.merge(b)
					first = false
				stack.append([c, xf])
	return box


## Distance de `point` à la boîte `box` (0 dedans).
static func _aabb_distance(box: AABB, point: Vector3) -> float:
	var c := box.get_center()
	var half := box.size * 0.5
	var d := ((point - c).abs() - half).max(Vector3.ZERO)
	return d.length()


# --- Caméras, bras et mode photo (jalon 8) ----------------------------------------------

## Fonctions pures de CameraRig et BlockInteraction.aim_ray.
func _test_camera_math() -> void:
	var pivot := Vector3(10.5, 40.3, 20.0)
	var look := Basis() # regard vers -Z : la caméra recule vers +Z
	var free := CameraRig.third_person_position(pivot, look, INF, -INF)
	check(free.is_equal_approx(pivot + Vector3(0, 0, WS.THIRD_PERSON_DISTANCE)), "sans mur : recul complet (%s)" % free)
	# Mur à 2 blocs derrière le pivot (faux résultat du rayon) : on s'arrête avant.
	var walled := CameraRig.third_person_position(pivot, look, 2.0, -INF)
	check(is_equal_approx(walled.z - pivot.z, 2.0 - WS.THIRD_PERSON_MARGIN), "mur à 2 blocs : la caméra s'arrête avant (%.2f)"
		% (walled.z - pivot.z))
	# Mur collé : jamais derrière lui, même sous la distance minimale.
	for hit: float in [0.5, WS.THIRD_PERSON_MARGIN, 0.05, 0.0]:
		var d := CameraRig.third_person_position(pivot, look, hit, -INF).z - pivot.z
		check(d >= 0.0 and d <= maxf(hit - WS.THIRD_PERSON_MARGIN, 0.0) + 0.0001,
			"mur à %.2f : la caméra reste devant (recul %.2f)" % [hit, d])
	check(CameraRig.allowed_distance(WS.THIRD_PERSON_DISTANCE, 0.6) < WS.THIRD_PERSON_MIN_DISTANCE,
		"mur proche : sous la distance minimale (la tête du Passeur se cachera)")
	check(is_equal_approx(CameraRig.allowed_distance(WS.THIRD_PERSON_HELM_DISTANCE, INF), WS.THIRD_PERSON_HELM_DISTANCE),
		"à la barre, sans mur : recul de la barre")
	# Garde au-dessus de l'eau : regard vers le haut, la caméra descendrait sous la surface.
	var up := Basis(Vector3.RIGHT, 0.9) # regard vers le haut : la caméra passe dessous
	var low_pivot := Vector3(0.5, WS.SEA_LEVEL + 1.2, 0.5)
	var dived := CameraRig.third_person_position(low_pivot, up, INF, -INF)
	var kept := CameraRig.third_person_position(low_pivot, up, INF, WS.SEA_LEVEL + WS.THIRD_PERSON_WATER_CLEARANCE)
	check(dived.y < WS.SEA_LEVEL and is_equal_approx(kept.y, WS.SEA_LEVEL + WS.THIRD_PERSON_WATER_CLEARANCE),
		"au-dessus de l'eau : la caméra reste hors de l'eau (%.2f au lieu de %.2f)" % [kept.y, dived.y])
	check(is_equal_approx(kept.x, dived.x) and is_equal_approx(kept.z, dived.z), "elle ne fait que monter")
	# Se rapprocher tout de suite, repartir en douceur.
	check(CameraRig.follow_distance(3.2, 1.0, 1.0 / 60.0) == 1.0, "mur : on se rapproche tout de suite")
	var back := CameraRig.follow_distance(1.0, 3.2, 1.0 / 60.0)
	check(back > 1.0 and back <= 1.0 + WS.THIRD_PERSON_RETURN_SPEED / 60.0 + 0.0001, "plus de mur : on repart en douceur")
	# Pivot lissé, retard borné.
	var target := Vector3(5, 5, 5)
	check(CameraRig.smooth_pivot(Vector3.INF, target, 0.016) == target, "premier pas : au pivot")
	var lag := CameraRig.smooth_pivot(Vector3.ZERO, Vector3(100, 0, 0), 0.016)
	check(lag.distance_to(Vector3(100, 0, 0)) <= WS.THIRD_PERSON_FOLLOW_MAX_LAG + 0.0001, "retard borné (téléportation)")
	var p := Vector3.ZERO
	var worst := 0.0
	for i in 120: # radeau à 10 blocs/s, images de 1/60 s
		var t := Vector3(i * 10.0 / 60.0, 0, 0)
		p = CameraRig.smooth_pivot(p, t, 1.0 / 60.0)
		worst = maxf(worst, p.distance_to(t))
	check(worst <= WS.THIRD_PERSON_FOLLOW_MAX_LAG + 0.0001 and worst > 0.0, "suit un radeau en marche, en retard borné (%.2f)" % worst)
	check(CameraRig.smooth_pivot(target, target, 0.016) == target, "immobile : immobile")

	# Visée depuis l'œil.
	var eye := Vector3(10.5, 40.6, 20.5)
	var r: Array = BlockInteraction.aim_ray(eye, Vector3(0, 0, -1), eye)
	check(r[0] == eye and is_equal_approx(r[1], WS.PLAYER_REACH), "première personne : depuis l'œil, portée entière")
	var cam := eye + Vector3(0.5, 0.3, WS.THIRD_PERSON_DISTANCE)
	r = BlockInteraction.aim_ray(cam, Vector3(0, 0, -2), eye)
	var origin: Vector3 = r[0]
	check(origin.is_equal_approx(Vector3(eye.x + 0.5, eye.y + 0.3, eye.z)), "troisième personne : origine au plus près de l'œil (%s)" % origin)
	var off := eye.distance_to(origin)
	check(is_equal_approx(off * off + r[1] * r[1], WS.PLAYER_REACH * WS.PLAYER_REACH), "le rayon s'arrête au bord de la portée")
	var five := Vector3i(floori(origin.x), floori(origin.y), floori(eye.z - 5.0))
	var seven := Vector3i(floori(origin.x), floori(origin.y), floori(eye.z - 7.0))
	var behind := Vector3i(floori(origin.x), floori(origin.y), floori(eye.z + 1.5))
	check(_ray_reaches(r, five) and BlockInteraction.within_reach(eye, five), "bloc à 5 de l'œil : visé")
	check(not _ray_reaches(r, seven) and not BlockInteraction.within_reach(eye, seven), "bloc à 7 : hors de portée")
	check(not _ray_reaches(r, behind) and _ray_reaches([cam, 10.0], behind), "bloc entre la caméra et le joueur : ignoré")
	r = BlockInteraction.aim_ray(eye + Vector3(0, 0, -20), Vector3(0, 0, -1), eye)
	check(r[1] == 0.0, "caméra loin devant l'œil : rien à viser")

	# Caméra du mode photo : rayon borné, refusée dans le terrain (glisse).
	var ground := func(q: Vector3) -> bool: return q.y > 30.0
	var at := Vector3(0, 40, 0)
	var stepped := CameraRig.photo_step(at, at, at + Vector3(50, 0, 0), WS.PHOTO_MAX_DISTANCE, ground)
	check(is_equal_approx(stepped.distance_to(at), WS.PHOTO_MAX_DISTANCE), "photo : au plus %d blocs de l'œil" % int(WS.PHOTO_MAX_DISTANCE))
	var slid := CameraRig.photo_step(at, at + Vector3(0, -9, 0), at + Vector3(3, -12, 0), WS.PHOTO_MAX_DISTANCE, ground)
	check(slid == at + Vector3(3, -9, 0), "photo : refusée dans le terrain, elle glisse le long (%s)" % slid)
	check(CameraRig.photo_step(at, at + Vector3(0, -20, 0), at + Vector3(0, -21, 0), WS.PHOTO_MAX_DISTANCE, ground) == at,
		"photo : position plus permise du tout, retour à l'œil")
	# Nom des photos.
	var when := {"year": 2026, "month": 3, "day": 7, "hour": 9, "minute": 5, "second": 2}
	var path := CameraRig.photo_path(when)
	check(path == WS.PHOTO_DIR.path_join("waystone_2026-03-07_09-05-02.png"), "nom de la photo (%s)" % path)
	var img := Image.create(16, 9, false, Image.FORMAT_RGB8)
	img.fill(Color(0.3, 0.5, 0.8))
	var first := CameraRig.save_photo(img, when)
	var second := CameraRig.save_photo(img, when)
	check(first == path and FileAccess.file_exists(first), "PNG écrit dans %s" % WS.PHOTO_DIR)
	check(second == WS.PHOTO_DIR.path_join("waystone_2026-03-07_09-05-02_2.png") and FileAccess.file_exists(second),
		"deux photos dans la même seconde : la seconde ne remplace pas la première")
	var back_img := Image.load_from_file(ProjectSettings.globalize_path(first))
	check(back_img != null and back_img.get_size() == Vector2i(16, 9), "le PNG se relit")
	for f: String in [first, second]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	check(CameraRig.save_photo(Image.new()) == "", "image vide : rien d'enregistré")
	# Souris libre en mode photo : un clic la reprend seulement (pas de photo).
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	check(CameraRig.click_only_recaptures(click, false), "souris libre : le clic reprend la souris, sans photo")
	check(not CameraRig.click_only_recaptures(click, true), "souris prise : le clic prend la photo")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	check(not CameraRig.click_only_recaptures(wheel, false), "la molette reste la focale")
	click.pressed = false
	check(not CameraRig.click_only_recaptures(click, false), "bouton relâché : rien")


## Le rayon [origine, longueur] (aim_ray), vers -Z, traverse-t-il le bloc
## `cell` ? (pas fins, comme un rayon voxel)
func _ray_reaches(r: Array, cell: Vector3i) -> bool:
	var origin: Vector3 = r[0]
	var length: float = r[1]
	var dir := Vector3(0, 0, -1)
	var steps := int(length / 0.01)
	for i in steps + 1:
		var q := origin + dir * (i * 0.01)
		if Vector3i(q.floor()) == cell:
			return true
	return false


func _test_camera_transitions() -> void:
	var rig := CameraRig.new()
	check(rig.mode == CameraRig.Mode.FIRST and rig.effective_mode() == CameraRig.Mode.FIRST, "première personne par défaut")
	rig.toggle_view(false)
	check(rig.mode == CameraRig.Mode.THIRD and rig.preferred == CameraRig.Mode.THIRD, "V : troisième personne")
	rig.toggle_view(false)
	check(rig.mode == CameraRig.Mode.FIRST, "V encore : première personne")
	rig.set_reason(CameraRig.REASON_HELM, true)
	check(rig.mode == CameraRig.Mode.THIRD, "prendre la barre : troisième personne")
	rig.toggle_view(false)
	check(rig.mode == CameraRig.Mode.FIRST and rig.preferred == CameraRig.Mode.FIRST, "V reste permis à la barre")
	rig.toggle_view(false)
	check(rig.mode == CameraRig.Mode.THIRD, "et rebascule")
	rig.set_reason(CameraRig.REASON_HELM, false)
	check(rig.mode == CameraRig.Mode.FIRST, "lâcher la barre : retour à la première personne")
	rig.set_reason(CameraRig.REASON_HELM, true)
	rig.toggle_view(false)
	rig.set_reason(CameraRig.REASON_HELM, false)
	rig.set_reason(CameraRig.REASON_HELM, true)
	check(rig.mode == CameraRig.Mode.THIRD, "la bascule à la barre ne dure que le temps de la barre")
	rig.set_reason(CameraRig.REASON_HELM, false)
	rig.set_preferred(CameraRig.Mode.THIRD)
	rig.set_reason(CameraRig.REASON_HELM, true)
	check(rig.mode == CameraRig.Mode.THIRD, "déjà en troisième personne : on y reste à la barre")
	rig.set_reason(CameraRig.REASON_EMOTE, true)
	rig.set_reason(CameraRig.REASON_HELM, false)
	check(rig.mode == CameraRig.Mode.THIRD and rig.has_reason(CameraRig.REASON_EMOTE), "une autre raison la garde")
	rig.set_reason(CameraRig.REASON_EMOTE, false)
	check(rig.mode == CameraRig.Mode.THIRD, "lâcher : mode d'avant (troisième personne)")
	rig.set_reason(CameraRig.REASON_HELM, true)
	rig.set_reason(CameraRig.REASON_HELM, true)
	rig.set_reason(CameraRig.REASON_HELM, false)
	check(rig.mode == CameraRig.Mode.THIRD and not rig.has_reason(CameraRig.REASON_HELM), "raison donnée deux fois, retirée une fois")
	rig.free()


func _test_fp_arms_pose() -> void:
	# Poses finies sur toute la durée des gestes, en marchant, à la nage.
	var finite := true
	var moved := {}
	var wrist_moved := {}
	for g: int in [0] + WS.GESTURES:
		for i in 21:
			for bob: Dictionary in [{}, {"stride": 1.0, "phase": i / 20.0, "time": i * 0.1},
					{"swim": 1.0, "phase": i / 20.0}, {"lower": i / 20.0}]:
				var pose := FirstPersonArms.pose(g, i / 20.0, bob)
				var h: Vector3 = pose["hand"]
				finite = finite and h.is_finite() and (pose["tilt"] as Vector3).is_finite() and is_finite(pose["wrist"])
				if h.distance_to(FirstPersonArms.REST_HAND) > 0.04:
					moved[g] = true
				if absf(pose["wrist"]) > 0.2:
					wrist_moved[g] = true
	check(finite, "poses finies")
	check(WS.GESTURES.all(func(g: int) -> bool: return moved.has(g)), "creuser, poser et approcher la main bougent la main")
	check(WS.GESTURES.all(func(g: int) -> bool: return wrist_moved.has(g)) and not wrist_moved.has(0),
		"creuser, poser et approcher la main cassent le poignet (le geste se lit), pas le repos")
	var rest := FirstPersonArms.pose(0, 1.0, {})
	check((rest["hand"] as Vector3).is_equal_approx(FirstPersonArms.REST_HAND), "au repos (temps 0) : la main à sa place")
	var low: Vector3 = FirstPersonArms.pose(0, 1.0, {"lower": 1.0})["hand"]
	check(low.y < FirstPersonArms.REST_HAND.y - 0.1 and low.x > FirstPersonArms.REST_HAND.x,
		"changement de case : la main sort par le bas à droite")
	var dig_end: Vector3 = FirstPersonArms.pose(WS.GESTURE_DIG, 1.0, {})["hand"]
	check(dig_end.is_equal_approx(FirstPersonArms.REST_HAND), "geste fini : la main revient")
	# Triangles bornés, pour les trois carrures (bloc tenu compris) ; le bloc
	# tenu est le cube du monde (12 triangles, matériaux de la vue subjective).
	var arms := FirstPersonArms.new()
	for build: String in WS.AVATAR_BUILDS:
		var a := Appearance.from_nickname("Yuki")
		a["build"] = build
		arms.setup(a)
		arms._show_held(Blocks.LANTERN)
		var n := arms.triangle_count()
		check(n > 12 and n <= WS.ARMS_MAX_TRIANGLES, "carrure %s : %d triangles (au plus %d)"
			% [build, n, WS.ARMS_MAX_TRIANGLES])
	var planks := FirstPersonArms.held_block_mesh(Blocks.PLANKS)
	check(planks != null and PasseurMesh.mesh_triangles(planks) == 12 and FirstPersonArms.held_block_mesh(Blocks.PLANKS) == planks,
		"bloc tenu : le cube du monde, calculé une fois")
	check(planks.get_aabb().position.is_equal_approx(Vector3.ZERO) and planks.get_aabb().size.is_equal_approx(Vector3.ONE),
		"bloc tenu : de 0 à 1 sur chaque axe")
	# Discret : au repos, bloc tenu, pas plus d'écran qu'un petit coin, pour
	# toutes les carrures.
	var share_view := Vector2(1280, 720)
	arms.apply_layout(WS.FP_VIEW_FOV, share_view)
	arms._show_held(Blocks.PLANKS)
	var widest := 0.0
	for build: String in WS.AVATAR_BUILDS:
		var a := Appearance.from_nickname("Yuki")
		a["build"] = build
		arms.setup(a)
		arms._apply_pose(FirstPersonArms.pose(0, 1.0, {}))
		widest = maxf(widest, _covered_pixels(arms.screen_triangles(share_view, WS.FP_VIEW_FOV), share_view)
			/ (share_view.x * share_view.y))
	check(widest > 0.0 and widest <= WS.FP_ARMS_MAX_SCREEN_SHARE, "bras discret : %.1f %% de l'écran (au plus %.1f %%)"
		% [widest * 100.0, WS.FP_ARMS_MAX_SCREEN_SHARE * 100.0])
	arms.setup(Appearance.from_nickname("Yuki"))
	# Volume de la manche (style) : section à pans coupés (grands pans et
	# biseaux éclaircis), revers à la couleur de la tenue
	# (Appearance.cuff_color), creux sous le revers et plis plus sombres, et
	# un dégradé qui s'assombrit vers le coude ; le poignet se détache de la
	# main (plus sombre que la paume et le dos de la main).
	for nick: String in ["Yuki", "Tom", "Inès", "Léa"]:
		var look := Appearance.from_nickname(nick)
		var lc := Appearance.colors_of(look)
		var coat: Color = lc["coat"]
		var skin: Color = lc["skin"]
		var cuff := Appearance.cuff_color(coat, skin, PasseurMesh.CUFF_SHADE)
		# Lu sur le maillage : couleur de chaque anneau du profil (celle des
		# grands pans : les biseaux sont éclaircis), du poignet au coude, et
		# sa forme (demi-côté) ; les rôles se déduisent de la forme, pas des
		# indices de teinte du profil.
		var sleeve := PasseurMesh.first_person_parts(look)["sleeve"] as Mesh
		var arrays := sleeve.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var ring_color: Array[Color] = []
		var ring_size: Array[float] = []
		var lighter_bevel := false
		for p: Array in PasseurMesh.FP_SLEEVE_PROFILE:
			var y := float(p[0]) - PasseurMesh.FP_SLEEVE
			var at_ring: Array[Color] = []
			for i in verts.size():
				if absf(verts[i].y - y) < 0.0001:
					at_ring.append(colors[i])
			var darkest: Color = at_ring[0]
			for c in at_ring:
				if c.get_luminance() < darkest.get_luminance():
					darkest = c
			for c in at_ring:
				lighter_bevel = lighter_bevel or _same_color(c, darkest.lightened(PasseurMesh.FP_SLEEVE_BEVEL_LIGHT))
			ring_color.append(darkest)
			ring_size.append(float(p[1]))
		var n := ring_size.size()
		# Creux sous le revers : premier rétrécissement ; le revers est
		# l'anneau le plus large avant lui, la lèvre le tout premier.
		var hollow := -1
		for i in range(1, n - 1):
			if hollow < 0 and ring_size[i] < ring_size[i - 1] and ring_size[i] <= ring_size[i + 1]:
				hollow = i
		var cuff_ring := 0
		for i in range(maxi(hollow, 0)):
			if ring_size[i] > ring_size[cuff_ring]:
				cuff_ring = i
		# Pli : la bosse (plus large) qui suit le creux, puis son creux.
		var bump := hollow + 1
		var fold := bump + 1
		check(hollow > 1 and fold < n - 1 and ring_size[fold] < ring_size[bump],
			"%s : revers, creux sous le revers puis un pli (forme du profil)" % nick)
		check(_same_color(ring_color[cuff_ring], cuff) and ring_color[0].get_luminance() < cuff.get_luminance(),
			"%s : revers à la couleur de la tenue, lèvre plus sombre" % nick)
		check(ring_color[hollow].get_luminance() < coat.get_luminance()
			and ring_color[hollow].get_luminance() < ring_color[bump].get_luminance(),
			"%s : creux sous le revers plus sombre que la manche" % nick)
		check(ring_color[fold].get_luminance() < ring_color[bump].get_luminance(), "%s : creux du pli plus sombre que sa bosse" % nick)
		var coat_ring := -1
		for i in range(fold + 1, n - 1):
			if _same_color(ring_color[i], coat):
				coat_ring = i
		check(coat_ring > 0 and ring_color[n - 1].get_luminance() < coat.get_luminance(),
			"%s : manche au manteau, plus sombre vers le coude (dégradé le long du bras)" % nick)
		# Section à pans coupés : sur un anneau, côtés alternés longs (grands
		# pans) et courts (biseaux), là où une manche tournée a des côtés égaux.
		var ring: Array[Vector3] = []
		var mid_y := float(PasseurMesh.FP_SLEEVE_PROFILE[coat_ring if coat_ring > 0 else n - 1][0]) - PasseurMesh.FP_SLEEVE
		for v in verts:
			if absf(v.y - mid_y) < 0.0001 and not ring.any(func(o: Vector3) -> bool: return o.is_equal_approx(v)):
				ring.append(v)
		ring.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2(a.z, a.x) < atan2(b.z, b.x))
		var long_sides := 0
		var short_sides := 0
		var longest := 0.0
		for i in ring.size():
			longest = maxf(longest, ring[i].distance_to(ring[(i + 1) % ring.size()]))
		for i in ring.size():
			var side := ring[i].distance_to(ring[(i + 1) % ring.size()])
			if side > longest * 0.9:
				long_sides += 1
			elif side < longest * 0.7:
				short_sides += 1
		check(ring.size() == 8 and long_sides == 4 and short_sides == 4 and lighter_bevel,
			"%s : manche à pans coupés (4 grands pans, 4 biseaux éclaircis ; %d sommets)" % [nick, ring.size()])
		var hand := PasseurMesh.first_person_parts(look)["hand_rest"] as Mesh
		var wrist := skin.darkened(PasseurMesh.FP_WRIST_SHADE)
		var has_wrist := false
		for c: Color in hand.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
			has_wrist = has_wrist or _same_color(c, wrist)
		check(has_wrist and wrist.get_luminance() < skin.get_luminance(), "%s : poignet plus sombre que la main" % nick)

	# Place à l'écran : pour toutes les formes d'écran et focales, toutes les
	# poses, main vide ou bloc tenu, aucun triangle sur la barre de blocs ni
	# dans le tiers central, tout devant l'œil, au-delà du plan proche, dans le
	# corps une fois mis à l'échelle.
	var sizes: Array[Vector2] = [Vector2(1280, 720), Vector2(1920, 1080), Vector2(854, 480), Vector2(960, 720),
		Vector2(1024, 768), Vector2(800, 600), Vector2(1280, 1024), Vector2(1680, 720), Vector2(2560, 1080),
		Vector2(3440, 1440), Vector2(1440, 900)]
	var near := _scene_property("res://client/player.tscn", "Camera3D", "near") as float
	check(near > 0.0, "plan proche de la caméra de tête lu (%.3f)" % near)
	for view: Vector2 in sizes:
		for fov: float in [70.0, WS.FP_VIEW_FOV, 90.0]:
			arms.apply_layout(fov, view)
			var bar := Hud.hotbar_rect(view)
			var worst_left := INF
			var on_bar := false
			var behind := false
			var nearest := INF
			var farthest := 0.0
			var sleeve_out := true
			for held: int in [Blocks.AIR, Blocks.PLANKS]:
				arms._show_held(held)
				for g: int in [0] + WS.GESTURES:
					for i in 11:
						for bob: Dictionary in [{}, {"stride": 1.0, "phase": i / 10.0}, {"swim": 1.0, "phase": i / 10.0},
								{"lower": i / 10.0}]:
							arms._apply_pose(FirstPersonArms.pose(g, i / 10.0, bob))
							var tris := arms.screen_triangles(view, fov)
							if tris.is_empty():
								behind = true
								continue
							for k in range(0, tris.size(), 3):
								var tri := [tris[k], tris[k + 1], tris[k + 2]]
								if _triangle_meets_rect(tri, Rect2(Vector2.ZERO, view)):
									worst_left = minf(worst_left, minf(tris[k].x, minf(tris[k + 1].x, tris[k + 2].x)))
								on_bar = on_bar or _triangle_meets_rect(tri, bar)
							nearest = minf(nearest, arms.nearest_depth() * WS.FP_ARMS_SCALE)
							# La manche sort toujours de l'écran (par la droite ou le bas).
							arms._hand_mesh.visible = false
							arms._held.visible = false
							var out := false
							for q in arms.screen_triangles(view, fov):
								out = out or q.x >= view.x or q.y >= view.y
							sleeve_out = sleeve_out and out
							arms._hand_mesh.visible = true
							arms._held.visible = held != Blocks.AIR
							var c := arms._corners()
							for p in c:
								farthest = maxf(farthest, p.length() * WS.FP_ARMS_SCALE)
			var label := "%dx%d, focale %d" % [view.x, view.y, fov]
			check(not behind, "%s : tout le bras devant l'œil" % label)
			check(not on_bar, "%s : jamais sur la barre de blocs" % label)
			check(worst_left >= view.x * WS.FP_VIEW_MIN_X, "%s : hors du tiers central (bord gauche %.0f px, limite %.0f)"
				% [label, worst_left, view.x * WS.FP_VIEW_MIN_X])
			check(nearest > near, "%s : au-delà du plan proche (%.3f)" % [label, nearest])
			check(farthest < WS.PLAYER_RADIUS, "%s : tient dans le corps (%.3f)" % [label, farthest])
			check(sleeve_out, "%s : la manche sort de l'écran" % label)
	# Bloc tenu vu de trois quarts : le dessus et deux côtés tournés vers
	# l'œil, assez pour se lire (pas une plaque vue par la tranche).
	arms._show_held(Blocks.PLANKS)
	var three_quarter := true
	for view: Vector2 in [Vector2(1280, 720), Vector2(960, 720), Vector2(2560, 1080)]:
		arms.apply_layout(WS.FP_VIEW_FOV, view)
		for g: int in [0, WS.GESTURE_PLACE]:
			arms._apply_pose(FirstPersonArms.pose(g, 0.4 if g != 0 else 1.0, {}))
			var xf := arms._relative(arms._held)
			var to_eye := -(xf * (Vector3.ONE * 0.5)).normalized()
			# Au repos, nettement ; en posant, le bloc penche vers là où il va.
			var least := 0.3 if g == 0 else 0.1
			var seen := 0
			for n: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				if (xf.basis.inverse().transposed() * n).normalized().dot(to_eye) > least:
					seen += 1
			var top := (xf.basis.inverse().transposed() * Vector3.UP).normalized().dot(to_eye)
			three_quarter = three_quarter and seen == 3 and top > least
	check(three_quarter, "bloc tenu : de trois quarts (dessus et deux côtés vers l'œil)")
	# Même place et même taille à l'écran quelle que soit la focale.
	arms._show_held(Blocks.PLANKS)
	arms._apply_pose(FirstPersonArms.pose(0, 1.0, {}))
	arms.apply_layout(70.0, Vector2(1280, 720))
	var r70 := arms.screen_rect(Vector2(1280, 720), 70.0)
	arms.apply_layout(90.0, Vector2(1280, 720))
	var r90 := arms.screen_rect(Vector2(1280, 720), 90.0)
	check(r70.position.distance_to(r90.position) < 1.0 and r70.size.distance_to(r90.size) < 1.0,
		"même place quelle que soit la focale (%s / %s)" % [r70, r90])

	# Lumière : le bras reçoit les lumières de la scène (sa fonction light()),
	# pas d'ombres ; plein, dessiné après le voile des arêtes ; le bloc tenu a
	# la peinture du terrain avec la même lumière.
	var mat := arms._material
	check(mat.shader == FirstPersonArms.VIEWMODEL_SHADER, "bras : matériau de vue subjective")
	var code := mat.shader.code + FileAccess.get_file_as_string("res://client/avatar/viewmodel_light.gdshaderinc")
	check(code.contains("void light()") and code.contains("shadows_disabled") and code.contains("sun_visibility")
		and code.contains("sky_visibility"), "bras : éclairé par la scène, sans ses ombres, soleil et ciel réglables")
	check(mat.render_priority > WS.EDGE_OVERLAY_RENDER_PRIORITY, "bras : dessiné après le voile des arêtes")
	# Même lumière que le Passeur vu en troisième personne : le calcul du
	# moteur (Burley, GGX, liseré), avec la rugosité, le spéculaire et le
	# liseré de son matériau (pas de reflet plus fort : main délavée).
	var avatar_mat := PasseurMesh.material()
	check(code.contains("fd90_minus_1") and code.contains("rim_light") and not code.contains("SPECULAR_POWER"),
		"bras : diffus, reflet et liseré du moteur")
	check(is_equal_approx(mat.get_shader_parameter("roughness_value"), avatar_mat.roughness)
		and is_equal_approx(mat.get_shader_parameter("view_specular"), avatar_mat.metallic_specular)
		and is_equal_approx(mat.get_shader_parameter("view_rim"), avatar_mat.rim)
		and is_equal_approx(mat.get_shader_parameter("view_rim_tint"), avatar_mat.rim_tint),
		"bras : rugosité, spéculaire et liseré du matériau du Passeur")
	# Le bloc tenu fait de l'ombre à la main (comme sur le Passeur) : repère
	# du maillage de la main -> cube du bloc ; rien sans bloc en main.
	var hand_mat := arms._hand_mesh.material_override as ShaderMaterial
	check(hand_mat != mat and hand_mat.shader == FirstPersonArms.VIEWMODEL_SHADER
		and code.contains("HELD_SHADOW"), "main : son matériau, avec l'ombre du bloc tenu")
	var held_was := arms.held
	arms._show_held(Blocks.PLANKS)
	arms._apply_pose(arms.pose(0, 1.0, {}))
	var to_block := arms.held_shadow_transform()
	var centre := (arms._relative(arms._hand_mesh).affine_inverse() * arms._relative(arms._held)) * (Vector3.ONE * 0.5)
	check(is_equal_approx(hand_mat.get_shader_parameter("held_shadow"), 1.0)
		and (to_block * centre).is_equal_approx(Vector3.ONE * 0.5)
		and (hand_mat.get_shader_parameter("held_from_model") as Transform3D).is_equal_approx(to_block),
		"bloc en main : la main sait où est le bloc (centre %s)" % (to_block * centre))
	arms._show_held(Blocks.AIR)
	check(is_equal_approx(hand_mat.get_shader_parameter("held_shadow"), 0.0), "main vide : pas d'ombre de bloc")
	arms._show_held(held_was)
	if VisualSettings.midpoly():
		var block_mats := arms.materials().slice(2)
		var all_view := not block_mats.is_empty()
		for m: Material in block_mats:
			all_view = all_view and m is ShaderMaterial and (m as ShaderMaterial).shader == MidPolyStyle.VIEWMODEL_BLOCK_SHADER \
				and m.render_priority > WS.EDGE_OVERLAY_RENDER_PRIORITY
		check(all_view, "bloc tenu : peinture du terrain, lumière de la vue subjective")
	arms.set_light(Vector3(0, 1, 1), 0.0, WS.FP_ARMS_COVER_SHADE)
	var st := arms.light_state()
	check(is_equal_approx(st["sun"], 0.0) and is_equal_approx(st["sky"], WS.FP_ARMS_COVER_SHADE)
		and (st["sun_direction"] as Vector3).is_normalized(), "à l'ombre : soleil coupé, ciel baissé")
	check(is_equal_approx(mat.get_shader_parameter("sun_visibility"), 0.0)
		and is_equal_approx(mat.get_shader_parameter("sky_visibility"), WS.FP_ARMS_COVER_SHADE),
		"à l'ombre : le matériau le sait")
	arms.set_light(Vector3.UP, 1.0, 1.0, 0.1)
	check(is_equal_approx(arms.light_state()["sun"], 0.1), "retour au soleil en fondu")
	# Lumière inchangée : rien n'est renvoyé aux matériaux (pas à chaque image).
	arms.set_light(Vector3.UP, 1.0, 1.0)
	mat.set_shader_parameter("sun_visibility", -1.0)
	arms.set_light(Vector3.UP, 1.0, 1.0)
	arms.set_light(Vector3.UP.rotated(Vector3.RIGHT, 0.001), 1.0, 1.0)
	check(is_equal_approx(mat.get_shader_parameter("sun_visibility"), -1.0), "même lumière : matériaux inchangés")
	arms.set_light(Vector3.UP, 0.5, 1.0)
	check(is_equal_approx(mat.get_shader_parameter("sun_visibility"), 0.5), "lumière changée : renvoyée")
	mat.set_shader_parameter("sun_visibility", -1.0)
	arms._show_held(arms.held)
	arms.set_light(Vector3.UP, 0.5, 1.0)
	check(is_equal_approx(mat.get_shader_parameter("sun_visibility"), 0.5), "bloc tenu changé : lumière renvoyée")
	# Ancien style (ou verre) : la couleur s'assombrit à l'ombre.
	var classic := StandardMaterial3D.new()
	classic.albedo_color = Color(0.8, 0.6, 0.4)
	var fp := FirstPersonArms.view_material(classic) as BaseMaterial3D
	check(fp != null and fp.disable_receive_shadows and fp.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_ALWAYS
		and fp.render_priority == WS.FP_ARMS_RENDER_PRIORITY and FirstPersonArms.view_material(classic) == fp,
		"ancien style : copie sans ombres reçues, dessinée après, une par matériau")
	FirstPersonArms._fallback.erase(fp.get_instance_id())
	FirstPersonArms._view_materials.erase(classic.get_instance_id())
	arms.free()


## Valeur de la propriété `property` du nœud `node_name` d'une scène, lue
## sans l'instancier (null si absente).
func _scene_property(path: String, node_name: String, property: String) -> Variant:
	var state := (load(path) as PackedScene).get_state()
	for n in state.get_node_count():
		if state.get_node_name(n) == node_name:
			for k in state.get_node_property_count(n):
				if state.get_node_property_name(n, k) == property:
					return state.get_node_property_value(n, k)
	return null


## Rectangle des pixels pleins (presque opaques) d'une icône.
func _opaque_box(img: Image) -> Rect2i:
	var lo := Vector2i(img.get_width(), img.get_height())
	var hi := Vector2i(-1, -1)
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.95:
				lo = lo.min(Vector2i(x, y))
				hi = hi.max(Vector2i(x, y))
	return Rect2i(lo, hi - lo + Vector2i.ONE)


## Le triangle `tri` (trois points) et le rectangle `rect` se touchent-ils
## (axes séparateurs : ceux du rectangle et les trois côtés du triangle) ?
func _triangle_meets_rect(tri: Array, rect: Rect2) -> bool:
	var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
		Vector2(rect.position.x, rect.end.y)]
	var axes: Array[Vector2] = [Vector2.RIGHT, Vector2.DOWN]
	for i in 3:
		var e: Vector2 = tri[(i + 1) % 3] - tri[i]
		axes.append(Vector2(-e.y, e.x))
	for axis in axes:
		if axis.length_squared() < 1e-12:
			continue
		var lo_t := INF
		var hi_t := -INF
		for p: Vector2 in tri:
			lo_t = minf(lo_t, p.dot(axis))
			hi_t = maxf(hi_t, p.dot(axis))
		var lo_r := INF
		var hi_r := -INF
		for p in corners:
			lo_r = minf(lo_r, p.dot(axis))
			hi_r = maxf(hi_r, p.dot(axis))
		if hi_t <= lo_r or hi_r <= lo_t:
			return false
	return true

func _test_third_person_framing() -> void:
	# Le Passeur se tient au milieu de l'écran, dans son tiers bas, au-dessus
	# de la barre de blocs, pour tous les regards ordinaires et toutes les
	# formes d'écran ; à la barre aussi (plus loin, plus haut).
	for view: Vector2 in [Vector2(1280, 720), Vector2(960, 720), Vector2(1680, 720), Vector2(854, 480)]:
		var bar := Hud.hotbar_rect(view)
		for helm: bool in [false, true]:
			var ok := true
			var worst := ""
			for deg: float in [-45.0, -30.0, -15.0, 0.0, 15.0, 30.0]:
				var r := CameraRig.avatar_screen_rect(deg_to_rad(deg), helm, view, WS.FP_VIEW_FOV)
				var c := r.get_center()
				var fine := r.end.y < bar.position.y and c.x > view.x / 3.0 and c.x < view.x * 2.0 / 3.0 \
					and c.y > view.y * 0.45 and c.y < view.y * 0.8 and r.position.y > 0.0 \
					and CameraRig.avatar_fade(r, r, view) == 0.0
				if not fine:
					worst = "%d° : %s" % [deg, r]
				ok = ok and fine
			check(ok, "%dx%d%s : le Passeur au milieu, en bas, au-dessus de la barre, opaque %s"
				% [view.x, view.y, " (barre)" if helm else "", worst])
	# Caméra poussée contre lui par un mur (de THIRD_PERSON_MIN_DISTANCE au
	# recul entier) : il s'efface avant de toucher la barre de blocs ou de
	# dépasser THIRD_PERSON_FADE_HEIGHT de l'écran, en fondu, de plus en plus
	# à mesure que la caméra s'approche (son ombre reste).
	var faded_ok := true
	var monotone := true
	var gradual := false
	var faded_worst := ""
	for view: Vector2 in [Vector2(1280, 720), Vector2(960, 720), Vector2(1680, 720), Vector2(854, 480)]:
		var bar := Hud.hotbar_rect(view)
		for helm: bool in [false, true]:
			var full := WS.THIRD_PERSON_HELM_DISTANCE if helm else WS.THIRD_PERSON_DISTANCE
			for deg: float in [-60.0, -45.0, -30.0, -15.0, 0.0, 15.0, 30.0]:
				var free := CameraRig.avatar_screen_rect(deg_to_rad(deg), helm, view, WS.FP_VIEW_FOV)
				var last := 1.0
				var steps := 60
				for i in steps + 1:
					var d := lerpf(WS.THIRD_PERSON_MIN_DISTANCE, full, float(i) / steps)
					var r := CameraRig.body_screen_rect(CameraRig.free_camera(deg_to_rad(deg), helm, d),
						Transform3D.IDENTITY, view, WS.FP_VIEW_FOV)
					var f := CameraRig.avatar_fade(r, free, view)
					if f < 1.0 and (r.intersects(bar) or r.size.y > WS.THIRD_PERSON_FADE_HEIGHT * view.y):
						faded_ok = false
						faded_worst = "%dx%d%s %d° recul %.2f : %s, fondu %.2f" % [view.x, view.y,
							" (barre)" if helm else "", deg, d, r, f]
					monotone = monotone and f <= last + 0.0001
					gradual = gradual or (f > 0.1 and f < 0.9)
					last = f
				monotone = monotone and last == 0.0
	check(faded_ok, "caméra poussée par un mur : le Passeur effacé avant de couvrir la barre ou l'écran %s"
		% faded_worst)
	check(monotone, "effacé de plus en plus à mesure que la caméra s'approche, opaque au recul entier")
	check(gradual, "en fondu (pas d'un coup)")
	var view_1 := Vector2(1280, 720)
	var inside := CameraRig.body_screen_rect(Transform3D(Basis.IDENTITY, Vector3(0, 1, 0)), Transform3D.IDENTITY,
		view_1, WS.FP_VIEW_FOV)
	check(CameraRig.avatar_fade(inside, CameraRig.avatar_screen_rect(0.0, false, view_1, WS.FP_VIEW_FOV), view_1)
		== 1.0, "caméra dans le corps : effacé")
	var p := Passeur.new()
	p.setup(Appearance.from_nickname("Yuki"))
	p.set_shadow_mode(GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	p.set_fade(0.5)
	var half := true
	for mi in p.find_children("*", "MeshInstance3D", true, false):
		half = half and is_equal_approx((mi as MeshInstance3D).transparency, 0.5)
	check(half and p.get_shadow_mode() == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "à moitié effacé : transparence, ombre")
	p.set_fade(1.0)
	var shadow_only := true
	for mi in p.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh != null and m.visible:
			shadow_only = shadow_only and m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	check(shadow_only, "effacé : son ombre seule reste")
	p.set_fade(0.0)
	var back := true
	for mi in p.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		back = back and m.transparency == 0.0 and (m.mesh == null or not m.visible
			or m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	check(back, "revenu : opaque, ombre portée")
	p.free()


func _test_face_contrast() -> void:
	# Visage lisible sur toutes les peaux : l'œil se détache de la peau, la
	# pupille de son blanc, les sourcils de la peau, quels que soient les
	# cheveux.
	for skin_key: String in WS.AVATAR_SKIN_TONES:
		var skin: Color = WS.AVATAR_SKIN_TONES[skin_key]
		for hair_key: String in WS.AVATAR_HAIR_COLORS:
			var face := Appearance.face_colors(skin, WS.AVATAR_HAIR_COLORS[hair_key])
			var eye := maxf(Appearance.contrast_ratio(face["pupil"], skin), Appearance.contrast_ratio(face["eye_white"], skin))
			check(eye >= WS.FACE_EYE_CONTRAST, "%s : l'œil se détache de la peau (%.2f)" % [skin_key, eye])
			check(Appearance.contrast_ratio(face["pupil"], face["eye_white"]) >= WS.FACE_PUPIL_CONTRAST,
				"%s : pupille sur son blanc" % skin_key)
			var brow := Appearance.contrast_ratio(face["brow"], skin)
			check(brow >= WS.FACE_BROW_CONTRAST, "%s, %s : sourcils visibles (%.2f)" % [skin_key, hair_key, brow])
	check(is_equal_approx(Appearance.contrast_ratio(Color.WHITE, Color.WHITE), 1.0)
		and Appearance.contrast_ratio(Color.BLACK, Color.WHITE) == Appearance.contrast_ratio(Color.WHITE, Color.BLACK),
		"contraste : 1 pour une même couleur, symétrique")
	# Les sourcils gardent la couleur des cheveux quand elle suffit.
	var dark := WS.AVATAR_HAIR_COLORS["waystone:cheveux_noirs"] as Color
	check(Appearance.face_colors(WS.AVATAR_SKIN_TONES["waystone:peau_claire"], dark)["brow"] == dark,
		"cheveux noirs sur peau claire : sourcils de la couleur des cheveux")
	# Revers de la manche : la main se détache toujours de la manche, pour
	# tous les manteaux et toutes les peaux ; même revers sur le Passeur et
	# sur le bras en vue subjective (même couleur dans la même lumière).
	var worst := INF
	for skin_key: String in WS.AVATAR_SKIN_TONES:
		var skin: Color = WS.AVATAR_SKIN_TONES[skin_key]
		for coat_key: String in WS.AVATAR_COAT_CHOICES:
			var cuff := Appearance.cuff_color(WS.AVATAR_PALETTE[coat_key], skin, PasseurMesh.CUFF_SHADE)
			worst = minf(worst, Appearance.contrast_ratio(cuff, skin))
	check(worst >= WS.AVATAR_CUFF_CONTRAST, "revers de la manche : se détache de la peau partout (%.2f)" % worst)
	var marine := WS.AVATAR_PALETTE["waystone:marine"] as Color
	check(Appearance.cuff_color(marine, WS.AVATAR_SKIN_TONES["waystone:peau_claire"], PasseurMesh.CUFF_SHADE)
		== marine.darkened(PasseurMesh.CUFF_SHADE), "revers : le manteau assombri quand il suffit")
	var look := Appearance.sanitize({"coat": "waystone:lin", "skin": "waystone:peau_claire"}, "Yuki")
	var cuff_lin := Appearance.cuff_color(WS.AVATAR_PALETTE["waystone:lin"], WS.AVATAR_SKIN_TONES["waystone:peau_claire"],
		PasseurMesh.CUFF_SHADE)
	var has_cuff := func(mesh: Mesh) -> bool:
		for c: Color in mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
			if maxf(absf(c.r - cuff_lin.r), maxf(absf(c.g - cuff_lin.g), absf(c.b - cuff_lin.b))) < 1.0 / 255.0:
				return true
		return false
	check(has_cuff.call(PasseurMesh.parts(look, false)["forearm"]) and has_cuff.call(PasseurMesh.first_person_parts(look)["sleeve"]),
		"lin sur peau claire : même revers contrasté au Passeur et au bras en vue subjective")

## Mêmes couleurs, à un pas de 8 bits près (couleurs des sommets).
func _same_color(a: Color, b: Color) -> bool:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) < 1.0 / 255.0


## Pixels de l'écran `view` couverts par des triangles (trois points par
## triangle, pixels ; un pixel compte une fois).
func _covered_pixels(tris: PackedVector2Array, view: Vector2) -> int:
	var w := int(view.x)
	var h := int(view.y)
	var seen := PackedByteArray()
	seen.resize(w * h)
	var n := 0
	for k in range(0, tris.size(), 3):
		var a := tris[k]
		var b := tris[k + 1]
		var c := tris[k + 2]
		var lo := a.min(b).min(c).floor()
		var hi := a.max(b).max(c).ceil()
		for y in range(maxi(int(lo.y), 0), mini(int(hi.y), h)):
			for x in range(maxi(int(lo.x), 0), mini(int(hi.x), w)):
				if seen[y * w + x] == 0 and Geometry2D.point_is_inside_triangle(Vector2(x + 0.5, y + 0.5), a, b, c):
					seen[y * w + x] = 1
					n += 1
	return n


func _test_block_looks() -> void:
	# Chaque bloc a une apparence connue ; l'eau est liquide, le verre du verre
	# (les seuls transparents), les feuilles du feuillage, les blocs fabriqués
	# par l'artisanat (et le totem) sont « fabriqués », le relief est naturel.
	for id in Blocks.COUNT:
		var look := Blocks.look_of(id)
		check(Blocks.LOOKS.has(look), "apparence connue pour %s" % Blocks.get_def(id)["key"])
		if id != Blocks.AIR:
			check(Blocks.get_def(id)["transparent"] == (look == Blocks.LOOK_GLASS or look == Blocks.LOOK_LIQUID),
				"transparent si et seulement si verre ou liquide (%s)" % Blocks.get_def(id)["key"])
	check(Blocks.look_of(Blocks.WATER) == Blocks.LOOK_LIQUID and Blocks.look_of(Blocks.GLASS) == Blocks.LOOK_GLASS
		and Blocks.look_of(Blocks.LEAVES) == Blocks.LOOK_FOLIAGE, "eau, verre, feuillage")
	for id: int in [Blocks.PLANKS, Blocks.TOTEM, Blocks.WORKBENCH, Blocks.BRICKS, Blocks.CUT_STONE, Blocks.LANTERN,
			Blocks.CAMPFIRE]:
		check(Blocks.look_of(id) == Blocks.LOOK_CRAFTED, "%s : fabriqué" % Blocks.get_def(id)["key"])
	for id: int in [Blocks.STONE, Blocks.DIRT, Blocks.GRASS, Blocks.SAND, Blocks.LOG, Blocks.COAL_ORE, Blocks.SNOW]:
		check(Blocks.look_of(id) == Blocks.LOOK_NATURAL, "%s : naturel" % Blocks.get_def(id)["key"])
	check(Blocks.ore_color(Blocks.COAL_ORE).a > 0.0 and Blocks.ore_color(Blocks.STONE).a == 0.0, "minerai : le charbon seul")
	# Biseau et variations suivent l'apparence : un mur fabriqué se lit bloc par bloc.
	var params := MidPolyStyle.build_tile_params()
	for id in range(1, Blocks.COUNT):
		var c := params.get_pixelv(BlockLibrary.base_tile(id))
		var crafted := Blocks.look_of(id) == Blocks.LOOK_CRAFTED
		check((c.g >= 0.5) == crafted, "biseau sur toutes les faces si fabriqué (%s)" % Blocks.get_def(id)["key"])
	# Faces : cernes aux deux bouts du tronc, dessus propre au totem (visage
	# sur les côtés seulement), côtés d'herbe.
	var log_tiles := BlockLibrary.face_tiles(Blocks.LOG)
	check(log_tiles["top"] == BlockLibrary.top_tile(Blocks.LOG) and log_tiles["bottom"] == log_tiles["top"]
		and log_tiles["side"] == BlockLibrary.TILE_LOG_SIDE, "tronc : cernes aux deux bouts, écorce autour")
	var totem_tiles := BlockLibrary.face_tiles(Blocks.TOTEM)
	check(totem_tiles["top"] == BlockLibrary.TILE_TOTEM_TOP and totem_tiles["side"] == BlockLibrary.base_tile(Blocks.TOTEM),
		"totem : dessus à part")
	var lib := BlockLibrary.build_library()
	var totem_model := lib.models[Blocks.TOTEM] as VoxelBlockyModelCube
	check(totem_model.get_tile(VoxelBlockyModel.SIDE_POSITIVE_Y) == BlockLibrary.TILE_TOTEM_TOP
		and totem_model.get_tile(VoxelBlockyModel.SIDE_POSITIVE_X) == BlockLibrary.base_tile(Blocks.TOTEM),
		"totem : le modèle utilise ces tuiles")
	# Atlas du style : tuiles plus fines, aplats sans grain pour les blocs
	# naturels (le minerai est dessiné par le shader, pas en pixels), motif
	# net (au moins deux couleurs) pour les blocs fabriqués, joint sur le bord
	# des planches, briques et pierres taillées (la grille reste lisible).
	var t := WS.STYLE_TILE_PX
	var atlas := BlockLibrary.build_atlas_image(true)
	check(atlas.get_width() == t * BlockLibrary.ATLAS_TILES and atlas.get_height() == t * BlockLibrary.ATLAS_TILES,
		"atlas du style : %d pixels par tuile" % t)
	var tile_colors := func(tile: Vector2i) -> Dictionary:
		var seen := {}
		for py in t:
			for px in t:
				seen[atlas.get_pixel(tile.x * t + px, tile.y * t + py).to_html()] = true
		return seen
	for id in range(1, Blocks.COUNT):
		var def := Blocks.get_def(id)
		var look := Blocks.look_of(id)
		var tiles := BlockLibrary.face_tiles(id)
		if look == Blocks.LOOK_CRAFTED or look == Blocks.LOOK_GLASS:
			check((tile_colors.call(tiles["side"]) as Dictionary).size() >= 2, "motif sur %s" % def["key"])
		elif id != Blocks.GRASS and id != Blocks.LOG:
			var seen: Dictionary = tile_colors.call(tiles["side"])
			check(seen.size() == 1 and seen.has((def["color"] as Color).to_html()), "aplat sans grain : %s" % def["key"])
			if def.has("top_color"):
				var top: Dictionary = tile_colors.call(tiles["top"])
				check(top.size() == 1, "dessus sans grain : %s" % def["key"])
	for id: int in [Blocks.PLANKS, Blocks.BRICKS, Blocks.CUT_STONE]:
		var o := BlockLibrary.base_tile(id) * t
		var body := atlas.get_pixel(o.x + t / 2 - 3, o.y + 2)
		check(atlas.get_pixel(o.x + t / 2 - 3, o.y + t - 1) != body and atlas.get_pixel(o.x + t - 1, o.y + 2) != body,
			"joint au bord de la tuile : %s" % Blocks.get_def(id)["key"])
	# L'ancien style garde ses tuiles de 16 pixels et ses mouchetures.
	var old_atlas := BlockLibrary.build_atlas_image()
	check(old_atlas.get_width() == BlockLibrary.TILE_PX * BlockLibrary.ATLAS_TILES, "ancien atlas inchangé")
	# Lanterne : un couvercle dessus et dessous (pas de vitre ni de flamme vue
	# d'en haut) ; l'ancien style y recopie ses côtés.
	var lantern_tiles := BlockLibrary.face_tiles(Blocks.LANTERN)
	check(lantern_tiles["top"] == BlockLibrary.TILE_LANTERN_TOP and lantern_tiles["bottom"] == BlockLibrary.TILE_LANTERN_TOP
		and lantern_tiles["side"] == BlockLibrary.base_tile(Blocks.LANTERN), "lanterne : couvercle dessus et dessous")
	var lantern := Blocks.get_def(Blocks.LANTERN)
	var flame := (lantern["color"] as Color).lightened(BlockLibrary.STYLE_FLAME_LIGHTEN).to_html()
	var lid: Dictionary = tile_colors.call(BlockLibrary.TILE_LANTERN_TOP)
	var lantern_side: Dictionary = tile_colors.call(lantern_tiles["side"])
	check(lid.size() >= 2 and not lid.has(flame) and lantern_side.has(flame), "lanterne : flamme sur les côtés, pas sur le couvercle")
	var lo := BlockLibrary.TILE_LANTERN_TOP * t
	check(atlas.get_pixel(lo.x + t / 2, lo.y + t / 2).get_luminance() < (lantern["color"] as Color).get_luminance(),
		"lanterne : couvercle sombre au milieu")
	var tp := BlockLibrary.TILE_PX
	check(old_atlas.get_region(Rect2i(BlockLibrary.TILE_LANTERN_TOP * tp, Vector2i.ONE * tp)).get_data()
		== old_atlas.get_region(Rect2i(BlockLibrary.base_tile(Blocks.LANTERN) * tp, Vector2i.ONE * tp)).get_data(),
		"ancien style : dessus de la lanterne = ses côtés")
	# Motifs dessinés sur une grille fixe et remis à l'échelle de la tuile :
	# en tuiles de deux fois la grille, chaque pixel est doublé (même image
	# une fois réduite) ; en tuiles de la moitié, les motifs et les joints de
	# bord restent là.
	var d := BlockLibrary.STYLE_DESIGN_PX
	var big := BlockLibrary.build_atlas_image(true, d * 2)
	var ref := BlockLibrary.build_atlas_image(true, d)
	big.resize(ref.get_width(), ref.get_height(), Image.INTERPOLATE_NEAREST)
	check(big.get_data() == ref.get_data(), "atlas du style : tuiles de %d pixels = tuiles de %d agrandies" % [d * 2, d])
	var half := d / 2
	var small := BlockLibrary.build_atlas_image(true, half)
	check(small.get_width() == half * BlockLibrary.ATLAS_TILES, "atlas du style : tuiles de %d pixels" % half)
	for id in range(1, Blocks.COUNT):
		var look := Blocks.look_of(id)
		if look != Blocks.LOOK_CRAFTED and look != Blocks.LOOK_GLASS:
			continue
		var seen_small := {}
		var o: Vector2i = BlockLibrary.face_tiles(id)["side"] * half
		for py in half:
			for px in half:
				seen_small[small.get_pixel(o.x + px, o.y + py).to_html()] = true
		check(seen_small.size() >= 2, "motif sur %s en tuiles de %d pixels" % [Blocks.get_def(id)["key"], half])
	for id: int in [Blocks.PLANKS, Blocks.BRICKS, Blocks.CUT_STONE]:
		var o := BlockLibrary.base_tile(id) * half
		# Mêmes points que plus haut (grille de dessin), remis à l'échelle.
		var bx := (d / 2 - 3) * half / d
		var by := 2 * half / d
		var body := small.get_pixel(o.x + bx, o.y + by)
		check(small.get_pixel(o.x + bx, o.y + half - 1) != body and small.get_pixel(o.x + half - 1, o.y + by) != body,
			"joint au bord de la tuile de %d pixels : %s" % [half, Blocks.get_def(id)["key"]])


func _test_ore_stones_and_icons() -> void:
	# Pierres de minerai : au moins une par face, une part raisonnable de la
	# face (lisibles, sans la couvrir), des facettes claires et sombres, une
	# ombre portée ; toujours les mêmes pour une même face.
	var samples := 24
	var min_cover := 1.0
	var max_cover := 0.0
	var shades := {}
	var shadow := false
	var rims := 0
	var rim_outside := false
	var rim_away := false
	var light := WS.ORE_STONE_LIGHT_DIR.normalized()
	for f in 40:
		var seed := Vector3(f * 13 % 7, f * 5, f) * Vector3(1.0, 57.0, 113.0)
		var inside := 0
		for y in samples:
			for x in samples:
				var st := MidPolyStyle.ore_stone(Vector2((x + 0.5) / samples, (y + 0.5) / samples), seed, WS.ORE_STONE_SHARE)
				if st["inside"]:
					inside += 1
					if not st["table"]:
						shades[snappedf(st["shade"], 0.25)] = true
				shadow = shadow or st["shadow"]
				if st["rim"]:
					rims += 1
					rim_outside = rim_outside or not st["inside"] or st["table"]
					rim_away = rim_away or st["shade"] < 0.5
		var cover := float(inside) / (samples * samples)
		min_cover = minf(min_cover, cover)
		max_cover = maxf(max_cover, cover)
	check(min_cover > 0.02 and max_cover < 0.5, "minerai : au moins une pierre par face, sans la couvrir (%.2f à %.2f)"
		% [min_cover, max_cover])
	check(shades.size() >= 3 and shadow, "minerai : facettes claires et sombres, ombre portée")
	# Liseré clair : sur le bord des pierres, du côté de la lumière seulement,
	# plus clair que la roche (les pierres se détachent même à l'ombre).
	check(rims > 0 and not rim_outside and not rim_away, "minerai : liseré sur les arêtes éclairées des pierres")
	check(WS.ORE_STONE_RIM_COLOR.get_luminance() > (Blocks.get_def(Blocks.STONE)["color"] as Color).get_luminance(),
		"minerai : liseré plus clair que la roche")
	var a := MidPolyStyle.ore_stone(Vector2(0.5, 0.5), Vector3(4, 5, 6), WS.ORE_STONE_SHARE)
	check(a == MidPolyStyle.ore_stone(Vector2(0.5, 0.5), Vector3(4, 5, 6), WS.ORE_STONE_SHARE), "minerai : déterministe")
	var rock_lum: float = Blocks.get_def(Blocks.STONE)["color"].get_luminance()
	check(WS.ORE_STONE_HIGHLIGHT.get_luminance() > Blocks.ore_color(Blocks.COAL_ORE).get_luminance() * 2.0
		and WS.ORE_STONE_HIGHLIGHT.get_luminance() < rock_lum,
		"minerai : facettes claires (pas des trous noirs), pierres plus sombres que la roche")
	# Icônes : une par bloc posable (et le totem), toutes différentes, coins
	# transparents ; l'herbe a un dessus vert et des côtés de terre ; le charbon
	# montre ses pierres sombres sur la pierre ; le feuillage est une boule.
	var seen := {}
	var shown: Array[int] = Blocks.PLACEABLE.duplicate()
	shown.append_array(Blocks.UNLIMITED)
	for id in shown:
		var img := BlockIcons.build_image(id)
		check(img.get_width() == WS.ICON_PX and img.get_height() == WS.ICON_PX and img.get_pixel(0, 0).a == 0.0,
			"icône de %s : taille, fond transparent" % Blocks.get_def(id)["key"])
		var key := Marshalls.raw_to_base64(img.get_data()).sha256_text()
		check(not seen.has(key), "icône de %s distincte" % Blocks.get_def(id)["key"])
		seen[key] = true
	var grass := BlockIcons.build_image(Blocks.GRASS)
	var s := WS.ICON_PX
	var top_px := grass.get_pixel(s / 2, int(s * 0.25))
	var side_px := grass.get_pixel(int(s * 0.3), int(s * 0.8))
	check(top_px.g > top_px.r and top_px.g > top_px.b and side_px.r > side_px.g, "icône de l'herbe : dessus vert, côtés de terre")
	var coal := BlockIcons.build_image(Blocks.COAL_ORE)
	var stone := BlockIcons.build_image(Blocks.STONE)
	var darker := 0
	for y in s:
		for x in s:
			if coal.get_pixel(x, y).a > 0.0 and coal.get_pixel(x, y).get_luminance() < stone.get_pixel(x, y).get_luminance() * 0.6:
				darker += 1
	check(darker > s * s / 50, "icône du charbon : pierres sombres sur la pierre")
	var leaves := BlockIcons.build_image(Blocks.LEAVES)
	check(leaves.get_pixel(s / 2, s / 2).a > 0.0 and leaves.get_pixel(s / 2, 1).a == 0.0, "icône du feuillage : une boule")
	# La lanterne a sa forme (corps étroit, anse au-dessus), pas celle d'une caisse.
	check(Blocks.icon_shape(Blocks.LANTERN) == Blocks.ICON_LANTERN and Blocks.icon_shape(Blocks.PLANKS) == Blocks.ICON_CUBE,
		"forme d'icône : lanterne pour la lanterne, cube sinon")
	var all_shapes := true
	for id in Blocks.COUNT:
		all_shapes = all_shapes and Blocks.ICON_SHAPES.has(Blocks.icon_shape(id))
	check(all_shapes, "formes d'icône toutes connues")
	var lantern_box := _opaque_box(BlockIcons.build_image(Blocks.LANTERN))
	var cube_box := _opaque_box(BlockIcons.build_image(Blocks.PLANKS))
	check(lantern_box.size.x < cube_box.size.x * 0.85 and lantern_box.size.x > cube_box.size.x * 0.4,
		"icône de la lanterne : plus étroite qu'un cube (%d / %d px)" % [lantern_box.size.x, cube_box.size.x])
	check(lantern_box.position.y < cube_box.position.y + s * 0.2 and absf(lantern_box.get_center().x - s * 0.5) < s * 0.08,
		"icône de la lanterne : anse au-dessus, au milieu")
	# Préchargement (au lancement de la partie, en parallèle) : toutes les
	# icônes de l'interface prêtes, identiques à celles calculées une à une.
	BlockIcons.warm_up()
	var all_ready := true
	for id in shown:
		all_ready = all_ready and BlockIcons._icons.has(id)
	check(all_ready, "icônes : toutes prêtes après le préchargement")
	var parallel := BlockIcons.build_images([Blocks.COAL_ORE, Blocks.LEAVES] as Array[int])
	check(parallel[0].get_data() == coal.get_data() and parallel[1].get_data() == leaves.get_data(),
		"icônes : calculées en parallèle = calculées une à une")
	if VisualSettings.midpoly():
		var sw := BlockSwatch.create(Blocks.BRICKS, Vector2(32, 32))
		check(sw.get_icon() == BlockIcons.icon(Blocks.BRICKS) and sw.get_fill_color() == Blocks.swatch_color(Blocks.BRICKS),
			"pastille : l'icône du bloc")
		sw.set_block(Blocks.AIR)
		check(sw.get_icon() == null, "pastille vide : pas d'icône")
		sw.free()


func _test_midpoly_ambience() -> void:
	if not VisualSettings.midpoly():
		return
	# Eau à facettes : claire et transparente au bord, plus opaque au large,
	# écume plus opaque que l'eau du bord ; la surface ne bouge pas (pas de houle).
	var lib := BlockLibrary.get_shared_library()
	var water := lib.models[Blocks.WATER].get_material_override(0) as ShaderMaterial
	check(water != null and water.shader == MidPolyStyle.WATER_SHADER, "eau : shader à facettes")
	check(WS.WATER_SHALLOW_COLOR.a < WS.WATER_DEEP_COLOR.a and WS.WATER_FOAM_ALPHA > WS.WATER_SHALLOW_COLOR.a,
		"eau : transparente au bord, opaque au large, écume visible")
	check(WS.WATER_SHALLOW_COLOR.get_luminance() > WS.WATER_DEEP_COLOR.get_luminance(), "eau : plus sombre au large")
	check(WS.WATER_WAVE_DETAIL_WEIGHT > 0.0 and WS.WATER_WAVE_DETAIL_WEIGHT < 1.0, "eau : deux couches de facettes")
	check(not water.shader.code.contains("VERTEX.y"), "eau : surface fixe (le radeau et la nage n'en dépendent pas)")
	check(water.shader.code.contains("FRONT_FACING"), "eau : vue de dessous, normale retournée")
	# Arêtes à l'écran : vues à travers l'eau, atténuées puis éteintes dès un
	# bloc d'eau (les marches du fond ne se dessinent pas sur la surface).
	var edges := MidPolyStyle.make_edge_overlay()
	var edge_mat := edges.mesh.surface_get_material(0) as ShaderMaterial
	check(WS.EDGE_UNDERWATER_FACTOR < 1.0 and WS.EDGE_UNDERWATER_FADE_DEPTH > 0.0
		and WS.EDGE_UNDERWATER_FADE_DEPTH <= 1.0
		and float(edge_mat.get_shader_parameter("underwater_fade_depth")) == WS.EDGE_UNDERWATER_FADE_DEPTH,
		"arêtes : éteintes sous un bloc d'eau")
	edges.free()
	# Boue : la marge de lisibilité de nuit du style mid-poly est plus haute.
	check(SkyController.night_min_luminance() == WS.MIDPOLY_NIGHT_MIN_LUMINANCE
		and WS.MIDPOLY_NIGHT_MIN_LUMINANCE >= WS.NIGHT_MIN_LUMINANCE, "boue : marge de luminance du mid-poly")
	# Lueurs : la lanterne et le feu de camp ont leur matériau (halo la nuit),
	# la mousse luisante le sien (éteinte, discrète le jour) ; le totem
	# éclaire sans briller.
	var moss := lib.models[Blocks.GLOWMOSS].get_material_override(0) as ShaderMaterial
	var lantern := lib.models[Blocks.LANTERN].get_material_override(0) as ShaderMaterial
	var fire := lib.models[Blocks.CAMPFIRE].get_material_override(0) as ShaderMaterial
	check(moss != null and lantern != null and lantern == fire and lantern != moss, "lueurs : deux matériaux")
	check(not MidPolyStyle.material_glows(lib.models[Blocks.TOTEM].get_material_override(0)), "le totem ne brille pas")
	check(float(moss.get_shader_parameter("saturation")) < 1.0, "mousse luisante : couleur éteinte")
	var mud := lib.models[Blocks.MUD].get_material_override(0) as ShaderMaterial
	MidPolyStyle.set_night_factor(0.0)
	var puddles_day := float(mud.get_shader_parameter("wet_darken"))
	var moss_day := float(moss.get_shader_parameter("emission_energy"))
	var lantern_day := float(lantern.get_shader_parameter("emission_energy"))
	MidPolyStyle.set_night_factor(1.0)
	# Eau de nuit : plus sombre et moins saturée qu'au jour (pas d'aplat bleu vif).
	var deep_night := water.get_shader_parameter("deep_color") as Color
	check(deep_night.is_equal_approx(WS.WATER_DEEP_COLOR_NIGHT) and deep_night.s < WS.WATER_DEEP_COLOR.s
		and deep_night.get_luminance() < WS.WATER_DEEP_COLOR.get_luminance()
		and WS.WATER_SHALLOW_COLOR_NIGHT.s < WS.WATER_SHALLOW_COLOR.s, "eau : sombre et éteinte la nuit")
	check(is_equal_approx(float(water.get_shader_parameter("facet_shade")), WS.WATER_FACET_SHADE_NIGHT)
		and WS.WATER_FACET_SHADE_NIGHT > WS.WATER_FACET_SHADE_DAY and WS.WATER_FACET_SHADE_NIGHT < 1.0,
		"eau : facettes ombrées la nuit")
	check(float(water.get_shader_parameter("specular_value")) < WS.WATER_SPECULAR, "eau : moins de reflet la nuit")
	var moss_night := float(moss.get_shader_parameter("emission_energy"))
	var lantern_night := float(lantern.get_shader_parameter("emission_energy"))
	check(float(mud.get_shader_parameter("wet_darken")) < puddles_day and float(mud.get_shader_parameter("mud_lighten")) > 0.0,
		"boue : éclaircie, flaques moins sombres la nuit (lisible)")
	check(moss_day > 0.0 and moss_day < moss_night and moss_night == WS.EMISSIVE_ENERGY,
		"mousse : lueur discrète le jour, pleine la nuit")
	check(lantern_day < lantern_night and lantern_night > moss_night, "lanterne : plus forte la nuit, plus que la mousse")
	# Halo (allumé par BlockLights) : éteint à force nulle, ne s'étend pas au-delà
	# de la portée des lumières.
	var halo := MidPolyStyle.make_halo()
	check(not halo.visible, "halo éteint au départ")
	MidPolyStyle.set_halo(halo, Color.ORANGE, WS.HALO_STRENGTH)
	check(halo.visible and halo.get_instance_shader_parameter("halo_color") == Color.ORANGE, "halo allumé, coloré")
	halo.free()
	check(WS.HALO_SIZE / 2.0 < Blocks.light_of(Blocks.LANTERN)["range"] and WS.HALO_STRENGTH <= 1.0, "halo discret")
	MidPolyStyle.set_night_factor(0.0)
	check((water.get_shader_parameter("deep_color") as Color).is_equal_approx(WS.WATER_DEEP_COLOR), "eau : couleur du jour revenue")
	# Ambiance : jour chaud (ombres moins bleues), brume teintée, tonemapping filmique.
	check(WS.MIDPOLY_DAY_AMBIENT_COLOR.r > WS.MIDPOLY_DAY_AMBIENT_COLOR.b, "ambiance de jour chaude")
	check(WS.MIDPOLY_DAY_SKY_CONTRIBUTION < WS.DAY_SKY_CONTRIBUTION, "moins de bleu du ciel dans les ombres")
	var env := Environment.new()
	var sun := DirectionalLight3D.new()
	MidPolyStyle.apply_environment(env, sun)
	check(env.tonemap_mode == Environment.TONE_MAPPER_ACES
		and env.ssao_enabled == (int(VisualSettings.get_value("ssao_quality")) >= 0)
		and env.glow_enabled == VisualSettings.get_value("glow"),
		"environnement : ACES, SSAO et lueur selon la qualité")
	check(is_equal_approx(env.fog_aerial_perspective, WS.MIDPOLY_FOG_AERIAL)
		and is_equal_approx(env.fog_sun_scatter, WS.MIDPOLY_FOG_SUN_SCATTER),
		"brume éclairée par le soleil et teintée par le ciel")
	check(is_equal_approx(sun.shadow_blur, WS.MIDPOLY_SHADOW_BLUR) and WS.MIDPOLY_SHADOW_BLUR > 1.0, "ombres adoucies")
	sun.free()
	# Troncs : bois brun chaud (rouge > vert > bleu), vraies normales (alpha 0) ;
	# l'herbe garde ses normales tournées vers le haut (alpha 1).
	for kind: int in [PropMeshes.Kind.TRUNK, PropMeshes.Kind.TRUNK_BASE, PropMeshes.Kind.GRASS]:
		var colors: PackedColorArray = PropMeshes.get_mesh(kind).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var wood := kind != PropMeshes.Kind.GRASS
		var ok := not colors.is_empty()
		for c in colors:
			if wood:
				ok = ok and c.a == 0.0 and c.r > c.g and c.g > c.b
			else:
				ok = ok and c.a == 1.0
		check(ok, "maillage %d : %s" % [kind, "bois brun, normales vraies" if wood else "végétation, normales vers le haut"])


func _test_surface_props() -> void:
	var shape := WorldShape.new(TEST_SEED)
	var edits := ChunkEdits.new()
	var prop_seed := WorldShape.derive_seed(TEST_SEED, WS.PROPS_SEED_SALT)
	var spawn := shape.find_spawn_point()
	var key := SurfaceProps.chunk_key(floori(spawn.x), floori(spawn.z))
	# Déterministe : deux calculs donnent les mêmes tampons.
	var found_tree := false
	var keys: Array[Vector2i] = []
	for dz in range(-4, 5):
		for dx in range(-4, 5):
			keys.append(key + Vector2i(dx, dz) * 3)
	var total := 0
	var bad_support := 0
	var tree_key := Vector2i.ZERO
	for k in keys:
		var a := SurfaceProps.plan_chunk(shape, edits, prop_seed, k)
		var b := SurfaceProps.plan_chunk(shape, edits, prop_seed, k)
		check(a == b, "carré %s : même résultat deux fois" % k)
		if a.has(PropMeshes.Kind.LEAF_BLOB) and not found_tree:
			found_tree = true
			tree_key = k
		# Chaque élément au sol est posé sur le dessus d'origine, avec de l'air au-dessus.
		for z in range(k.y * WS.PROPS_CHUNK, (k.y + 1) * WS.PROPS_CHUNK):
			for x in range(k.x * WS.PROPS_CHUNK, (k.x + 1) * WS.PROPS_CHUNK):
				var p := SurfaceProps.plan_column(shape, edits, prop_seed, x, z)
				if p.is_empty():
					continue
				total += 1
				var col := shape.column(x, z)
				var t: Transform3D = p["transform"]
				if shape.block_at(x, col.x - 1, z) != col.z or shape.block_at(x, col.x, z) != Blocks.AIR \
						or not is_equal_approx(t.origin.y, float(col.x)) or floori(t.origin.x) != x or floori(t.origin.z) != z:
					bad_support += 1
	check(total > 100, "des éléments au sol (%d)" % total)
	check(bad_support == 0, "%d élément(s) mal posé(s)" % bad_support)
	check(found_tree, "au moins un arbre habillé")
	# Casser le bloc dessous, ou poser un bloc dessus, retire l'élément.
	var removed := 0
	var tried := 0
	for x in range(floori(spawn.x) - 20, floori(spawn.x) + 20):
		if tried >= 6:
			break
		var z := floori(spawn.z)
		if SurfaceProps.plan_column(shape, edits, prop_seed, x, z).is_empty():
			continue
		tried += 1
		var col := shape.column(x, z)
		var ground := Vector3i(x, col.x - 1, z)
		if tried % 2 == 0:
			edits.set_block(ground, Blocks.AIR, col.z)
		else:
			edits.set_block(ground + Vector3i.UP, Blocks.STONE, Blocks.AIR)
		if SurfaceProps.plan_column(shape, edits, prop_seed, x, z).is_empty():
			removed += 1
	check(tried > 0 and removed == tried, "éléments retirés : %d / %d" % [removed, tried])
	# Arbre : casser une feuille retire sa boule ; casser le tronc, ses pans.
	if found_tree:
		var before := SurfaceProps.plan_chunk(shape, edits, prop_seed, tree_key)
		var x0 := tree_key.x * WS.PROPS_CHUNK
		var z0 := tree_key.y * WS.PROPS_CHUNK
		var broken := 0
		for cz in range(WorldFeatures.cell_of(z0, WS.TREE_CELL), WorldFeatures.cell_of(z0 + WS.PROPS_CHUNK - 1, WS.TREE_CELL) + 1):
			for cx in range(WorldFeatures.cell_of(x0, WS.TREE_CELL), WorldFeatures.cell_of(x0 + WS.PROPS_CHUNK - 1, WS.TREE_CELL) + 1):
				var cell := WorldFeatures.tree_cell(shape, cx, cz)
				if cell.w == 0 or cell.x < x0 or cell.x >= x0 + WS.PROPS_CHUNK or cell.y < z0 or cell.y >= z0 + WS.PROPS_CHUNK:
					continue
				# Tout l'arbre : bois et feuilles.
				for y in range(cell.z, cell.w + 1):
					for dz in range(-WS.TREE_CROWN_RADIUS, WS.TREE_CROWN_RADIUS + 1):
						for dx in range(-WS.TREE_CROWN_RADIUS, WS.TREE_CROWN_RADIUS + 1):
							var pos := Vector3i(cell.x + dx, y, cell.y + dz)
							var natural := shape.block_at(pos.x, pos.y, pos.z)
							if natural == Blocks.LEAVES or natural == Blocks.LOG:
								edits.set_block(pos, Blocks.AIR, natural)
								broken += 1
		var after := SurfaceProps.plan_chunk(shape, edits, prop_seed, tree_key)
		check(broken > 0 and not after.has(PropMeshes.Kind.LEAF_BLOB) and not after.has(PropMeshes.Kind.TRUNK)
			and before.has(PropMeshes.Kind.TRUNK_BASE) and not after.has(PropMeshes.Kind.TRUNK_BASE),
			"arbres abattus : plus de feuillage ni de tronc décoratifs")
		# Une feuille posée par un joueur reçoit sa boule.
		var placed := Vector3i(x0 + 3, WS.SEA_LEVEL + 40, z0 + 3)
		edits.set_block(placed, Blocks.LEAVES, shape.block_at(placed.x, placed.y, placed.z))
		var with_leaf := SurfaceProps.plan_chunk(shape, edits, prop_seed, tree_key)
		check(with_leaf.get(PropMeshes.Kind.LEAF_BLOB, PackedFloat32Array()).size() == SurfaceProps.FLOATS_PER_INSTANCE,
			"feuille posée : une boule")
	# Les nœuds construits n'ont aucune collision (purement visuels).
	var props := SurfaceProps.new()
	var node := props._make_chunk_node(key, SurfaceProps.plan_chunk(shape, ChunkEdits.new(), prop_seed, key))
	var colliders := node.find_children("*", "CollisionObject3D", true, false)
	check(node.get_child_count() > 0 and colliders.is_empty(), "éléments sans collision")
	props.free()
	# Carré modifié dans l'anneau radius + 1 (encore affiché) : recalculé, en
	# premier ; au-delà (retiré) ou déjà en calcul : non.
	var center := Vector2i(10, 10)
	var radius := 2
	var shown := {}
	for dz in range(-radius - 1, radius + 2):
		for dx in range(-radius - 1, radius + 2):
			shown[center + Vector2i(dx, dz)] = true
	var edge := center + Vector2i(radius + 1, 0)
	var corner := center + Vector2i(-radius - 1, radius + 1)
	var busy := center + Vector2i(0, radius + 1)
	var far := center + Vector2i(radius + 2, 0)
	var dirty := {edge: true, corner: true, busy: true, far: true}
	var todo := SurfaceProps.keys_to_build(center, radius, shown, {busy: true}, dirty)
	check(todo.size() == 2 and todo.has(edge) and todo.has(corner),
		"carré modifié au bord (anneau radius + 1) : recalculé, pas celui en calcul ni au-delà (%s)" % [todo])
	shown.erase(center)
	var with_missing := SurfaceProps.keys_to_build(center, radius, shown, {}, {edge: true})
	check(with_missing == ([edge, center] as Array[Vector2i]), "modifiés d'abord, puis les manquants")


func _test_world_save() -> void:
	_cleanup_test_world()
	check(not WorldSave.exists(TEST_WORLD), "monde de test absent au départ")
	var big_seed := 9007199254740993 # 2^53 + 1 : perdu si stocké en flottant
	var s1 := WorldSave.load_or_create(TEST_WORLD, big_seed)
	check(s1 != null and WorldSave.exists(TEST_WORLD), "création")
	var s2 := WorldSave.load_or_create(TEST_WORLD, 1)
	check(s2 != null and s2.world_seed == big_seed, "rechargement : même seed exacte (seed 64 bits)")
	check(s2.created_at == s1.created_at, "date de création conservée")
	# Fichiers JSON du monde : écrits d'un coup, une version illisible est gardée.
	check(s2.load_bases() == null, "pas encore de bases.json")
	check(s2.store_bases({"next_id": 3, "bases": []}) == OK and int(s2.load_bases()["next_id"]) == 3,
		"bases.json écrit puis relu")
	var bases_path := s2.get_dir().path_join("bases.json")
	check(not FileAccess.file_exists(bases_path + ".tmp"), "pas de fichier temporaire laissé")
	var garbled := FileAccess.open(bases_path, FileAccess.WRITE)
	garbled.store_string("{\"next_id\": 3, \"bas")
	garbled.close()
	check(s2.load_bases() == null and FileAccess.file_exists(bases_path + ".corrompu"),
		"bases.json coupé : ignoré, mais copie gardée en .corrompu")
	# Écriture coupée entre l'effacement de l'ancien fichier et le renommage.
	s2.store_bases({"next_id": 4, "bases": []})
	DirAccess.copy_absolute(bases_path, bases_path + ".tmp")
	DirAccess.remove_absolute(bases_path)
	var recovered: Variant = s2.load_bases()
	check(recovered is Dictionary and int(recovered["next_id"]) == 4 and FileAccess.file_exists(bases_path)
		and not FileAccess.file_exists(bases_path + ".tmp"), "bases.json repris depuis le fichier temporaire")
	# Heure du monde : celle d'un monde neuf, puis relue à l'identique.
	check(s1.world_time == WS.NEW_WORLD_TIME, "monde neuf : heure du matin (%f)" % s1.world_time)
	s2.world_time = 12.345678901234567
	s2.store_to_disk()
	var s4 := WorldSave.load_or_create(TEST_WORLD, 1)
	check(s4.world_time == 12.345678901234567, "heure relue à l'identique (%.17f)" % s4.world_time)
	# Un world.json d'avant le cycle jour/nuit, ou à l'heure illisible.
	for bad: Variant in [null, "midi", -3.0, []]:
		var d := s4.to_dict()
		if typeof(bad) == TYPE_NIL:
			d.erase("world_time")
		else:
			d["world_time"] = bad
		var old := WorldSave.new(TEST_WORLD)
		check(old.from_dict(d) == OK and old.world_time == WS.NEW_WORLD_TIME,
			"world.json sans heure valide (%s) : heure d'un monde neuf" % [bad])
	var s3 := WorldSave.load_or_create(TEST_WORLD + "_aleatoire", null)
	check(s3 != null and s3.world_seed >= 0, "seed aléatoire")
	_remove_world(TEST_WORLD + "_aleatoire")
	_cleanup_test_world()


# --- Tests unitaires du jalon 2 ------------------------------------------------------

func _test_seed_overflow() -> void:
	check(SeedUtil.parse("9223372036854775807") == 9223372036854775807, "int64 max accepté tel quel")
	check(SeedUtil.parse("-9223372036854775807") == -9223372036854775807, "grand négatif accepté")
	check(SeedUtil.parse("99999999999999999999") != SeedUtil.parse("88888888888888888888"),
		"deux nombres trop grands donnent deux seeds différentes")
	check(SeedUtil.parse("9223372036854775808") == SeedUtil.hash_text("9223372036854775808"), "int64 max + 1 -> hash")
	check(SeedUtil.parse("000042") == 42, "zéros en tête")


func _test_nicknames() -> void:
	check(Nickname.normalize("  Léa   la  Brave ") == "Léa la Brave", "espaces nettoyés")
	check(Nickname.key_of("Léa") == Nickname.key_of("léa"), "clé insensible à la casse")
	check(Nickname.key_of("Léa la Brave") == "j_léa_la_brave", "clé sûre comme nom de fichier")
	check(Nickname.normalize("x") == "" and Nickname.normalize("a".repeat(WS.NICKNAME_MAX_LENGTH + 1)) == "", "longueur bornée")
	check(Nickname.normalize("../etc") == "" and Nickname.normalize("a/b") == "" and Nickname.normalize("é:é") == "", "caractères dangereux refusés")
	check(Nickname.normalize("Jo_42-b") == "Jo_42-b", "chiffres, - et _ acceptés")
	check(Nickname.is_valid(Nickname.random_default()), "pseudo par défaut valide")
	check(Nickname.color_of("Léa") == Nickname.color_of("LÉA"), "couleur stable")


func _test_fingerprint() -> void:
	var a := WorldShape.new(TEST_SEED).fingerprint()
	check(a.length() == 64, "SHA-256 en hexadécimal")
	check(a == WorldShape.new(TEST_SEED).fingerprint(), "même seed : même empreinte")
	check(a != WorldShape.new(TEST_SEED + 1).fingerprint(), "seed différente : empreinte différente")
	var shape := WorldShape.new(TEST_SEED)
	var values := shape.fingerprint_values()
	var points := WorldShape.fingerprint_points()
	check(values[0] == WS.WORLDGEN_VERSION, "l'empreinte contient la version du générateur")
	check(values.size() == 1 + 3 * points.size(), "hauteur, biome et dessus par colonne")
	var biomes := {}
	for i in points.size():
		biomes[values[2 + 3 * i]] = true
		if i % 97 == 0:
			check(values[2 + 3 * i] == shape.biome_at(points[i].x, points[i].y), "biome dans l'empreinte")
	check(biomes.size() == Biomes.COUNT, "tous les biomes dans l'empreinte (%d)" % biomes.size())


## Tout bloc que le relief peut donner (dessus, sous-couche, terre, pierre) se
## ramasse : il apparaît alors dans le sac (Tab), d'où on le met dans la barre.
## Sinon il remplirait l'inventaire sans que le joueur puisse le voir ni le poser.
func _test_hotbar_terrain_blocks() -> void:
	var found := {}
	for b in Biomes.COUNT:
		for h in range(WS.OCEAN_FLOOR, WS.WORLD_HEIGHT):
			for d: float in [-1.0, 0.0, 0.5, 1.0]:
				var top := WorldShape._top_block(b, h, d)
				found[top] = true
				found[WorldShape.subsoil_of(top)] = true
	for id: int in [Blocks.DIRT, Blocks.STONE, Blocks.LOG, Blocks.LEAVES, Blocks.COAL_ORE]:
		found[id] = true # sous-sol, arbres et charbon
	var missing: Array[String] = []
	for id: int in found:
		if not Blocks.is_placeable(id):
			missing.append(Blocks.get_display_name(id))
	check(missing.is_empty(), "blocs du relief ramassables (manquants : %s)" % ", ".join(missing))
	for i in WS.HOTBAR_SIZE:
		check(InputMap.has_action("slot_%d" % (i + 1)), "touche de la case %d" % (i + 1))
	check(InputMap.has_action("toggle_bag"), "touche du sac")


func _test_hotbar() -> void:
	var bar := Hotbar.new()
	check(bar.slots.size() == WS.HOTBAR_SIZE and bar.slots == PackedInt32Array(Hotbar.DEFAULT), "barre par défaut")
	check(Hotbar.DEFAULT.size() == WS.HOTBAR_SIZE and Hotbar.TOTEM_SLOT == WS.HOTBAR_SIZE - 1
		and bar.slots[Hotbar.TOTEM_SLOT] == Blocks.TOTEM, "le totem en dernière case")
	# Remplissage automatique.
	var inv := Inventory.new()
	check(not bar.auto_fill(inv), "inventaire vide : la barre ne change pas")
	inv.add(Blocks.CLAY, 1)
	inv.add(Blocks.STONE, 3)
	inv.add(Blocks.LOG, 2)
	check(bar.auto_fill(inv), "nouveaux blocs : la barre change")
	check(bar.slots[4] == Blocks.LOG and bar.slots[5] == Blocks.CLAY,
		"rangés dans les premières cases vides, dans l'ordre du sac (%s)" % bar.slots)
	check(bar.slots.count(Blocks.STONE) == 1, "un bloc déjà dans la barre n'est pas ajouté deux fois")
	check(not bar.auto_fill(inv), "rien de nouveau : rien ne change")
	inv.remove(Blocks.LOG, 2)
	check(not bar.auto_fill(inv) and bar.slots[4] == Blocks.LOG, "une case retombée à 0 garde son bloc")
	inv.add(Blocks.LOG, 1)
	check(not bar.auto_fill(inv) and bar.slots.count(Blocks.LOG) == 1, "et le retrouve sans doublon")
	for id: int in Blocks.PLACEABLE:
		inv.add(id)
	bar.auto_fill(inv)
	check(not bar.slots.has(Blocks.AIR) and bar.slots[Hotbar.TOTEM_SLOT] == Blocks.TOTEM,
		"barre pleine : le reste va au sac, le totem reste")
	# Réglage depuis le sac.
	var b2 := Hotbar.new()
	check(b2.assign(4, Blocks.GLOWMOSS) and b2.slots[4] == Blocks.GLOWMOSS, "mettre un bloc dans une case vide")
	check(b2.assign(0, Blocks.GLOWMOSS) and b2.slots[0] == Blocks.GLOWMOSS and b2.slots[4] == Blocks.STONE,
		"bloc déjà dans une autre case : les deux cases s'échangent")
	check(not b2.assign(0, Blocks.GLOWMOSS), "même bloc : rien ne change")
	check(not b2.assign(Hotbar.TOTEM_SLOT, Blocks.DIRT) and not b2.assign(2, Blocks.TOTEM)
		and not b2.assign(2, Blocks.WATER) and not b2.assign(-1, Blocks.DIRT)
		and not b2.assign(WS.HOTBAR_SIZE, Blocks.DIRT) and not b2.assign(2, 999),
		"refusés : case du totem, totem, eau, case ou bloc inconnus")
	check(b2.assign(1, Blocks.AIR) and b2.slots[1] == Blocks.AIR and b2.slots.count(Blocks.AIR) == 4, "vider une case")
	check(not b2.assign(1, Blocks.AIR), "case déjà vide : rien ne change")
	# Validation (données d'un client ou d'une sauvegarde).
	var raw := [Blocks.TOTEM, Blocks.SAND, Blocks.SAND, 999, -3, Blocks.WATER, "x", float(Blocks.CLAY), Blocks.STONE, Blocks.DIRT]
	var expected := PackedInt32Array([Blocks.AIR, Blocks.SAND, Blocks.AIR, Blocks.AIR, Blocks.AIR, Blocks.AIR,
		Blocks.AIR, Blocks.CLAY, Blocks.TOTEM])
	check(Hotbar.sanitize(raw) == expected, "totem forcé en case 9, doublons et ids invalides vidés (%s)" % Hotbar.sanitize(raw))
	check(Hotbar.sanitize(PackedInt32Array([Blocks.DIRT])) == PackedInt32Array([Blocks.DIRT, 0, 0, 0, 0, 0, 0, 0, Blocks.TOTEM]),
		"barre trop courte complétée")
	check(Hotbar.sanitize([]).count(Blocks.AIR) == Hotbar.TOTEM_SLOT, "barre vide : reste vide (choix du joueur)")
	for bad: Variant in [null, "abc", {}, 42]:
		check(Hotbar.sanitize(bad) == PackedInt32Array(Hotbar.DEFAULT), "pas un tableau (%s) : barre par défaut" % [bad])
	check(Hotbar.sanitize(bar.slots) == bar.slots, "une barre valide ne change pas")
	# Sauvegarde avec le joueur.
	var proof := PlayerToken.proof("jeton-barre-12345", "monde")
	var p := ServerPlayer.new(7, "Barre", proof)
	check(p.hotbar == PackedInt32Array(Hotbar.DEFAULT), "nouveau joueur : barre par défaut")
	p.hotbar = Hotbar.sanitize([Blocks.LOG, Blocks.AIR, Blocks.MUD])
	var copy := ServerPlayer.new(8, "Barre", proof)
	copy.load_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	check(copy.hotbar == p.hotbar, "barre sauvegardée avec le joueur (aller-retour JSON)")
	var old := p.to_dict()
	old.erase("hotbar")
	old["inventory"] = {str(Blocks.CLAY): 4, str(Blocks.STONE): 1}
	var legacy := ServerPlayer.new(9, "Barre", proof)
	legacy.load_dict(JSON.parse_string(JSON.stringify(old)))
	check(legacy.hotbar[0] == Blocks.STONE and legacy.hotbar[4] == Blocks.CLAY
		and legacy.hotbar[Hotbar.TOTEM_SLOT] == Blocks.TOTEM,
		"fichier joueur d'avant la barre : barre par défaut complétée par l'inventaire (%s)" % legacy.hotbar)
	var garbled := p.to_dict()
	garbled["hotbar"] = "n'importe quoi"
	legacy.load_dict(garbled)
	check(legacy.hotbar == PackedInt32Array(Hotbar.DEFAULT), "barre illisible : barre par défaut")
	# Pastilles de l'interface : chaque bloc posable a la sienne, distincte.
	var colors := {}
	for id: int in Blocks.PLACEABLE:
		colors[Blocks.swatch_color(id).to_html()] = true
	check(colors.size() == Blocks.PLACEABLE.size() and Blocks.swatch_color(Blocks.GRASS) == Blocks.get_def(Blocks.GRASS)["top_color"],
		"pastilles distinctes (le charbon ne ressemble pas à la pierre)")
	# Deux pastilles de teinte voisine se distinguent par leur bordure (lanterne
	# et sable, feu de camp et totem, établi et terre).
	var shown: Array[int] = Blocks.PLACEABLE.duplicate()
	shown.append_array(Blocks.UNLIMITED)
	var alike := PackedStringArray()
	for i in shown.size():
		for j in range(i + 1, shown.size()):
			var a := shown[i]
			var b := shown[j]
			if _color_gap(Blocks.swatch_color(a), Blocks.swatch_color(b)) <= SWATCH_CLOSE_GAP \
					and _color_gap(Blocks.swatch_border(a), Blocks.swatch_border(b)) <= SWATCH_CLOSE_GAP:
				alike.append("%s/%s" % [Blocks.get_display_name(a), Blocks.get_display_name(b)])
	check(alike.is_empty(), "pastilles voisines distinguées par leur bordure (semblables : %s)" % ", ".join(alike))
	check(Blocks.swatch_border(Blocks.LANTERN) == Blocks.get_def(Blocks.LANTERN)["frame"]
		and Blocks.swatch_border(Blocks.CAMPFIRE) == Blocks.get_def(Blocks.CAMPFIRE)["color"]
		and Blocks.swatch_border(Blocks.WORKBENCH) == Blocks.get_def(Blocks.WORKBENCH)["color"]
		and Blocks.swatch_border(Blocks.SAND).a == 0.0 and Blocks.swatch_border(Blocks.TOTEM).a == 0.0
		and Blocks.swatch_border(Blocks.COAL_ORE).a == 0.0,
		"bordures : cadre de la lanterne, côtés du feu de camp et de l'établi ; aucune pour le sable, le totem, le charbon")


func _test_world_version_notice() -> void:
	check(WorldSave.version_notice(WS.WORLDGEN_VERSION) == "", "même version : rien")
	check(WorldSave.version_notice(WS.WORLDGEN_VERSION - 1).contains("ancienne version"), "monde plus ancien")
	var newer: String = WorldSave.version_notice(WS.WORLDGEN_VERSION + 1)
	check(newer.contains("plus récente") and not newer.contains("ancienne"), "monde plus récent : son propre message")


# --- Cycle jour/nuit (jalon 6) -------------------------------------------------------

func _test_day_cycle() -> void:
	check(DayCycle.daylight(0.5) == 1.0 and DayCycle.daylight(7.5) == 1.0, "midi : plein jour")
	check(DayCycle.daylight(0.0) == 0.0 and DayCycle.daylight(3.0) == 0.0, "minuit : nuit pleine")
	check(is_equal_approx(DayCycle.sun_elevation(0.25), 0.0) and is_equal_approx(DayCycle.sun_elevation(0.75), 0.0)
		and is_equal_approx(DayCycle.sun_elevation(0.5), 1.0), "lever à 0,25, midi à 0,5, coucher à 0,75")
	# Continu partout, y compris au passage d'un jour à l'autre.
	var samples := 4000
	var max_jump := 0.0
	var night := 0
	var full_day := 0
	var ambient_ok := true
	var dusk_max := 0.0
	var day_sky_without_sun := 0
	var moon_min_height := 1.0
	var direct_min := INF
	var max_up_dot := 0.0
	var sun_below_horizon := 0
	var prev := DayCycle.daylight(0.0)
	for i in range(1, 2 * samples + 1):
		var t := float(i) / samples
		var d := DayCycle.daylight(t)
		max_jump = maxf(max_jump, absf(d - prev))
		prev = d
		if i <= samples:
			night += 1 if d == 0.0 else 0
			full_day += 1 if d == 1.0 else 0
			var a := DayCycle.ambient_energy(t)
			ambient_ok = ambient_ok and a >= WS.NIGHT_AMBIENT and a <= WS.DAY_AMBIENT
			var sun := DayCycle.sun_energy(t)
			# La lune éclaire d'en haut dès qu'elle brille, crépuscule compris.
			var to_moon := DayCycle.moon_direction(t)
			if DayCycle.moon_energy(t) > 0.0:
				moon_min_height = minf(moon_min_height, to_moon.y)
			# Toujours une lumière directe : le soleil prend le relais de la lune.
			direct_min = minf(direct_min, sun / WS.SUN_ENERGY + DayCycle.moon_energy(t) / WS.MOON_ENERGY)
			max_up_dot = maxf(max_up_dot, maxf(absf(to_moon.dot(DayCycle.sky_up())),
				absf(DayCycle.sun_direction(t).dot(DayCycle.sky_up()))))
			# Ciel de plein jour seulement avec le soleil à pleine énergie.
			if d == 1.0 and sun < WS.SUN_ENERGY:
				day_sky_without_sun += 1
			# Jamais de soleil sous l'horizon (il éclairerait par en dessous).
			if DayCycle.sun_elevation(t) < 0.0 and sun > 0.0:
				sun_below_horizon += 1
			dusk_max = maxf(dusk_max, DayCycle.dusk_weight(t))
	check(max_jump < 0.02, "niveau de jour continu (plus grand saut : %.4f)" % max_jump)
	check(absf(DayCycle.daylight(0.99999) - DayCycle.daylight(1.00001)) < 1e-4
		and absf(DayCycle.sun_elevation(0.99999) - DayCycle.sun_elevation(1.00001)) < 1e-3, "continu de 1 à 0")
	var night_part := float(night) / samples
	check(night_part >= 0.30 and night_part <= 0.40, "nuit pleine : %.1f %% du cycle (30 à 40 %%)" % (night_part * 100.0))
	check(full_day > night, "le jour dure plus que la nuit (%d contre %d)" % [full_day, night])
	check(ambient_ok, "ambiance toujours entre NIGHT_AMBIENT et DAY_AMBIENT : la nuit reste claire")
	check(DayCycle.ambient_energy(0.0) == WS.NIGHT_AMBIENT and DayCycle.ambient_energy(0.5) == WS.DAY_AMBIENT,
		"ambiance de nuit et de jour")
	check(DayCycle.sun_energy(0.0) == 0.0 and DayCycle.sun_energy(0.5) == WS.SUN_ENERGY, "soleil : nuit 0, midi plein")
	check(day_sky_without_sun == 0, "plein jour (ciel, ambiance) seulement soleil levé (%d échantillons sans)" % day_sky_without_sun)
	check(sun_below_horizon == 0, "le soleil n'éclaire jamais de sous l'horizon (%d échantillons)" % sun_below_horizon)
	check(is_equal_approx(direct_min, 1.0), "toujours le soleil ou la lune : relais sans creux (%.3f)" % direct_min)
	check(moon_min_height > 0.35, "la lune éclaire toujours d'en haut (hauteur minimale %.2f)" % moon_min_height)
	check(max_up_dot < 0.99, "soleil et lune jamais parallèles au « haut » du ciel (%.3f)" % max_up_dot)
	check(DayCycle.sun_direction(0.5).y > 0.8 and DayCycle.sun_direction(0.0).y < -0.8
		and DayCycle.sun_direction(0.25).x > 0.99, "soleil : levé à l'est, haut à midi, sous l'horizon à minuit")
	check(DayCycle.sun_energy(0.24) == 0.0 and DayCycle.sun_energy(0.76) == 0.0, "soleil éteint juste avant le lever et après le coucher")
	check(DayCycle.moon_energy(0.0) == WS.MOON_ENERGY and DayCycle.moon_energy(0.5) == 0.0, "lune : seulement la nuit")
	# Nuit nocturne (fin du jalon 8) : lune et ambiance bleu-gris doux (pas de
	# bloc ni de Passeur bleu marine), couleurs un peu éteintes, plus sombre
	# que le jour, et les blocs qui brillent ressortent nettement sur la
	# lumière de la nuit (ambiance renforcée du style comprise).
	check(WS.MOON_COLOR.s <= WS.NIGHT_LIGHT_MAX_SATURATION and WS.NIGHT_AMBIENT_COLOR.s <= WS.NIGHT_LIGHT_MAX_SATURATION,
		"nuit : lune et ambiance bleu-gris doux (saturations %.2f, %.2f)" % [WS.MOON_COLOR.s, WS.NIGHT_AMBIENT_COLOR.s])
	check(WS.MOON_COLOR.b >= WS.MOON_COLOR.r and WS.NIGHT_AMBIENT_COLOR.b >= WS.NIGHT_AMBIENT_COLOR.r, "nuit : lumière froide")
	check(SkyController.night_saturation(0.0) == 1.0 and SkyController.night_saturation(1.0) == WS.NIGHT_SATURATION
		and WS.NIGHT_SATURATION > 0.5 and WS.NIGHT_SATURATION < 1.0, "nuit : couleurs un peu éteintes, jour intact")
	var night_light := WS.NIGHT_AMBIENT * WS.MIDPOLY_AMBIENT_FACTOR + WS.MOON_ENERGY
	var lights_stand_out := WS.NIGHT_AMBIENT < WS.DAY_AMBIENT
	for id in Blocks.light_sources():
		if Blocks.is_emissive(id):
			lights_stand_out = lights_stand_out and Blocks.light_of(id)["energy"] >= WS.NIGHT_LIGHT_CONTRAST * night_light
	check(lights_stand_out, "nuit : les lanternes éclairent nettement plus que la nuit, près d'elles (lumière de la nuit %.2f)"
		% night_light)
	# Le bloc lui-même et son halo (mid-poly) : plus clairs que le sol voisin
	# éclairé par la nuit seule.
	check(WS.MIDPOLY_LIGHT_NIGHT_ENERGY >= WS.NIGHT_EMISSION_CONTRAST * night_light
		and WS.MIDPOLY_LIGHT_NIGHT_ENERGY > WS.MIDPOLY_LIGHT_DAY_ENERGY and WS.NIGHT_EMISSION_CONTRAST > 1.0,
		"nuit : la lanterne luit plus que la nuit n'éclaire (émission %.2f, au moins %.2f)"
		% [WS.MIDPOLY_LIGHT_NIGHT_ENERGY, WS.NIGHT_EMISSION_CONTRAST * night_light])
	check(WS.HALO_STRENGTH >= WS.NIGHT_HALO_CONTRAST * night_light and WS.NIGHT_HALO_CONTRAST >= 1.0,
		"nuit : le halo des lanternes ressort (force %.2f, au moins %.2f)" % [WS.HALO_STRENGTH, WS.NIGHT_HALO_CONTRAST * night_light])
	check(DayCycle.dusk_weight(0.5) == 0.0 and DayCycle.dusk_weight(0.0) == 0.0 and dusk_max > 0.99,
		"crépuscule : seulement entre le jour et la nuit")
	check(DayCycle.clock_text(3.6) == "Jour 4, 14:24", "horloge : %s" % DayCycle.clock_text(3.6))
	check(DayCycle.clock_text(WS.NEW_WORLD_TIME) == "Jour 1, 07:12", "monde neuf : %s" % DayCycle.clock_text(WS.NEW_WORLD_TIME))
	check(DayCycle.clock_text(0.0) == "Jour 1, 00:00" and DayCycle.clock_text(0.99999) == "Jour 2, 00:00",
		"minuit (arrondi à la minute)")
	check(DayCycle.day_number(0.0) == 1 and DayCycle.day_number(2.5) == 3, "numéro du jour")
	check(DayCycle.sanitize(2) == 2.0 and DayCycle.sanitize(1.5) == 1.5, "heure valide gardée")
	for bad: Variant in ["midi", -0.1, NAN, INF, null, [1.0]]:
		check(DayCycle.sanitize(bad, 0.7) == 0.7, "heure invalide (%s) remplacée" % [bad])
	check(WS.DAY_LIGHT_FACTOR <= 1.0 and WS.LIGHT_HIDE_DAYLIGHT < 1.0 and WS.MAX_BLOCK_LIGHTS > 0, "réglages des lumières")


## Compteur de jours (jalon 8) : « Jour N · moment », et l'aube (carte de
## l'aube) franchie une seule fois même après un saut de plusieurs jours.
func _test_day_counter() -> void:
	var expected := [[0.0, "nuit"], [0.21, "nuit"], [0.22, "aube"], [0.29, "aube"], [0.30, "matin"],
		[0.45, "midi"], [0.55, "après-midi"], [0.70, "soir"], [0.79, "soir"], [0.80, "nuit"], [0.99, "nuit"],
		[3.30, "matin"], [7.80, "nuit"]]
	for e: Array in expected:
		check(DayCycle.moment_name(e[0]) == e[1], "moment à %.2f : « %s » (attendu « %s »)"
			% [e[0], DayCycle.moment_name(e[0]), e[1]])
	check(DayCycle.total_minutes(0.3) == 432 and DayCycle.total_minutes(-1.0) == 0,
		"minutes de jeu écoulées (le HUD ne refait la ligne du jour qu'à chaque minute)")
	check(DayCycle.day_line_text(3.6) == "Jour 4 · après-midi", "ligne du jour : %s" % DayCycle.day_line_text(3.6))
	check(DayCycle.day_line_text(WS.NEW_WORLD_TIME) == "Jour 1 · matin", "monde neuf : %s" % DayCycle.day_line_text(WS.NEW_WORLD_TIME))
	var prev := -1.0
	for m: Array in WS.DAY_MOMENTS:
		check(float(m[0]) > prev and float(m[0]) < 1.0, "seuils des moments croissants (%s)" % [m])
		prev = float(m[0])
	check(DayCycle.dawn_crossed(0.95, 1.3), "aube franchie (nuit -> matin)")
	check(DayCycle.dawn_crossed(2.24, 2.25), "aube franchie pile au lever")
	check(not DayCycle.dawn_crossed(2.25, 2.26), "juste après le lever : rien")
	check(not DayCycle.dawn_crossed(0.3, 0.9), "dans la journée : pas d'aube")
	check(not DayCycle.dawn_crossed(0.8, 1.2), "nuit, lever pas encore atteint : pas d'aube")
	check(DayCycle.dawn_crossed(0.5, 3.5), "saut de 3 jours : aube franchie (vrai une fois, pas trois)")
	check(not DayCycle.dawn_crossed(1.3, 0.95) and not DayCycle.dawn_crossed(1.3, 1.3), "l'heure qui recule ou reste : rien")
	# Une horloge qui avance par petits pas n'en voit qu'une par jour.
	var count := 0
	var t := 0.4
	while t < 3.4:
		var nt := t + 0.003
		if DayCycle.dawn_crossed(t, nt):
			count += 1
		t = nt
	check(count == 3, "trois aubes en trois jours (%d)" % count)
	check(DayIcon.arc_progress(0.25)[1] and is_equal_approx(DayIcon.arc_progress(0.5)[0], 0.5)
		and not DayIcon.arc_progress(0.0)[1] and is_equal_approx(DayIcon.arc_progress(0.0)[0], 0.5),
		"icône : soleil au milieu de l'arc à midi, lune au milieu à minuit")
	check(WS.DAWN_CARD_FADE_IN > 0.0 and WS.DAWN_CARD_HOLD > 0.0 and WS.DAWN_CARD_FADE_OUT > 0.0, "durées de la carte de l'aube")


## Règles du monde (jalon 8) : on stocke le préréglage ; ce qu'on ne connaît
## pas est gardé et réécrit tel quel, un préréglage inconnu s'applique comme
## Balade.
func _test_world_rules() -> void:
	var def := WorldRules.new()
	check(def.preset == WS.RULES_DEFAULT and WS.RULES_DEFAULT == WS.RULES_BALADE and def.free_flight(),
		"par défaut : Balade, vol libre permis")
	for v: Variant in [null, "balade", 3, [], {}]:
		var r := WorldRules.from_dict(v)
		check(r.preset == WS.RULES_BALADE and r.free_flight(), "règles absentes ou illisibles (%s) : Balade" % [v])
	var balade := WorldRules.from_dict({"preset": WS.RULES_BALADE, "overrides": {}})
	var voyage := WorldRules.from_dict({"preset": WS.RULES_VOYAGE, "overrides": {}})
	check(balade.free_flight() and balade.display_name() == "Balade" and balade.summary() == "vol libre permis",
		"Balade : vol libre permis")
	check(not voyage.free_flight() and voyage.display_name() == "Voyage" and voyage.summary() == "sans vol libre · forces",
		"Voyage : sans vol libre")
	check(voyage.value(WS.RULE_FREE_FLIGHT) == false and voyage.value("monmod:inconnu") == null, "valeurs du préréglage")
	check(WorldRules.with_preset(WS.RULES_VOYAGE).to_dict() == {"preset": WS.RULES_VOYAGE, "overrides": {}},
		"on stocke le préréglage, pas les valeurs")
	# Préréglage d'une version plus récente : gardé, appliqué comme Balade.
	var future := {"preset": "waystone:pelerinage", "overrides": {"waystone:appetite": 0.5, "monmod:x": [1, 2]},
		"waystone:notes": "plus tard"}
	var f := WorldRules.from_dict(future)
	check(f.preset == "waystone:pelerinage" and not f.is_known_preset() and f.free_flight(),
		"préréglage inconnu gardé, appliqué comme Balade")
	check(f.display_name() == "waystone:pelerinage", "nom affiché d'un préréglage inconnu : sa clé")
	# Lecture pour le menu (sans avertissement) : mêmes règles.
	var quiet := WorldRules.from_dict(future, false)
	check(quiet.preset == f.preset and quiet.to_dict() == f.to_dict(), "lecture sans avertissement : mêmes règles")
	check(JSON.stringify(f.to_dict(), "", true) == JSON.stringify(future, "", true),
		"préréglage, réglages et champs inconnus réécrits à l'identique (%s)" % JSON.stringify(f.to_dict()))
	# Réglage explicite : prime sur le préréglage ; valeur illisible ignorée.
	var o := WorldRules.from_dict({"preset": WS.RULES_VOYAGE, "overrides": {WS.RULE_FREE_FLIGHT: true}})
	check(o.free_flight(), "réglage explicite : prime sur le préréglage")
	var bad := WorldRules.from_dict({"preset": WS.RULES_VOYAGE, "overrides": {WS.RULE_FREE_FLIGHT: "oui"}})
	check(bad.free_flight() == true and bad.overrides[WS.RULE_FREE_FLIGHT] == "oui",
		"réglage illisible : valeur de Balade, gardé tel quel")
	# Réseau : préréglage et valeurs résolues.
	var net := voyage.to_network()
	check(net == {"preset": WS.RULES_VOYAGE, "values": {WS.RULE_FREE_FLIGHT: false, WS.RULE_WAYSTONES: true,
		WS.RULE_OFFERING_RANGE: [5, 8], WS.RULE_BODY: true, WS.RULE_APPETITE: true,
		WS.RULE_ANIMALS: true}}, "to_network (%s)" % [net])
	check(f.to_network()["values"][WS.RULE_FREE_FLIGHT] == true, "to_network d'un préréglage inconnu : valeurs de Balade")
	var back := WorldRules.from_network(net)
	check(back.preset == WS.RULES_VOYAGE and not back.free_flight() and back.display_name() == "Voyage",
		"règles reçues du serveur")
	var unknown_net := WorldRules.from_network({"preset": "waystone:pelerinage", "values": {WS.RULE_FREE_FLIGHT: false}})
	check(not unknown_net.free_flight(), "client : applique les valeurs résolues par le serveur, même d'un préréglage inconnu")
	check(WorldRules.from_network(null).free_flight() and WorldRules.from_network({}).preset == WS.RULES_BALADE,
		"rien reçu (hôte plus ancien) : Balade")
	check(WS.RULES_PRESETS.has(WS.RULES_BALADE) and WS.RULES_PRESETS.has(WS.RULES_VOYAGE)
		and WS.RULES_BALADE.begins_with("waystone:") and WS.RULE_FREE_FLIGHT.begins_with("waystone:"),
		"clés texte avec espace de noms")
	# Pierres de chemin (jalon 9) : accesseurs typés ; un override mal typé
	# compte comme le préréglage, la plage est toujours dans [4, 8].
	check(balade.waystones_enabled() and voyage.waystones_enabled() and f.waystones_enabled(),
		"pierres de chemin : permises en Balade, en Voyage et pour un préréglage inconnu")
	check(balade.offering_range() == Vector2i(4, 6) and voyage.offering_range() == Vector2i(5, 8)
		and f.offering_range() == Vector2i(4, 6), "offrande : 4 à 6 en Balade, 5 à 8 en Voyage, Balade sinon")
	var no_stones := WorldRules.from_dict({"preset": WS.RULES_VOYAGE, "overrides": {WS.RULE_WAYSTONES: false}})
	check(not no_stones.waystones_enabled() and no_stones.to_network()["values"][WS.RULE_WAYSTONES] == false,
		"override faux : monde sans pierres")
	for bad_v: Variant in ["non", 0, 1, null, [true]]:
		var rb := WorldRules.from_dict({"preset": WS.RULES_VOYAGE, "overrides": {WS.RULE_WAYSTONES: bad_v}})
		check(rb.waystones_enabled() and rb.overrides[WS.RULE_WAYSTONES] == bad_v,
			"pierres : override mal typé (%s) = préréglage, gardé tel quel" % [bad_v])
	var ranges := [
		[[5.0, 7.0], WS.RULES_BALADE, Vector2i(5, 7), "nombres relus du JSON"],
		[[6, 6], WS.RULES_BALADE, Vector2i(6, 6), "plage d'un seul point"],
		[[7, 5], WS.RULES_VOYAGE, Vector2i(5, 8), "min > max : préréglage"],
		[[4.5, 6], WS.RULES_BALADE, Vector2i(4, 6), "nombre non entier : préréglage"],
		["4-6", WS.RULES_VOYAGE, Vector2i(5, 8), "texte : préréglage"],
		[[4, 6, 8], WS.RULES_BALADE, Vector2i(4, 6), "trois valeurs : préréglage"],
		[[1, 20], WS.RULES_BALADE, Vector2i(4, 8), "bornée à [4, 8]"],
		[[1, 2], WS.RULES_BALADE, Vector2i(4, 4), "jamais sous 4"],
		[[12, 40], WS.RULES_BALADE, Vector2i(8, 8), "jamais au-dessus de 8"],
		[{"min": 4}, "waystone:pelerinage", Vector2i(4, 6), "préréglage inconnu : Balade"],
	]
	for e: Array in ranges:
		var rr := WorldRules.from_dict({"preset": e[1], "overrides": {WS.RULE_OFFERING_RANGE: e[0]}}, false)
		check(rr.offering_range() == e[2], "offrande %s (%s) : %s au lieu de %s" % [e[3], e[0], rr.offering_range(), e[2]])
	var net_range: Variant = WorldRules.from_dict({"preset": WS.RULES_BALADE,
		"overrides": {WS.RULE_OFFERING_RANGE: [1, 20]}}).to_network()["values"][WS.RULE_OFFERING_RANGE]
	check(net_range == [4, 8], "réseau : plage résolue et bornée (%s)" % [net_range])
	check(WS.RULE_WAYSTONES.begins_with("waystone:") and WS.RULE_OFFERING_RANGE.begins_with("waystone:")
		and WS.RULE_WAYSTONE_TRAVEL.begins_with("waystone:") and not WS.RULES_PRESETS[WS.RULES_BALADE].has(WS.RULE_WAYSTONE_TRAVEL),
		"réglages des pierres : clés texte ; le voyage entre pierres est réservé, sans valeur")
	check(WS.VOYAGE_MAX_HORIZONTAL_SPEED > WS.PLAYER_SPRINT_SPEED
		and WS.VOYAGE_MAX_HORIZONTAL_SPEED < WS.PLAYER_FLY_SPEED, "bride : entre la course et le vol")
	check(WS.PROTOCOL_VERSION >= 13, "version du protocole : au moins 13 (règles du monde)")


## world.json : un monde sans règles est en Balade ; un monde Voyage est
## relu Voyage ; le préréglage passé à load_or_create ne change pas un monde
## existant ; le menu lit les règles sans charger le monde.
func _test_world_rules_save() -> void:
	_cleanup_test_world()
	var s := WorldSave.load_or_create(TEST_WORLD, 5)
	check(s != null and s.rules.preset == WS.RULES_BALADE, "nouveau monde par défaut : Balade")
	check(WorldSave.stored_rules(TEST_WORLD + "_absent") == null, "règles d'un monde absent : null")
	# Monde d'avant les règles (pas de champ « rules ») : Balade.
	var path := s.get_dir().path_join("world.json")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(d.get("rules") == {"preset": WS.RULES_BALADE, "overrides": {}}, "règles écrites dans world.json (%s)" % [d.get("rules")])
	d.erase("rules")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	check(WorldSave.stored_rules(TEST_WORLD).preset == WS.RULES_BALADE, "menu : monde sans règles = Balade")
	var old := WorldSave.load_or_create(TEST_WORLD, 5, WS.RULES_VOYAGE)
	check(old != null and old.rules.preset == WS.RULES_BALADE and old.rules.free_flight(),
		"monde existant sans règles : Balade, même si Voyage est demandé")
	_cleanup_test_world()
	# Monde Voyage : aller-retour.
	var v := WorldSave.load_or_create(TEST_WORLD, 5, WS.RULES_VOYAGE)
	check(v != null and v.rules.preset == WS.RULES_VOYAGE and not v.rules.free_flight(), "nouveau monde Voyage")
	check(WorldSave.stored_rules(TEST_WORLD).preset == WS.RULES_VOYAGE, "menu : règles lues sans charger le monde")
	var again := WorldSave.load_or_create(TEST_WORLD, 5, WS.RULES_BALADE)
	check(again.rules.preset == WS.RULES_VOYAGE, "rechargé Voyage (le préréglage demandé est ignoré)")
	var text := FileAccess.get_file_as_string(path)
	var d2: Dictionary = JSON.parse_string(text)
	check(d2["rules"] == {"preset": WS.RULES_VOYAGE, "overrides": {}}, "world.json : préréglage seul (%s)" % [d2["rules"]])
	# Préréglage inconnu (version plus récente) : relu, réécrit tel quel.
	d2["rules"] = {"preset": "waystone:pelerinage", "overrides": {"monmod:x": 1}}
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d2))
	f.close()
	var newer := WorldSave.load_or_create(TEST_WORLD, 5)
	check(newer.rules.preset == "waystone:pelerinage" and newer.rules.free_flight(), "préréglage inconnu : Balade appliquée")
	var d3: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(d3["rules"]["preset"] == "waystone:pelerinage" and d3["rules"]["overrides"].has("monmod:x"),
		"préréglage inconnu réécrit tel quel (%s)" % [d3["rules"]])
	_cleanup_test_world()


## Garde-fou du serveur (jalon 8) : sans vol libre, à pied, la vitesse
## horizontale acceptée est bridée à WS.VOYAGE_MAX_HORIZONTAL_SPEED ; les
## chutes, les passagers et le barreur ne le sont pas ; Balade inchangé.
func _test_voyage_speed_guard() -> void:
	var voyage := WorldRules.with_preset(WS.RULES_VOYAGE)
	var balade := WorldRules.with_preset(WS.RULES_BALADE)
	var proof := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
	var step_ms := int(1000.0 / WS.POSITION_REPORT_RATE)
	var seconds := 3
	var steps := seconds * int(WS.POSITION_REPORT_RATE)
	# Avance de `speed` blocs/s (horizontal) et `fall` blocs/s (vers le bas)
	# pendant `seconds` ; renvoie [distance horizontale acceptée, chute
	# acceptée, toutes les positions acceptées].
	var run := func(rules: WorldRules, speed: float, fall: float, raft: int, helm: bool) -> Array:
		var p := ServerPlayer.new(2, "Garde", proof)
		var start := Vector3(500, 120, 500)
		p.position = start
		p.raft_id = raft
		p.start_tracking(1000)
		var all_ok := true
		for i in range(1, steps + 1):
			var target := start + Vector3(speed, -fall, 0.0) * (i * step_ms / 1000.0)
			all_ok = p.accept_reported_position(target, 1000 + i * step_ms, rules, helm) and all_ok
		return [p.position.x - start.x, start.y - p.position.y, all_ok]
	var fly: Array = run.call(voyage, WS.PLAYER_FLY_SPEED, 0.0, 0, false)
	check(not fly[2] and fly[0] <= WS.VOYAGE_MAX_HORIZONTAL_SPEED * seconds + 0.01,
		"Voyage : vol à 18 blocs/s bridé (%.1f blocs en %d s)" % [fly[0], seconds])
	check(fly[0] >= WS.VOYAGE_MAX_HORIZONTAL_SPEED * seconds * 0.9, "bridé, pas bloqué (%.1f blocs)" % fly[0])
	var sprint: Array = run.call(voyage, WS.PLAYER_SPRINT_SPEED, 0.0, 0, false)
	check(sprint[2] and is_equal_approx(sprint[0], WS.PLAYER_SPRINT_SPEED * seconds), "Voyage : la course est acceptée")
	var fall: Array = run.call(voyage, WS.PLAYER_WALK_SPEED, 40.0 / seconds, 0, false)
	check(fall[2] and is_equal_approx(fall[1], 40.0), "Voyage : chute de 40 blocs acceptée (%.1f)" % fall[1])
	var straight_down: Array = run.call(voyage, 0.0, 40.0, 0, false)
	check(straight_down[2], "Voyage : chute rapide verticale jamais bridée par la règle")
	var passenger: Array = run.call(voyage, WS.PLAYER_FLY_SPEED, 0.0, 7, false)
	check(passenger[2] and is_equal_approx(passenger[0], WS.PLAYER_FLY_SPEED * seconds), "Voyage : passager non bridé")
	var helm: Array = run.call(voyage, WS.PLAYER_FLY_SPEED, 0.0, 0, true)
	check(helm[2] and is_equal_approx(helm[0], WS.PLAYER_FLY_SPEED * seconds), "Voyage : barreur non bridé")
	var free: Array = run.call(balade, WS.PLAYER_FLY_SPEED, 0.0, 0, false)
	check(free[2] and is_equal_approx(free[0], WS.PLAYER_FLY_SPEED * seconds), "Balade : vol inchangé")
	var no_rules: Array = run.call(null, WS.PLAYER_FLY_SPEED, 0.0, 0, false)
	check(no_rules[2], "sans règles (appel d'avant le jalon 8) : inchangé")
	# Téléportation (H, entrée) : start_tracking remet la réserve à zéro.
	var p := ServerPlayer.new(3, "Retour", proof)
	p.position = Vector3(100, 70, 100)
	p.start_tracking(0)
	p.accept_reported_position(Vector3(100, 70, 100), 5000, voyage) # réserve pleine
	p.position = Vector3(300, 70, 300) # replacé par le serveur (H)
	p.start_tracking(5000)
	check(not p.accept_reported_position(Vector3(305, 70, 300), 5000, voyage) and p.position.x == 300.0,
		"après start_tracking : pas de reliquat de réserve")
	check(p.accept_reported_position(Vector3(300.5, 70, 300), 5100, voyage), "puis on repart à pied")


## F (vol libre) : refusé sans vol libre, avec un message ; permis en Balade.
func _test_flight_refused() -> void:
	var player: Player = load("res://client/player.tscn").instantiate()
	var messages: Array[String] = []
	player.notice_requested.connect(func(t: String) -> void: messages.append(t))
	check(player.rules.free_flight(), "joueur : Balade tant que les règles ne sont pas reçues")
	check(player.toggle_fly() and player.flying and player.toggle_fly() and not player.flying,
		"Balade : F active puis coupe le vol")
	player.flying = true
	player.set_rules(WorldRules.with_preset(WS.RULES_VOYAGE))
	check(not player.flying, "règles Voyage reçues : on se pose")
	check(not player.toggle_fly() and not player.flying, "Voyage : F refusé, le joueur reste au sol")
	check(messages.size() == 1 and messages[0] == "Le vol libre n'est pas permis dans ce monde (règles : Voyage).",
		"Voyage : message (%s)" % [messages])
	player.toggle_fly()
	check(messages.size() == 1 and not player.flying, "pas un message par appui répété")
	player.set_rules(WorldRules.with_preset(WS.RULES_BALADE))
	check(player.toggle_fly() and player.flying, "Balade : F permis de nouveau")
	player.free()


## Les sources de lumière sont toujours posées par des joueurs : le relief
## (dessus, sous-sol, arbres, charbon) n'en génère jamais. Elles sont donc
## toutes dans les modifications, où BlockLights les cherche.
func _test_light_sources() -> void:
	check(Blocks.light_sources() == ([Blocks.TOTEM, Blocks.LANTERN, Blocks.CAMPFIRE, Blocks.WAYSTONE_LIT,
		Blocks.MOTHER_LIT] as Array[int]),
		"sources : totem, lanterne, feu de camp, pierre rallumée, Pierre-Mère embrasée (%s)" % [Blocks.light_sources()])
	for id in Blocks.light_sources():
		var light := Blocks.light_of(id)
		check(light["energy"] > 0.0 and light["range"] > 0.0, "%s : énergie et portée" % Blocks.get_display_name(id))
		check(Biomes.biome_of_resource(id) == -1, "%s : ressource d'aucun biome" % Blocks.get_display_name(id))
	var shape := WorldShape.new(TEST_SEED)
	var generated := 0
	var step := WS.WORLD_SIZE / 48
	for gx in 48:
		for gz in 48:
			var x := gx * step + 7
			var z := gz * step + 3
			var h := shape.surface_height(x, z)
			for y in range(maxi(0, h - WS.ORE_MAX_DEPTH - 2), mini(WS.WORLD_HEIGHT, WS.FEATURE_MAX_Y)):
				if Blocks.light_sources().has(shape.block_at(x, y, z)):
					generated += 1
	check(generated == 0, "aucune source de lumière dans le relief généré (%d)" % generated)


func _test_inventory() -> void:
	var inv := Inventory.new()
	check(inv.is_empty() and not inv.has(Blocks.DIRT), "vide au départ")
	check(inv.add(Blocks.DIRT, 3) == 3 and inv.get_count(Blocks.DIRT) == 3, "ajout")
	check(inv.add(Blocks.WATER) == 0 and inv.add(Blocks.AIR) == 0, "eau et air non stockables")
	check(not inv.remove(Blocks.DIRT, 4) and inv.get_count(Blocks.DIRT) == 3, "retrait refusé si pas assez")
	check(inv.remove(Blocks.DIRT, 3) and not inv.has(Blocks.DIRT) and inv.is_empty(), "retrait")
	inv.add(Blocks.STONE, WS.STACK_MAX + 50)
	check(inv.get_count(Blocks.STONE) == WS.STACK_MAX, "plafond STACK_MAX")
	var copy := Inventory.new()
	copy.load_dict(JSON.parse_string(JSON.stringify(inv.to_save())))
	check(copy.get_count(Blocks.STONE) == WS.STACK_MAX, "aller-retour JSON")
	check(not copy.can_add(Blocks.STONE) and copy.can_add(Blocks.DIRT, 5) and not copy.can_add(Blocks.WATER), "can_add")
	copy.load_dict({"999": 5, "abc": 2, str(Blocks.SAND): -3, str(Blocks.WATER): 4})
	check(copy.is_empty(), "données invalides ignorées")
	check(copy.to_save() == {"999": 5, "abc": 2}, "mais les clés inconnues sont gardées telles quelles (%s)" % copy.to_save())


# --- Objets qui ne sont pas des blocs, glanage (jalon 10) --------------------------------

func _test_items_content() -> void:
	var warnings: Array = []
	var reg := Items.load_path(WS.ITEMS_CONTENT_PATH, warnings)
	check(warnings.is_empty() and reg.size() == 13, "items.json : 13 objets, aucun avertissement (%d, %s)" % [reg.size(), warnings])
	check(Items.registry() == reg and Items.registry().is_read_only(), "registre du jeu : le même, figé")
	var ok := true
	for key: String in reg:
		var d: Dictionary = reg[key]
		var fine: bool = Animals.is_namespaced(key) and Blocks.id_of(key) < 0 and WS.ITEM_KINDS.has(d["kind"]) \
			and (int(d["food"]) > 0) == (d["kind"] == WS.ITEM_KIND_FOOD) and WS.ITEM_ICON_SHAPES.has(d["icon"]["shape"]) \
			and d["icon"]["shape"] != WS.ITEM_ICON_DEFAULT
		if d["kind"] == WS.ITEM_KIND_TOOL:
			fine = fine and d["max"] == 1 and WS.TOOL_EFFECTS.has(d["tool"].get("effect")) \
				and Animals.is_namespaced(d["tool"]["family"]) and int(d["tool"]["extra"]) > 0 \
				and not str(d["one"]).begins_with("«")
		else:
			fine = fine and d["max"] == WS.STACK_MAX and d["tool"].is_empty()
		if not fine:
			ok = false
			printerr("    objet %s mal décrit : %s" % [key, d])
	check(ok, "objets : clé avec espace de noms qui n'est pas celle d'un bloc, sorte, nourriture, outils, icône")
	check(Items.food_value("waystone:berries") == 1 and Items.food_value("waystone:berry_tart") == 6
		and Items.food_value("waystone:feather") == 0 and Items.food_value("waystone:axe") == 0, "crans d'appétit")
	# Ce que les bêtes donnent et aiment existe.
	var known := true
	for species: String in Animals.registry():
		var a: Dictionary = Animals.registry()[species]
		var gift: Dictionary = a.get("gift", {})
		if not gift.is_empty():
			known = known and Items.is_known(str(gift["item"]))
		for liked: Variant in a.get("likes", []):
			known = known and Items.is_known(str(liked))
	check(known, "présents et goûts des bêtes : des objets connus")

	# Fichier abîmé ou d'un pack : ignoré ou ramené à un défaut, avec un avertissement.
	warnings = []
	check(Items.parse("{", warnings).is_empty() and Items.parse("", warnings).is_empty()
		and Items.parse("{\"items\": 3}", warnings).is_empty() and warnings.size() == 3, "fichier illisible : rien, un avertissement chacun")
	warnings = []
	reg = Items.parse(JSON.stringify({"items": {"waystone:stone": {"name": "Faux bloc"}, "sans_espace": {}, "pack:rien": 4,
		"pack:sucre": {"name": "Sucre", "kind": "waystone:magie", "food": 5, "icon": {"shape": "pack:cristal", "color": "bleu"}},
		"pack:miel": {"kind": "food", "food": 900, "max": 0}, "pack:pain": {"kind": "food"},
		"pack:rabot": {"name": "Rabot", "kind": "tool", "max": 1, "tool": {"family": "waystone:wood", "effect": "pack:vol"}}}}, "", false), warnings)
	check(reg.keys() == ["pack:sucre", "pack:miel", "pack:pain", "pack:rabot"], "clé de bloc, sans espace de noms, illisible : ignorées (%s)" % [reg.keys()])
	check(Items.kind("pack:sucre", reg) == WS.ITEM_KIND_DEFAULT and Items.food_value("pack:sucre", reg) == 0
		and reg["pack:sucre"]["icon"]["shape"] == WS.ITEM_ICON_DEFAULT, "sorte et forme d'icône inconnues : matière, bourse")
	check(Items.food_value("pack:miel", reg) == WS.ITEM_FOOD_MAX and Items.max_of("pack:miel", reg) == 1
		and Items.food_value("pack:pain", reg) == 1, "nombres ramenés dans leurs bornes")
	check(Items.tool_of("pack:rabot", reg).is_empty() and Items.kind("pack:rabot", reg) == WS.ITEM_KIND_TOOL
		and warnings.any(func(w: String) -> bool: return w.contains("pack:vol")), "effet d'outil inconnu : aucun effet, un avertissement")
	check(warnings.size() == 9, "un avertissement par défaut trouvé (%s)" % [warnings])
	check(not Items.is_known("pack:absent") and Items.display_name("pack:absent") != "" and Items.max_of("pack:absent") == WS.STACK_MAX,
		"objet inconnu : une définition neutre, pas d'erreur")

	# Entrées : un id et une clé ne sont jamais la même chose.
	check(Items.same_entry(3, 3) and Items.same_entry("waystone:egg", "waystone:egg") and not Items.same_entry(3, "3")
		and not Items.same_entry("waystone:stone", Blocks.STONE), "same_entry")
	check(Items.entry_name(Blocks.STONE) == "Pierre" and Items.entry_name("waystone:egg") == "Œuf"
		and Items.entry_save_key(Blocks.STONE) == "waystone:stone" and Items.entry_save_key("waystone:egg") == "waystone:egg", "nom et clé d'une entrée")
	check(Items.same_entry(Items.entry_of_saved("1"), 1) and Items.same_entry(Items.entry_of_saved("waystone:stone"), Blocks.STONE)
		and Items.same_entry(Items.entry_of_saved("waystone:egg"), "waystone:egg") and Items.entry_of_saved("pack:absent") == null,
		"entry_of_saved : id, clé de bloc, clé d'objet, inconnue")

	# Nourriture qui comble un creux sans gaspiller.
	var inv := Inventory.new()
	check(Items.best_food(inv, 3) == "", "rien à manger")
	inv.add_item("waystone:berry_tart")
	inv.add_item("waystone:berries", 2)
	inv.add_item("waystone:feather", 4)
	check(Items.best_food(inv, 1) == "waystone:berries" and Items.best_food(inv, 5) == "waystone:berries"
		and Items.best_food(inv, 7) == "waystone:berry_tart" and Items.best_food(inv, 0) == "",
		"creux de 1 : une baie ; de 7 : la tourte ; aucun : rien")
	inv.remove_item("waystone:berries", 2)
	check(Items.best_food(inv, 1) == "waystone:berry_tart", "rien d'autre : la tourte, même pour un petit creux")
	inv.remove_item("waystone:berry_tart")
	check(Items.best_food(inv, 5) == "", "une plume ne se mange pas")


func _test_item_inventory() -> void:
	var inv := Inventory.new()
	var changes := [0]
	inv.changed.connect(func() -> void: changes[0] += 1)
	check(inv.add_item("waystone:berries", 3) == 3 and inv.get_item("waystone:berries") == 3 and inv.has_item("waystone:berries", 3)
		and not inv.is_empty() and changes[0] == 1, "ajout d'un objet")
	check(inv.add_item("pack:absent") == 0 and inv.add_item("waystone:stone") == 0 and inv.add_item("waystone:egg", 0) == 0
		and not inv.can_add_item("pack:absent"), "objet inconnu, clé de bloc, nombre nul : rien")
	check(not inv.remove_item("waystone:berries", 4) and not inv.remove_item("waystone:egg") and inv.get_item("waystone:berries") == 3,
		"retrait refusé s'il n'y en a pas assez")
	check(inv.add_item("waystone:axe", 3) == 1 and not inv.can_add_item("waystone:axe") and inv.add_item("waystone:axe") == 0,
		"un outil : un seul exemplaire")
	inv.add_item("waystone:seeds", WS.STACK_MAX + 5)
	check(inv.get_item("waystone:seeds") == WS.STACK_MAX, "plafond STACK_MAX")
	inv.remove_item("waystone:seeds", WS.STACK_MAX - 2)
	# Blocs et objets par « entrée ».
	check(inv.add_entry(Blocks.STONE, 12) == 12 and inv.add_entry("waystone:egg") == 1 and inv.count_of(Blocks.STONE) == 12
		and inv.count_of("waystone:egg") == 1 and inv.remove_entry("waystone:egg") and inv.remove_entry(Blocks.STONE, 2)
		and inv.can_add_entry(Blocks.STONE) and inv.can_add_entry("waystone:egg"), "add_entry, count_of, remove_entry : l'un ou l'autre")
	check(inv.item_keys() == ["waystone:berries", "waystone:seeds", "waystone:axe"], "objets possédés, dans l'ordre du registre (%s)" % [inv.item_keys()])
	# Sauvegarde : un seul dictionnaire par clé ; réseau : blocs par id, objets par clé.
	var saved := inv.to_save()
	check(saved == {"waystone:stone": 10, "waystone:berries": 3, "waystone:seeds": 2, "waystone:axe": 1}, "sauvegarde mêlée (%s)" % saved)
	check(inv.to_network() == {str(Blocks.STONE): 10, "waystone:berries": 3, "waystone:seeds": 2, "waystone:axe": 1}, "réseau (%s)" % inv.to_network())
	var copy := Inventory.new()
	copy.load_dict(JSON.parse_string(JSON.stringify(saved)))
	check(copy.to_save() == saved, "relue à l'identique (JSON)")
	var client := Inventory.new()
	client.load_dict(inv.to_network())
	check(client.to_save() == saved, "aller-retour par le réseau")
	# Objet inconnu, nombres absurdes, trop d'outils (réglé autrement ailleurs).
	copy.load_dict({"waystone:berries": 2.0, "pack:sucre": 4.0, "pack:lettre": {"texte": "a"}, "waystone:egg": -3, "waystone:seeds": 0,
		"waystone:axe": 2})
	check(copy.to_save() == {"waystone:berries": 2, "pack:sucre": 4, "pack:lettre": {"texte": "a"}, "waystone:axe": 2}
		and copy.to_network() == {"waystone:berries": 2, "waystone:axe": 2}, "objets inconnus gardés tels quels, jamais envoyés (%s)" % copy.to_save())
	check(not copy.can_add_item("waystone:axe") and copy.add_item("waystone:axe") == 0 and copy.get_item("waystone:axe") == 2, "un de trop : gardé, jamais un de plus")
	# Une version qui ne connaît aucun objet garde tout et le réécrit.
	var bare := Inventory.new()
	bare.items_registry = {}
	bare.load_dict(JSON.parse_string(JSON.stringify(saved)))
	check(bare.get_count(Blocks.STONE) == 10 and bare.item_keys().is_empty() and bare.add_item("waystone:berries") == 0
		and bare.get_unknown().size() == 3 and bare.to_save() == saved, "registre vide : objets gardés et réécrits à l'identique (%s)" % bare.to_save())
	bare.load_dict({"waystone:berries": 3})
	check(bare.is_empty(), "rien de connu : sac vide")
	# Fichier du joueur complet.
	var p := ServerPlayer.new(4, "Glaneuse", "")
	p.inventory.load_dict(saved)
	var again := ServerPlayer.new(5, "Glaneuse", "")
	again.load_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	check(again.inventory.to_save() == saved, "objets relus du fichier du joueur")


## Une clé connue (objet ou bloc) dont la valeur n'est pas un nombre vient
## d'une version plus récente : gardée et réécrite telle quelle, comme une clé
## inconnue, et jamais écrasée par ce qu'on gagne ensuite.
func _test_item_unreadable_value() -> void:
	var newer := {"waystone:axe": {"n": 1, "wear": 12}, "waystone:feather": "x", "waystone:berries": 2,
		"waystone:stone": {"n": 5}, "pack:axe": {"n": 1, "wear": 3}}
	var p := ServerPlayer.new(4, "Outilleuse", "")
	p.load_dict(JSON.parse_string(JSON.stringify({"nickname": "Outilleuse", "inventory": newer})))
	var inv := p.inventory
	check(inv.to_save() == newer and inv.to_network() == {"waystone:berries": 2} and inv.item_keys() == ["waystone:berries"],
		"valeurs illisibles gardées telles quelles, ni montrées ni envoyées (%s)" % inv.to_save())
	check((p.to_dict()["inventory"] as Dictionary) == newer, "réécrites à l'identique dans le fichier du joueur")
	# Rien ne prend leur place : ni la fabrication, ni ce qu'on gagne.
	var axe := {"key": "essai", "in": {"waystone:berries": 1}, "out": "waystone:axe", "n": 1, "station": Recipes.STATION_NONE}
	check(Recipes.refusal(inv, axe, 1, true) == "tu as déjà une hache" and not Recipes.apply(inv, axe, 1),
		"hache illisible : « %s »" % Recipes.refusal(inv, axe, 1, true))
	check(not inv.can_add_item("waystone:feather") and inv.add_item("waystone:feather", 3) == 0 and inv.to_save() == newer,
		"plume illisible : on n'en gagne pas d'autres (%s)" % inv.to_save())
	# Un bloc se ramasse toujours : son compte s'écrit alors par son id.
	check(inv.can_add(Blocks.STONE) and inv.add(Blocks.STONE, 7) == 7, "pierre ramassée malgré la valeur illisible")
	var again := Inventory.new()
	again.load_dict(JSON.parse_string(JSON.stringify(inv.to_save())))
	check(again.get_count(Blocks.STONE) == 7 and again.to_save() == inv.to_save()
		and again.to_save()["waystone:stone"] == {"n": 5}, "les deux relus et réécrits (%s)" % again.to_save())
	# Contenu remplacé (reçu du serveur, partie suivante) : plus rien de gardé.
	inv.load_dict({"waystone:feather": 1})
	check(inv.can_add_item("waystone:feather") and inv.to_save() == {"waystone:feather": 1}, "nouveau contenu : rien ne reste de l'ancien")


func _test_item_recipes() -> void:
	var tart := Recipes.find("berry_tart")
	var inv := Inventory.new()
	inv.add_item("waystone:berries", 4)
	check(Recipes.refusal(inv, tart, 1, true) == "il manque : 1 Œuf", "« %s »" % Recipes.refusal(inv, tart, 1, true))
	check(Recipes.refusal(inv, tart, 1, false) == "il faut être près d'un feu de camp", "loin du feu : refusé d'abord")
	check(not Recipes.apply(inv, tart, 1) and inv.to_save() == {"waystone:berries": 4}, "refusé : rien ne change")
	inv.add_item("waystone:egg", 2)
	check(Recipes.apply(inv, tart, 1) and inv.to_save() == {"waystone:egg": 1, "waystone:berry_tart": 1}, "tourte faite (%s)" % inv.to_save())
	check(Recipes.get_display_name(tart) == "Tourte aux baies", "nom du résultat")
	# Blocs et objets mêlés (l'étape 10 en aura de vraies), exemplaire unique.
	var axe := {"key": "essai", "in": {Blocks.PLANKS: 2, "waystone:shed_antler": 1}, "out": "waystone:axe", "n": 1, "station": Recipes.STATION_BENCH}
	inv.load_dict({})
	inv.add(Blocks.PLANKS, 6)
	check(Recipes.refusal(inv, axe, 1, true) == "il manque : 1 Bois de mue", "ingrédients mêlés : l'objet manque")
	inv.add_item("waystone:shed_antler", 3)
	check(Recipes.refusal(inv, axe, 2, true) == Recipes.REFUSAL_SINGLE and Recipes.apply(inv, axe, 1), "un outil à la fois")
	check(inv.to_save() == {"waystone:planks": 4, "waystone:shed_antler": 2, "waystone:axe": 1}, "ingrédients mêlés retirés (%s)" % inv.to_save())
	check(Recipes.refusal(inv, axe, 1, true) == "tu as déjà une hache" and not Recipes.apply(inv, axe, 1)
		and inv.get_item("waystone:shed_antler") == 2, "« %s », rien de perdu" % Recipes.refusal(inv, axe, 1, true))
	check(Recipes.refusal(inv, {"key": "essai", "in": {Blocks.PLANKS: 1}, "out": Blocks.SAND, "n": 1, "station": "pack:four"}, 1, false)
		== "il faut être %s" % Recipes.STATION_NEAR_UNKNOWN, "poste d'un pack absent : refusé, sans erreur")
	check(Recipes.makes("waystone:baked_egg") and Recipes.makes(Blocks.PLANKS) and not Recipes.makes("waystone:berries")
		and not Recipes.makes(Blocks.STONE) and Recipes.ingredient_count(tart, "waystone:berries") == 4
		and Recipes.ingredient_count(tart, Blocks.STONE) == 0, "makes, ingredient_count")
	# Carnet : matières (rien ne les fabrique) et recettes.
	check(Journal.is_material("waystone:berries") and Journal.is_material("waystone:egg") and Journal.is_material("waystone:fleece")
		and not Journal.is_material("waystone:baked_egg") and not Journal.is_material("waystone:axe")
		and not Journal.is_material("pack:absent"), "matières du carnet : ni plat cuisiné, ni outil, ni inconnu")
	check(Journal.recipe_key("berry_tart") == "waystone:berry_tart", "savoir-faire : la clé de la recette")


func _test_glean() -> void:
	# Réglage des blocs : objet connu, chances entre 0 et 1000.
	var settings := {}
	for id in Blocks.COUNT:
		var g := Blocks.glean_of(id)
		if not g.is_empty():
			settings[id] = g
			check(Items.is_known(g["item"]) and int(g["per_mille"]) > 0 and int(g["per_mille"]) < WS.GLEAN_PER_MILLE_MAX
				and Blocks.is_breakable(id), "%s : réglage glean" % Blocks.get_display_name(id))
	check(settings.keys() == [Blocks.GRASS, Blocks.LEAVES, Blocks.MUD], "herbe, feuillage et boue se glanent (%s)" % [settings.keys()])
	check(Glean.sources_text("waystone:berries") == "feuillage" and Glean.sources("waystone:egg").is_empty(), "où ça se glane")
	# Tirage pur : le même partout, ~12 % du feuillage, sans motif évident.
	var hits := {}
	var same := true
	for i in 10000:
		var pos := Vector3i(300 + i % 100, 60 + i % 7, 900 + i / 100)
		var item := Glean.item_at(TEST_SEED, Blocks.LEAVES, pos)
		same = same and item == Glean.item_at(TEST_SEED, Blocks.LEAVES, pos)
		if not item.is_empty():
			hits[pos] = item
	check(same and hits.values().all(func(v: String) -> bool: return v == "waystone:berries"), "même position, même résultat")
	check(absf(hits.size() / 10000.0 - 0.12) < 0.02, "feuillage : %.1f %% de baies" % (hits.size() / 100.0))
	var elsewhere := 0
	var above := 0
	for pos: Vector3i in hits:
		elsewhere += int(Glean.item_at(TEST_SEED + 1, Blocks.LEAVES, pos) != "")
		above += int(Glean.item_at(TEST_SEED, Blocks.LEAVES, pos + Vector3i.UP) != "")
	check(elsewhere < hits.size() / 4 and above < hits.size() / 4, "autre seed ou bloc d'au-dessus : un autre tirage (%d, %d sur %d)"
		% [elsewhere, above, hits.size()])
	check(Glean.item_at(TEST_SEED, Blocks.STONE, hits.keys()[0]) == "", "la pierre ne cache rien")

	# Le serveur : une fois par position et par jour, plafond, sac plein.
	var spots: Array = hits.keys()
	check(spots.size() > WS.GLEAN_DAILY_MAX + 4, "assez de feuillages à baies pour la suite")
	var g := Gleaner.new()
	var p := ServerPlayer.new(5, "Zoe", "")
	var other := ServerPlayer.new(6, "Tom", "")
	check(p.glean == null and not p.to_dict().has("glean"), "rien glané : aucun champ dans le fichier")
	check(g.glean(p, TEST_SEED, Blocks.LEAVES, spots[0], 3) == "waystone:berries" and p.inventory.get_item("waystone:berries") == 1
		and p.glean == {"day": 3, "n": 1}, "une baie, comptée (%s)" % [p.glean])
	check(g.glean(p, TEST_SEED, Blocks.LEAVES, spots[0], 3) == "" and g.glean(other, TEST_SEED, Blocks.LEAVES, spots[0], 3) == "",
		"la même position le même jour : plus rien, pour personne")
	check(g.glean(p, TEST_SEED, Blocks.LEAVES, spots[0], 4) == "waystone:berries" and p.glean == {"day": 4, "n": 1}, "le lendemain : de nouveau")
	p.inventory.add_item("waystone:berries", WS.STACK_MAX)
	check(g.glean(p, TEST_SEED, Blocks.LEAVES, spots[1], 4) == "" and p.glean["n"] == 1, "sac plein : rien, rien de compté")
	check(g.glean(other, TEST_SEED, Blocks.LEAVES, spots[1], 4) == "waystone:berries", "la position reste à glaner pour un autre")
	p.inventory.load_dict({})
	var got := 1
	for i in range(2, spots.size()):
		got += int(g.glean(p, TEST_SEED, Blocks.LEAVES, spots[i], 4) != "")
	check(got == WS.GLEAN_DAILY_MAX and p.glean["n"] == WS.GLEAN_DAILY_MAX, "au plus %d par jour (%d)" % [WS.GLEAN_DAILY_MAX, got])
	# Redémarrage le même jour : mémoire des positions perdue, le plafond tient.
	var stored: Dictionary = JSON.parse_string(JSON.stringify(p.to_dict()))
	var back := ServerPlayer.new(7, "Zoe", "")
	back.load_dict(stored)
	var g2 := Gleaner.new()
	check(back.glean == {"day": 4, "n": WS.GLEAN_DAILY_MAX} and g2.glean(back, TEST_SEED, Blocks.LEAVES, spots[0], 4) == "",
		"serveur redémarré le même jour : le plafond tient (%s)" % [back.glean])
	check(g2.glean(back, TEST_SEED, Blocks.LEAVES, spots[0], 5) == "waystone:berries", "le lendemain : on glane de nouveau")
	# Une version sans glanage garde le compteur ; une valeur abîmée ne bloque rien.
	var old_known: Array[String] = ServerPlayer.KNOWN_KEYS.duplicate()
	check(old_known.has("glean"), "glean : clé connue du fichier")
	old_known.erase("glean")
	check(SaveData.unknown_fields(stored, old_known) == {"glean": {"day": 4, "n": WS.GLEAN_DAILY_MAX}}, "version sans glanage : compteur gardé tel quel")
	for odd: Variant in ["x", 12, [], {"day": "hier", "n": []}, {"day": 9, "n": -4}]:
		stored["glean"] = odd
		back.load_dict(stored)
		check(back.to_dict()["glean"] == odd and Glean.count_on(back.glean, 9) == 0, "compteur illisible %s : gardé, compté 0" % [odd])
	back.glean = {"day": 9, "n": 2, "pack": "a"}
	check(Glean.count_one(back.glean, 9) == {"day": 9, "n": 3, "pack": "a"} and Glean.count_one("x", 9) == {"day": 9, "n": 1},
		"champs inconnus du compteur gardés")


func _test_item_icons() -> void:
	var seen := {}
	for key in Items.keys():
		var tex := ItemIcons.icon(key)
		check(tex != null and tex.get_width() == tex.get_height() and tex.get_width() > 0 and tex == ItemIcons.icon(key), "%s : une icône, gardée" % key)
		var image := tex.get_image()
		check(image.get_pixel(0, 0).a < 0.05 and not image.is_invisible(), "%s : dessinée sur fond transparent" % key)
		seen[image.get_data().hex_encode().hash()] = true
	check(seen.size() == Items.keys().size(), "une icône différente par objet (%d)" % seen.size())
	var pouch := ItemIcons.build_image(WS.ITEM_ICON_DEFAULT, ItemIcons.DEFAULT_COLORS[WS.ITEM_ICON_DEFAULT])
	check(ItemIcons.build_image("pack:inconnue", ItemIcons.DEFAULT_COLORS[WS.ITEM_ICON_DEFAULT]).get_data() == pouch.get_data()
		and ItemIcons.icon("pack:absent").get_image().get_data() == pouch.get_data(), "forme ou objet inconnus : la bourse")
	var block := ItemIcons.swatch(Blocks.STONE, Vector2(24, 24))
	var item := ItemIcons.swatch("waystone:egg", Vector2(24, 24))
	check(block is BlockSwatch and item is TextureRect and (item as TextureRect).texture == ItemIcons.icon("waystone:egg")
		and item.custom_minimum_size == Vector2(24, 24), "pastille d'un bloc, icône d'un objet, à la taille demandée")
	block.free()
	item.free()


## Biomes dont dépend un bloc ou un objet : celui dont le bloc est la
## ressource, ou ceux des ingrédients (récursivement) s'il se fabrique.
func _biomes_needed(entry: Variant, depth: int = 0) -> Dictionary:
	var out := {}
	var b := Biomes.biome_of_resource(entry) if entry is int else -1
	if b >= 0:
		out[b] = true
	if depth > Recipes.LIST.size():
		return out
	for r: Dictionary in Recipes.LIST:
		if Items.same_entry(r["out"], entry):
			for ing: Variant in r["in"]:
				out.merge(_biomes_needed(ing, depth + 1))
	return out


## Vrai si l'entrée peut être dans un inventaire : bloc posable ou objet connu.
func _can_be_held(entry: Variant) -> bool:
	return Blocks.is_placeable(entry) if entry is int else Items.is_known(str(entry))


func _test_recipes() -> void:
	# Données.
	var keys := {}
	var used := {}
	var data_ok := true
	for r: Dictionary in Recipes.LIST:
		check(not keys.has(r["key"]), "clé unique : %s" % r["key"])
		keys[r["key"]] = true
		check(Recipes.find(r["key"]) == r, "find(%s)" % r["key"])
		if not _can_be_held(r["out"]) or int(r["n"]) < 1 or r["in"].is_empty() \
				or Recipes.ingredient_count(r, r["out"]) > 0:
			data_ok = false
			printerr("    recette %s : résultat invalide" % r["key"])
		for e: Variant in r["in"]:
			used[e] = true
			if not _can_be_held(e) or int(r["in"][e]) < 1:
				data_ok = false
				printerr("    recette %s : ingrédient %s invalide" % [r["key"], e])
	check(data_ok, "ingrédients et résultats : blocs posables ou objets connus, aucun résultat qui soit son propre ingrédient")
	check(Recipes.find("inconnue").is_empty() and Recipes.find("").is_empty() and Recipes.find("PLANKS").is_empty(),
		"clé inconnue : {}")
	for b: int in Biomes.LAND:
		var res := Biomes.resource_of(b)
		check(used.has(res), "la ressource de %s (%s) sert à une recette" % [Biomes.get_display_name(b), Blocks.get_display_name(res)])
	var lantern_biomes := _biomes_needed(Blocks.LANTERN)
	check(lantern_biomes.size() >= 3, "la lanterne demande au moins 3 biomes (%s)" % [lantern_biomes.keys()])
	check(Recipes.STATIONS[Recipes.STATION_BENCH] == [Blocks.WORKBENCH, Blocks.TOTEM]
		and Recipes.STATIONS[Recipes.STATION_FIRE] == [Blocks.CAMPFIRE],
		"établi et totem servent d'établi, le feu de camp de cuisine")
	for r: Dictionary in Recipes.LIST:
		var s: String = r["station"]
		check(s == Recipes.STATION_NONE or (Recipes.STATIONS.has(s) and Recipes.STATION_NEAR.has(s)
			and Recipes.STATION_AT.has(s)), "%s : poste connu, avec ses textes (« %s »)" % [r["key"], s])
	check(Recipes.find("planks")["station"] == "" and Recipes.find("workbench")["station"] == ""
		and Recipes.find("campfire")["station"] == "", "planches, établi, feu de camp : n'importe où")
	check(Recipes.find("glass")["station"] == "bench" and Recipes.find("lantern")["station"] == "bench",
		"verre, lanterne : à l'établi")
	check(Recipes.find("baked_egg")["station"] == "fire" and Recipes.find("berry_tart")["station"] == "fire"
		and Recipes.find("seed_cake")["station"] == "fire", "œuf cuit, tourte, galette : au feu de camp")

	# Refus, dans l'ordre : nombre, établi, ingrédients, place.
	var lantern := Recipes.find("lantern")
	var inv := Inventory.new()
	for t in [0, -1, WS.CRAFT_MAX_BATCH + 1, 1 << 62, -(1 << 62)]:
		check(Recipes.refusal(inv, lantern, t, false).begins_with("nombre de fabrications invalide"),
			"%d fabrication(s) : refusé" % t)
	check(Recipes.refusal(inv, {}, 1, true) == Recipes.REFUSAL_UNKNOWN, "recette vide : inconnue")
	check(Recipes.refusal(inv, lantern, 1, false) == "il faut être près d'un établi ou d'un totem"
		and Recipes.refusal(inv, lantern, 1, false) == Recipes.station_refusal("bench"),
		"sans établi : refusé avant les ingrédients")
	check(Recipes.refusal(inv, lantern, 2, true) == "il manque : 2 Verre, 2 Mousse luisante, 2 Planches",
		"il manque : tout, multiplié par 2 (%s)" % Recipes.refusal(inv, lantern, 2, true))
	inv.add(Blocks.GLASS, 1)
	inv.add(Blocks.PLANKS, 5)
	check(Recipes.refusal(inv, lantern, 1, true) == "il manque : 1 Mousse luisante", "il manque : un seul ingrédient")
	check(Recipes.missing(inv, lantern, 3) == {Blocks.GLASS: 2, Blocks.GLOWMOSS: 3}, "missing() : nombres manquants")
	var before := inv.to_save()
	check(not Recipes.apply(inv, lantern, 1) and inv.to_save() == before, "ingrédient manquant : rien ne change")
	inv.add(Blocks.GLOWMOSS, 1)
	inv.add(Blocks.LANTERN, WS.STACK_MAX - 1)
	before = inv.to_save()
	check(Recipes.refusal(inv, lantern, 1, true) == Recipes.REFUSAL_FULL, "inventaire plein : refusé")
	check(not Recipes.apply(inv, lantern, 1) and inv.to_save() == before, "inventaire plein : rien ne change")
	inv.remove(Blocks.LANTERN, WS.STACK_MAX - 1)
	check(Recipes.refusal(inv, lantern, 1, true) == "" and Recipes.apply(inv, lantern, 1), "lanterne fabriquée")
	check(inv.get_count(Blocks.LANTERN) == 2 and inv.get_count(Blocks.GLASS) == 0 and inv.get_count(Blocks.GLOWMOSS) == 0
		and inv.get_count(Blocks.PLANKS) == 4, "ingrédients retirés, 2 lanternes ajoutées (%s)" % inv.to_save())
	check(not Recipes.apply(inv, Recipes.find("inconnue"), 1), "apply : recette inconnue refusée")

	# Chaque recette, une fois, avec juste ce qu'il faut.
	for r: Dictionary in Recipes.LIST:
		var one := Inventory.new()
		for e: Variant in r["in"]:
			one.add_entry(e, r["in"][e])
		check(Recipes.has_ingredients(one, r) and Recipes.apply(one, r, 1)
			and one.count_of(r["out"]) == r["n"] and one.to_save().size() == 1,
			"%s : fabriquée avec juste ses ingrédients (%s)" % [r["key"], one.to_save()])
	# Lots : 64 d'un coup, pas 65 ; ×5 demande 5 fois les ingrédients.
	var planks := Recipes.find("planks")
	var logs := Inventory.new()
	logs.add(Blocks.LOG, WS.CRAFT_MAX_BATCH + 1)
	check(Recipes.apply(logs, planks, WS.CRAFT_MAX_BATCH) and logs.get_count(Blocks.LOG) == 1
		and logs.get_count(Blocks.PLANKS) == 4 * WS.CRAFT_MAX_BATCH, "%d planches d'un coup" % (4 * WS.CRAFT_MAX_BATCH))
	check(not Recipes.apply(logs, planks, WS.CRAFT_MAX_BATCH + 1), "%d fabrications : refusé" % (WS.CRAFT_MAX_BATCH + 1))
	check(Recipes.refusal(logs, planks, WS.CRAFT_BATCH_BUTTON, false) == "il manque : %d Tronc" % (WS.CRAFT_BATCH_BUTTON - 1),
		"×%d : il manque %d troncs" % [WS.CRAFT_BATCH_BUTTON, WS.CRAFT_BATCH_BUTTON - 1])
	# Recettes dont on a les ingrédients (annonce « nouvelle recette possible »).
	var few := Inventory.new()
	check(Recipes.keys_with_ingredients(few).is_empty(), "inventaire vide : aucune recette")
	few.add(Blocks.LOG, 2)
	few.add(Blocks.STONE, 4)
	check(Recipes.keys_with_ingredients(few) == ["planks", "campfire", "cut_stone"],
		"2 troncs et 4 pierres : planches, feu de camp, pierre taillée (%s)" % [Recipes.keys_with_ingredients(few)])
	# Textes du sac.
	check(BagPanel.ingredient_text(Blocks.GLOWMOSS, 0, 1) == "Mousse luisante 0/1 (marais)"
		and BagPanel.ingredient_text(Blocks.GLOWMOSS, 2, 1) == "Mousse luisante 2/1"
		and BagPanel.ingredient_text(Blocks.GLASS, 0, 1) == "Verre 0/1"
		and BagPanel.ingredient_text(Blocks.SAND, 1, 3) == "Sable 1/3 (plage et îlots)", "textes des ingrédients")

	# La lanterne a un cadre (sinon on la confondrait avec le sable).
	var atlas := BlockLibrary.build_atlas_image()
	var lt := BlockLibrary.base_tile(Blocks.LANTERN) * BlockLibrary.TILE_PX
	var mid := lt + Vector2i(BlockLibrary.TILE_PX / 2, BlockLibrary.TILE_PX / 2)
	check(atlas.get_pixelv(lt).is_equal_approx(Blocks.get_def(Blocks.LANTERN)["frame"])
		and atlas.get_pixelv(mid).v > atlas.get_pixelv(lt).v + 0.3, "lanterne : cadre sombre, centre lumineux")
	var framed := 0
	for id in Blocks.COUNT:
		if Blocks.get_def(id).has("frame") and atlas.get_pixelv(BlockLibrary.base_tile(id) * BlockLibrary.TILE_PX) \
				.is_equal_approx(Blocks.get_def(id)["frame"]):
			framed += 1
	check(framed == 10, "cadre peint pour la lanterne, l'établi, la pierre taillée, le coussin, le bloc inconnu et les 5 blocs des pierres de chemin (%d)"
		% framed)
	# L'établi aussi (sur les côtés), et ses côtés ne sont pas ceux des planches :
	# on le reconnaît dans un mur de planches.
	var bench_def := Blocks.get_def(Blocks.WORKBENCH)
	var bt := BlockLibrary.side_tile(Blocks.WORKBENCH) * BlockLibrary.TILE_PX
	check(bench_def.has("frame") and atlas.get_pixelv(bt).is_equal_approx(bench_def["frame"])
		and not atlas.get_pixelv(BlockLibrary.top_tile(Blocks.WORKBENCH) * BlockLibrary.TILE_PX).is_equal_approx(bench_def["frame"])
		and _color_gap(bench_def["color"], Blocks.get_def(Blocks.PLANKS)["color"]) > SWATCH_CLOSE_GAP,
		"établi : côtés encadrés, d'une autre teinte que les planches ; dessus sans cadre")

	# Établi à portée : seulement les blocs posés (modifications), Tchebychev.
	var edits := ChunkEdits.new()
	var eye := Vector3(100.5, 70.7, 200.5) # bloc des yeux : (100, 70, 200)
	var bench := Recipes.STATION_BENCH
	check(not Recipes.station_near(edits, eye, bench) and not Recipes.station_near(edits, eye, Recipes.STATION_FIRE)
		and Recipes.station_near(edits, eye, Recipes.STATION_NONE), "aucun poste ; une recette sans poste s'en passe")
	edits.set_block(Vector3i(104, 66, 196), Blocks.WORKBENCH, Blocks.AIR)
	check(Recipes.station_near(edits, eye, bench) and not Recipes.station_near(edits, eye, Recipes.STATION_FIRE),
		"établi à 4 blocs (en diagonale) : à portée, mais ce n'est pas un feu")
	edits.set_block(Vector3i(104, 66, 196), Blocks.AIR, Blocks.AIR)
	edits.set_block(Vector3i(95, 70, 200), Blocks.WORKBENCH, Blocks.AIR)
	edits.set_block(Vector3i(100, 75, 200), Blocks.TOTEM, Blocks.AIR)
	edits.set_block(Vector3i(101, 70, 200), Blocks.STONE, Blocks.AIR)
	edits.set_block(Vector3i(100, 69, 201), Blocks.LANTERN, Blocks.AIR)
	check(not Recipes.station_near(edits, eye, bench), "à 5 blocs : hors de portée ; pierre et lanterne ne comptent pas")
	edits.set_block(Vector3i(100, 74, 200), Blocks.TOTEM, Blocks.AIR)
	check(Recipes.station_near(edits, eye, bench), "totem à 4 blocs au-dessus : à portée")
	edits.set_block(Vector3i(100, 74, 200), Blocks.AIR, Blocks.AIR)
	check(not Recipes.station_near(edits, eye, bench), "totem retiré : plus d'établi")
	edits.set_block(Vector3i(103, 69, 200), Blocks.CAMPFIRE, Blocks.AIR)
	check(Recipes.station_near(edits, eye, Recipes.STATION_FIRE) and not Recipes.station_near(edits, eye, bench)
		and not Recipes.station_near(edits, eye, "four_d_un_pack"), "feu de camp : la cuisine seulement ; poste inconnu : jamais")


## L'index des sources de lumière (ChunkEdits.find_lights_near, utilisé par
## BlockLights) donne toujours les mêmes positions que find_blocks_near, après
## des poses, des casses, des remplacements et un rechargement.
func _test_light_index() -> void:
	var edits := ChunkEdits.new()
	var sources := Blocks.light_sources()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var corner := Vector3i(48, 70, -16)
	var kinds: Array[int] = [Blocks.STONE, Blocks.PLANKS, Blocks.AIR]
	kinds.append_array(sources)
	for i in 3000:
		var pos := corner + Vector3i(rng.randi_range(-40, 40), rng.randi_range(-20, 20), rng.randi_range(-40, 40))
		# Air sur de l'air : retour au bloc d'origine (l'entrée disparaît).
		edits.set_block(pos, kinds[rng.randi() % kinds.size()], Blocks.AIR)
	var compare := func(e: ChunkEdits) -> bool:
		for center: Vector3i in [corner, corner + Vector3i(17, -5, 30), Vector3i(-1, 64, -1)]:
			for radius in [0, 3, 20, WS.BLOCK_LIGHT_VIEW]:
				var a := e.find_lights_near(center, radius)
				var b := e.find_blocks_near(center, radius, sources)
				a.sort()
				b.sort()
				if a != b:
					printerr("    centre %s, rayon %d : %d dans l'index, %d attendu(s)" % [center, radius, a.size(), b.size()])
					return false
		return true
	var total := edits.find_blocks_near(corner, 64, sources).size()
	check(total > 0 and edits.get_light_count() == total, "index : %d source(s) sur %d" % [edits.get_light_count(), total])
	check(compare.call(edits), "index = recherche dans toutes les modifications (poses, casses, remplacements)")
	# Une lanterne remplacée par de la pierre, puis cassée (retour à l'air).
	var lamp := corner + Vector3i(0, 30, 0)
	edits.set_block(lamp, Blocks.LANTERN, Blocks.AIR)
	check(edits.find_lights_near(lamp, 0) == ([lamp] as Array[Vector3i]), "lanterne posée : dans l'index")
	edits.set_block(lamp, Blocks.STONE, Blocks.AIR)
	check(edits.find_lights_near(lamp, 0).is_empty(), "remplacée par de la pierre : plus dans l'index")
	edits.set_block(lamp, Blocks.CAMPFIRE, Blocks.AIR)
	edits.set_block(lamp, Blocks.AIR, Blocks.AIR)
	check(edits.find_lights_near(lamp, 0).is_empty(), "cassée : plus dans l'index")
	# Rechargement (réseau, sauvegarde : decode_chunk).
	var copy := ChunkEdits.new()
	check(copy.load_network(edits.to_network()), "rechargement")
	check(copy.get_light_count() == edits.get_light_count() and compare.call(copy), "index reconstruit au rechargement")
	# Un chunk rechargé sans source les retire de l'index.
	var c := ChunkEdits.chunk_of(corner)
	var empty := ChunkEdits.new()
	empty.set_block(c * WS.CHUNK_SIZE, Blocks.STONE, Blocks.AIR)
	var before := copy.get_light_count()
	var in_chunk := 0
	for pos in copy.find_lights_near(c * WS.CHUNK_SIZE, WS.CHUNK_SIZE):
		in_chunk += 1 if ChunkEdits.chunk_of(pos) == c else 0
	check(copy.decode_chunk(c, empty.encode_chunk(c)), "chunk remplacé")
	check(in_chunk > 0 and copy.get_light_count() == before - in_chunk and compare.call(copy),
		"chunk remplacé : ses %d source(s) quittent l'index" % in_chunk)
	check(edits.find_lights_near(corner, -1).is_empty() and ChunkEdits.new().find_lights_near(corner, 48).is_empty(),
		"rayon négatif ou aucune modification : rien")


func _test_find_blocks_near() -> void:
	var edits := ChunkEdits.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var placed := {}
	# Autour d'un coin de chunks (en 0 : coordonnées négatives aussi).
	var corner := Vector3i(32, 64, 0)
	var ids: Array[int] = [Blocks.WORKBENCH, Blocks.TOTEM]
	for i in 600:
		var pos := corner + Vector3i(rng.randi_range(-30, 30), rng.randi_range(-30, 30), rng.randi_range(-30, 30))
		var id: int = [Blocks.WORKBENCH, Blocks.TOTEM, Blocks.STONE, Blocks.LANTERN][rng.randi() % 4]
		edits.set_block(pos, id, Blocks.AIR)
		placed[pos] = id
	# Un chunk plein (plus d'entrées que de cases du cube : on parcourt le cube).
	var dense := ChunkEdits.chunk_of(corner) * WS.CHUNK_SIZE
	for i in WS.CHUNK_SIZE * WS.CHUNK_SIZE * WS.CHUNK_SIZE:
		var pos := dense + ChunkEdits.index_to_local(i)
		var id := Blocks.WORKBENCH if i % 97 == 0 else Blocks.STONE
		edits.set_block(pos, id, Blocks.AIR)
		placed[pos] = id
	var all_ok := true
	for center: Vector3i in [corner, corner + Vector3i(5, -3, 7), Vector3i(-3, 60, -2), corner + Vector3i(15, 15, 15)]:
		for radius in [0, 1, WS.CRAFT_STATION_REACH, 20, 48]:
			var found := edits.find_blocks_near(center, radius, ids)
			var expected := {}
			for pos: Vector3i in placed:
				var d := (pos - center).abs()
				if ids.has(placed[pos]) and maxi(d.x, maxi(d.y, d.z)) <= radius:
					expected[pos] = true
			var got := {}
			for pos in found:
				got[pos] = true
			if got != expected or found.size() != got.size():
				all_ok = false
				printerr("    centre %s, rayon %d : %d trouvé(s), %d attendu(s)" % [center, radius, got.size(), expected.size()])
	check(all_ok, "mêmes blocs qu'une recherche exhaustive (rayons 0 à 48, chunk plein, coordonnées négatives)")
	check(edits.find_blocks_near(corner, -1, ids).is_empty() and edits.find_blocks_near(corner, 4, [] as Array[int]).is_empty(),
		"rayon négatif ou aucun id : rien")
	check(ChunkEdits.new().find_blocks_near(corner, 48, ids).is_empty(), "aucune modification : rien")

	# Banc d'essai : 8 chunks pleins autour du joueur, aucun établi.
	var full := ChunkEdits.new()
	var c0 := ChunkEdits.chunk_of(corner)
	for dc in [Vector3i(0, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, -1, 0), Vector3i(0, 0, -1),
			Vector3i(-1, -1, 0), Vector3i(-1, 0, -1), Vector3i(0, -1, -1), Vector3i(-1, -1, -1)]:
		var o: Vector3i = (c0 + dc) * WS.CHUNK_SIZE
		for i in WS.CHUNK_SIZE * WS.CHUNK_SIZE * WS.CHUNK_SIZE:
			full.set_block(o + ChunkEdits.index_to_local(i), Blocks.STONE, Blocks.AIR)
	var eye := Vector3(corner) + Vector3(0.5, 0.5, 0.5)
	var runs := 20
	var t0 := Time.get_ticks_usec()
	for i in runs:
		Recipes.station_near(full, eye, Recipes.STATION_BENCH)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / runs
	print("    établi cherché dans 8 chunks pleins (%d blocs posés) : %.3f ms" % [full.get_edit_count(), ms])
	check(not Recipes.station_near(full, eye, Recipes.STATION_BENCH) and ms < CRAFT_BENCH_MAX_MS,
		"recherche de l'établi < %.1f ms (%.3f ms)" % [CRAFT_BENCH_MAX_MS, ms])


func _test_reported_position() -> void:
	var p := ServerPlayer.new(2, "Test", "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa")
	check(not p.accept_reported_position(Vector3(1000, 70, 1000), 1000), "première position sans passe-droit")
	p.position = Vector3(100, 70, 100) # point de départ fixé par le serveur
	p.start_tracking(900)
	check(p.accept_reported_position(Vector3(100, 70, 100), 1000), "position de départ acceptée")
	check(p.accept_reported_position(Vector3(101, 70, 100), 1100), "petit déplacement accepté")
	check(not p.accept_reported_position(Vector3(900, 70, 100), 1200), "téléportation bridée")
	check(p.position.x > 101.0 and p.position.x < 900.0, "la position avance quand même vers la cible")
	var t := 1200
	while t < 30000 and p.position.x < 899.9:
		t += 100
		p.accept_reported_position(Vector3(900, 70, 100), t)
	check(is_equal_approx(p.position.x, 900.0), "et finit par la rejoindre (pas de blocage)")
	check(not p.accept_reported_position(Vector3(NAN, 0, 0), t + 100), "valeur invalide rejetée")
	var before := p.position
	p.accept_reported_position(Vector3(900, 70, 99999), t + 200000)
	check(p.position.z <= WS.WORLD_SIZE, "position bornée au monde")
	check(p.position.distance_to(before) <= WS.MAX_REPORTED_SPEED * WS.MAX_REPORT_GAP + 0.01,
		"se taire longtemps ne permet pas un grand saut")
	check(p.key == "j_test" and p.nickname == "Test", "clé tirée du pseudo")
	check(ServerPlayer.proof_matches({}, "abc", "monde1") and ServerPlayer.proof_matches({"proof": "abc"}, "abc", "monde1")
		and not ServerPlayer.proof_matches({"proof": "xyz"}, "abc", "monde1"), "propriétaire d'un pseudo")
	var legacy_tok := PlayerToken.generate()
	check(ServerPlayer.proof_matches({"token": legacy_tok}, PlayerToken.proof(legacy_tok, "monde1"), "monde1")
		and not ServerPlayer.proof_matches({"token": legacy_tok}, PlayerToken.proof(legacy_tok, "monde2"), "monde1"),
		"sauvegarde du jalon 3 (jeton en clair) reconnue")
	var tk := PlayerToken.generate()
	check(PlayerToken.is_valid_proof(PlayerToken.proof(tk, "m")) and not PlayerToken.is_valid_proof(tk), "format de la preuve")
	check(PlayerToken.proof(tk, "m1") != PlayerToken.proof(tk, "m2"), "une preuve différente par monde")
	check(PlayerToken.proof(tk, "m1").find(tk) < 0, "la preuve ne contient pas le jeton")
	p.set_look(10.0, 5.0)
	check(absf(p.yaw) <= PI and p.pitch <= PI / 2.0, "regard borné")
	var d := p.to_dict()
	check(d["proof"] == "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" and d["nickname"] == "Test" and not d.has("token"),
		"pseudo et preuve sauvegardés (jamais le jeton)")
	# Rafale de messages au même instant : pas plus loin que la réserve.
	var q := ServerPlayer.new(3, "Rafale", "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa")
	q.position = Vector3(100, 70, 100)
	q.start_tracking(5000)
	for i in 50:
		q.accept_reported_position(Vector3(1000, 70, 100), 5100)
	check(q.position.x <= 100.0 + WS.MAX_REPORTED_SPEED * 0.1 + 0.01,
		"une rafale de positions n'avance pas plus vite (%.1f)" % q.position.x)
	var tok := PlayerToken.generate()
	check(PlayerToken.is_valid(tok) and tok != PlayerToken.generate(), "jeton généré valide et aléatoire")


func _test_chunk_edits() -> void:
	check(ChunkEdits.chunk_of(Vector3i(0, 0, 0)) == Vector3i.ZERO, "chunk de l'origine")
	check(ChunkEdits.chunk_of(Vector3i(15, 16, 31)) == Vector3i(0, 1, 1), "chunk positif")
	check(ChunkEdits.chunk_of(Vector3i(-1, -16, -17)) == Vector3i(-1, -1, -2), "chunk négatif (arrondi vers le bas)")
	var ok := true
	for i in WS.CHUNK_SIZE * WS.CHUNK_SIZE * WS.CHUNK_SIZE:
		var l := ChunkEdits.index_to_local(i)
		if ChunkEdits.local_index(Vector3i(32, 48, 16) + l) != i:
			ok = false
	check(ok, "index local <-> position : aller-retour sur les 4096 voxels")
	check(ChunkEdits.parse_chunk_key(ChunkEdits.chunk_key(Vector3i(-3, 4, 127))) == Vector3i(-3, 4, 127), "clé de chunk")
	check(ChunkEdits.parse_chunk_key("1_2") == null and ChunkEdits.parse_chunk_key("a_b_c") == null, "clé invalide")

	var e := ChunkEdits.new()
	var p := Vector3i(100, 70, 200)
	check(e.get_block(p) == -1, "pas de modification au départ")
	e.set_block(p, Blocks.STONE, Blocks.AIR)
	check(e.get_block(p) == Blocks.STONE and e.get_edit_count() == 1, "modification enregistrée")
	check(e.take_dirty_chunks() == [ChunkEdits.chunk_of(p)], "chunk marqué à sauvegarder")
	check(e.take_dirty_chunks().is_empty(), "plus rien à sauvegarder")
	e.set_block(p, Blocks.AIR, Blocks.AIR)
	check(e.get_block(p) == -1 and e.get_chunk_count() == 0, "retour à l'état naturel = plus de différence")
	check(e.take_dirty_chunks().size() == 1, "le chunk revenu à l'origine est à sauvegarder (suppression)")


func _test_chunk_edits_encoding() -> void:
	var e := ChunkEdits.new()
	var c := Vector3i(6, 4, 12)
	var base := c * WS.CHUNK_SIZE
	for i in 50:
		e.set_block(base + Vector3i(i % 16, (i * 7) % 16, (i * 3) % 16), Blocks.SAND, Blocks.AIR)
	var data := e.encode_chunk(c)
	var e2 := ChunkEdits.new()
	check(e2.decode_chunk(c, data), "décodage")
	check(e2.encode_chunk(c) == data, "encodage stable (mêmes octets)")
	check(e2.get_edit_count() == e.get_edit_count(), "même nombre de modifications")
	var bad := data.duplicate()
	bad[0] = 99
	check(not ChunkEdits.new().decode_chunk(c, bad), "version inconnue refusée")
	check(not ChunkEdits.new().decode_chunk(c, data.slice(0, data.size() - 1)), "données tronquées refusées")
	var net := ChunkEdits.new()
	check(net.load_network(e.to_network()) and net.get_edit_count() == e.get_edit_count(), "aller-retour réseau")
	check(not ChunkEdits.new().load_network({"x": PackedByteArray()}), "réseau : clé invalide signalée")


func _test_generator_applies_edits() -> void:
	var shape := WorldShape.new(TEST_SEED)
	var edits := ChunkEdits.new()
	var spawn := shape.find_spawn_point()
	var ground := Vector3i(floori(spawn.x), floori(spawn.y) - 1, floori(spawn.z))
	var sky := Vector3i(ground.x, 200, ground.z) # chunk entièrement dans le ciel
	edits.set_block(ground, Blocks.AIR, shape.block_at(ground.x, ground.y, ground.z))
	edits.set_block(sky, Blocks.STONE, Blocks.AIR)
	var gen := WorldGenerator.new(shape, edits)
	for pos in [ground, sky]:
		var origin: Vector3i = ChunkEdits.chunk_of(pos) * WS.CHUNK_SIZE
		var buf := VoxelBuffer.new()
		buf.create(WS.CHUNK_SIZE, WS.CHUNK_SIZE, WS.CHUNK_SIZE)
		gen.generate_block(buf, Vector3(origin), 0)
		var l: Vector3i = pos - origin
		check(buf.get_voxel(l.x, l.y, l.z, VoxelBuffer.CHANNEL_TYPE) == edits.get_block(pos), "modification en %s regénérée" % pos)
		check(buf.get_voxel(l.x, (l.y + 1) % 16, l.z, VoxelBuffer.CHANNEL_TYPE)
			== shape.block_at(pos.x, origin.y + (l.y + 1) % 16, pos.z), "voxel voisin intact")


func _test_chunk_save() -> void:
	_cleanup_test_world()
	var save := WorldSave.load_or_create(TEST_WORLD, TEST_SEED)
	var e := ChunkEdits.new()
	var a := Vector3i(10, 80, 10)
	var b := Vector3i(500, 70, 900)
	e.set_block(a, Blocks.DIRT, Blocks.AIR)
	e.set_block(b, Blocks.STONE, Blocks.AIR)
	check(save.store_chunk_edits(e) == OK, "écriture")
	check(DirAccess.get_files_at(save.chunks_dir()).size() == 2, "un fichier par chunk modifié")
	var loaded := save.load_chunk_edits()
	check(loaded.get_block(a) == Blocks.DIRT and loaded.get_block(b) == Blocks.STONE, "relecture")
	check(loaded.take_dirty_chunks().is_empty(), "rien à réécrire après chargement")
	e.set_block(b, Blocks.AIR, Blocks.AIR)
	save.store_chunk_edits(e)
	check(DirAccess.get_files_at(save.chunks_dir()).size() == 1, "chunk revenu à l'origine : fichier supprimé")
	check(save.store_player("hote", {"position": [1.5, 2.0, 3.0]}) == OK and save.load_player("hote")["position"] == [1.5, 2.0, 3.0], "joueur")
	check(save.load_player("inconnu").is_empty(), "joueur inconnu = vide")
	# Échec d'écriture (ici « chunks » est un fichier) : rien n'est perdu, les
	# chunks restent à sauvegarder.
	for f in DirAccess.get_files_at(save.chunks_dir()):
		DirAccess.remove_absolute(save.chunks_dir().path_join(f))
	DirAccess.remove_absolute(save.chunks_dir())
	FileAccess.open(save.chunks_dir(), FileAccess.WRITE).store_string("bloque")
	e.set_block(a, Blocks.SAND, Blocks.AIR)
	check(save.store_chunk_edits(e) != OK, "erreur d'écriture signalée")
	check(e.take_dirty_chunks() == [ChunkEdits.chunk_of(a)], "le chunk reste à sauvegarder après l'échec")
	DirAccess.remove_absolute(save.chunks_dir())
	_cleanup_test_world()


# --- Sauvegardes sûres : ids réservés, blocs inconnus ----------------------------

func _test_block_id_ranges() -> void:
	check(WS.BASE_BLOCK_IDS == 1024 and Blocks.COUNT <= WS.BASE_BLOCK_IDS, "ids 0 à 1023 réservés au jeu de base")
	for id in Blocks.COUNT:
		check(id < WS.BASE_BLOCK_IDS, "bloc de base %s sous la limite" % Blocks.DEFS[id]["key"])
	for id: int in Blocks.PLACEABLE + Blocks.UNLIMITED + Blocks.light_sources():
		check(Blocks.is_valid(id) and id < WS.BASE_BLOCK_IDS, "id %d de base" % id)
	# Canal TYPE des voxels (terrain, générateur, radeaux) : 16 bits, donc des
	# ids bien au-delà de 255, jusqu'à WS.BLOCK_ID_MAX.
	var buf := VoxelBuffer.new()
	buf.create(WS.CHUNK_SIZE, WS.CHUNK_SIZE, WS.CHUNK_SIZE)
	check(buf.get_channel_depth(VoxelBuffer.CHANNEL_TYPE) == VoxelBuffer.DEPTH_16_BIT,
		"canal TYPE en 16 bits (%d)" % buf.get_channel_depth(VoxelBuffer.CHANNEL_TYPE))
	var ids := [255, 256, WS.BASE_BLOCK_IDS - 1, WS.BASE_BLOCK_IDS, WS.BLOCK_ID_MAX]
	for i in ids.size():
		buf.set_voxel(ids[i], i, 0, 0, VoxelBuffer.CHANNEL_TYPE)
	var read := []
	for i in ids.size():
		read.append(buf.get_voxel(i, 0, 0, VoxelBuffer.CHANNEL_TYPE))
	check(read == ids, "ids au-delà de 255 relus à l'identique (%s)" % [read])
	buf.set_voxel(WS.BLOCK_ID_MAX + 1, 0, 1, 0, VoxelBuffer.CHANNEL_TYPE)
	check(buf.get_voxel(0, 1, 0, VoxelBuffer.CHANNEL_TYPE) != WS.BLOCK_ID_MAX + 1, "au-delà de BLOCK_ID_MAX : hors du canal")
	# Le générateur écrit dans un buffer de même profondeur.
	var gen := WorldGenerator.new(WorldShape.new(TEST_SEED), ChunkEdits.new())
	check(gen._get_used_channels_mask() == 1 << VoxelBuffer.CHANNEL_TYPE, "le générateur n'utilise que le canal TYPE")
	# Modifications : ids sur 16 bits, jusqu'à BLOCK_ID_MAX.
	var e := ChunkEdits.new()
	var p := Vector3i(40, 90, 40)
	e.set_block(p, WS.BLOCK_ID_MAX, Blocks.AIR)
	var e2 := ChunkEdits.new()
	check(e2.decode_chunk(ChunkEdits.chunk_of(p), e.encode_chunk(ChunkEdits.chunk_of(p)))
		and e2.get_raw_block(p) == WS.BLOCK_ID_MAX, "id %d gardé par l'encodage des modifications" % WS.BLOCK_ID_MAX)
	check(WS.PROTOCOL_VERSION >= 12, "version du protocole : au moins 12 (bloc inconnu)")
	check(WS.SAVE_FORMAT_VERSION >= 2, "format de sauvegarde : au moins 2 (table des blocs, clés texte)")


## Données d'un chunk écrites à la main (format de ChunkEdits) : { index -> id }.
func _chunk_bytes(entries: Dictionary) -> PackedByteArray:
	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.put_u8(ChunkEdits.FORMAT_VERSION)
	buf.put_u16(entries.size())
	var keys := entries.keys()
	keys.sort()
	for index: int in keys:
		buf.put_u16(index)
		buf.put_u16(entries[index])
	return buf.data_array


func _test_unknown_blocks() -> void:
	# Le bloc inconnu : jamais posé, fabriqué, cassé ni généré.
	var u := Blocks.UNKNOWN
	check(u == 21, "bloc inconnu : id 21, jamais déplacé (les blocs suivants viennent après lui)")
	check(not Blocks.is_placeable(u) and not Blocks.is_unlimited(u) and not Blocks.is_breakable(u)
		and not Blocks.is_replaceable(u) and Blocks.is_solid(u) and Blocks.light_of(u).is_empty()
		and not Blocks.is_emissive(u), "bloc inconnu : solide, ni posable, ni cassable, ni remplaçable, n'éclaire pas")
	for r: Dictionary in Recipes.LIST:
		check(not Items.same_entry(r["out"], u) and Recipes.ingredient_count(r, u) == 0,
			"recette %s sans bloc inconnu" % r["key"])
	check(Biomes.biome_of_resource(u) < 0, "aucun biome ne le fournit")
	var shape := WorldShape.new(TEST_SEED)
	var spawn := Vector3i(shape.find_spawn_point())
	var generated := 0
	for x in range(spawn.x - 24, spawn.x + 24, 3):
		for z in range(spawn.z - 24, spawn.z + 24, 3):
			for y in range(WS.SEA_LEVEL - 8, WS.SEA_LEVEL + 40, 2):
				if shape.block_at(x, y, z) == u:
					generated += 1
	check(generated == 0, "jamais généré par le relief")
	check(Blocks.shown(Blocks.STONE) == Blocks.STONE and Blocks.shown(u) == u and Blocks.shown(30) == u
		and Blocks.shown(500) == u and Blocks.shown(WS.BLOCK_ID_MAX) == u and Blocks.shown(-2) == u, "Blocks.shown")
	check("version" in Blocks.unknown_origin(30) and "pack" in Blocks.unknown_origin(WS.BASE_BLOCK_IDS),
		"origine probable : version plus récente (ids de base) ou pack absent")
	# Caisse fantôme : cadre et « ? » (réglages « frame » et « mark »), dans
	# les deux styles.
	var def := Blocks.get_def(u)
	var px := WS.STYLE_TILE_PX
	var style := BlockLibrary.build_atlas_image(true, px)
	var o := BlockLibrary.base_tile(u) * px
	var d := BlockLibrary.STYLE_DESIGN_PX
	var dot: Rect2i = BlockLibrary.STYLE_MARKS["?"][-1]
	check(style.get_pixelv(o).is_equal_approx(def["frame"])
		and style.get_pixelv(o + dot.get_center() * px / d).is_equal_approx(def["frame"])
		and style.get_pixelv(o + Vector2i(px * 5 / 6, px / 2)).v > def["frame"].v + 0.2,
		"style mid-poly : cadre, point du « ? » et panneau clair")
	var plain := BlockLibrary.build_atlas_image()
	check(plain.get_pixelv(BlockLibrary.base_tile(u) * BlockLibrary.TILE_PX).is_equal_approx(def["frame"]), "ancien style : cadre")

	# Un chunk qui contient des ids inconnus : lu, gardé, montré.
	var c := Vector3i(5, 5, 5)
	var origin := c * WS.CHUNK_SIZE
	var raw := {0: Blocks.STONE, 1: 30, 2: 500, 3: WS.BASE_BLOCK_IDS + 7, 4: WS.BLOCK_ID_MAX, 5: Blocks.LANTERN}
	var data := _chunk_bytes(raw)
	var e := ChunkEdits.new()
	check(e.decode_chunk(c, data), "chunk avec des ids inconnus accepté (plus ignoré en entier)")
	check(e.get_edit_count() == raw.size() and e.get_unknown_count() == 4, "toutes les entrées gardées (4 inconnues)")
	var shown_ok := true
	var raw_ok := true
	for index: int in raw:
		var pos := origin + ChunkEdits.index_to_local(index)
		if e.get_block(pos) != Blocks.shown(raw[index]):
			shown_ok = false
		if e.get_raw_block(pos) != raw[index]:
			raw_ok = false
	check(shown_ok, "montrés : connus tels quels, inconnus en bloc inconnu")
	check(raw_ok, "ids d'origine gardés")
	check(e.get_light_count() == 1, "seule la lanterne éclaire")
	check(e.encode_chunk(c) == data, "réencodé à l'identique")
	# Le terrain généré montre la caisse fantôme.
	var buf := VoxelBuffer.new()
	buf.create(WS.CHUNK_SIZE, WS.CHUNK_SIZE, WS.CHUNK_SIZE)
	e.apply_to_buffer(buf, origin, VoxelBuffer.CHANNEL_TYPE)
	var buf_ok := true
	for index: int in raw:
		var l := ChunkEdits.index_to_local(index)
		if buf.get_voxel(l.x, l.y, l.z, VoxelBuffer.CHANNEL_TYPE) != Blocks.shown(raw[index]):
			buf_ok = false
	check(buf_ok, "terrain : ids inconnus remplacés par le bloc inconnu")
	# Écrire « bloc inconnu » par-dessus (écho du serveur chez un client) ne
	# change pas l'id d'origine ; un vrai bloc, si.
	var p2 := origin + ChunkEdits.index_to_local(2)
	e.set_block(p2, u, Blocks.AIR)
	check(e.get_raw_block(p2) == 500 and e.encode_chunk(c) == data, "« bloc inconnu » écrit dessus : id d'origine gardé")
	# Réseau : un joueur qui rejoint reçoit les ids d'origine.
	var net := ChunkEdits.new()
	check(net.load_network(e.to_network()) and net.encode_chunk(c) == data, "aller-retour réseau à l'identique")
	# Monde : le bloc montré, même hors du terrain chargé.
	var w := World.new()
	w.setup(TEST_SEED, e)
	check(w.get_block(p2) == u and w.get_block(origin) == Blocks.STONE, "World.get_block montre le bloc inconnu")
	w.apply_block_change(origin + Vector3i(9, 9, 9), 777)
	check(w.edits.get_raw_block(origin + Vector3i(9, 9, 9)) == 777 and w.get_block(origin + Vector3i(9, 9, 9)) == u,
		"World.apply_block_change : id inconnu gardé, montré en bloc inconnu")
	w.free()
	# Toujours refusé : index hors du chunk, données tronquées.
	check(not ChunkEdits.new().decode_chunk(c, _chunk_bytes({5000: Blocks.STONE})), "index hors du chunk refusé")
	check(not ChunkEdits.new().decode_chunk(c, data.slice(0, data.size() - 2)), "données tronquées refusées")


func _test_unknown_blocks_save() -> void:
	_cleanup_test_world()
	var save := WorldSave.load_or_create(TEST_WORLD, TEST_SEED)
	DirAccess.make_dir_recursive_absolute(save.chunks_dir())
	var c := Vector3i(3, 5, 7)
	var origin := c * WS.CHUNK_SIZE
	var data := _chunk_bytes({10: Blocks.PLANKS, 11: 500, 12: WS.BASE_BLOCK_IDS + 3, 300: 40})
	var path := save.chunks_dir().path_join(ChunkEdits.chunk_key(c) + ".bin")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(data)
	f.close()
	# Un chunk ordinaire à côté (ancienne sauvegarde) : lu comme avant.
	var c2 := Vector3i(4, 5, 7)
	var plain := _chunk_bytes({0: Blocks.STONE, 1: Blocks.DIRT})
	f = FileAccess.open(save.chunks_dir().path_join(ChunkEdits.chunk_key(c2) + ".bin"), FileAccess.WRITE)
	f.store_buffer(plain)
	f.close()
	var edits := save.load_chunk_edits()
	check(edits.has_chunk(c) and edits.get_edit_count() == 6, "monde chargé : le chunk aux ids inconnus est gardé")
	check(edits.get_block(origin + ChunkEdits.index_to_local(11)) == Blocks.UNKNOWN
		and edits.get_block(origin + ChunkEdits.index_to_local(10)) == Blocks.PLANKS, "montré : caisse fantôme et planches")
	check(edits.encode_chunk(c2) == plain, "chunk ordinaire inchangé")
	# Sauvegarde sans changement : rien n'est réécrit.
	check(save.store_chunk_edits(edits) == OK and FileAccess.get_file_as_bytes(path) == data, "rien à réécrire")
	# On modifie un autre voxel du chunk : les ids inconnus restent dans le fichier.
	var other := origin + ChunkEdits.index_to_local(20)
	edits.set_block(other, Blocks.GLASS, Blocks.AIR)
	check(save.store_chunk_edits(edits) == OK, "réécriture")
	var again := ChunkEdits.new()
	check(again.decode_chunk(c, FileAccess.get_file_as_bytes(path)) and again.get_unknown_count() == 3
		and again.get_raw_block(origin + ChunkEdits.index_to_local(12)) == WS.BASE_BLOCK_IDS + 3,
		"fichier réécrit : les ids inconnus y sont toujours")
	# Retour à l'état d'avant : le fichier redevient identique à l'original.
	edits.set_block(other, Blocks.AIR, Blocks.AIR)
	save.store_chunk_edits(edits)
	check(FileAccess.get_file_as_bytes(path) == data, "réécrit à l'identique (octet pour octet)")
	# Rechargé une deuxième fois : toujours là.
	check(save.load_chunk_edits().get_unknown_count() == 3, "toujours là au chargement suivant")
	# Un fichier vraiment illisible est ignoré mais copié avant d'être écrasé.
	var broken := save.chunks_dir().path_join("9_9_9.bin")
	f = FileAccess.open(broken, FileAccess.WRITE)
	f.store_buffer(PackedByteArray([ChunkEdits.FORMAT_VERSION, 7]))
	f.close()
	var with_broken := save.load_chunk_edits()
	check(not with_broken.has_chunk(Vector3i(9, 9, 9)) and FileAccess.file_exists(broken + ".corrompu"),
		"chunk illisible : ignoré, copie gardée en .corrompu")
	_cleanup_test_world()


func _test_unknown_player_entries() -> void:
	# Inventaire : clés inconnues (id d'une autre version, d'un pack, clé texte)
	# gardées telles quelles, jamais montrées ni utilisées.
	var text := '{"%d": 12, "500": 7, "waystone:marble": 3, "%d": 4, "%d": 2}' % [Blocks.STONE, Blocks.WATER, Blocks.UNKNOWN]
	var inv := Inventory.new()
	inv.load_dict(JSON.parse_string(text))
	check(inv.get_count(Blocks.STONE) == 12 and inv.get_count(Blocks.WATER) == 0 and inv.get_count(Blocks.UNKNOWN) == 0,
		"blocs connus lus comme avant (eau et bloc inconnu non stockables)")
	var expected := {Blocks.text_key(Blocks.STONE): 12, "500": 7, "waystone:marble": 3}
	check(inv.to_save() == expected, "entrées inconnues gardées, blocs connus par clé texte (%s)" % inv.to_save())
	check(inv.to_network() == {str(Blocks.STONE): 12}, "le joueur ne reçoit que les blocs connus")
	check(inv.get_unknown() == {"500": 7, "waystone:marble": 3}, "get_unknown")
	check("\"500\": 7" in JSON.stringify(inv.to_save(), "", false) or "\"500\":7" in JSON.stringify(inv.to_save()),
		"réécrites en entiers (%s)" % JSON.stringify(inv.to_save()))
	inv.add(Blocks.DIRT, 2)
	inv.remove(Blocks.STONE, 12)
	check(inv.get_unknown() == {"500": 7, "waystone:marble": 3}, "ajouts et retraits ne les touchent pas")
	var copy := Inventory.new()
	copy.load_dict(JSON.parse_string(JSON.stringify(inv.to_save())))
	check(copy.to_save() == inv.to_save(), "aller-retour JSON à l'identique")

	# Barre : entrées inconnues gardées à leur place, vidées pour l'affichage.
	var bar := [Blocks.STONE, 500, Blocks.AIR, "waystone:marble", Blocks.AIR, Blocks.AIR, Blocks.AIR, Blocks.AIR, Blocks.TOTEM]
	var slots := Hotbar.sanitize(bar)
	check(slots == PackedInt32Array([Blocks.STONE, 0, 0, 0, 0, 0, 0, 0, Blocks.TOTEM]), "affichées vides")
	var unknown := Hotbar.unknown_entries(bar)
	check(unknown == {1: 500, 3: "waystone:marble"}, "entrées inconnues relevées (%s)" % unknown)
	check(Hotbar.with_unknown(slots, unknown) == bar, "remises à leur place à la sauvegarde")
	check(Hotbar.unknown_entries(JSON.parse_string(JSON.stringify(bar))) == unknown, "relevées aussi après JSON (entiers)")
	# Case reprise par le joueur : l'entrée va dans la première case vide,
	# sinon après la barre.
	slots[1] = Blocks.DIRT
	var moved := Hotbar.with_unknown(slots, unknown)
	check(moved[1] == Blocks.DIRT and moved[2] == 500 and moved[3] == "waystone:marble", "case reprise : première case vide (%s)" % [moved])
	var full := PackedInt32Array([1, 2, 3, 4, 6, 8, 9, 10, Blocks.TOTEM])
	var kept := Hotbar.with_unknown(full, unknown)
	check(kept.size() == WS.HOTBAR_SIZE + 2 and kept.slice(WS.HOTBAR_SIZE) == [500, "waystone:marble"]
		and Hotbar.sanitize(kept) == full, "barre pleine : gardées après la dernière case (%s)" % [kept])
	check(Hotbar.with_unknown(Hotbar.sanitize(kept), Hotbar.unknown_entries(kept)) == kept, "stable d'une sauvegarde à l'autre")
	check(Hotbar.unknown_entries("abc").is_empty() and Hotbar.with_unknown(full, {}) == Array(full), "rien d'inconnu : rien ne change")

	# Fichier du joueur : relu puis réécrit à l'identique.
	var proof := PlayerToken.proof("jeton-inconnu-12345", "monde")
	var p := ServerPlayer.new(7, "Curieux", proof)
	var d := p.to_dict()
	d["inventory"] = JSON.parse_string(text)
	d["hotbar"] = bar
	var stored: Dictionary = JSON.parse_string(JSON.stringify(d))
	p.load_dict(stored)
	check(p.hotbar == PackedInt32Array([Blocks.STONE, 0, 0, 0, 0, 0, 0, 0, Blocks.TOTEM]), "barre du joueur affichée sans inconnu")
	var out: Dictionary = JSON.parse_string(JSON.stringify(p.to_dict()))
	var air := Blocks.text_key(Blocks.AIR)
	var bar_keys := [Blocks.text_key(Blocks.STONE), 500.0, air, "waystone:marble", air, air, air, air, Blocks.text_key(Blocks.TOTEM)]
	check(out["hotbar"] == bar_keys, "barre réécrite en clés texte, inconnues à leur place (%s)" % [out["hotbar"]])
	var again := ServerPlayer.new(8, "Curieux", proof)
	again.load_dict(out)
	check(JSON.parse_string(JSON.stringify(again.to_dict())) == out, "puis relue et réécrite à l'identique")
	var inv_out: Dictionary = out["inventory"]
	check(inv_out.get("500") == 7.0 and inv_out.get("waystone:marble") == 3.0 and not inv_out.has(str(Blocks.WATER)),
		"inventaire réécrit avec ses entrées inconnues (%s)" % inv_out)
	# Le joueur change sa barre : les entrées inconnues ne sont pas perdues.
	p.hotbar = Hotbar.sanitize([Blocks.STONE, Blocks.DIRT, Blocks.SAND])
	var after: Array = p.to_dict()["hotbar"]
	check(after.has(500) and after.has("waystone:marble"), "barre changée : entrées inconnues toujours là (%s)" % [after])


## Le champ qu'une version plus récente aurait ajouté (règles du monde, carnet…).
const FUTURE_FIELD := {"regles": "voyage", "n": 3, "liste": [1, 2.5, "x", {"k": 4}]}


func _test_unknown_save_fields() -> void:
	check(SaveData.as_read(JSON.parse_string('{"a": [1, {"b": 2}], "c": 2.5}')) == {"a": [1, {"b": 2}], "c": 2.5}
		and typeof(SaveData.as_read(JSON.parse_string("[3]"))[0]) == TYPE_INT, "nombres entiers relus en entiers, jusque dans les tableaux")
	_cleanup_test_world()
	var save := WorldSave.load_or_create(TEST_WORLD, TEST_SEED)
	var world_path := save.get_dir().path_join("world.json")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(world_path))
	d["waystone:futur"] = FUTURE_FIELD
	var f := FileAccess.open(world_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	# Ouvrir le monde le réécrit (load_or_create), puis une partie l'enregistre.
	var opened := WorldSave.load_or_create(TEST_WORLD, 1)
	check(opened != null and opened.world_seed == TEST_SEED, "monde rouvert")
	opened.world_time = 3.5
	check(opened.store_to_disk() == OK, "enregistré")
	var text := FileAccess.get_file_as_string(world_path)
	var reread: Dictionary = JSON.parse_string(text)
	var future_read: Variant = JSON.parse_string(JSON.stringify(FUTURE_FIELD)) # nombres en flottants, comme relus
	check(reread.get("waystone:futur") == future_read and not "3.0" in text and not "4.0" in text,
		"world.json : champ inconnu réécrit à l'identique (%s)" % [reread.get("waystone:futur")])
	check(float(reread["world_time"]) == 3.5 and str(reread["seed"]) == str(TEST_SEED), "champs connus à jour")
	check(not FileAccess.file_exists(world_path + ".tmp"), "world.json : pas de fichier temporaire laissé")
	# Joueur : fichier écrit à la main avec un champ d'une version plus récente.
	var key := Nickname.key_of("Voyageur")
	var proof := PlayerToken.proof(PlayerToken.generate(), opened.uid)
	var pd := {"nickname": "Voyageur", "proof": proof, "inventory": {"1": 4}, "waystone:futur": FUTURE_FIELD}
	opened.store_player(key, pd)
	var p := ServerPlayer.new(3, "Voyageur", proof)
	p.load_dict(opened.load_player(key))
	p.inventory.add(Blocks.DIRT, 2)
	check(opened.store_player(key, p.to_dict()) == OK, "joueur enregistré")
	var player_text := FileAccess.get_file_as_string(opened.get_dir().path_join(WorldSave.player_file(key)))
	var stored: Dictionary = JSON.parse_string(player_text)
	check(stored.get("waystone:futur") == future_read and not "3.0" in player_text,
		"joueur : champ inconnu réécrit à l'identique (%s)" % [stored.get("waystone:futur")])
	check(int(stored["inventory"][Blocks.text_key(Blocks.DIRT)]) == 2 and int(stored["inventory"][Blocks.text_key(Blocks.STONE)]) == 4
		and stored["inventory"].size() == 2, "joueur : inventaire à jour, réécrit en clés texte (%s)" % [stored["inventory"]])
	# Le jeton d'une sauvegarde du jalon 3 est lu (preuve) mais jamais réécrit.
	var old := ServerPlayer.new(4, "Ancien", proof)
	old.load_dict({"nickname": "Ancien", "token": "jeton-secret"})
	check(not old.to_dict().has("token"), "l'ancien jeton n'est pas gardé")
	_cleanup_test_world()


func _test_interrupted_saves() -> void:
	_cleanup_test_world()
	var save := WorldSave.load_or_create(TEST_WORLD, TEST_SEED)
	# --- Joueur : écrit d'un coup ; illisible = gardé, pas « nouveau joueur ».
	var key := Nickname.key_of("Abime")
	var path := save.get_dir().path_join(WorldSave.player_file(key))
	check(save.store_player(key, {"nickname": "Abime", "inventory": {"1": 40}}) == OK
		and not FileAccess.file_exists(path + ".tmp"), "joueur écrit, pas de fichier temporaire laissé")
	check(not save.is_player_unreadable(key) and not save.is_player_unreadable("personne"), "lisible / absent")
	var full := FileAccess.get_file_as_string(path)
	var cut := full.substr(0, full.length() / 2)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(cut)
	f.close()
	check(save.is_player_unreadable(key) and FileAccess.file_exists(path + ".corrompu")
		and FileAccess.get_file_as_string(path + ".corrompu") == cut, "joueur coupé : illisible, copie .corrompu")
	check(save.load_player(key).is_empty(), "rien à charger")
	# Écriture coupée entre l'effacement de l'ancien fichier et le renommage.
	DirAccess.remove_absolute(path)
	f = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	f.store_string(full)
	f.close()
	check(not save.is_player_unreadable(key) and int(save.load_player(key)["inventory"]["1"]) == 40
		and FileAccess.file_exists(path), "joueur repris depuis le fichier temporaire")
	# --- Chunks : écrits dans un .tmp puis renommés ; .tmp repris.
	var edits := ChunkEdits.new()
	var c := Vector3i(2, 3, 4)
	var pos := c * WS.CHUNK_SIZE + Vector3i(1, 2, 3)
	edits.set_block(pos, Blocks.BRICKS, Blocks.AIR)
	check(save.store_chunk_edits(edits) == OK, "chunk écrit")
	var bin := save.chunks_dir().path_join(ChunkEdits.chunk_key(c) + ".bin")
	var good := FileAccess.get_file_as_bytes(bin)
	check(not good.is_empty() and not FileAccess.file_exists(bin + ".tmp"), "chunk : pas de fichier temporaire laissé")
	f = FileAccess.open(bin + ".tmp", FileAccess.WRITE)
	f.store_buffer(good)
	f.close()
	f = FileAccess.open(bin, FileAccess.WRITE)
	f.store_buffer(good.slice(0, good.size() - 3))
	f.close()
	var loaded := save.load_chunk_edits()
	check(loaded.get_block(pos) == Blocks.BRICKS, "chunk coupé : repris depuis .bin.tmp")
	check(FileAccess.get_file_as_bytes(bin) == good and not FileAccess.file_exists(bin + ".tmp")
		and FileAccess.file_exists(bin + ".corrompu"), "fichier remis en place, copie de l'abîmé gardée")
	# .bin effacé avant le renommage : le .bin.tmp seul est repris.
	DirAccess.rename_absolute(bin, bin + ".tmp")
	check(save.load_chunk_edits().get_block(pos) == Blocks.BRICKS and FileAccess.file_exists(bin),
		"chunk seul en .bin.tmp : repris")
	# Chunk revenu à l'état d'origine : son .bin et un vieux .tmp disparaissent.
	DirAccess.copy_absolute(bin, bin + ".tmp")
	edits.set_block(pos, Blocks.AIR, Blocks.AIR)
	check(save.store_chunk_edits(edits) == OK and not FileAccess.file_exists(bin)
		and not FileAccess.file_exists(bin + ".tmp"), "chunk d'origine : fichiers supprimés (pas de .tmp repris ensuite)")
	# --- world.json : écrit d'un coup ; coupé, repris depuis son .tmp.
	var world_path := save.get_dir().path_join("world.json")
	var world_text := FileAccess.get_file_as_string(world_path)
	DirAccess.rename_absolute(world_path, world_path + ".tmp")
	check(WorldSave.exists(TEST_WORLD), "world.json seul en .tmp : le monde existe")
	check(WorldSave.stored_worldgen_version(TEST_WORLD) == WS.WORLDGEN_VERSION, "version lue dans le .tmp")
	f = FileAccess.open(world_path, FileAccess.WRITE)
	f.store_string(world_text.substr(0, world_text.length() / 2))
	f.close()
	var reopened := WorldSave.load_or_create(TEST_WORLD, 1)
	check(reopened != null and reopened.world_seed == TEST_SEED and FileAccess.file_exists(world_path + ".corrompu"),
		"world.json coupé : repris depuis son .tmp, copie gardée")
	_cleanup_test_world()


func _test_newer_chunk_locked() -> void:
	_cleanup_test_world()
	var save := WorldSave.load_or_create(TEST_WORLD, TEST_SEED)
	DirAccess.make_dir_recursive_absolute(save.chunks_dir())
	var c := Vector3i(6, 2, 6)
	var newer := _chunk_bytes({10: Blocks.PLANKS})
	newer[0] = ChunkEdits.FORMAT_VERSION + 1
	check(ChunkEdits.is_newer_format(newer) and not ChunkEdits.is_newer_format(_chunk_bytes({}))
		and not ChunkEdits.is_newer_format(PackedByteArray()), "format plus récent reconnu")
	var bin := save.chunks_dir().path_join(ChunkEdits.chunk_key(c) + ".bin")
	var f := FileAccess.open(bin, FileAccess.WRITE)
	f.store_buffer(newer)
	f.close()
	var edits := save.load_chunk_edits()
	check(edits.is_locked(c) and not edits.has_chunk(c) and edits.is_locked_at(c * WS.CHUNK_SIZE + Vector3i(15, 15, 15))
		and not edits.is_locked(c + Vector3i.RIGHT), "chunk verrouillé (lui seul)")
	check(not FileAccess.file_exists(bin + ".corrompu"), "pas traité comme un fichier abîmé")
	# Même si on le modifie (le serveur le refuse), son fichier n'est jamais réécrit.
	edits.set_block(c * WS.CHUNK_SIZE, Blocks.STONE, Blocks.AIR)
	check(save.store_chunk_edits(edits) == OK and FileAccess.get_file_as_bytes(bin) == newer, "jamais réécrit")
	edits.set_block(c * WS.CHUNK_SIZE, Blocks.AIR, Blocks.AIR)
	check(save.store_chunk_edits(edits) == OK and FileAccess.get_file_as_bytes(bin) == newer, "jamais supprimé")
	_cleanup_test_world()


func _test_saved_block_keys() -> void:
	var ns := WS.BASE_NAMESPACE
	check(Blocks.id_of_saved(ns + "stone") == Blocks.STONE and Blocks.id_of_saved(Blocks.DIRT) == Blocks.DIRT
		and Blocks.id_of_saved(float(Blocks.SAND)) == Blocks.SAND, "id ou clé texte d'un bloc connu")
	check(Blocks.id_of_saved(ns + "marble") == -1 and Blocks.id_of_saved("stone") == -1 and Blocks.id_of_saved(500) == -1
		and Blocks.id_of_saved(2.5) == -1 and Blocks.id_of_saved(null) == -1, "le reste n'est pas un bloc connu")
	for id in Blocks.COUNT:
		check(Blocks.id_of_saved(ns + Blocks.DEFS[id]["key"]) == id, "clé de %s" % Blocks.DEFS[id]["key"])
	# Inventaire d'une version suivante (clés texte), mêlé à l'ancienne forme.
	var inv := Inventory.new()
	inv.load_dict(JSON.parse_string('{"1": 5, "waystone:stone": 12, "waystone:planks": 3, "waystone:marble": 2}'))
	check(inv.get_count(Blocks.STONE) == 17 and inv.get_count(Blocks.PLANKS) == 3, "deux formes additionnées")
	check(inv.to_save() == {ns + "stone": 17, ns + "planks": 3, "waystone:marble": 2},
		"réécrit sous une seule forme, l'inconnu gardé (%s)" % inv.to_save())
	# Barre : clé texte reconnue ; cases au-delà de la barre gardées, même connues.
	var bar := [ns + "dirt", Blocks.STONE, 0, 0, 0, 0, 0, 0, Blocks.TOTEM, Blocks.GRASS, "pack:x"]
	var slots := Hotbar.sanitize(bar)
	check(slots == PackedInt32Array([Blocks.DIRT, Blocks.STONE, 0, 0, 0, 0, 0, 0, Blocks.TOTEM]), "clé texte lue dans la barre")
	var unknown := Hotbar.unknown_entries(bar)
	check(unknown == {9: Blocks.GRASS, 10: "pack:x"}, "cases en trop gardées (%s)" % unknown)
	var tail := Array(PackedInt32Array(Hotbar.DEFAULT)) + [Blocks.GRASS]
	check(Hotbar.with_unknown(Hotbar.sanitize(tail), Hotbar.unknown_entries(tail)) == tail,
		"barre plus longue : aller-retour identique")
	var reported := [1, 1500, "pack:x", 2, 0, 0, 0, 0, 7, 3]
	check(Hotbar.with_unknown(Hotbar.sanitize(reported), Hotbar.unknown_entries(reported)) == reported,
		"cas de la relecture : la 10e case reste")


func _test_block_text_keys() -> void:
	var seen := {}
	for id in Blocks.COUNT:
		var key := Blocks.text_key(id)
		check(key == WS.BASE_NAMESPACE + Blocks.DEFS[id]["key"] and Blocks.id_of(key) == id,
			"aller-retour clé texte de l'id %d (%s)" % [id, key])
		seen[key] = true
	check(seen.size() == Blocks.COUNT, "clés texte uniques")
	check(Blocks.text_key(Blocks.AIR) == "waystone:air" and Blocks.text_key(Blocks.UNKNOWN) == "waystone:unknown"
		and Blocks.text_key(Blocks.STONE) == "waystone:stone", "exemples (air, inconnu, pierre)")
	check(Blocks.text_key(-1) == "" and Blocks.text_key(Blocks.COUNT) == "", "id inconnu : pas de clé")
	check(Blocks.id_of("stone") == -1 and Blocks.id_of("waystone:marbre") == -1 and Blocks.id_of("") == -1,
		"sans espace de noms ou bloc absent : -1")
	var table := Blocks.name_table()
	check(table.size() == Blocks.COUNT and table["waystone:stone"] == Blocks.STONE
		and table["waystone:unknown"] == Blocks.UNKNOWN, "name_table : %d entrées" % table.size())
	check(Blocks.id_of_saved("waystone:lantern") == Blocks.LANTERN, "id_of_saved passe par id_of")


func _test_block_table() -> void:
	var r := BlockTable.check(null)
	check(r["ok"] and r["conflicts"].is_empty() and r["unknown"].is_empty(), "pas de table (format 1) : identité")
	# Table relue de JSON (ids en flottants).
	var exact: Dictionary = JSON.parse_string(JSON.stringify(Blocks.name_table()))
	r = BlockTable.check(exact)
	check(r["ok"] and r["unknown"].is_empty(), "table exacte : ok")
	var clash := exact.duplicate()
	clash["waystone:stone"] = 7
	r = BlockTable.check(clash)
	check(not r["ok"] and r["conflicts"].size() == 1 and "waystone:stone" in r["conflicts"][0],
		"bloc connu sous un autre id : conflit (%s)" % [r["conflicts"]])
	var stolen := {"monmod:marbre": float(Blocks.STONE)}
	check(not BlockTable.check(stolen)["ok"], "bloc inconnu sous un id du jeu : conflit")
	check(not BlockTable.check({"monmod:a": 1500, "monmod:b": 1500})["ok"], "deux blocs inconnus sous le même id : conflit")
	var newer := exact.duplicate()
	newer["monmod:marbre"] = 1500.0
	newer["waystone:marble"] = float(Blocks.COUNT)
	r = BlockTable.check(newer)
	check(r["ok"] and r["unknown"] == {"monmod:marbre": 1500, "waystone:marble": Blocks.COUNT},
		"blocs inconnus (pack, version plus récente) gardés (%s)" % [r["unknown"]])
	var merged := BlockTable.merged(newer)
	check(merged.size() == Blocks.COUNT + 2 and merged["monmod:marbre"] == 1500 and merged["waystone:stone"] == Blocks.STONE,
		"merged : table du jeu plus les inconnus, rien d'écrasé")
	check(BlockTable.merged(null) == Blocks.name_table(), "merged sans table : celle du jeu")
	var odd := {"waystone:stone": "un", "monmod:x": 2.5, "monmod:y": -4}
	r = BlockTable.check(odd)
	check(r["ok"] and r["unknown"].is_empty(), "ids illisibles ignorés (avertissement)")
	check(BlockTable.merged(odd) == Blocks.name_table(), "et pas réécrits")


## world.json du monde de test, relu.
func _read_world_json() -> Dictionary:
	var path := WorldSave.world_dir(TEST_WORLD).path_join("world.json")
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _write_world_json(d: Dictionary) -> void:
	var f := FileAccess.open(WorldSave.world_dir(TEST_WORLD).path_join("world.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()


func _test_world_save_format2() -> void:
	_cleanup_test_world()
	var created := WorldSave.load_or_create(TEST_WORLD, TEST_SEED)
	check(created != null and created.format_version == WS.SAVE_FORMAT_VERSION, "nouveau monde au format %d" % WS.SAVE_FORMAT_VERSION)
	var d := _read_world_json()
	check(int(d["format_version"]) == WS.SAVE_FORMAT_VERSION and SaveData.as_read(d["blocks"]) == Blocks.name_table(),
		"nouveau monde : format du jeu et table des blocs écrits")
	var table := SaveData.as_read(d["blocks"]) as Dictionary
	for id in range(Blocks.WAYSTONE_FOOT, Blocks.MOTHER_LIT + 1):
		check(int(table.get(Blocks.text_key(id), -1)) == id, "table des blocs : %s (%d)" % [Blocks.text_key(id), id])
	# Monde du format 1 (jalon 7) : ni table, ni format 2.
	d.erase("blocks")
	d["format_version"] = WS.SAVE_FORMAT_LEGACY
	_write_world_json(d)
	var old := WorldSave.load_or_create(TEST_WORLD, 1)
	check(old != null and old.world_seed == TEST_SEED, "monde du format 1 ouvert")
	d = _read_world_json()
	check(int(d["format_version"]) == WS.SAVE_FORMAT_VERSION and SaveData.as_read(d["blocks"]) == Blocks.name_table(),
		"réécrit au format du jeu avec la table complète (%s)" % [d.get("blocks")])
	# Entrée inconnue de la table (pack) : gardée à la réécriture.
	d["blocks"]["monmod:marbre"] = 1500
	_write_world_json(d)
	var with_pack := WorldSave.load_or_create(TEST_WORLD, 1)
	check(with_pack != null and with_pack.blocks_unknown == {"monmod:marbre": 1500}, "entrée inconnue lue")
	with_pack.world_time = 2.0
	check(with_pack.store_to_disk() == OK, "monde enregistré")
	d = _read_world_json()
	check(int(d["blocks"]["monmod:marbre"]) == 1500 and d["blocks"].size() == Blocks.COUNT + 1,
		"entrée inconnue gardée à la réécriture")
	# Conflit : monde refusé, rien n'est écrit.
	d["blocks"]["waystone:stone"] = 7
	_write_world_json(d)
	var world_path := WorldSave.world_dir(TEST_WORLD).path_join("world.json")
	var bytes := FileAccess.get_file_as_bytes(world_path)
	var refused := WorldSave.load_or_create(TEST_WORLD, 1)
	check(refused == null, "table en conflit : monde non ouvert")
	check(FileAccess.get_file_as_bytes(world_path) == bytes and not FileAccess.file_exists(world_path + ".tmp"),
		"world.json identique octet pour octet")
	check(TEST_WORLD in WorldSave.last_open_error and "table de blocs incompatible" in WorldSave.last_open_error,
		"message lisible pour le menu (%s)" % WorldSave.last_open_error)
	var direct := WorldSave.new(TEST_WORLD)
	check(direct.from_dict(d) == ERR_INVALID_DATA and not direct.block_conflicts.is_empty(), "from_dict : ERR_INVALID_DATA")
	# Format plus récent : jamais rabaissé.
	d["blocks"]["waystone:stone"] = Blocks.STONE
	d["format_version"] = 9
	_write_world_json(d)
	var newer := WorldSave.load_or_create(TEST_WORLD, 1)
	check(newer != null and newer.format_version == 9 and WorldSave.last_open_error.is_empty(), "format 9 relu")
	check(int(_read_world_json()["format_version"]) == 9, "format 9 réécrit tel quel")
	_cleanup_test_world()


func _test_player_save_text_keys() -> void:
	var ns := WS.BASE_NAMESPACE
	# Inventaire.
	var inv := Inventory.new()
	inv.load_dict(JSON.parse_string('{"1": 12}'))
	check(inv.to_save() == {ns + "stone": 12}, "ancien inventaire (ids) réécrit en clés texte (%s)" % inv.to_save())
	inv.load_dict(JSON.parse_string('{"1": 12, "500": 7, "waystone:marbre": 3}'))
	check(inv.to_save() == {ns + "stone": 12, "500": 7, "waystone:marbre": 3}, "entrées inconnues gardées (%s)" % inv.to_save())
	check(inv.to_network() == {str(Blocks.STONE): 12}, "réseau : ids des seuls blocs connus (%s)" % inv.to_network())
	inv.load_dict(JSON.parse_string('{"1": 5, "waystone:stone": 12}'))
	check(inv.get_count(Blocks.STONE) == 17 and inv.to_save() == {ns + "stone": 17}, "les deux formes additionnées")
	var copy := Inventory.new()
	copy.load_dict(JSON.parse_string(JSON.stringify(inv.to_save())))
	check(copy.to_save() == inv.to_save(), "aller-retour JSON")
	# Barre : ancienne barre en ids réécrite en clés texte.
	var air := Blocks.text_key(Blocks.AIR)
	var old_bar := [Blocks.STONE, Blocks.DIRT, 0, 0, 0, 0, 0, 0, Blocks.TOTEM]
	var keys := Hotbar.to_save(Hotbar.sanitize(old_bar), Hotbar.unknown_entries(old_bar))
	check(keys == [ns + "stone", ns + "dirt", air, air, air, air, air, air, ns + "totem"],
		"barre en ids réécrite en clés texte (%s)" % [keys])
	check(Hotbar.sanitize(keys) == Hotbar.sanitize(old_bar) and Hotbar.unknown_entries(keys).is_empty(),
		"« waystone:air » relu comme case vide, pas comme inconnu")
	var bar: Array = JSON.parse_string(JSON.stringify([ns + "stone", "pack:fougere", air, 1500, air, air, air, air,
		ns + "totem", ns + "planks"]))
	var saved := Hotbar.to_save(Hotbar.sanitize(bar), Hotbar.unknown_entries(bar))
	check(saved == SaveData.as_read(bar), "barre texte avec inconnues : réécrite à l'identique (%s)" % [saved])
	check(Hotbar.to_save(Hotbar.sanitize(saved), Hotbar.unknown_entries(saved)) == saved, "stable d'une sauvegarde à l'autre")
	# Fichier complet d'un joueur : aller-retour JSON à l'identique.
	var proof := PlayerToken.proof("jeton-cles-12345", "monde")
	var p := ServerPlayer.new(5, "Cles", proof)
	p.position = Vector3(100.5, 70.0, 200.25) # dans le monde (relue telle quelle)
	p.inventory.load_dict({"1": 3, "waystone:log": 4, "monmod:x": 2})
	p.hotbar = Hotbar.sanitize([Blocks.LOG, Blocks.AIR, Blocks.STONE])
	p.hotbar_unknown = {1: "monmod:x"}
	var text := JSON.stringify(p.to_dict())
	var q := ServerPlayer.new(6, "Cles", proof)
	q.load_dict(JSON.parse_string(text))
	check(JSON.stringify(q.to_dict()) == text, "joueur relu puis réécrit à l'identique")
	var d: Dictionary = JSON.parse_string(text)
	check(d["inventory"] == {ns + "stone": 3.0, ns + "log": 4.0, "monmod:x": 2.0}
		and d["hotbar"][0] == ns + "log" and d["hotbar"][1] == "monmod:x" and d["hotbar"][2] == ns + "stone",
		"fichier du joueur en clés texte (%s)" % text)


# --- Carnet de route (jalon 8) : logique pure ---------------------------------------

func _test_journal() -> void:
	var j := Journal.new()
	check(j.count(Journal.MATIERES) == 0 and not j.pistes_done and j.version == WS.JOURNAL_VERSION, "carnet neuf : vide")
	check(j.note(Journal.MATIERES, "waystone:log", {"day": 1}), "première fois : notée")
	check(not j.note(Journal.MATIERES, "waystone:log", {"day": 5}), "deuxième fois : rien")
	check(j.entry_of(Journal.MATIERES, "waystone:log") == {"day": 1}, "une entrée n'est jamais réécrite")
	check(not j.note("inconnue", "waystone:x") and not j.note(Journal.MATIERES, ""), "catégorie inconnue, clé vide : refusées")
	j.add_stat(Journal.STAT_GATHERED, 1)
	j.add_stat(Journal.STAT_GATHERED, 1)
	j.add_stat(Journal.STAT_ON_FOOT, 2.5)
	check(j.stat(Journal.STAT_GATHERED) == 2.0 and j.stat(Journal.STAT_ON_FOOT) == 2.5, "statistiques additionnées")
	check(j.max_stat(Journal.STAT_HIGHEST, 80) and not j.max_stat(Journal.STAT_HIGHEST, 70)
		and j.stat(Journal.STAT_HIGHEST) == 80.0, "maximum gardé")
	check(typeof(j.stats[Journal.STAT_GATHERED]) == TYPE_INT, "compteur entier écrit en entier")
	# Plafond par catégorie.
	var big := Journal.new()
	for i in WS.JOURNAL_MAX_ENTRIES:
		big.note(Journal.CONTREES, "waystone:c%d" % i)
	check(big.count(Journal.CONTREES) == WS.JOURNAL_MAX_ENTRIES and not big.note(Journal.CONTREES, "waystone:de_trop"),
		"au plus %d entrées par catégorie" % WS.JOURNAL_MAX_ENTRIES)
	var swollen := {"entries": {Journal.CONTREES: {}}}
	for i in WS.JOURNAL_MAX_ENTRIES + 20:
		swollen["entries"][Journal.CONTREES]["waystone:c%d" % i] = {"day": 1}
	big.load_save(swollen)
	check(big.count(Journal.CONTREES) == WS.JOURNAL_MAX_ENTRIES, "fichier gonflé : le reste est ignoré à la lecture")
	# Inconnues gardées, aller-retour JSON, réseau sans inconnues.
	var saved := {
		"version": 1,
		"entries": {
			Journal.CONTREES: {"waystone:forest": {"day": 1, "at": [1024, 980]}, "waystone:volcan": {"day": 2}},
			Journal.MATIERES: {"waystone:log": {"day": 1, "note": "futur"}, "waystone:sand": "abîmée", "": {"day": 1}},
			Journal.SAVOIR_FAIRE: {"waystone:planks": {"day": 1}},
			Journal.ETAPES: {},
			Journal.PIERRES: {},
			Journal.FRAGMENTS: {},
			"souvenirs": {"waystone:coquillage": {"day": 3}},
		},
		"stats": {Journal.STAT_ON_FOOT: 1834.5, Journal.STAT_DAYS: 3, "waystone:nage": 12, "waystone:bizarre": "x"},
		"pistes_done": true,
		"last_day": 3,
		"waystone:futur": FUTURE_FIELD,
	}
	var r := Journal.new()
	r.load_save(JSON.parse_string(JSON.stringify(saved)))
	check(r.has(Journal.CONTREES, "waystone:forest") and r.entry_of(Journal.CONTREES, "waystone:forest")["at"] == [1024, 980],
		"contrée relue, lieu en entiers")
	check(r.pistes_done and r.last_day == 3 and r.stat(Journal.STAT_DAYS) == 3.0, "pistes, dernier jour, jours relus")
	check(not r.has(Journal.MATIERES, "waystone:sand") and r.count(Journal.MATIERES) == 1, "entrée mal formée : pas utilisée")
	var out: Dictionary = JSON.parse_string(JSON.stringify(r.to_save()))
	var expected: Dictionary = JSON.parse_string(JSON.stringify(saved))
	check(out == expected, "aller-retour à l'identique, inconnues comprises (%s)" % [out])
	var again := Journal.new()
	again.load_save(out)
	check(JSON.stringify(again.to_save()) == JSON.stringify(r.to_save()), "et stable")
	var net := r.to_network()
	check(not net.has("waystone:futur") and not net["entries"].has("souvenirs") and not net.has("last_day"),
		"réseau : ni champ, ni catégorie inconnus")
	check(not net["entries"][Journal.CONTREES].has("waystone:volcan") and net["entries"][Journal.CONTREES].has("waystone:forest"),
		"réseau : entrée sans données du carnet non envoyée")
	check(not net["stats"].has("waystone:nage") and not net["stats"].has("waystone:bizarre")
		and net["stats"][Journal.STAT_ON_FOOT] == 1834.5, "réseau : statistiques connues seulement")
	var client := Journal.new()
	client.load_save(JSON.parse_string(JSON.stringify(net)))
	check(client.has(Journal.SAVOIR_FAIRE, "waystone:planks") and client.pistes_done, "copie du client relue")
	# Version plus récente : jamais rabaissée ; valeur illisible : carnet vide.
	var newer := Journal.new()
	newer.load_save({"version": 7})
	check(newer.to_save()["version"] == 7, "version plus récente gardée")
	var empty := Journal.new()
	empty.load_save(null)
	check(empty.count(Journal.MATIERES) == 0 and not empty.pistes_done, "absent : carnet vide")
	# Matières : blocs du relief, pas les ouvrages fabriqués.
	check(Journal.is_material(Blocks.LOG) and Journal.is_material(Blocks.SNOW) and Journal.is_material(Blocks.GRASS),
		"tronc, neige, herbe : matières")
	check(not Journal.is_material(Blocks.PLANKS) and not Journal.is_material(Blocks.LANTERN)
		and not Journal.is_material(Blocks.TOTEM) and not Journal.is_material(Blocks.AIR)
		and not Journal.is_material(Blocks.WATER) and not Journal.is_material(Blocks.UNKNOWN), "ouvrages, totem, air, eau : non")
	# Sous la terre.
	check(JournalKeeper.is_underground(WS.SEA_LEVEL, WS.SEA_LEVEL - WS.UNDERGROUND_DEPTH - 1.0),
		"loin sous la mer, sous le terrain : sous la terre")
	check(not JournalKeeper.is_underground(WS.SEA_LEVEL - WS.UNDERGROUND_DEPTH - 2, WS.SEA_LEVEL - WS.UNDERGROUND_DEPTH - 1.0),
		"au fond de la mer, sans terrain au-dessus : non")
	check(not JournalKeeper.is_underground(WS.SEA_LEVEL + 20, WS.SEA_LEVEL - WS.UNDERGROUND_DEPTH + 1.0), "pas assez profond : non")


func _test_region_of() -> void:
	var land := WS.COAST_END + 0.1
	check(Journal.region_of(Biomes.FOREST, land, 80.0, 79) == "waystone:forest", "forêt")
	check(Journal.region_of(Biomes.MARSH, land, 66.0, 65) == "waystone:marsh", "marais")
	check(Journal.region_of(Biomes.BEACH, WS.COAST_START + 0.01, 66.0, 65) == "waystone:beach", "plage près de la côte")
	check(Journal.region_of(Biomes.BEACH, WS.COAST_START - 0.01, 66.0, 65) == Journal.REGION_ISLETS, "îlot au large")
	check(Journal.region_of(Biomes.OCEAN, -0.5, WS.SEA_LEVEL, WS.SEA_LEVEL - WS.OPEN_SEA_DEPTH) == Journal.REGION_OPEN_SEA,
		"océan profond : le large")
	check(Journal.region_of(Biomes.OCEAN, -0.05, WS.SEA_LEVEL, WS.SEA_LEVEL - WS.OPEN_SEA_DEPTH + 1) == "",
		"océan côtier : rien")
	check(Journal.region_of(Biomes.MOUNTAINS, land, WS.SNOW_Y, WS.SNOW_Y - 1) == Journal.REGION_PEAKS, "montagne au-dessus de la neige : cimes")
	check(Journal.region_of(Biomes.MOUNTAINS, land, WS.SNOW_Y - 1.0, WS.SNOW_Y - 2) == "waystone:mountains", "en dessous : montagne")
	check(Journal.region_of(-1, 0.0, 0.0, 0) == "" and Journal.region_of(Biomes.COUNT, 0.0, 0.0, 0) == "", "biome invalide : rien")
	for b in Biomes.LAND:
		check(CarnetContent.has_entry(Journal.CONTREES, Journal.region_of(b, land, WS.SEA_LEVEL + 2.0, WS.SEA_LEVEL + 1)),
			"%s : contrée décrite par le carnet" % Biomes.get_display_name(b))
	check(WS.JOURNAL_LAND_REGIONS.size() == Biomes.LAND.size(), "cinq contrées terrestres")
	# Dans un vrai monde : une contrée de chaque sorte, au fil d'une grille.
	var shape := WorldShape.new(TEST_SEED)
	var seen := {}
	for x in range(0, WS.WORLD_SIZE, 16):
		for z in range(0, WS.WORLD_SIZE, 16):
			var col := shape.column(x, z)
			seen[Journal.region_of(col.y, shape.continentalness(x, z), maxf(col.x, WS.SEA_LEVEL), col.x)] = true
	for key in CarnetContent.keys_of(Journal.CONTREES):
		if key != Journal.REGION_PEAKS:
			check(seen.has(key), "contrée « %s » trouvée dans le monde de test" % key)


func _test_discoveries() -> void:
	var d := Discoveries.new()
	check(d.claim(Journal.MATIERES, "waystone:log", "Léa", 1), "Léa la première")
	check(not d.claim(Journal.MATIERES, "waystone:log", "Tom", 2), "Tom ensuite : rien")
	check(d.by_of(Journal.MATIERES, "waystone:log") == "Léa" and d.day_of(Journal.MATIERES, "waystone:log") == 1,
		"le premier seulement, jamais réécrit")
	check(d.by_of(Journal.MATIERES, "waystone:sand") == "" and d.day_of(Journal.MATIERES, "waystone:sand") == 0, "personne")
	check(d.claim(Journal.CONTREES, "waystone:marsh", "Tom", 3), "autre entrée : à Tom")
	var saved: Dictionary = d.to_save()
	saved["souvenirs"] = "futur"
	saved[Journal.MATIERES]["waystone:clay"] = {"par": "Zoé"}
	var r := Discoveries.new()
	r.load_save(JSON.parse_string(JSON.stringify(saved)))
	check(r.by_of(Journal.CONTREES, "waystone:marsh") == "Tom" and r.day_of(Journal.CONTREES, "waystone:marsh") == 3,
		"relues")
	check(not r.claim(Journal.MATIERES, "waystone:clay", "Tom", 4), "mal formée mais présente : pas réclamée à nouveau")
	var out: Dictionary = JSON.parse_string(JSON.stringify(r.to_save()))
	check(out == JSON.parse_string(JSON.stringify(saved)), "inconnues gardées, aller-retour à l'identique (%s)" % [out])
	check(not r.to_network().has("souvenirs") and not r.to_network()[Journal.MATIERES].has("waystone:clay"),
		"réseau : bien formées seulement")
	# Pas un dictionnaire : réécrit tel quel tant que rien n'est découvert.
	var odd := Discoveries.new()
	odd.load_save(JSON.parse_string(JSON.stringify(5)))
	check(JSON.stringify(odd.to_save()) == "5" and odd.to_network().is_empty(), "« discoveries »: 5 gardé tel quel")
	check(odd.claim(Journal.MATIERES, "waystone:log", "Léa", 1), "puis une découverte")
	var after: Variant = JSON.parse_string(JSON.stringify(odd.to_save()))
	check(after is Dictionary and str(after[Journal.MATIERES]["waystone:log"][Discoveries.FIELD_BY]) == "Léa",
		"elle remplace la valeur illisible (%s)" % [after])


func _test_next_piste() -> void:
	var day := 0.4
	var evening := WS.PISTE_EVENING_PHASE + 0.01
	var j := Journal.new()
	var keys := func(phase: float) -> String: return str(Journal.next_piste(j, phase).get("key", ""))
	check(keys.call(day) == "waystone:piste.break", "carnet vide : première piste")
	check(keys.call(evening) == "waystone:piste.evening" and keys.call(0.1) == "waystone:piste.evening",
		"le soir et la nuit : la piste du soir passe devant")
	j.note(Journal.MATIERES, "waystone:stone")
	check(keys.call(day) == "waystone:piste.wood", "une matière : piste du bois")
	# Faites dans le désordre : sautées.
	j.note(Journal.SAVOIR_FAIRE, "waystone:found_base")
	j.note(Journal.SAVOIR_FAIRE, "waystone:summon_raft")
	j.note(Journal.MATIERES, "waystone:log")
	check(keys.call(day) == "waystone:piste.planks", "bois noté : planches")
	j.note(Journal.SAVOIR_FAIRE, "waystone:planks")
	j.note(Journal.SAVOIR_FAIRE, "waystone:workbench")
	check(keys.call(day) == "waystone:piste.helm", "totem et radeau déjà faits : sautés")
	j.note(Journal.SAVOIR_FAIRE, "waystone:take_helm")
	check(keys.call(day) == "waystone:piste.elsewhere", "le jour, la piste du soir attend")
	j.note(Journal.MATIERES, "waystone:sand")
	check(keys.call(day) == "waystone:piste.waystones", "deux matières d'autres contrées (bois et sable) : les pierres")
	check(keys.call(evening) == "waystone:piste.evening", "le soir : la piste du soir")
	j.note(Journal.SAVOIR_FAIRE, "waystone:light_night")
	check(keys.call(evening) == "waystone:piste.waystones", "feu posé : plus de piste du soir")
	# Jalon 9 : la piste des pierres, faite par une pierre de chemin (préfixe),
	# pas par la Pierre-Mère ; elle passe avant celle du carnet.
	j.note(Journal.PIERRES, WS.MOTHER_KEY)
	check(keys.call(day) == "waystone:piste.waystones", "la Pierre-Mère ne fait pas la piste des pierres")
	j.note(Journal.PIERRES, "waystone:stone.4_4")
	check(keys.call(day) == "waystone:piste.journal", "une pierre de chemin vue : la piste du carnet")
	var prefix := {"cat": Journal.PIERRES, "prefix": WS.WAYSTONE_KEY_PREFIX}
	check(Journal.is_known_condition(prefix) and Journal.condition_met(j, prefix)
		and not Journal.condition_met(Journal.new(), prefix), "condition {cat, prefix}")
	check(not Journal.is_known_condition({"cat": Journal.PIERRES, "prefix": ""})
		and not Journal.is_known_condition({"cat": Journal.PIERRES, "prefix": 3}), "préfixe vide ou pas un texte : forme inconnue")
	var mother_only := Journal.new()
	mother_only.note(Journal.PIERRES, WS.MOTHER_KEY)
	mother_only.note(Journal.PIERRES, "monpack:stone.1_1")
	check(not Journal.condition_met(mother_only, prefix) and not Journal.has_prefix(null, Journal.PIERRES, "x"),
		"la Mère et une pierre d'un autre espace de noms ne comptent pas")
	j.pistes_done = true
	check(Journal.next_piste(j, day).is_empty() and Journal.next_piste(j, evening).is_empty(), "pistes_done : plus rien")
	# Conditions : formes connues ; une forme inconnue ne bloque jamais.
	var k := Journal.new()
	check(not Journal.condition_met(k, {"cat": Journal.MATIERES, "any": true}), "any : rien noté")
	check(Journal.condition_met(k, {"forme": "future"}) and not Journal.is_known_condition({"forme": "future"}),
		"forme inconnue : tenue pour faite")
	check(not Journal.condition_met(k, {"ui": "journal"}), "carnet pas encore ouvert")
	var odd := [{"key": "pack:piste", "text": "…", "done": {"forme": "future"}, "evening": false},
		{"key": "waystone:piste.x", "text": "Abats un tronc.", "done": {"cat": Journal.MATIERES, "key": "waystone:log"}, "evening": false}]
	check(Journal.next_piste(k, day, odd).get("key") == "waystone:piste.x", "piste à condition inconnue : sautée")
	check(Journal.next_piste(null, day).is_empty(), "sans carnet : rien")


## content/waystone/carnet.json : lisible hors de l'éditeur, complet, en clés
## texte, touches de l'InputMap.
func _test_carnet_content() -> void:
	var text := FileAccess.get_file_as_string(WS.CARNET_CONTENT_PATH)
	check(not text.is_empty(), "carnet.json lu par FileAccess (%s)" % WS.CARNET_CONTENT_PATH)
	var data := CarnetContent.parse(text)
	check(not data.is_empty() and CarnetContent.data().size() == data.size(), "carnet.json lisible")
	check(CarnetContent.parse("{pas du json").is_empty() and CarnetContent.parse("[1]").is_empty(), "texte illisible : {}")
	# Chaque clé n'apparaît qu'une fois comme entrée (JSON garderait la dernière).
	# Une même clé peut servir dans deux catégories (« waystone:stone » : la
	# matière et la famille des pierres de chemin), jamais deux fois dans une.
	var re := RegEx.create_from_string("\"([a-z0-9_]+:[a-z0-9_.]+)\"\\s*:\\s*\\{")
	var written := re.search_all(text).size()
	var read := 0
	# (« betes » : textes seuls jusqu'à l'étape 9, pas encore une catégorie.)
	for cat: String in Journal.CATEGORIES + ([Journal.BETES] as Array[String]):
		read += (data.get(cat, {}) as Dictionary).size()
	check(read > 0 and written == read, "clés uniques dans chaque catégorie (%d écrites, %d lues)" % [written, read])
	var expected := {
		Journal.CONTREES: ["waystone:forest", "waystone:plains", "waystone:marsh", "waystone:mountains", "waystone:beach",
			Journal.REGION_ISLETS, Journal.REGION_OPEN_SEA, Journal.REGION_PEAKS],
		Journal.MATIERES: [],
		Journal.SAVOIR_FAIRE: [Journal.FOUND_BASE, Journal.SUMMON_RAFT, Journal.TAKE_HELM, Journal.GO_HOME,
			Journal.LIGHT_NIGHT, Journal.WELCOME_GUEST, Journal.RELIGHT_STONE, Journal.TEND_ANIMAL, Journal.SHOO_ANIMAL],
		Journal.ETAPES: [Journal.FIRST_NIGHT, Journal.ONE_KM, Journal.LONG_VOYAGE, Journal.UNDERGROUND, Journal.WORLD_EDGE,
			Journal.ALL_REGIONS, Journal.ONE_WEEK, Journal.FIRST_FAINT, Journal.FIRST_STONE, Journal.MOTHER_LIT],
		# Jalon 9 : la famille de toutes les pierres et la Mère ; 15 fragments
		# puis une gravure par contrée terrestre, îlots et cimes compris.
		Journal.PIERRES: ["waystone:stone", WS.MOTHER_KEY],
		Journal.FRAGMENTS: [],
	}
	for i in WS.FRAGMENT_COUNT:
		expected[Journal.FRAGMENTS].append("%s%02d" % [WS.WAYSTONE_FRAGMENT_PREFIX, i + 1])
	for region: String in WS.JOURNAL_LAND_REGIONS + [Journal.REGION_ISLETS, Journal.REGION_PEAKS]:
		expected[Journal.FRAGMENTS].append(WS.WAYSTONE_ENGRAVING_PREFIX + region.trim_prefix(WS.BASE_NAMESPACE))
	check(expected[Journal.FRAGMENTS].size() == 22, "15 fragments et 7 gravures attendus")
	for id in Blocks.COUNT:
		if Blocks.is_placeable(id) and not Blocks.is_unlimited(id) and id != Blocks.UNKNOWN \
				and not Recipes.makes(id):
			expected[Journal.MATIERES].append(Blocks.text_key(id))
	for key in Items.keys():
		if Items.kind(key) != WS.ITEM_KIND_TOOL and not Recipes.makes(key):
			expected[Journal.MATIERES].append(key)
	for rr: Dictionary in Recipes.LIST:
		expected[Journal.SAVOIR_FAIRE].append(Journal.recipe_key(rr["key"]))
	check(expected[Journal.MATIERES].size() == 19 and expected[Journal.SAVOIR_FAIRE].size() == Recipes.LIST.size() + 9,
		"19 matières (11 blocs, 8 objets), les recettes et 9 gestes attendus")
	for cat: String in expected:
		var have := CarnetContent.keys_of(cat)
		var want: Array = expected[cat]
		var missing := want.filter(func(k: String) -> bool: return not have.has(k))
		var extra := have.filter(func(k: String) -> bool: return not want.has(k))
		check(missing.is_empty() and extra.is_empty(), "%s : %d entrées couvertes (manque %s, en trop %s)"
			% [cat, want.size(), missing, extra])
	check(data.size() == Journal.CATEGORIES.size() + 2 and data.has(Journal.BETES) and not Journal.CATEGORIES.has(Journal.BETES),
		"six catégories, les textes des bêtes et les pistes, rien d'autre")
	# Textes : nom, texte et indice ; clés en « waystone: » ; touches connues.
	var all_texts := PackedStringArray()
	var all_ok := true
	for cat in Journal.CATEGORIES:
		for key in CarnetContent.keys_of(cat):
			all_ok = all_ok and key.begins_with(WS.BASE_NAMESPACE)
			for f: String in [CarnetContent.FIELD_NAME, CarnetContent.FIELD_TEXT, CarnetContent.FIELD_HINT]:
				var v: Variant = data[cat][key].get(f)
				all_ok = all_ok and v is String and not (v as String).is_empty()
				all_texts.append(str(v))
	check(all_ok, "chaque entrée a un nom, un texte et un indice ; clés « waystone:… »")
	var logs_ok := true
	var seen_logs := {}
	var doubled_logs: Array[String] = []
	for cat in Journal.CATEGORIES:
		for key in CarnetContent.keys_of(cat):
			var line: Variant = data[cat][key].get(CarnetContent.FIELD_LOG)
			logs_ok = logs_ok and line is String and (line as String).ends_with(".")
			if line is String and (seen_logs.has(line) or (line as String).count("«") > 1):
				doubled_logs.append(line)
			seen_logs[line] = true
	check(logs_ok, "chaque entrée a sa ligne du journal daté (« log »)")
	check(doubled_logs.is_empty(), "lignes du journal daté toutes différentes, sans guillemets imbriqués (%s)" % [doubled_logs])
	# Le premier rallumage note le savoir-faire et l'étape le même jour : deux
	# lignes qui ne répètent pas le rallumage (ligne calculée, étape 5).
	var relight_log := CarnetContent.log_of(Journal.SAVOIR_FAIRE, Journal.RELIGHT_STONE)
	var first_log := CarnetContent.log_of(Journal.ETAPES, Journal.FIRST_STONE)
	check(not relight_log.begins_with("Rallumé") and not first_log.begins_with("Rallumé"),
		"rallumage : « %s » et « %s »" % [relight_log, first_log])
	check(CarnetContent.log_of(Journal.CONTREES, "waystone:marsh") == "Arrivé dans le marais."
		and CarnetContent.log_of(Journal.SAVOIR_FAIRE, "waystone:lantern") == "Fabriqué la première lanterne."
		and CarnetContent.log_of(Journal.MATIERES, "monpack:fougere_bleue") == "Noté : Fougere bleue.",
		"lignes du journal daté (et générique)")
	check(CarnetContent.name_of(Journal.MATIERES, "waystone:log") == "Tronc"
		and CarnetContent.text_of(Journal.CONTREES, "waystone:marsh").begins_with("L'eau dort entre les roseaux")
		and CarnetContent.hint_of(Journal.SAVOIR_FAIRE, "waystone:lantern") == "Une mousse qui luit, enfermée dans du verre…",
		"textes du plan")
	check(CarnetContent.name_of(Journal.MATIERES, "monpack:fougere_bleue") == "Fougere bleue"
		and CarnetContent.text_of(Journal.MATIERES, "monpack:x") == CarnetContent.GENERIC_TEXT
		and CarnetContent.hint_of("inconnue", "x") == CarnetContent.GENERIC_HINT, "entrée sans données : texte générique")
	var zone := 2 * WS.BASE_ZONE_HALF + 1
	check(("%d × %d" % [zone, zone]) in CarnetContent.text_of(Journal.SAVOIR_FAIRE, Journal.FOUND_BASE),
		"la taille de zone citée est celle du jeu")
	# Pistes.
	var pistes := CarnetContent.pistes()
	check(pistes.size() == 11, "11 pistes (%d)" % pistes.size())
	var piste_keys := {}
	var evenings := 0
	var conds_ok := true
	for p: Dictionary in pistes:
		piste_keys[p["key"]] = true
		all_texts.append(p["text"])
		conds_ok = conds_ok and (p["key"] as String).begins_with(WS.BASE_NAMESPACE + "piste.") \
			and Journal.is_known_condition(p["done"])
		var cond: Dictionary = p["done"]
		if cond.has("cat"):
			conds_ok = conds_ok and Journal.CATEGORIES.has(cond["cat"])
			for k: Variant in ([cond["key"]] if cond.has("key") else cond.get("keys", [])):
				conds_ok = conds_ok and CarnetContent.has_entry(cond["cat"], k)
		if p["evening"]:
			evenings += 1
	check(piste_keys.size() == pistes.size() and conds_ok, "pistes : clés uniques, conditions connues, entrées du carnet")
	check(evenings == 1 and pistes[7]["key"] == "waystone:piste.evening" and pistes[0]["key"] == "waystone:piste.break"
		and pistes[9]["key"] == "waystone:piste.waystones" and pistes[10]["key"] == "waystone:piste.journal",
		"ordre du plan (les pierres avant le carnet), une seule piste du soir")
	check(pistes[9]["done"] == {"cat": Journal.PIERRES, "prefix": WS.WAYSTONE_KEY_PREFIX}
		and "{toggle_map}" in str(pistes[9]["text"]), "piste des pierres : une pierre de chemin, la touche de la carte")
	# Pierres de chemin : page au crayon d'une contrée, ligne calculée d'un rallumage.
	var region_hint := CarnetContent.field_of(Journal.PIERRES, "waystone:stone", CarnetContent.FIELD_HINT_REGION)
	var lit_log := CarnetContent.field_of(Journal.PIERRES, "waystone:stone.3_5", CarnetContent.FIELD_LOG_LIT)
	check(KeyLabels.placeholders(region_hint) == PackedStringArray(["dans_contree"])
		and lit_log.begins_with("Rallumé") and KeyLabels.placeholders(lit_log) == PackedStringArray(["de_contree"]),
		"pierres : « %s », « %s »" % [region_hint, lit_log])
	# L'épilogue (étape « La Pierre-Mère ») : chaque morceau écrit, gabarits
	# de l'épilogue seulement (jamais des touches) ; la Mère embrasée a son texte.
	var epilogue_ok := true
	for f: String in [CarnetContent.FIELD_EPILOGUE, CarnetContent.FIELD_EPILOGUE_TRAVEL, CarnetContent.FIELD_EPILOGUE_WALK,
			CarnetContent.FIELD_EPILOGUE_WITH, CarnetContent.FIELD_EPILOGUE_ABSENT, CarnetContent.FIELD_EPILOGUE_END]:
		var t := CarnetContent.field_of(Journal.ETAPES, Journal.MOTHER_LIT, f)
		epilogue_ok = epilogue_ok and not t.is_empty()
		for ph in KeyLabels.placeholders(t):
			epilogue_ok = epilogue_ok and CarnetContent.EPILOGUE_FIELDS.has(ph)
	check(epilogue_ok and CarnetContent.name_of(Journal.ETAPES, Journal.MOTHER_LIT) == "La Pierre-Mère"
		and CarnetContent.text_of(Journal.ETAPES, Journal.MOTHER_LIT) == "Cinq contrées ont parlé. La Pierre-Mère a répondu."
		and not CarnetContent.field_of(Journal.PIERRES, WS.MOTHER_KEY, CarnetContent.FIELD_TEXT_LIT).is_empty(),
		"épilogue en morceaux, gabarits connus ; texte de la Mère embrasée")
	var unknown_actions := PackedStringArray()
	for t in all_texts:
		for action in KeyLabels.placeholders(t):
			# Gabarits des pierres de chemin (remplis à l'affichage), jamais des touches.
			if not InputMap.has_action(action) and not Waystones.TEMPLATE_FIELDS.has(action):
				unknown_actions.append(action)
	check(unknown_actions.is_empty(), "touches entre accolades : des actions de l'InputMap (%s)" % ", ".join(unknown_actions))


func _test_key_labels() -> void:
	check(KeyLabels.of("break_block") == "clic gauche" and KeyLabels.of("place_block") == "clic droit", "souris")
	check(KeyLabels.of("interact") == "E" and KeyLabels.of("toggle_bag") == "Tab" and KeyLabels.of("jump") == "Espace",
		"clavier (sans affichage : disposition QWERTY) : %s, %s, %s" % [KeyLabels.of("interact"), KeyLabels.of("toggle_bag"), KeyLabels.of("jump")])
	check(KeyLabels.of("action_inconnue") == KeyLabels.NONE, "action inconnue")
	check(KeyLabels.fill("{interact} : prendre la barre, {pas_une_action}, {}") == "E : prendre la barre, {pas_une_action}, {}",
		"fill : actions remplacées, le reste tel quel")
	check(KeyLabels.capitalized("clic droit") == "Clic droit" and KeyLabels.capitalized("") == "", "majuscule")
	var logical := InputEventKey.new()
	logical.keycode = KEY_J
	check(KeyLabels.key_name(logical) == "J" and KeyLabels.of("toggle_journal") == "J" and KeyLabels.of("toggle_map") == "M",
		"touche logique (J du carnet, M de la carte) : la lettre elle-même")
	# Libellés gardés en mémoire (aide du HUD refaite à chaque image), oubliés
	# au retour du focus (KeyLabels.forget).
	var action := &"test_touche_gardee"
	InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F
	InputMap.action_add_event(action, ev)
	check(KeyLabels.of(action) == "F" and KeyLabels.fill("{test_touche_gardee} : essai") == "F : essai", "libellé lu")
	ev.physical_keycode = KEY_G
	check(KeyLabels.of(action) == "F" and KeyLabels.fill("{test_touche_gardee} : essai") == "F : essai",
		"libellé gardé en mémoire")
	KeyLabels.forget()
	check(KeyLabels.of(action) == "G" and KeyLabels.fill("{test_touche_gardee} : essai") == "G : essai",
		"oublié (focus) : relu (%s)" % KeyLabels.of(action))
	InputMap.erase_action(action)
	KeyLabels.forget()
	check(KeyLabels.of(action) == KeyLabels.NONE, "action retirée")
	# Tombée de la nuit (première nuit) : le jour passe sous DAWN_DAYLIGHT.
	var p := DayCycle.nightfall_phase()
	check(p > 0.5 and p < 1.0 and DayCycle.daylight(p - 0.001) >= WS.DAWN_DAYLIGHT
		and DayCycle.daylight(p + 0.001) < WS.DAWN_DAYLIGHT, "tombée de la nuit à la phase %.4f" % p)
	check(DayCycle.nightfall_crossed(2.5, 2.9) and not DayCycle.nightfall_crossed(2.9, 3.5)
		and DayCycle.nightfall_crossed(2.5, 6.9) and not DayCycle.nightfall_crossed(2.9, 2.5),
		"franchie une fois, pas en reculant")


# --- Le carnet à l'écran (jalon 8, touche J) ---------------------------------------------

## Textes calculés du carnet à l'écran : indices des recettes, « sert à »,
## chiffres, « découvert d'abord par », journal daté.
func _test_journal_texts() -> void:
	check(WS.PROTOCOL_VERSION >= 15, "protocole 15 ou plus (carnet à l'écran)")
	# Indice calculé de chaque recette : ses ingrédients, la contrée de chaque
	# matière de contrée, « se fabrique » pour un produit, l'établi.
	for r: Dictionary in Recipes.LIST:
		var hint := Journal.recipe_hint(r)
		var ok := hint.begins_with("Il faut : ") and hint.ends_with(".")
		for e: Variant in r["in"]:
			ok = ok and hint.contains("%s ×%d" % [Items.entry_name(e).to_lower(), r["in"][e]])
			var region := Journal.region_of_resource(e)
			if not region.is_empty():
				ok = ok and hint.contains("(%s)" % CarnetContent.name_of(Journal.CONTREES, region).to_lower())
			elif Journal.is_crafted(e):
				ok = ok and hint.contains("(se fabrique)")
		ok = ok and hint.contains("à l'établi ou au totem") == (r["station"] == Recipes.STATION_BENCH) \
			and hint.contains("au feu de camp") == (r["station"] == Recipes.STATION_FIRE)
		check(ok, "indice de « %s » : %s" % [r["key"], hint])
	check(Journal.recipe_hint(Recipes.find("bricks")) == "Il faut : argile ×3 (plaine) et charbon ×1 (montagne), à l'établi ou au totem.",
		"briques : « %s »" % Journal.recipe_hint(Recipes.find("bricks")))
	check(Journal.recipe_hint(Recipes.find("lantern")).contains("verre ×1 (se fabrique)")
		and Journal.recipe_hint(Recipes.find("lantern")).contains("mousse luisante ×1 (marais)"), "lanterne : verre fabriqué, mousse du marais")
	check(Journal.recipe_hint(Recipes.find("planks")) == "Il faut : tronc ×1 (forêt).", "planches : sans établi")
	check(Journal.recipe_hint(Recipes.find("berry_tart")) == "Il faut : baies ×4 et œuf ×1, au feu de camp.",
		"tourte : « %s »" % Journal.recipe_hint(Recipes.find("berry_tart")))
	check(Journal.recipe_hint({}) != "" and Journal.join_and(PackedStringArray(["a", "b", "c"])) == "a, b et c", "sans ingrédients ; « a, b et c »")
	# « Sert à » : calculé à partir des recettes.
	var sand_uses := Journal.recipes_using(Blocks.SAND)
	check(sand_uses.size() == 1 and sand_uses[0]["key"] == "glass", "le sable sert au verre")
	check(JournalPanel.material_uses_text(Blocks.SAND) == "Sert à : verre."
		and JournalPanel.material_uses_text(Blocks.COAL_ORE) == "Sert à : briques et verre."
		and JournalPanel.material_uses_text(Blocks.DIRT) == "Sert à : bâtir, tout simplement.",
		"« sert à » : %s / %s" % [JournalPanel.material_uses_text(Blocks.SAND), JournalPanel.material_uses_text(Blocks.COAL_ORE)])
	check(JournalPanel.material_found_text(Blocks.GLOWMOSS) == "Se trouve : marais."
		and JournalPanel.material_found_text(Blocks.SAND) == "Se trouve : plage."
		and JournalPanel.material_found_text(Blocks.STONE) == "", "« se trouve »")
	check(JournalPanel.material_uses_text("waystone:egg") == "Sert à : œuf cuit et tourte aux baies."
		and JournalPanel.material_uses_text("waystone:mushroom").begins_with("Sert à : grignoter")
		and JournalPanel.material_uses_text("waystone:feather") == "Sert à : coussin de plumes."
		and JournalPanel.material_uses_text("waystone:shed_antler") == ""
		and JournalPanel.material_found_text("waystone:berries") == "Se glane : feuillage."
		and JournalPanel.material_found_text("waystone:egg") == "", "objets : à quoi ils servent, où ils se glanent")
	check(JournalPanel.entry_name(Journal.MATIERES, "waystone:berries") == "Baies"
		and JournalPanel.entry_name(Journal.SAVOIR_FAIRE, "waystone:baked_egg") == "Œuf cuit", "objets : noms dans le carnet")
	check(JournalPanel.region_resource_text("waystone:marsh") == "On y trouve : mousse luisante."
		and JournalPanel.region_resource_text(Journal.REGION_ISLETS) == ""
		and JournalPanel.region_resource_text("pack:volcan") == "", "« on y trouve » : les cinq contrées terrestres")
	check(JournalPanel.region_color(Journal.REGION_ISLETS) == Biomes.get_map_color(Biomes.BEACH)
		and JournalPanel.region_color(Journal.REGION_OPEN_SEA) == Biomes.get_map_color(Biomes.OCEAN)
		and JournalPanel.region_color(Journal.REGION_PEAKS) == Blocks.get_def(Blocks.SNOW)["color"]
		and JournalPanel.region_color("waystone:forest") == Biomes.get_map_color(Biomes.FOREST),
		"couleurs des contrées : celles de la carte")
	# Chiffres : virgule, espace insécable, singulier.
	check(JournalPanel.format_km(3200.0) == "3,2 km" and JournalPanel.format_km(0.0) == "0 km"
		and JournalPanel.format_km(1234567.0) == "1\u00a0234,6 km", "kilomètres : %s" % JournalPanel.format_km(3200.0))
	check(JournalPanel.format_count(1204) == "1\u00a0204" and JournalPanel.format_count(12) == "12"
		and JournalPanel.format_count(1234567) == "1\u00a0234\u00a0567", "milliers : %s" % JournalPanel.format_count(1204))
	check(JournalPanel.day_header(12, 6) == "Jour 12 du monde · 6 jours de voyage"
		and JournalPanel.day_header(1, 1) == "Jour 1 du monde · 1 jour de voyage", "en-tête")
	var nj := Journal.new()
	nj.stats = {Journal.STAT_ON_FOOT: 3210.0, Journal.STAT_HIGHEST: WS.SEA_LEVEL + 61, Journal.STAT_PLACED: 1204,
		Journal.STAT_FARTHEST: 940, Journal.STAT_DAYS: 6}
	var lines := ""
	for line: Array in JournalPanel.number_lines(nj):
		lines += "%s : %s\n" % line
	check(lines.contains("3,2 km") and lines.contains("61 m au-dessus de la mer") and lines.contains("1\u00a0204")
		and lines.contains("940 m du point d'arrivée") and lines.contains("0 km"), "en chiffres : %s" % lines)
	check(not lines.contains("%") and not lines.contains("/"), "aucun pourcentage ni « x/y »")
	# « Découvert d'abord par » : un autre ; soi avec des invités ; soi seul : rien.
	var d := Discoveries.new()
	d.claim(Journal.CONTREES, "waystone:marsh", "Tom", 3)
	d.claim(Journal.CONTREES, "waystone:forest", "Léa", 1)
	check(JournalPanel.discovery_line(d, Journal.CONTREES, "waystone:marsh", "Léa", false) == "Découvert d'abord par Tom, jour 3.",
		"un autre d'abord")
	check(JournalPanel.discovery_line(d, Journal.CONTREES, "waystone:forest", "Léa", true) == "Tu es le premier Passeur à l'avoir vu.",
		"soi, avec des invités")
	check(JournalPanel.discovery_line(d, Journal.CONTREES, "waystone:forest", "Léa", false) == ""
		and JournalPanel.discovery_line(d, Journal.CONTREES, "waystone:beach", "Léa", true) == "", "en solo, ou personne : rien")
	# Le même joueur, quelle que soit la casse du pseudo (Nickname.key_of).
	d.claim(Journal.CONTREES, "waystone:plains", "tom", 2)
	check(JournalPanel.discovery_line(d, Journal.CONTREES, "waystone:plains", "Tom", false) == ""
		and JournalPanel.discovery_line(d, Journal.CONTREES, "waystone:plains", "TOM", true) == "Tu es le premier Passeur à l'avoir vu.",
		"« tom » revenu en « Tom » : c'est soi")
	# Rubans : le nom se lit sur sa couleur (encre sur un ruban clair).
	for i in JournalPanel.TAB_COLOR_KEYS.size():
		var ribbon: Color = WS.AVATAR_PALETTE[JournalPanel.TAB_COLOR_KEYS[i]]
		var ratio := JournalPanel.contrast_ratio(JournalPanel.ribbon_text_color(ribbon), ribbon)
		check(ratio >= JournalPanel.RIBBON_MIN_CONTRAST, "ruban « %s » lisible (contraste %.1f:1)" % [JournalPanel.TAB_NAMES[i], ratio])
	check(JournalPanel.ribbon_text_color(WS.AVATAR_PALETTE["waystone:ocre"]) == Color(WS.JOURNAL_INK_COLOR, 1.0)
		and is_equal_approx(JournalPanel.contrast_ratio(Color.BLACK, Color.WHITE), 21.0), "ocre : à l'encre ; noir sur blanc 21:1")
	# Journal daté : calculé, regroupé par jour, plus récent en haut ; entrées
	# inconnues et jours absents ignorés.
	var j := Journal.new()
	j.note(Journal.MATIERES, "waystone:log", {"day": 1})
	j.note(Journal.CONTREES, "waystone:marsh", {"day": 4, "at": [10, 10]})
	j.note(Journal.SAVOIR_FAIRE, "waystone:lantern", {"day": 4})
	j.note(Journal.CONTREES, "waystone:forest", {"day": 1})
	j.note(Journal.SAVOIR_FAIRE, "waystone:planks", {"day": 2.0})
	j.note(Journal.CONTREES, "waystone:volcan", {"day": 3})
	j.note(Journal.MATIERES, "waystone:sand", {})
	var log := Journal.dated_log(j)
	var days: Array = log.map(func(e: Dictionary) -> int: return e["day"])
	check(days == [4, 2, 1], "jours du plus récent au plus ancien, sans jour inconnu (%s)" % [days])
	check(log[0]["entries"] == [[Journal.CONTREES, "waystone:marsh"], [Journal.SAVOIR_FAIRE, "waystone:lantern"]]
		and log[2]["entries"] == [[Journal.CONTREES, "waystone:forest"], [Journal.MATIERES, "waystone:log"]],
		"dans un jour : catégories puis données (%s)" % [log])
	var texts := JournalPanel.dated_log_texts(j)
	check(texts[0]["day"] == "Jour 4" and texts[0]["lines"] == PackedStringArray(["Arrivé dans le marais.", "Fabriqué la première lanterne."]),
		"« Jour 4 · Arrivé dans le marais. · Fabriqué la première lanterne. » (%s)" % [texts[0]])
	check(Journal.dated_log(Journal.new()).is_empty() and Journal.dated_log(null).is_empty(), "carnet vide : rien")
	# Entrées de chaque onglet : notées (par jour) puis pages vides ;
	# « Accueillir quelqu'un » sans page vide tant que personne n'est venu.
	var regions := JournalPanel.page_entries(JournalPanel.Tab.REGIONS, j, false)
	var keys: Array = regions.map(func(e: Dictionary) -> String: return e["key"])
	check(keys.size() == 8 and keys[0] == "waystone:forest" and keys[1] == "waystone:marsh" and not keys.has("waystone:volcan")
		and regions[0]["noted"] and not regions[2]["noted"], "contrées : notées par jour, puis vides, inconnue ignorée (%s)" % [keys])
	var skills := JournalPanel.page_entries(JournalPanel.Tab.SKILLS, j, false)
	var skill_keys: Array = skills.map(func(e: Dictionary) -> String: return e["key"])
	check(skills.size() == Recipes.LIST.size() + 8 and not skill_keys.has(Journal.WELCOME_GUEST)
		and skill_keys[0] == "waystone:planks" and skills[0]["group"] == JournalPanel.GROUP_RECIPES
		and skills[skills.size() - 1]["group"] == JournalPanel.GROUP_GESTURES,
		"savoir-faire : recettes puis gestes, pas d'accueil en solo (%s)" % [skill_keys])
	check(JournalPanel.page_entries(JournalPanel.Tab.SKILLS, j, true).size() == Recipes.LIST.size() + 9, "avec des invités : accueillir")
	check(JournalPanel.page_entries(JournalPanel.Tab.TRAVELS, j, true).is_empty() and JournalPanel.page_entries(9, j, true).is_empty(),
		"Voyages, onglet inconnu : pas d'entrées")
	check(JournalPanel.hint_text(Journal.SAVOIR_FAIRE, "waystone:lantern") == CarnetContent.hint_of(Journal.SAVOIR_FAIRE, "waystone:lantern"),
		"indice des données d'abord")
	# La dernière piste : faite quand pistes_done (request_pistes_done).
	var pj := Journal.new()
	check(not Journal.condition_met(pj, {"ui": "journal"}), "carnet pas encore ouvert")
	pj.pistes_done = true
	check(Journal.condition_met(pj, {"ui": "journal"}), "pistes_done : la dernière piste est faite")
	check(not Journal.is_known_condition({"ui": "radar"}) and Journal.condition_met(Journal.new(), {"ui": "radar"}),
		"écran inconnu : condition sautée")


## Le panneau se construit et se remplit sans affichage : carnet vide, carnet
## complet, carnet avec des entrées et catégories inconnues.
func _test_journal_panel_build() -> void:
	var panel := JournalPanel.new()
	root.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT) # sans affichage, la fenêtre fait 64 px
	panel.size = Vector2(1280, 720)
	var empty := Journal.new()
	var d := Discoveries.new()
	panel.setup(empty, d, func() -> bool: return false, Vector3(1024, 70, 1024), "Léa")
	panel.open_journal()
	var all_texts := PackedStringArray()
	for t in JournalPanel.TAB_NAMES.size():
		panel.select_tab(t)
		all_texts.append_array(panel.get_texts())
	var joined := "\n".join(all_texts)
	check(panel.visible and joined.contains("Carnet de route de Léa") and joined.contains("Jour 1 du monde · 0 jour de voyage"),
		"en-tête (vide)")
	for tab_name in JournalPanel.TAB_NAMES:
		check(joined.contains(tab_name), "ruban « %s »" % tab_name)
	check(joined.contains("……  « Là où les arbres se serrent, le bois ne manque pas. »")
		and joined.contains(JournalPanel.EMPTY_LOG_HINT) and not joined.contains("%"), "carnet vide : pages au crayon")
	var book := panel.get_book_rect()
	check(book.size.x <= WS.JOURNAL_MAX_WIDTH and is_equal_approx(book.size.y, 720.0 * WS.JOURNAL_HEIGHT_FRACTION)
		and Rect2(Vector2.ZERO, panel.size).encloses(book)
		and Rect2(Vector2.ZERO, panel.size).encloses(panel.get_ribbon_rect(JournalPanel.TAB_NAMES.size() - 1)),
		"en 1280 × 720 : 90 %% de la hauteur, 1 040 px au plus, rubans dans l'écran (%s)" % [book])
	# Complet : toutes les entrées notées, des chiffres, des découvertes.
	var full := Journal.new()
	var day := 1
	for cat in Journal.CATEGORIES:
		for key in CarnetContent.keys_of(cat):
			full.note(cat, key, {"day": day, "at": [1300, 1024]} if cat == Journal.CONTREES else {"day": day})
			day = day % 9 + 1
	full.stats = {Journal.STAT_ON_FOOT: 3210.0, Journal.STAT_BY_RAFT: 1400.0, Journal.STAT_HIGHEST: 123,
		Journal.STAT_FARTHEST: 940, Journal.STAT_PLACED: 1204, Journal.STAT_GATHERED: 310, Journal.STAT_DAYS: 6}
	d.claim(Journal.CONTREES, "waystone:forest", "Tom", 3)
	panel.journal = full
	panel.select_tab(JournalPanel.Tab.REGIONS)
	check(panel.entry_count() == 8 and panel.selected_key() == "waystone:forest", "contrées : 8 entrées, la première choisie")
	var detail := "\n".join(panel.get_detail_texts())
	check(detail.contains("Forêt") and detail.contains("On y trouve : bois.")
		and detail.contains("à 276 m du point d'arrivée") and detail.contains("Découvert d'abord par Tom, jour 3.")
		and detail.contains("Souvenir rapporté : gland de bois."),
		"détail d'une contrée : %s" % detail)
	check(not "\n".join(panel.get_list_texts()).contains("……"), "tout est noté : plus de page vide")
	panel.select_tab(JournalPanel.Tab.MATERIALS)
	panel.select_entry(panel.entry_count() - 1)
	panel.select_entry(0)
	check(panel.entry_count() == 19, "matières : 11 blocs et 8 objets (%d)" % panel.entry_count())
	var sand := -1
	for i in panel.entry_count():
		panel.select_entry(i)
		if panel.selected_key() == "waystone:sand":
			sand = i
			break
	detail = "\n".join(panel.get_detail_texts())
	check(sand >= 0 and detail.contains("Se trouve : plage.") and detail.contains("Sert à : verre."), "détail du sable : %s" % detail)
	panel.select_tab(JournalPanel.Tab.SKILLS)
	detail = "\n".join(panel.get_detail_texts())
	check(detail.contains("Il faut :") and detail.contains("×") and detail.contains("Fabriqué pour la première fois"),
		"détail d'une recette : %s" % detail)
	panel.select_tab(JournalPanel.Tab.TRAVELS)
	var travel := "\n".join(panel.get_texts())
	check(travel.contains("3,2 km") and travel.contains("1\u00a0204") and travel.contains("Jour 9")
		and travel.contains(CarnetContent.name_of(Journal.ETAPES, Journal.ONE_WEEK)), "Voyages : chiffres, journal daté, tampons")
	# ✦ : noté depuis la dernière ouverture (mémoire du client).
	panel.close_journal()
	full.note(Journal.MATIERES, "waystone:nouvelle", {"day": 9})
	check(not panel.is_new(Journal.MATIERES, "waystone:sand"), "déjà vu à la fermeture : pas de ✦")
	var fresh := Journal.new()
	fresh.note(Journal.MATIERES, "waystone:log", {"day": 1})
	panel._seen = {}
	panel.journal = fresh
	fresh.note(Journal.MATIERES, "waystone:clay", {"day": 2})
	panel.mark_all_seen()
	fresh.note(Journal.MATIERES, "waystone:sand", {"day": 2})
	panel.open_journal()
	panel.select_tab(JournalPanel.Tab.MATERIALS)
	var list := panel.get_list_texts()
	check(("Sable  " + JournalPanel.NEW_MARK) in list and "Argile" in list, "✦ sur l'entrée nouvelle seulement (%s)" % [list])
	panel.close_journal()
	panel.open_journal()
	check(not ("\n".join(panel.get_list_texts())).contains(JournalPanel.NEW_MARK), "rouvert : plus de ✦")
	# Inconnues : catégories, entrées, champs ; rien n'est affiché, rien ne casse.
	var odd := Journal.new()
	odd.load_save({"entries": {
		Journal.CONTREES: {"waystone:volcan": {"day": 2}, "waystone:marsh": {"day": "hier", "at": "là"}},
		Journal.MATIERES: {"pack:fougere": {"day": 1}},
		Journal.SAVOIR_FAIRE: {"pack:tisser": {"day": 1}, "waystone:planks": {"day": -4}},
		Journal.ETAPES: {"waystone:lune": {"day": 1}},
		"souvenirs": {"waystone:coquillage": {"day": 3}}},
		"stats": {Journal.STAT_ON_FOOT: "loin", "waystone:nage": 3}})
	panel.journal = odd
	var odd_texts := PackedStringArray()
	for t in JournalPanel.TAB_NAMES.size():
		panel.select_tab(t)
		for i in panel.entry_count():
			panel.select_entry(i)
			odd_texts.append_array(panel.get_texts())
	var odd_joined := "\n".join(odd_texts)
	check(not odd_joined.contains("Volcan") and not odd_joined.contains("Fougere") and not odd_joined.contains("Tisser")
		and not odd_joined.contains("Lune") and not odd_joined.contains("Coquillage") and not odd_joined.contains("Souvenirs"),
		"entrées et catégories inconnues : ignorées")
	check(odd_joined.contains("Marais") and odd_joined.contains("Planches"), "entrées connues aux champs bizarres : montrées sans jour")
	panel.close_journal()
	panel.free()


## Un autre onglet s'ouvre en haut (Voyages : le jour le plus récent) ; une
## autre entrée, en haut de son détail ; Page↓ fait défiler la page de droite
## (Voyages : les tampons du bas) ; un tampon par ligne, le cercle en haut.
func _test_journal_panel_scroll() -> void:
	var panel := JournalPanel.new()
	root.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.size = Vector2(1280, 720)
	var full := Journal.new()
	var day := 1
	for cat in Journal.CATEGORIES:
		for key in CarnetContent.keys_of(cat):
			full.note(cat, key, {"day": day})
			day = day % 9 + 1
	full.stats = {Journal.STAT_ON_FOOT: 3210.0, Journal.STAT_DAYS: 6}
	panel.setup(full, Discoveries.new(), func() -> bool: return false, Vector3.ZERO, "Léa")
	panel.open_journal()
	panel.select_tab(JournalPanel.Tab.SKILLS)
	panel.select_entry(panel.entry_count() - 1)
	for i in 4:
		await process_frame
	check(panel.list_scroll_position() > 0, "dernière entrée de Savoir-faire : la liste a défilé (%d)" % panel.list_scroll_position())
	panel.select_tab(JournalPanel.Tab.TRAVELS)
	for i in 4:
		await process_frame
	check(panel.list_scroll_position() == 0 and panel.detail_scroll_position() == 0,
		"Voyages s'ouvre en haut (%d, %d)" % [panel.list_scroll_position(), panel.detail_scroll_position()])
	for i in 6:
		panel.scroll_detail(1)
	await process_frame
	var scrolled := panel.detail_scroll_position()
	check(scrolled > 0, "Page↓ : la page de droite défile (%d)" % scrolled)
	var first: Control = panel.find_child("Stamp_*", true, false)
	var stamps := first.get_parent() if first != null else null
	var one_column := stamps is VBoxContainer and stamps.get_child_count() == CarnetContent.keys_of(Journal.ETAPES).size()
	var top_aligned := true
	if one_column:
		for cell: Control in stamps.get_children():
			var mark: Control = cell.get_child(0)
			var text: Control = cell.get_child(1)
			top_aligned = (top_aligned and is_equal_approx(mark.position.y, 0.0) and is_equal_approx(text.position.y, 0.0)
				and is_equal_approx(cell.size.x, stamps.size.x))
	check(one_column and top_aligned, "tampons : un par ligne, toute la largeur, cercle aligné en haut")
	var last: Control = stamps.get_child(stamps.get_child_count() - 1) if one_column else null
	var view: Rect2 = panel._detail_scroll.get_global_rect()
	check(last != null and last.get_global_rect().end.y <= view.end.y + 1.0,
		"Page↓ : le dernier tampon devient visible (%s dans %s)" % [last.get_global_rect() if last else Rect2(), view])
	panel.select_tab(JournalPanel.Tab.MATERIALS)
	panel.scroll_detail(3)
	panel.select_entry(1)
	await process_frame
	check(panel.detail_scroll_position() == 0, "autre entrée : son détail commence en haut")
	panel.close_journal()
	panel.free()


# --- Souvenirs par contrée (jalon 9) -------------------------------------------------

## Profil des tests : pseudo et jeton lus d'abord (gardés en mémoire par
## Session), puis un profil à part, vide.
func _use_test_profile() -> void:
	var session := root.get_node("Session")
	session.get_nickname()
	session.get_player_token()
	session.profile = TEST_PROFILE
	_remove_profile(TEST_PROFILE)


func _remove_profile(profile_name: String) -> void:
	var session := root.get_node("Session")
	var keep: String = session.profile
	session.profile = profile_name
	var path := ProjectSettings.globalize_path(session._profile_path(session.PROFILE_FILE))
	session.profile = keep
	for p in [path, path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## Un souvenir par contrée terrestre (îlots, cimes, le large : aucun), clés
## texte, noms et mots courts ; jamais tiré du pseudo ni au hasard, gardé
## par le serveur s'il est connu ; gagnés d'après le carnet, annoncés d'un
## message ; la page de la contrée le dit.
func _test_souvenirs() -> void:
	check(str(WS.SOUVENIRS.keys()) == str(WS.JOURNAL_LAND_REGIONS),
		"un souvenir par contrée terrestre, dans l'ordre (%s)" % [WS.SOUVENIRS.keys()])
	var keys_ok := true
	for region: String in WS.SOUVENIRS:
		var key: String = WS.SOUVENIRS[region]
		keys_ok = keys_ok and key.begins_with("waystone:souvenir.") and Souvenirs.of_region(region) == key \
			and Souvenirs.region_of(key) == region and Souvenirs.is_known(key) and WS.SOUVENIR_LABELS.has(key) \
			and Appearance.name_of(key) != key
	check(keys_ok, "clés texte waystone:souvenir.…, contrée d'origine, nom, mot court")
	check(WS.SOUVENIR_LABELS.size() == WS.SOUVENIRS.size() + 1 and WS.SOUVENIR_LABELS.has(WS.SOUVENIR_NONE)
		and Appearance.name_of(WS.SOUVENIR_NONE) == "Aucun", "« aucun » : nommé, mot court")
	check(Souvenirs.of_region(Journal.REGION_ISLETS) == "" and Souvenirs.of_region(Journal.REGION_PEAKS) == ""
		and Souvenirs.of_region(Journal.REGION_OPEN_SEA) == "" and Souvenirs.of_region("pack:volcan") == "",
		"îlots, cimes, le large, contrée d'un pack : pas de souvenir")
	check(not Souvenirs.is_known(WS.SOUVENIR_NONE) and not Souvenirs.is_known("pack:souvenir.dent")
		and Souvenirs.region_of("pack:souvenir.dent") == "", "« aucun » ou clé inconnue : pas un souvenir du jeu")
	check(str(Appearance.choices_of("souvenir")) == str([WS.SOUVENIR_NONE] + WS.SOUVENIRS.values()),
		"choix : aucun, puis les cinq")
	# Jamais tiré du pseudo ni au hasard : on ne porte que ce qu'on a rapporté.
	var none_ok := true
	for nick: String in ["Léa", "Tom", "Voyageur 225", "Zoé", "Ana", "Berthe"]:
		none_ok = none_ok and Appearance.from_nickname(nick)["souvenir"] == WS.SOUVENIR_NONE
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 50:
		none_ok = none_ok and Appearance.random_contrasted(rng)["souvenir"] == WS.SOUVENIR_NONE
	check(none_ok, "jamais tiré du pseudo ni au hasard")
	# Serveur (sanitize) : un souvenir connu passe, un inconnu ou absent
	# (apparence d'avant le jalon 9) redevient « aucun ».
	var worn := Appearance.from_nickname("Léa")
	worn["souvenir"] = WS.SOUVENIR_GREY_FEATHER
	check(Appearance.sanitize(worn, "Léa") == worn, "souvenir connu : gardé")
	check(Appearance.cache_key(worn) != Appearance.cache_key(Appearance.from_nickname("Léa")),
		"maillages : un par souvenir porté")
	var odd := worn.duplicate()
	odd["souvenir"] = "pack:souvenir.dent"
	var old := worn.duplicate()
	old.erase("souvenir")
	check(Appearance.sanitize(odd, "Léa")["souvenir"] == WS.SOUVENIR_NONE
		and Appearance.sanitize(old, "Léa") == Appearance.from_nickname("Léa"), "souvenir inconnu ou absent : aucun")
	# Gagnés d'après le carnet : les contrées terrestres notées, avec leur jour.
	var j := Journal.new()
	check(Souvenirs.missing(j, {}).is_empty() and Souvenirs.missing(null, {}).is_empty(), "carnet vide : rien")
	j.note(Journal.CONTREES, "waystone:beach", {Journal.ENTRY_DAY: 4})
	j.note(Journal.CONTREES, "waystone:forest", {Journal.ENTRY_DAY: 6})
	j.note(Journal.CONTREES, Journal.REGION_ISLETS, {Journal.ENTRY_DAY: 7})
	j.note(Journal.CONTREES, Journal.REGION_PEAKS, {Journal.ENTRY_DAY: 7})
	j.note(Journal.MATIERES, "waystone:log", {Journal.ENTRY_DAY: 1})
	var gained := Souvenirs.missing(j, {})
	check(gained.size() == 2 and gained.get(WS.SOUVENIR_ACORN) == 6 and gained.get(WS.SOUVENIR_SHELL_NECKLACE) == 4
		and gained.keys()[0] == WS.SOUVENIR_ACORN, "forêt et plage notées : gland (jour 6), collier (jour 4)")
	var rest := Souvenirs.missing(j, {WS.SOUVENIR_ACORN: 1, "pack:souvenir.dent": 3})
	check(rest.size() == 1 and rest.has(WS.SOUVENIR_SHELL_NECKLACE), "déjà rapporté : pas regagné")
	var expected: Array[String] = [WS.SOUVENIR_GREY_FEATHER, WS.SOUVENIR_STRAW_HAT, WS.SOUVENIR_SHELL_NECKLACE,
		WS.SOUVENIR_ACORN]
	check(Souvenirs.ordered({WS.SOUVENIR_SHELL_NECKLACE: 4, WS.SOUVENIR_ACORN: 6, WS.SOUVENIR_STRAW_HAT: 4,
		"pack:souvenir.dent": 1, WS.SOUVENIR_GREY_FEATHER: "x"}) == expected,
		"rangés par jour du gain (puis par contrée), clés inconnues à part")
	check(Souvenirs.notice([]) == "" and Souvenirs.notice([WS.SOUVENIR_SHELL_NECKLACE])
		== "Souvenir : collier de coquillages (Mon Passeur)." and Souvenirs.notice([WS.SOUVENIR_ACORN,
		WS.SOUVENIR_STRAW_HAT, WS.SOUVENIR_GREY_FEATHER])
		== "Souvenirs : gland de bois, chapeau de paille et plume de crête (Mon Passeur).",
		"message : un seul pour les souvenirs gagnés d'un coup")
	check(Souvenirs.region_text("waystone:marsh") == "Souvenir rapporté : brin de mousse luisante."
		and Souvenirs.region_text(Journal.REGION_ISLETS) == "", "page d'une contrée : le souvenir qu'on en rapporte")


## Profil local (Session, section [souvenirs]) : ajoutés sans réécrire ceux
## qu'on a (premier jour gardé), clés inconnues gardées, l'apparence ne les
## efface pas, un profil illisible n'est jamais écrasé.
func _test_souvenir_profile() -> void:
	var session := root.get_node("Session")
	var keep_profile: String = session.profile
	session.profile = "__test_souvenirs"
	var path := ProjectSettings.globalize_path(session._profile_path(session.PROFILE_FILE))
	DirAccess.remove_absolute(path)
	check(session.get_souvenirs().is_empty(), "sans profil : aucun souvenir")
	check(session.add_souvenirs({}) == OK and not FileAccess.file_exists(path), "rien de neuf : rien d'écrit")
	check(session.add_souvenirs({WS.SOUVENIR_ACORN: 3, "pack:souvenir.dent": 2, WS.SOUVENIR_NONE: 1, 7: 1}) == OK
		and session.get_souvenirs() == {WS.SOUVENIR_ACORN: 3}, "seuls les souvenirs du jeu s'ajoutent")
	session.add_souvenirs({WS.SOUVENIR_ACORN: 9, WS.SOUVENIR_STRAW_HAT: 5})
	check(session.get_souvenirs() == {WS.SOUVENIR_ACORN: 3, WS.SOUVENIR_STRAW_HAT: 5}, "déjà rapporté : son premier jour reste")
	# Clé d'un pack absent (autre version) : gardée ; l'apparence enregistrée
	# (souvenir porté compris) ne touche pas aux souvenirs.
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value(session.SOUVENIRS_SECTION, "pack:souvenir.dent", 4)
	cfg.save(path)
	var look := Appearance.from_nickname("Léa")
	look["souvenir"] = WS.SOUVENIR_ACORN
	check(session.set_appearance(look) == OK and session.get_appearance()["souvenir"] == WS.SOUVENIR_ACORN,
		"souvenir porté : dans l'apparence du profil")
	session.add_souvenirs({WS.SOUVENIR_GREY_FEATHER: 6})
	check(session.get_souvenirs() == {WS.SOUVENIR_ACORN: 3, WS.SOUVENIR_STRAW_HAT: 5, "pack:souvenir.dent": 4,
		WS.SOUVENIR_GREY_FEATHER: 6}, "clé inconnue gardée, apparence enregistrée sans les effacer")
	# Profil illisible : aucun souvenir, sans erreur, et jamais écrasé.
	var hurt := FileAccess.open(path, FileAccess.WRITE)
	hurt.store_string("[souvenirs]\n\"waystone:souvenir.acorn\" = {{{ [[\n")
	hurt.close()
	var before := FileAccess.get_file_as_string(path)
	check(session.get_souvenirs().is_empty(), "profil illisible : aucun souvenir")
	check(session.add_souvenirs({WS.SOUVENIR_SHELL_NECKLACE: 1}) != OK and FileAccess.get_file_as_string(path) == before,
		"profil illisible : jamais écrasé")
	# Ni par les autres écritures (pseudo au clic sur Solo, vue, pistes,
	# apparence) : le pseudo vaut pour la partie, rien n'est réécrit.
	var keep_nick: String = session._nickname
	check(session.set_nickname("Réparé") and session.get_nickname() == "Réparé"
		and session.set_option("vue", "troisieme") != OK and session.set_pistes_shown(false) != OK
		and session.set_appearance(Appearance.from_nickname("Léa")) != OK
		and FileAccess.get_file_as_string(path) == before and not FileAccess.file_exists(path + ".tmp"),
		"profil illisible : ni le pseudo, ni les options, ni l'apparence ne l'écrasent")
	session._nickname = keep_nick
	DirAccess.remove_absolute(path)
	check(session.set_option("vue", "troisieme") == OK and session.get_option("vue", "") == "troisieme",
		"pas encore de profil : créé à la première écriture")
	DirAccess.remove_absolute(path)
	session.profile = keep_profile


## Souvenirs sur le Passeur : fondus dans la tête ou le torse (pas de pièce
## ni de surface de plus : pas d'appel de dessin de plus), dans le budget,
## rien au loin ; le chapeau remplace le bonnet, de près comme au loin ; le
## brin de mousse luit (UV de ses sommets, matériau du torse) ; chaque
## surface a un matériau (le Passeur n'en impose plus un seul).
func _test_souvenir_mesh() -> void:
	var base := Appearance.from_nickname("Léa")
	var budget_ok := true
	var small_ok := true
	var far_same := true
	var materials_ok := true
	var one_surface := true
	for souvenir: String in WS.SOUVENIRS.values():
		for build: String in WS.AVATAR_BUILDS:
			for haircut: String in WS.AVATAR_HAIRCUTS:
				var plain := base.duplicate()
				plain["build"] = build
				plain["haircut"] = haircut
				var a := plain.duplicate()
				a["souvenir"] = souvenir
				var parts := PasseurMesh.parts(a, false)
				var near := PasseurMesh.triangle_count(a, false)
				budget_ok = budget_ok and near <= WS.AVATAR_TRIANGLES_MAX \
					and parts.keys() == PasseurMesh.parts(plain, false).keys()
				var plain_hat := plain.duplicate()
				if souvenir == WS.SOUVENIR_STRAW_HAT and haircut == "waystone:bonnet":
					plain_hat["haircut"] = "waystone:courte"
				var extra := near - PasseurMesh.triangle_count(plain_hat, false)
				small_ok = small_ok and extra > 0 and extra <= WS.SOUVENIR_TRIANGLES_MAX
				# Au loin : la version légère de la même coiffure (le bonnet
				# déjà remplacé sous le chapeau), sans le souvenir.
				var far_parts := PasseurMesh.parts(a, true)
				var far_plain := PasseurMesh.parts(plain_hat, true)
				for part: String in far_parts:
					far_same = far_same and PasseurMesh.mesh_triangles(far_parts[part]) \
						== PasseurMesh.mesh_triangles(far_plain[part]) \
						and (far_parts[part] as ArrayMesh).get_aabb() == (far_plain[part] as ArrayMesh).get_aabb()
				for part: String in parts:
					var m: ArrayMesh = parts[part]
					for i in m.get_surface_count():
						materials_ok = materials_ok and m.surface_get_material(i) != null
					one_surface = one_surface and m.get_surface_count() <= 1
	check(budget_ok, "toutes carrures et coupes : dans le budget (%d), aucune pièce de plus" % WS.AVATAR_TRIANGLES_MAX)
	check(small_ok, "chaque souvenir : au plus %d triangles" % WS.SOUVENIR_TRIANGLES_MAX)
	check(far_same, "au loin : pas de souvenir, même coiffure que de près (version légère)")
	check(materials_ok and one_surface, "chaque surface a son matériau ; une seule par pièce, mousse comprise")
	# Le chapeau de paille remplace le bonnet (cheveux courts dessous) ; il
	# couvre la tête, la plume la dépasse.
	var hat := base.duplicate()
	hat["souvenir"] = WS.SOUVENIR_STRAW_HAT
	hat["haircut"] = "waystone:bonnet"
	var hat_short := hat.duplicate()
	hat_short["haircut"] = "waystone:courte"
	var head_of := func(a: Dictionary) -> ArrayMesh: return PasseurMesh.parts(a, false)["head"]
	check(head_of.call(hat).get_aabb() == head_of.call(hat_short).get_aabb()
		and PasseurMesh.mesh_triangles(head_of.call(hat)) == PasseurMesh.mesh_triangles(head_of.call(hat_short)),
		"chapeau sur un bonnet : le chapeau seul, cheveux courts dessous")
	var bonnet := base.duplicate()
	bonnet["haircut"] = "waystone:bonnet"
	var far_head := func(a: Dictionary) -> ArrayMesh: return PasseurMesh.parts(a, true)["head"]
	check(far_head.call(hat).get_aabb() == far_head.call(hat_short).get_aabb()
		and far_head.call(hat).get_aabb() != far_head.call(bonnet).get_aabb(),
		"au loin aussi, chapeau sur un bonnet : cheveux courts, pas de bonnet")
	var bare := base.duplicate()
	bare["haircut"] = "waystone:courte"
	var feather := bare.duplicate()
	feather["souvenir"] = WS.SOUVENIR_GREY_FEATHER
	var bare_box: AABB = head_of.call(bare).get_aabb()
	check(head_of.call(hat_short).get_aabb().size.x > bare_box.size.x
		and head_of.call(feather).get_aabb().end.y > bare_box.end.y, "le chapeau couvre la tête, la plume la dépasse")
	# Brin de mousse : il luit (comme la mousse luisante) sans surface de
	# plus : ses sommets lisent le texel vert, ceux du torse le texel sombre
	# (aucune lueur) du matériau du torse.
	var sprig := base.duplicate()
	sprig["souvenir"] = WS.SOUVENIR_GLOWMOSS_SPRIG
	var torso: ArrayMesh = PasseurMesh.parts(sprig, false)["torso"]
	var glow := torso.surface_get_material(0) as BaseMaterial3D
	var glow_tex: Image = glow.emission_texture.get_image() if glow.emission_texture != null else null
	var uvs: PackedVector2Array = torso.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV] if torso.get_surface_count() == 1 \
		else PackedVector2Array()
	var lit := 0
	var dark := 0
	for uv in uvs:
		lit += int(uv == PasseurMesh.SPRIG_UV_GLOW)
		dark += int(uv == PasseurMesh.SPRIG_UV_DARK)
	var texel := func(uv: Vector2) -> Color:
		return glow_tex.get_pixelv(Vector2i(uv * Vector2(glow_tex.get_size())))
	check(torso.get_surface_count() == 1 and glow == PasseurMesh.souvenir_glow_material() and glow.emission_enabled
		and glow.emission_energy_multiplier > 0.0 and glow.emission == Color.BLACK and glow_tex != null
		and texel.call(PasseurMesh.SPRIG_UV_DARK) == Color.BLACK
		and texel.call(PasseurMesh.SPRIG_UV_GLOW).is_equal_approx(PasseurMesh.SPRIG_COLOR)
		and lit > 0 and dark > lit and lit + dark == uvs.size(),
		"brin de mousse : ses sommets luisent, pas le reste du torse, sur une seule surface (%d / %d)" % [lit, uvs.size()])
	# Monté : pas plus d'appels de dessin (surfaces comptées), matériaux des
	# surfaces (pas d'override).
	for worn: String in WS.SOUVENIRS.values():
		var with_souvenir := base.duplicate()
		with_souvenir["souvenir"] = worn
		var p := Passeur.new()
		p.setup(with_souvenir)
		root.add_child(p)
		var override_free := true
		for mi: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
			override_free = override_free and mi.material_override == null
		check(p.part_count <= WS.AVATAR_PARTS_MAX and override_free,
			"Passeur monté (%s) : %d appels de dessin, matériaux des surfaces" % [Appearance.name_of(worn), p.part_count])
		p.free()


## En partie : un vétéran (contrées déjà au carnet) les reçoit d'un coup à
## l'arrivée, une contrée nouvelle donne le sien (une fois, un message), les
## îlots rien ; gardés dans le profil local ; « Mon Passeur » ne propose que
## ceux rapportés ; le serveur et les autres voient celui qu'on porte.
func _test_solo_souvenirs() -> void:
	var server: GameServer = _game.server
	var hud = _game.hud
	var keep_profile: String = _session.profile
	_session.profile = "__test_souvenirs_jeu"
	var path := ProjectSettings.globalize_path(_session._profile_path(_session.PROFILE_FILE))
	DirAccess.remove_absolute(path)
	var keep_journal: Journal = _game.journal
	var j := Journal.new()
	j.note(Journal.CONTREES, "waystone:forest", {Journal.ENTRY_DAY: 5})
	j.note(Journal.CONTREES, "waystone:beach", {Journal.ENTRY_DAY: 2})
	j.note(Journal.CONTREES, Journal.REGION_ISLETS, {Journal.ENTRY_DAY: 6})
	_game.journal = j
	hud.clear_notifications()
	_game._check_souvenirs()
	check(_session.get_souvenirs() == {WS.SOUVENIR_ACORN: 5, WS.SOUVENIR_SHELL_NECKLACE: 2},
		"vétéran : les souvenirs de ses contrées, avec leur jour (%s)" % _session.get_souvenirs())
	check(_count_notifications("Souvenirs : collier de coquillages et gland de bois (Mon Passeur).") == 1
		and _count_notifications("Souvenir") == 1, "un seul message pour tous, dans l'ordre où les contrées ont été notées")
	_game._check_souvenirs()
	check(_count_notifications("Souvenir") == 1, "déjà rapportés : rien de plus")
	_game.receive_journal_entry(Journal.CONTREES, "waystone:marsh", {Journal.ENTRY_DAY: 7})
	check(_session.get_souvenirs().get(WS.SOUVENIR_GLOWMOSS_SPRIG) == 7
		and _count_notifications("Souvenir : brin de mousse luisante (Mon Passeur).") == 1, "contrée nouvelle : son souvenir")
	_game.receive_journal_entry(Journal.CONTREES, "waystone:marsh", {Journal.ENTRY_DAY: 9})
	_game.receive_journal_entry(Journal.CONTREES, Journal.REGION_PEAKS, {Journal.ENTRY_DAY: 9})
	check(_session.get_souvenirs().size() == 3 and _session.get_souvenirs()[WS.SOUVENIR_GLOWMOSS_SPRIG] == 7
		and _count_notifications("Souvenir") == 2, "contrée déjà notée, cimes : rien")
	# Annonces du carnet masquées (captures) : gagné quand même, sans message.
	hud.carnet_notices_shown = false
	_game.receive_journal_entry(Journal.CONTREES, "waystone:mountains", {Journal.ENTRY_DAY: 9})
	hud.carnet_notices_shown = true
	check(_session.get_souvenirs().get(WS.SOUVENIR_GREY_FEATHER) == 9 and _count_notifications("Souvenir") == 2,
		"annonces masquées : souvenir gagné, sans message")
	# Profil illisible : rien d'écrit, rien d'annoncé.
	var hurt := FileAccess.open(path, FileAccess.WRITE)
	hurt.store_string("[souvenirs]\n= {{{ [[\n")
	hurt.close()
	var before := FileAccess.get_file_as_string(path)
	_game.receive_journal_entry(Journal.CONTREES, "waystone:plains", {Journal.ENTRY_DAY: 10})
	check(FileAccess.get_file_as_string(path) == before and _count_notifications("Souvenir") == 2,
		"profil illisible : ni écrit ni annoncé")
	DirAccess.remove_absolute(path)
	_game.journal = keep_journal
	# « Mon Passeur » : seulement les souvenirs rapportés.
	var panel := AppearancePanel.new()
	root.add_child(panel)
	var look := Appearance.from_nickname("Léa")
	look["souvenir"] = WS.SOUVENIR_GREY_FEATHER
	panel.open(look, "Léa", [WS.SOUVENIR_ACORN])
	await _frames(2)
	check(panel.appearance["souvenir"] == WS.SOUVENIR_NONE, "porté mais pas rapporté : aucun")
	var row := panel.find_child("Row_souvenir", true, false)
	var acorn_b: Button = row.find_child(WS.SOUVENIR_ACORN.validate_node_name(), true, false) if row != null else null
	var hat_b: Button = row.find_child(WS.SOUVENIR_STRAW_HAT.validate_node_name(), true, false) if row != null else null
	check(acorn_b != null and not acorn_b.disabled and acorn_b.text == "Gland" and acorn_b.tooltip_text == "Gland de bois"
		and hat_b != null and hat_b.disabled and hat_b.tooltip_text == "Chapeau de paille — pas encore rapporté (Plaine)",
		"boutons : mot court, nom au survol ; pas rapporté : grisé, avec sa contrée")
	panel.set_choice("souvenir", WS.SOUVENIR_STRAW_HAT)
	check(panel.appearance["souvenir"] == WS.SOUVENIR_NONE and panel.choice_text("souvenir") == "Aucun",
		"pas encore rapporté : refusé")
	panel.set_choice("souvenir", WS.SOUVENIR_ACORN)
	await _frames(1)
	check(panel.appearance["souvenir"] == WS.SOUVENIR_ACORN and acorn_b.button_pressed
		and panel.choice_text("souvenir") == "Gland de bois"
		and panel.preview_passeur().appearance["souvenir"] == WS.SOUVENIR_ACORN, "porté : nom entier à droite, aperçu")
	panel.randomize_look()
	var kept: bool = panel.appearance["souvenir"] == WS.SOUVENIR_ACORN
	panel.use_nickname_look()
	check(kept and panel.appearance["souvenir"] == WS.SOUVENIR_ACORN, "au hasard, allure du pseudo : même souvenir")
	panel.validate()
	check(_session.get_appearance()["souvenir"] == WS.SOUVENIR_ACORN, "Valider : souvenir porté enregistré")
	panel.free()
	DirAccess.remove_absolute(path)
	_session.profile = keep_profile
	# Serveur et autres joueurs : le souvenir porté passe, un inconnu non.
	var worn := Appearance.from_nickname("Plume")
	worn["souvenir"] = WS.SOUVENIR_GREY_FEATHER
	check(server.new_player(86, "", "Plume", worn).appearance == worn, "serveur : souvenir porté gardé")
	var forged := worn.duplicate()
	forged["souvenir"] = "waystone:souvenir.couronne"
	check(server.new_player(87, "", "Plume", forged).appearance["souvenir"] == WS.SOUVENIR_NONE,
		"serveur : souvenir inconnu, aucun")
	var spot: Vector3 = _game.local_player.global_position + Vector3(3, 0, 0)
	_game.receive_player_joined({"id": 88, "nickname": "Plume", "state": [88, spot, 0.0, 0.0], "appearance": worn})
	var rp: RemotePlayer = _game.remote_players.get(88)
	check(rp != null and rp.avatar.appearance["souvenir"] == WS.SOUVENIR_GREY_FEATHER, "autre joueur : avec son souvenir")
	_game.receive_player_left(88)


# --- Le corps du Passeur en Voyage (jalon 10, étape 2) ------------------------------

## Corps du Passeur : règles pures (table des chutes, amortis, remontée,
## attente après un repositionnement, régénération, sauvegarde).
func _test_body_pure() -> void:
	# Table des chutes (question 4) : rien jusqu'à 8 blocs, un cran par 3
	# blocs au-delà de 6, évanoui à 36 depuis le plein.
	var table := {0.0: 0, 6.0: 0, 8.0: 0, 8.9: 0, 9.0: 1, 10.0: 1, 12.0: 2, 20.0: 4, 30.0: 8, 36.0: 10, 40.0: 11}
	for fall: float in table:
		check(Body.damage_for(fall, 0.0) == table[fall], "chute de %.1f blocs : %d cran(s) (%d)" % [fall, table[fall], Body.damage_for(fall, 0.0)])
	check(Body.damage_for(11.96, 0.0) == 2, "tolérance de mesure : 11,96 blocs comptent comme 12")
	check(Body.damage_for(12.0, 0.5) == 1 and Body.damage_for(36.0, 0.5) == 5 and Body.damage_for(80.0, 1.0) == 0,
		"amorti : feuillage et neige à moitié, l'eau à rien")
	check(Body.damage_for(NAN, 0.0) == 0 and Body.damage_for(-5.0, 0.0) == 0, "chute illisible ou négative : rien")
	check(Blocks.cushion_of(Blocks.LEAVES) == 0.5 and Blocks.cushion_of(Blocks.SNOW) == 0.5
		and Blocks.cushion_of(Blocks.STONE) == 0.0 and Blocks.cushion_of(-1) == 0.0 and Blocks.cushion_of(99999) == 0.0,
		"amorti des blocs : feuillage et neige 0,5, le reste 0")
	# Échantillons : premier = départ ; appui = chute mesurée jusqu'à la face.
	var b := Body.new()
	check(b.health == WS.BODY_HEALTH_MAX and b.appetite == WS.BODY_APPETITE_MAX, "nouveau corps : plein")
	check(b.on_sample(Vector3(0, 112, 0), 0.0, null) == 0 and b.tracked_fall() == 0.0, "premier échantillon : départ")
	b.on_sample(Vector3(0, 106, 0), 0.1, null)
	check(is_equal_approx(b.tracked_fall(), 6.0), "chute suivie (F3) : %.1f" % b.tracked_fall())
	check(b.on_sample(Vector3(0, 100, 0), 0.2, Body.Support.new(100.0, 0.0)) == 2 and b.health == 8,
		"12 blocs sur la pierre : 2 crans (forces %d)" % b.health)
	check(b.on_sample(Vector3(0, 100, 0), 0.3, Body.Support.new(100.0, 0.0)) == 0, "debout : rien de plus")
	# Dans l'eau : aucun dégât.
	b.on_sample(Vector3(0, 140, 0), 0.4, null) # remontée de 40 : repositionnement, rien
	check(b.health == 8, "remontée de plus de %d blocs : aucun dégât" % int(WS.BODY_RESET_RISE))
	check(b.on_sample(Vector3(0, 100, 0), 0.5, Body.Support.new(100.0, 1.0)) == 0 and b.health == 8, "40 blocs dans l'eau : rien")
	# Remontée sans appui (rebond, échelle d'eau) : mesurée au plus bas vu,
	# amorti lu dessous.
	b.on_sample(Vector3(0, 100, 0), 0.6, Body.Support.new(100.0, 0.0))
	b.on_sample(Vector3(0, 120, 0), 0.7, null) # repositionnement
	b.on_sample(Vector3(0, 110, 0), 0.8, null)
	b.on_sample(Vector3(0, 106, 0), 0.9, null)
	var under := func(_p: Vector3) -> float: return 0.5
	check(b.on_sample(Vector3(0, 107, 0), 1.0, null, under) == 1 and b.health == 7,
		"remontée sans appui : 14 blocs mesurés au plus bas, amorti 0,5 : 1 cran (forces %d)" % b.health)
	# Jamais sous 0 : évanoui, puis réveil à WS.BODY_FAINT_HEALTH.
	b.on_sample(Vector3(0, 190, 0), 1.1, null)
	var y := 190.0
	var t := 1.1
	while y > 100.0: # chute de 90 blocs à 60 blocs/s (plafond du client)
		y = maxf(y - 6.0, 100.0)
		t += 0.1
		b.on_sample(Vector3(0, y, 0), t, Body.Support.new(100.0, 0.0) if y <= 100.0 else null)
	check(b.health == 0 and b.is_fainted(), "chute de 90 blocs : forces à 0, jamais en dessous")
	b.wake()
	check(b.health == WS.BODY_FAINT_HEALTH and not b.is_fainted() and b.tracked_fall() == 0.0, "réveil : forces à %d" % WS.BODY_FAINT_HEALTH)
	# Attente après un repositionnement par le serveur.
	b.on_sample(Vector3(0, 150, 0), 2.0, null)
	b.start_wait(Vector3(5, 70, 5), 2.0)
	check(b.is_waiting() and b.tracked_fall() == 0.0, "repositionné : chute oubliée, attente")
	var stale := 0
	for i in 3: # trois rapports périmés, 30 blocs plus bas
		stale += 1 if b.accepts(Vector3(5, 40, 5), 2.05 + i * 0.01) else 0
	check(stale == 0 and not b.accepts(Vector3(0, 140, 0), 2.1), "rapports encore en route depuis l'ancienne place : ignorés")
	check(b.accepts(Vector3(5, 69.5, 5.5), 2.2) and not b.is_waiting(), "premier rapport près du point fixé : relevé")
	# Placé en l'air par le serveur : la chute part du point fixé, même si le
	# premier rapport arrive un peu plus bas.
	var air := Body.new()
	air.start_wait(Vector3(0, 120, 0), 0.0)
	check(air.accepts(Vector3(0, 119.9, 0), 0.08), "placé en l'air : premier rapport près du point")
	air.on_sample(Vector3(0, 119.9, 0), 0.08, null)
	check(is_equal_approx(air.tracked_fall(), 0.1) and air.on_sample(Vector3(0, 108, 0), 1.0, Body.Support.new(108.0, 0.0)) == 2,
		"placé 12 blocs au-dessus du sol : 2 crans (forces %d)" % air.health)
	b.start_wait(Vector3(5, 70, 5), 3.0)
	check(not b.accepts(Vector3(0, 140, 0), 3.0 + WS.BODY_TELEPORT_GRACE - 0.1)
		and b.accepts(Vector3(0, 140, 0), 3.0 + WS.BODY_TELEPORT_GRACE), "attente bornée à %.0f s" % WS.BODY_TELEPORT_GRACE)
	# Vitesse verticale inconnue (sans échantillon, ou deux rapports traités
	# dans la même milliseconde) : comptée comme une chute rapide.
	var vs := Body.new()
	check(vs.vertical_speed(100.0, 0.0) == -INF, "sans échantillon : vitesse inconnue (-INF)")
	vs.on_sample(Vector3(0, 240, 0), 1.0, null)
	check(vs.vertical_speed(201.3, 1.0) == -INF and is_equal_approx(vs.vertical_speed(201.3, 1.1), -387.0),
		"même heure : inconnue (-INF) ; 0,1 s plus tard : -387 blocs/s")
	# Régénération : +1 cran toutes les WS.BODY_REGEN_SECONDS, jamais au-delà.
	var r := Body.new()
	r.health = 8
	check(not r.regen(WS.BODY_REGEN_SECONDS - 0.5) and r.regen(0.5) and r.health == 9, "un cran regagné en %.0f s" % WS.BODY_REGEN_SECONDS)
	check(r.regen(WS.BODY_REGEN_SECONDS) and r.health == 10 and not r.regen(WS.BODY_REGEN_SECONDS * 3.0) and r.health == 10,
		"jamais au-dessus de %d" % WS.BODY_HEALTH_MAX)
	r.health = 5
	r.appetite = 0.0
	check(not r.regen(WS.BODY_REGEN_SECONDS * 2.0) and r.health == 5, "appétit vide : rien ne revient")
	# Sauvegarde : jamais 0, valeurs mal formées, champs inconnus gardés.
	for v: Variant in [0, -3, 4.5, "x", null, [], {"health": 0}, {"health": NAN}]:
		var h := Body.from_save(v if not v is Dictionary else v).health
		check(h == WS.BODY_FAINT_HEALTH, "forces relues de %s : %d (%d)" % [v, WS.BODY_FAINT_HEALTH, h])
	check(Body.from_save({"health": 15}).health == WS.BODY_HEALTH_MAX and Body.from_save({"health": 3.0}).health == 3,
		"forces relues : plafonnées, entiers en flottant acceptés")
	check(Body.from_save({"health": 4, "appetite": -2}).appetite == 0.0 and Body.from_save({"appetite": 50}).appetite == WS.BODY_APPETITE_MAX
		and Body.from_save({"appetite": "x"}).appetite == WS.BODY_APPETITE_MAX, "appétit relu borné, plein s'il est illisible")
	var saved := {"health": 4, "appetite": 7.5, "monmod:soif": [1, 2]}
	check(Body.from_save(saved).to_save() == saved, "relu puis réécrit à l'identique, champ inconnu compris")
	var zero := Body.new()
	zero.health = 0
	check(zero.to_save()["health"] == WS.BODY_FAINT_HEALTH, "jamais sauvegardé à 0")
	check(Body.new().to_network(Body.CAUSE_FALL) == {"health": 10, "appetite": WS.BODY_APPETITE_MAX, "cause": "fall"}, "réseau : forces, appétit, raison")
	check(ServerPlayer.KNOWN_KEYS.has("body") and WorldSave.KNOWN_KEYS.has("body_offered"), "clés connues des sauvegardes")
	check(Journal.PRIVATE_KEYS.has(Journal.FIRST_FAINT) and WS.RULE_BODY.begins_with("waystone:")
		and WS.RULE_APPETITE.begins_with("waystone:"), "clés texte ; l'évanouissement n'est pas une découverte")


## Règles du corps : Voyage seulement, jamais avec le vol libre.
func _test_body_rules() -> void:
	var balade := WorldRules.with_preset(WS.RULES_BALADE)
	var voyage := WorldRules.with_preset(WS.RULES_VOYAGE)
	var flying := WorldRules.from_dict({"preset": WS.RULES_VOYAGE, "overrides": {WS.RULE_FREE_FLIGHT: true}})
	var off := WorldRules.from_dict({"preset": WS.RULES_VOYAGE, "overrides": {WS.RULE_BODY: false}})
	var odd := WorldRules.from_dict({"preset": WS.RULES_VOYAGE, "overrides": {WS.RULE_BODY: "oui"}})
	var forced := WorldRules.from_dict({"preset": WS.RULES_BALADE, "overrides": {WS.RULE_BODY: true}})
	check(not balade.body_enabled() and not balade.appetite_enabled(), "Balade : ni forces ni appétit")
	check(voyage.body_enabled() and voyage.appetite_enabled(), "Voyage : forces et appétit")
	check(not flying.body_enabled() and not flying.appetite_enabled(), "vol libre permis : jamais de forces")
	check(not forced.body_enabled(), "Balade avec forces demandées : vol libre, donc rien")
	check(not off.body_enabled() and not off.appetite_enabled() and off.summary() == "sans vol libre",
		"Voyage sans forces : « sans vol libre »")
	check(odd.body_enabled(), "réglage illisible : valeur du préréglage")
	check(voyage.summary() == "sans vol libre · forces" and balade.summary() == "vol libre permis", "résumés")
	var net: Dictionary = flying.to_network()["values"]
	check(net[WS.RULE_BODY] == false and net[WS.RULE_APPETITE] == false, "réseau : valeurs résolues (vol libre : pas de forces)")
	check(WorldRules.from_network(voyage.to_network()).body_enabled()
		and not WorldRules.from_network(off.to_network()).body_enabled(), "client : forces d'après les valeurs reçues")


## Corps côté serveur, sans partie : Balade sans rien ; joueurs d'avant le
## jalon 10 en Voyage (corps plein, annonce une fois) ; corps relu ; choix
## unique de l'hôte pour un monde Voyage d'avant (question 11).
func _test_body_server() -> void:
	_cleanup_test_world()
	var server := _start_server_only()
	var p := server.new_player(5, "", "Zoe", {})
	check(p.body == null and server.body_info(p) == null and not p.to_dict().has("body"), "Balade : aucun corps, rien d'envoyé ni d'écrit")
	p.position = Vector3(600.5, 200, 600.5)
	server.sample_body(p, p.position, 1.0)
	p.position = Vector3(600.5, 100, 600.5)
	server.sample_body(p, p.position, 2.0)
	check(p.body == null, "Balade : une chute de 100 blocs ne fait rien")
	_stop_server_only()
	_cleanup_test_world()
	# Voyage : un joueur d'avant (fichier sans corps) arrive avec un corps plein.
	server = _start_server_only(WS.RULES_VOYAGE)
	var old := ServerPlayer.new(6, "Ancien", "")
	server.save.store_player(old.key, old.to_dict())
	var hurt := ServerPlayer.new(7, "Blesse", "")
	hurt.body = Body.from_save({"health": 4, "appetite": 6.0})
	server.save.store_player(hurt.key, hurt.to_dict())
	var a := server.new_player(6, "", "Ancien", {})
	check(a.body != null and a.body.health == WS.BODY_HEALTH_MAX and a.body_new, "Voyage : joueur d'avant, corps plein, nouveau")
	var info: Variant = server.body_info(a)
	check(info is Dictionary and info["health"] == 10 and info["new"] == true, "world_info : corps et annonce (%s)" % [info])
	a.body_new = false
	check(server.body_info(a)["new"] == false, "annonce une seule fois")
	var h := server.new_player(7, "", "Blesse", {})
	check(h.body != null and h.body.health == 4 and h.body.appetite == 6.0 and not h.body_new, "corps relu (forces 4)")
	check(h.to_dict()["body"] == {"health": 4, "appetite": 6.0}, "corps écrit avec le joueur")
	# Appui : radeau, eau, bloc plein (cinq points), en l'air.
	var base := Vector3i(640, 205, 640)
	var cells := {base + Vector3i(3, -1, 0): Blocks.WATER, base + Vector3i(3, -2, 0): Blocks.STONE,
		base + Vector3i(2, -2, 0): Blocks.STONE}
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			cells[base + Vector3i(dx, -1, dz)] = Blocks.STONE
	check(_body_set_blocks(server, cells), "blocs de l'essai hors des zones protégées")
	var tp := ServerPlayer.new(77, "Trace", "")
	tp.position = Vector3(base) + Vector3(0.5, 0.0, 0.5)
	var s := server._support_at(tp, -20.0)
	check(s != null and s.floor_y == float(base.y) and s.cushion == 0.0, "sur la pierre : appui à sa face")
	tp.position.y = base.y + 0.15
	check(server._support_at(tp, -20.0) != null, "à %.2f de la face : appui" % WS.BODY_GROUND_EPSILON)
	tp.position.y = base.y + 1.0
	check(server._support_at(tp, -20.0) == null and server._support_at(tp, -5.0) != null,
		"à 1 bloc : en l'air à pleine vitesse, appui en ralentissant")
	tp.position = Vector3(base) + Vector3(1.45, 0.0, 0.5)
	check(server._support_at(tp, 0.0) != null, "au bord : un des cinq points porte")
	tp.position = Vector3(base) + Vector3(3.5, -1.0, 0.5)
	var w := server._support_at(tp, -30.0)
	check(w != null and w.cushion == 1.0, "dans l'eau : aucun dégât")
	# Bassin d'un bloc d'eau sur la pierre, juste au-dessus de l'eau : l'appui
	# proche (le fond) est recouvert d'eau, aucun dégât.
	tp.position = Vector3(base) + Vector3(3.5, 0.3, 0.5)
	var pool := server._support_at(tp, 0.0)
	check(pool != null and pool.floor_y == float(base.y - 1) and pool.cushion == 1.0,
		"0,3 bloc au-dessus d'un bassin d'un bloc : appui au fond, sous l'eau (amorti %s)" % [pool.cushion if pool != null else -1.0])
	# Deux rapports traités dans la même milliseconde : 40 blocs au-dessus du
	# fond, puis juste au-dessus de l'eau : vitesse inconnue, pas d'appui
	# proche ; l'eau, au rapport suivant : rien de perdu.
	tp.body = Body.new()
	tp.position = Vector3(base) + Vector3(3.5, 39.0, 0.5)
	var wet_lost := tp.body.on_sample(tp.position, 5.0, null)
	for step: Array in [[0.3, 5.0], [-0.6, 5.1]]:
		var dy: float = step[0]
		var at: float = step[1]
		tp.position = Vector3(base) + Vector3(3.5, dy, 0.5)
		var sup := server._support_at(tp, tp.body.vertical_speed(tp.position.y, at))
		wet_lost += tp.body.on_sample(tp.position, at, sup)
	check(wet_lost == 0 and tp.body.health == WS.BODY_HEALTH_MAX, "chute de 40 blocs dans un bassin d'un bloc, deux rapports à la même heure : rien (%d)" % wet_lost)
	# Posé sur une arête (le centre 0,17 au-delà) : la capsule du client
	# descend un peu sous la face ; un bloc plus bas sous le centre.
	tp.body = null
	tp.position = Vector3(base) + Vector3(2.17, -0.09, 0.5)
	var edge := server._support_at(tp, -20.0)
	var edge_still := server._support_at(tp, 0.0)
	check(edge != null and edge.floor_y == float(base.y) and edge_still != null and edge_still.floor_y == float(base.y),
		"sur une arête, les pieds 0,09 sous la face : appui sur elle, en arrivant comme à l'arrêt (pas sur le bloc d'en dessous)")
	tp.position = Vector3(base) + Vector3(6.5, 3.0, 0.5)
	check(server._support_at(tp, -30.0) == null, "en l'air : pas d'appui")
	tp.raft_id = 3
	var deck := server._support_at(tp, -30.0)
	check(deck != null and deck.floor_y == tp.position.y and deck.cushion == 0.0, "sur un radeau : le pont")
	# Saut de 12 blocs sur le pont : mesuré sur le premier rapport qui porte le radeau.
	tp.raft_id = 0
	tp.body = Body.new()
	var deck_y := 230.0
	var lost := 0
	for i in 6:
		tp.position = Vector3(base.x + 6.5, deck_y + 12.0 - i * i * 0.4, base.z + 0.5)
		lost += tp.body.on_sample(tp.position, i * 0.1, server._support_at(tp, tp.body.vertical_speed(tp.position.y, i * 0.1)))
	tp.raft_id = 3
	tp.position.y = deck_y
	lost += tp.body.on_sample(tp.position, 0.6, server._support_at(tp, tp.body.vertical_speed(deck_y, 0.6)))
	check(lost == 2, "12 blocs sur le pont d'un radeau : 2 crans (%d)" % lost)
	_stop_server_only()
	# Question 11 : un monde Voyage d'avant le jalon 10.
	var json_path := WorldSave.world_dir(TEST_WORLD).path_join("world.json")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	check(d.get("body_offered") == true and not WorldSave.body_choice_due(TEST_WORLD), "monde du jalon 10 : rien à choisir")
	d.erase("body_offered")
	d["monmod:x"] = 1
	_ws_store_file(JSON.stringify(d), "world.json")
	check(WorldSave.body_choice_due(TEST_WORLD), "monde Voyage d'avant : choix à faire")
	server = _start_server_only(WS.RULES_BALADE, true)
	check(not server.rules().body_enabled() and server.rules().summary() == "sans vol libre"
		and server.rules().overrides.get(WS.RULE_BODY) == false and server.save.body_offered,
		"« Voyage sans forces ni appétit » : écrit dans les réglages du monde")
	_stop_server_only()
	d = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	check(d.get("body_offered") == true and d["rules"]["overrides"] == {WS.RULE_BODY: false} and d.get("monmod:x") == 1
		and not WorldSave.body_choice_due(TEST_WORLD), "choix écrit une fois, champs inconnus gardés")
	server = _start_server_only(WS.RULES_BALADE, false)
	check(not server.rules().body_enabled(), "choix définitif")
	_stop_server_only()
	# Garder les forces (choix par défaut).
	d.erase("body_offered")
	d["rules"]["overrides"] = {}
	_ws_store_file(JSON.stringify(d), "world.json")
	server = _start_server_only()
	check(server.rules().body_enabled() and server.rules().overrides.is_empty() and server.save.body_offered,
		"« Garder les forces » : rien d'écrit dans les réglages")
	_stop_server_only()
	# Monde Balade d'avant : rien à choisir.
	d.erase("body_offered")
	d["rules"] = {"preset": WS.RULES_BALADE, "overrides": {}}
	_ws_store_file(JSON.stringify(d), "world.json")
	check(not WorldSave.body_choice_due(TEST_WORLD), "monde Balade : rien à choisir")
	_cleanup_test_world()


## Une trace de 10 Hz : le Passeur avance de `speed` blocs/s en +x au-dessus
## du profil `heights` (hauteur de chaque colonne au-dessus de
## BODY_TRACE_BASE_Y, à partir de x0), en sautant dès qu'il touche le sol si
## `jump` ; échantillonné toutes les 0,1 s décalées de `phase`, relevé par le
## vrai appui du serveur. Renvoie les crans perdus à chaque relevé non nul.
func _body_trace(server: GameServer, x0: int, z: int, heights: Array[int], speed: float, jump: bool, phase: float,
		start_health := WS.BODY_HEALTH_MAX) -> Array[int]:
	var ground := func(x: float) -> float:
		var g := -INF
		for c in range(floori(x - BODY_TRACE_FOOT), floori(x + BODY_TRACE_FOOT) + 1):
			var i := clampi(c - x0, 0, heights.size() - 1)
			g = maxf(g, float(BODY_TRACE_BASE_Y + heights[i]))
		return g
	var tp := ServerPlayer.new(78, "Trace", "")
	tp.body = Body.new()
	tp.body.health = start_health
	var x := x0 + 0.5
	var y: float = ground.call(x)
	var vy := 0.0
	var on_floor := true
	var t := 0.0
	var next := phase
	var lands: Array[int] = []
	var end := x0 + heights.size() - 1.5
	while x < end:
		if on_floor and jump:
			vy = WS.PLAYER_JUMP_VELOCITY
			on_floor = false
		x += speed * BODY_TRACE_DT
		var g: float = ground.call(x)
		if not on_floor or g < y:
			vy -= WS.PLAYER_GRAVITY * BODY_TRACE_DT
			y += vy * BODY_TRACE_DT
			g = ground.call(x)
			if y <= g:
				y = g
				vy = 0.0
				on_floor = true
			else:
				on_floor = false
		t += BODY_TRACE_DT
		if t >= next - 0.000001:
			next += 1.0 / WS.POSITION_REPORT_RATE
			tp.position = Vector3(x, y, z + 0.5)
			var support := server._support_at(tp, tp.body.vertical_speed(y, t))
			var lost := tp.body.on_sample(tp.position, t, support, server._cushion_below)
			if lost > 0:
				lands.append(lost)
	return lands


## Écrit les blocs `cells` (case -> id) sans passer par le serveur, sauf
## dans une zone protégée de pierre de chemin (règle de CLAUDE.md) : rien
## n'y est écrit. Vrai si aucune case n'y était.
func _body_set_blocks(server: GameServer, cells: Dictionary) -> bool:
	var clear := true
	for cell: Vector3i in cells:
		if server.waystone_keeper.state.guard_contains(cell):
			clear = false
			continue
		server.world.edits.set_block(cell, cells[cell], Blocks.AIR)
	return clear


## Bâtit le profil d'une trace (dalle sous tout, colonnes de pierre ou de
## `top` en surface ; eau : `pool` blocs d'eau au pied), sur trois blocs de
## large, hors des zones protégées (vérifié : une fois par profil).
func _body_build(server: GameServer, x0: int, z: int, heights: Array[int], top := Blocks.STONE, pool := 0) -> void:
	var cells := {}
	for i in heights.size():
		for dz in range(-1, 2):
			var col := Vector3i(x0 + i, 0, z + dz)
			cells[Vector3i(col.x, BODY_TRACE_BASE_Y - 1, col.z)] = Blocks.STONE
			for k in heights[i]:
				cells[Vector3i(col.x, BODY_TRACE_BASE_Y + k, col.z)] = top if k == heights[i] - 1 else Blocks.STONE
			if heights[i] == 0:
				for k in pool:
					cells[Vector3i(col.x, BODY_TRACE_BASE_Y + k, col.z)] = Blocks.WATER
	check(_body_set_blocks(server, cells), "profil de la trace en (%d, %d) hors des zones protégées" % [x0, z])


static func _body_cliff(h: int) -> Array[int]:
	var out: Array[int] = [h, h, h]
	for i in 22:
		out.append(0)
	return out


static func _body_stairs(run: int) -> Array[int]:
	var out: Array[int] = []
	for step in range(BODY_TRACE_SLOPE, -1, -1):
		for i in run:
			out.append(step)
	for i in 4:
		out.append(0)
	return out


## Traces de §16 (étape 2), à 10 Hz et sous huit décalages d'échantillonnage,
## sur des blocs posés dans le ciel du monde de test et relevées par l'appui du
## serveur : falaises (8 blocs sans effet, 12 blocs 2 crans, 36 blocs
## évanoui…), pentes de 30 blocs descendues en marchant ou en courant sans
## aucun cran, en sautant sans jamais s'évanouir depuis la moitié des forces.
func _test_body_traces() -> void:
	_cleanup_test_world()
	var server := _start_server_only(WS.RULES_VOYAGE)
	var x0 := 600
	var z := 600
	var cases := {8: 0, 10: 1, 12: 2, 20: 4, 30: 8}
	for h: int in cases:
		_body_build(server, x0, z, _body_cliff(h))
		for ph in BODY_TRACE_PHASES:
			var lands := _body_trace(server, x0, z, _body_cliff(h), WS.PLAYER_WALK_SPEED, false, ph)
			var total := 0
			for n in lands:
				total += n
			check(total == cases[h], "falaise de %d blocs (décalage %.3f s) : %d cran(s) (%s)" % [h, ph, cases[h], lands])
		z += 8
	for h: int in [36, 40]:
		_body_build(server, x0, z, _body_cliff(h))
		for ph in BODY_TRACE_PHASES:
			var lands := _body_trace(server, x0, z, _body_cliff(h), WS.PLAYER_WALK_SPEED, false, ph)
			check(lands == [10], "falaise de %d blocs (décalage %.3f s) : évanoui (%s)" % [h, ph, lands])
		z += 8
	# Amortis : feuillage au pied d'une falaise de 12 blocs, eau au pied de 36.
	var leafy := _body_cliff(12)
	_body_build(server, x0, z, leafy)
	var leaves := {}
	for i in range(3, leafy.size()):
		for dz in range(-1, 2):
			leaves[Vector3i(x0 + i, BODY_TRACE_BASE_Y - 1, z + dz)] = Blocks.LEAVES
	check(_body_set_blocks(server, leaves), "feuillage hors des zones protégées")
	var leaf_lands := _body_trace(server, x0, z, leafy, WS.PLAYER_WALK_SPEED, false, 0.0)
	check(leaf_lands == [1], "12 blocs sur le feuillage : 1 cran (%s)" % [leaf_lands])
	z += 8
	_body_build(server, x0, z, _body_cliff(36), Blocks.STONE, 2)
	var wet := _body_trace(server, x0, z, _body_cliff(36), WS.PLAYER_WALK_SPEED, false, 0.05)
	check(wet.is_empty(), "36 blocs dans l'eau : rien (%s)" % [wet])
	z += 8
	# Pentes de 30 blocs (1 pour 1, 1 pour 2).
	for run in [1, 2]:
		var slope := _body_stairs(run)
		_body_build(server, x0, z, slope)
		for speed in [WS.PLAYER_WALK_SPEED, WS.PLAYER_SPRINT_SPEED]:
			for ph in BODY_TRACE_PHASES:
				var lands := _body_trace(server, x0, z, slope, speed, false, ph)
				check(lands.is_empty(), "pente 1 pour %d descendue à %.1f blocs/s (décalage %.3f s) : aucun cran (%s)" % [run, speed, ph, lands])
				var hops := _body_trace(server, x0, z, slope, speed, true, ph, WS.BODY_HEALTH_MAX / 2)
				var total := 0
				for n in hops:
					total += n
				check(hops.all(func(n: int) -> bool: return n <= 1) and total < WS.BODY_HEALTH_MAX / 2,
					"pente 1 pour %d en sautant à %.1f blocs/s (décalage %.3f s) : 1 cran par bond au plus, jamais évanoui depuis la moitié (%s)"
					% [run, speed, ph, hops])
		z += 8
	_stop_server_only()
	_cleanup_test_world()


## Colonne de chute près de `around` (à BODY_DROP_MIN_DISTANCE au moins, pour
## que le repère de la carte reste) : sol de pierre, de terre ou d'herbe sous
## les cinq points du pied, rien au-dessus sur `height` blocs. Le pied du
## Passeur posé sur ce sol ; Vector3.INF sans colonne.
func _body_drop_column(world: World, around: Vector3, height: int) -> Vector3:
	var c := Vector2i(floori(around.x), floori(around.z))
	for r in range(BODY_DROP_MIN_DISTANCE, BODY_DROP_MIN_DISTANCE + 20):
		for i in range(-r, r + 1):
			for col: Vector2i in [c + Vector2i(i, -r), c + Vector2i(i, r), c + Vector2i(-r, i), c + Vector2i(r, i)]:
				var y := world.standing_y(col.x, col.y)
				var under := world.get_block(Vector3i(col.x, y - 1, col.y))
				if not [Blocks.STONE, Blocks.DIRT, Blocks.GRASS].has(under):
					continue
				var clear := true
				for dx in range(-1, 2):
					for dz in range(-1, 2):
						var n := Vector3i(col.x + dx, y, col.y + dz)
						if world.standing_y(n.x, n.z) > y:
							clear = false
						for k in height + 3:
							if clear and world.get_block(n + Vector3i(0, k, 0)) != Blocks.AIR:
								clear = false
				if clear:
					return Vector3(col.x + 0.5, y, col.y + 0.5)
	return Vector3.INF


## Le serveur place le Passeur `height` blocs au-dessus de `ground` (comme
## un retour à la base), puis attend qu'un message du corps arrive.
func _body_drop(player: Player, ground: Vector3, height: int, counter: String) -> bool:
	var sp: ServerPlayer = _game.server.get_player(WS.SERVER_PEER_ID)
	var target := ground + Vector3(0, height, 0)
	var before: int = _game.get(counter)
	sp.position = target
	sp.start_tracking(Time.get_ticks_msec())
	_game.receive_teleport(target)
	var t := 0
	while t < 600 and _game.get(counter) == before:
		await physics_frame
		t += 1
	return _game.get(counter) != before


## Balade : une chute de 20 blocs ne fait rien (ni corps, ni jauge, ni message).
func _test_solo_balade_no_body() -> void:
	var player: Player = _game.local_player
	var sp: ServerPlayer = _game.server.get_player(WS.SERVER_PEER_ID)
	var home := player.global_position
	check(sp.body == null and _game.body.is_empty() and not _game.hud.body_gauges.active
		and _game.server.world_info_for(sp, []).get("body") == null, "Balade : ni corps, ni jauge, rien dans world_info")
	var ground := _body_drop_column(_game.world, home, 20)
	check(ground.is_finite(), "une colonne dégagée près de l'arrivée")
	if not ground.is_finite():
		return
	var got: bool = await _body_drop(player, ground, 20, "bodies_received")
	check(not got and _game.bodies_received == 0 and sp.body == null and not sp.to_dict().has("body"),
		"Balade : chute de 20 blocs, rien (aucun receive_body)")
	sp.position = home
	sp.start_tracking(Time.get_ticks_msec())
	_game.receive_teleport(home)
	await _frames(30)


## Voyage en partie solo : jauges et annonce à l'arrivée ; 12 blocs : 2 crans,
## jauge et message ; 40 blocs : évanoui (panneaux fermés, réveil au point
## d'arrivée, rien de perdu, étape du carnet une fois, repère sur la carte) ;
## régénération ; mode photo fermé ; à la reprise : forces gardées, pas
## d'annonce.
func _test_solo_body() -> void:
	_stop_game()
	await process_frame
	_remove_world(TEST_WORLD_VOYAGE)
	var player: Player = await _start_game(TEST_WORLD_VOYAGE, WS.RULES_VOYAGE)
	check(player != null, "partie Voyage lancée")
	if player == null:
		return
	var hud: Hud = _game.hud
	var server: GameServer = _game.server
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	check(sp.body != null and not sp.body_new and _game.body == {"health": 10, "appetite": WS.BODY_APPETITE_MAX}
		and hud.body_gauges.active and hud.body_gauges.health == 10, "Voyage : corps plein, jauges actives")
	check(_count_notifications("Règles du monde : Voyage — sans vol libre · forces.") == 1, "notification des règles (%s)" % [hud.get_notification_texts()])
	check(hud.get_rules_line() == "Règles du monde : Voyage — sans vol libre · forces", "menu pause : « %s »" % hud.get_rules_line())
	var announced: bool = hud.text_card().size() > 0 and hud.text_card()[0] == _game.VOYAGE_NOTICE_TITLE
	for card in hud.queued_text_cards():
		announced = announced or card[0] == _game.VOYAGE_NOTICE_TITLE
	check(announced, "carte d'annonce du Voyage à la première entrée")
	await _frames(10)
	var ground := _body_drop_column(_game.world, player.global_position, 40)
	check(ground.is_finite(), "une colonne dégagée près de l'arrivée")
	if not ground.is_finite():
		return
	# 12 blocs : 2 crans.
	var got: bool = await _body_drop(player, ground, 12, "bodies_received")
	check(got and sp.body.health == 8 and _game.body["health"] == 8 and hud.body_gauges.health == 8,
		"12 blocs : 2 crans (serveur %d, client %s)" % [sp.body.health, _game.body])
	check(_count_notifications(_game.HURT_NOTICE) == 1 and hud.body_gauges.hurts_shown == 1, "« %s », jauge et voile" % _game.HURT_NOTICE)
	await _frames(20)
	# Une action porte une position plus ancienne (30 blocs plus haut) : elle
	# déplace le joueur côté serveur, mais seuls les rapports comptent.
	server.request_break(Vector3i(0, 1, 0), player.global_position + Vector3(0, 30, 0))
	await _frames(30)
	check(sp.body.health == 8, "position jointe à une action : pas un échantillon (forces %d)" % sp.body.health)
	# 40 blocs, sac ouvert : évanoui.
	var inv_before := sp.inventory.to_save()
	var bar_before := Hotbar.to_save(sp.hotbar, sp.hotbar_unknown)
	hud.open_bag()
	var teleports_before: int = _game.teleports_received
	got = await _body_drop(player, ground, 40, "faints_received")
	check(got and _game.faints_received == 1, "40 blocs : évanoui (receive_fainted)")
	check(_game.teleports_received == teleports_before + 1,
		"receive_fainted à la place de receive_teleport (seul celui de l'essai, pour monter : %d)" % (_game.teleports_received - teleports_before))
	await _frames(2)
	var card := hud.faint_card()
	check(card.size() == 2 and card[0] == _game.FAINT_TITLE and card[1] == _game.FAINT_TEXT_ARRIVAL, "écran noir : %s" % [card])
	check(not hud.bag_panel.visible, "le sac s'est fermé")
	check(player.global_position.distance_to(server.spawn_point) < 1.0 and sp.position.distance_to(server.spawn_point) < 0.01,
		"réveil au point d'arrivée (%s)" % player.global_position)
	check(sp.body.health == WS.BODY_FAINT_HEALTH and _game.body["health"] == WS.BODY_FAINT_HEALTH, "forces à %d au réveil" % WS.BODY_FAINT_HEALTH)
	check(sp.inventory.to_save() == inv_before and Hotbar.to_save(sp.hotbar, sp.hotbar_unknown) == bar_before, "rien ne manque dans le sac")
	check(sp.journal.has(Journal.ETAPES, Journal.FIRST_FAINT) and not server.save.discoveries.has(Journal.ETAPES, Journal.FIRST_FAINT),
		"étape du carnet « Réveillé chez soi », sans découverte")
	var mark: Variant = hud.map_view.faint_mark
	check(mark is Vector3 and Vector2(mark.x - ground.x, mark.z - ground.z).length() < 1.0, "repère sur la carte (%s)" % [mark])
	# Écran noir : commandes ignorées (avancer en courant, sauter, casser).
	check(player.controls_paused() and not player.takes_game_input() and not hud.can_open_emote_wheel(),
		"écran noir : commandes suspendues")
	var still := player.global_position
	for action: String in ["move_forward", "sprint", "jump", "break_block"]:
		Input.action_press(action)
	await _frames(20)
	for action: String in ["move_forward", "sprint", "jump", "break_block"]:
		Input.action_release(action)
	var drift := Vector2(player.global_position.x - still.x, player.global_position.z - still.z).length()
	check(drift < 0.05 and player.global_position.y < still.y + 0.05 and player.controls_paused(),
		"écran noir : avancer, courir et sauter ne font rien (%.2f bloc, %.2f en hauteur)" % [drift, player.global_position.y - still.y])
	# Rapports encore en route depuis le lieu de la chute, par
	# handle_report_position comme sur le réseau, à 0,1 s d'écart : la
	# position du serveur (bridée) n'en fait qu'un pas, à moins de 2 blocs du
	# point fixé ; l'attente se juge sur la position reçue et ne finit qu'au
	# premier rapport près de ce point.
	player.set_physics_process(false)
	var wake := sp.position
	var old_place := wake + Vector3(200, -45, 30)
	sp.start_tracking(Time.get_ticks_msec() - 100)
	var stale_seen := false
	for i in 3:
		server.handle_report_position(WS.SERVER_PEER_ID, old_place, 0.0, 0.0, 0, Vector3.ZERO)
		stale_seen = stale_seen or not sp.body.is_waiting() or sp.body.tracked_fall() > 0.0
		await _frames(6)
	check(not stale_seen and sp.position.distance_to(wake) < 8.0 and sp.body.health == WS.BODY_FAINT_HEALTH,
		"trois rapports périmés de l'ancienne place : ignorés (serveur à %.1f blocs du point fixé)" % sp.position.distance_to(wake))
	server.handle_report_position(WS.SERVER_PEER_ID, wake, 0.0, 0.0, 0, Vector3.ZERO)
	check(not sp.body.is_waiting() and sp.body.health == WS.BODY_FAINT_HEALTH,
		"premier rapport au point fixé : relevé, rien de plus après le réveil")
	sp.position = wake
	sp.start_tracking(Time.get_ticks_msec())
	player.set_physics_process(true)
	# Régénération : un cran par WS.BODY_REGEN_SECONDS.
	server.body_tick(WS.BODY_REGEN_SECONDS)
	await _frames(2)
	check(sp.body.health == 7 and _game.body["health"] == 7, "un cran regagné")
	# Avec une base : réveil près de son totem, nommé ; carnet ouvert, fermé.
	var tcol := Vector2i(floori(server.spawn_point.x) + BODY_BASE_OFFSET, floori(server.spawn_point.z))
	var totem := Vector3i(tcol.x, _game.world.standing_y(tcol.x, tcol.y), tcol.y)
	sp.position = Vector3(totem) + Vector3(1.5, 0.0, 0.5)
	var refusal := server.handle_place(WS.SERVER_PEER_ID, totem, Blocks.TOTEM)
	var base := server.bases.get_base(sp.home_base)
	check(refusal == "" and base != null, "base fondée (%s)" % refusal)
	sp.position = server.spawn_point
	sp.start_tracking(Time.get_ticks_msec())
	_game.receive_teleport(server.spawn_point)
	await _frames(20)
	if base != null:
		sp.body.health = 1
		hud.open_journal()
		got = await _body_drop(player, ground, 12, "faints_received")
		await _frames(2)
		check(got and hud.faint_card().size() == 2 and hud.faint_card()[1] == _game.FAINT_TEXT_BASE % base.name,
			"réveil près du totem : %s" % [hud.faint_card()])
		check(not hud.journal_panel.visible, "le carnet s'est fermé")
		check(player.global_position.distance_to(server.home_position(base)) < 1.0, "réveil à la base")
		await _test_faint_bases(sp, base, totem, ground)
	await _test_faint_helm_and_emote(sp, ground)
	# Mode photo : fermé avant l'écran noir ; texte avec le nom de la base.
	player.camera_rig.enter_photo()
	await _frames(2)
	_game.receive_fainted(server.spawn_point, "Les Saules", ground)
	await _frames(2)
	check(player.camera_rig.mode != CameraRig.Mode.PHOTO, "mode photo fermé")
	check(hud.faint_card().size() == 2 and hud.faint_card()[1] == _game.FAINT_TEXT_BASE % "Les Saules", "texte : %s" % [hud.faint_card()])
	# Reprise : forces gardées, pas d'annonce.
	_stop_game()
	await process_frame
	player = await _start_game(TEST_WORLD_VOYAGE, WS.RULES_VOYAGE)
	check(player != null, "partie Voyage relancée")
	if player == null:
		return
	sp = _game.server.get_player(WS.SERVER_PEER_ID)
	var again := false
	for c in _game.hud.queued_text_cards():
		again = again or c[0] == _game.VOYAGE_NOTICE_TITLE
	again = again or (_game.hud.text_card().size() > 0 and _game.hud.text_card()[0] == _game.VOYAGE_NOTICE_TITLE)
	check(sp.body.health == WS.BODY_FAINT_HEALTH and _game.body["health"] == WS.BODY_FAINT_HEALTH and not again,
		"forces gardées (%d), pas d'annonce la deuxième fois" % sp.body.health)
	_stop_game()
	await process_frame
	_remove_world(TEST_WORLD_VOYAGE)
	await _start_game()


## Évanouissements (appelés directement : la chute est vérifiée ailleurs)
## d'un invité, puis après que l'invitation, puis la base, ont été retirées
## pendant la partie.
func _test_faint_bases(sp: ServerPlayer, base: BaseManager.BaseData, totem: Vector3i, ground: Vector3) -> void:
	var server: GameServer = _game.server
	var hud: Hud = _game.hud
	# Invité : réveil à la base dont il est membre, le texte la nomme.
	var own := [base.owner_key, base.owner_name, base.name]
	base.owner_key = Nickname.key_of("Mireille")
	base.owner_name = "Mireille"
	base.name = "Chez Mireille"
	base.guests[sp.key] = sp.nickname
	check(sp.home_base == base.id and base.is_member(sp.key) and base.owner_key != sp.key, "invité de la base de Mireille")
	sp.position = ground
	server._faint(sp)
	await _frames(2)
	check(hud.faint_card().size() == 2 and hud.faint_card()[1] == _game.FAINT_TEXT_BASE % "Chez Mireille"
		and sp.position.distance_to(server.home_position(base)) < 0.01 and sp.home_base == base.id,
		"invité : réveil à la base dont il est membre, nommée (%s)" % [hud.faint_card()])
	# Invitation retirée pendant la partie : point d'arrivée, aucune base nommée.
	base.guests.erase(sp.key)
	sp.position = ground
	server._faint(sp)
	await _frames(2)
	check(hud.faint_card().size() == 2 and hud.faint_card()[1] == _game.FAINT_TEXT_ARRIVAL
		and sp.position.distance_to(server.spawn_point) < 0.01 and sp.home_base == 0 and _game.home_base == 0,
		"invitation retirée : réveil au point d'arrivée, sans nom de base (%s)" % [hud.faint_card()])
	# Sa base retirée pendant la partie (totem cassé) : point d'arrivée.
	base.owner_key = own[0]
	base.owner_name = own[1]
	base.name = own[2]
	server._set_home(sp, base.id)
	sp.position = Vector3(totem) + Vector3(1.5, 0.0, 0.5)
	var refusal := server.handle_break(WS.SERVER_PEER_ID, totem)
	check(refusal == "" and server.bases.get_base(base.id) == null, "totem cassé : base retirée (%s)" % refusal)
	sp.position = ground
	server._faint(sp)
	await _frames(2)
	check(hud.faint_card().size() == 2 and hud.faint_card()[1] == _game.FAINT_TEXT_ARRIVAL
		and sp.position.distance_to(server.spawn_point) < 0.01 and sp.home_base == 0,
		"base retirée : réveil au point d'arrivée (%s)" % [hud.faint_card()])


## Évanouissement à la barre d'un radeau avec un passager (barre lâchée,
## passager à bord, radeau sur place et toujours appelable par son
## propriétaire), puis pendant une émote en boucle (finie).
func _test_faint_helm_and_emote(sp: ServerPlayer, ground: Vector3) -> void:
	var server: GameServer = _game.server
	var vm := server.vehicles
	var me := WS.SERVER_PEER_ID
	var raft := VehicleManager.RaftData.new()
	raft.id = 9901
	raft.owner_key = sp.key
	raft.owner_name = sp.nickname
	raft.position = Vector3(ground.x + 0.5, Raft.float_height(), ground.z + 40.5)
	raft.driver_peer = me
	vm.rafts[raft.id] = raft
	var mate := ServerPlayer.new(86, "Passagère", "")
	var on_deck := Vector3(0.6, WS.RAFT_DECK_HEIGHT, -0.9)
	mate.position = Raft.transform_at(raft.position, raft.yaw) * on_deck
	mate.set_raft_position(raft.id, on_deck)
	server.players[86] = mate
	var mate_at := mate.position
	var raft_at := raft.position
	var drives: int = _game.drive_statuses_received
	sp.position = raft.position + Vector3(0.0, 1.0, 1.5)
	server._faint(sp)
	server.players.erase(86)
	check(raft.driver_peer == 0 and raft.throttle == 0.0 and vm.rafts.has(raft.id) and raft.position == raft_at
		and _game.drive_statuses_received == drives + 1 and _game.local_player.driving_raft == null,
		"barreur évanoui : barre lâchée (receive_drive_status), radeau resté sur place")
	check(mate.raft_id == raft.id and mate.position == mate_at, "le passager reste à bord")
	var water: Variant = vm.find_open_water(server.spawn_point, 12.0)
	check(vm.raft_of_owner(sp.key) == raft and water != null, "son radeau, toujours à lui ; de l'eau où l'appeler")
	if water != null:
		var keep := sp.position
		sp.position = water + Vector3(0, 4, 5)
		var summoned := vm.summon(sp, water, 0.0)
		check(summoned[0] == "" and summoned[1] == raft and raft.position.distance_to(raft_at) > 1.0,
			"son propriétaire l'appelle : le même radeau vient (%s)" % summoned[0])
		sp.position = keep
	vm.rafts.erase(raft.id)
	await _frames(2)
	# Pendant une émote en boucle : finie au réveil, annoncée.
	var ended := []
	var on_end := func(peer: int) -> void: ended.append(peer)
	server.emote_ended.connect(on_end)
	sp.last_emote_ms = -1
	var sat := server.handle_emote(me, "waystone:sit")
	var sitting := sp.emote
	sp.position = ground
	server._faint(sp)
	server.emote_ended.disconnect(on_end)
	check(sat == "" and sitting == "waystone:sit" and sp.emote == "" and ended == [me],
		"assis puis évanoui : l'émote en boucle finit (%s, %s)" % [sat, ended])
	await _frames(2)


# --- Tests d'intégration : une vraie partie solo ------------------------------------

var _game: Node
var _session: Node


## Réglages de session des parties de test : sans bêtes, sauf `beasts`.
static func _beast_overrides(beasts: bool) -> Dictionary:
	return {} if beasts else {WS.RULE_ANIMALS: false}


func _start_game(world_name := TEST_WORLD, rules := WS.RULES_DEFAULT, beasts := false) -> Player:
	_session = root.get_node("Session") # autoload (pas connu à la compilation avec -s)
	_session.start_solo(world_name, TEST_SEED, rules, false, _beast_overrides(beasts))
	_game = load("res://scenes/game.tscn").instantiate()
	root.add_child(_game)
	var t := 0
	while t < 300 and _game.local_player == null:
		await process_frame
		t += 1
	var player: Player = _game.local_player
	if player == null:
		return null
	var start := Time.get_ticks_msec()
	while player.waiting_for_terrain and Time.get_ticks_msec() - start < 30000:
		await physics_frame
	return player


func _stop_game() -> void:
	if _game != null and is_instance_valid(_game):
		_game.server.save_all()
		_game.free()
	_game = null
	if _session != null:
		_session.stop()


## Attend `n` pas de physique, et que ce qui se règle dans un _process (HUD,
## lumières, rayons, bêtes…) ait suivi : au moins `n` images entières (au plus
## FRAMES_SHOWN). Sur une machine chargée, une seule image peut porter jusqu'à
## huit pas de physique d'affilée : les compter seuls ne suffit pas.
const FRAMES_SHOWN := 3

func _frames(n: int) -> void:
	var shown := Engine.get_process_frames() + mini(n, FRAMES_SHOWN)
	for i in n:
		await physics_frame
	while Engine.get_process_frames() < shown:
		await physics_frame


## Nœud qui émet `done` après les _process de chaque image (priorité la plus
## basse) : l'état affiché, avant le pas de physique suivant.
func _after_process_probe() -> Node:
	var script := GDScript.new()
	script.source_code = "extends Node\nsignal done\nfunc _process(_delta: float) -> void:\n\tdone.emit()\n"
	script.reload()
	var probe := Node.new()
	probe.set_script(script)
	probe.process_priority = AFTER_PROCESS_PRIORITY
	root.add_child(probe)
	return probe


## Menu principal : nouveau monde, Balade choisie par défaut (Voyage au
## choix) ; monde existant, choix désactivé montrant ses règles.
func _test_menu_rules() -> void:
	_cleanup_test_world()
	var menu: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	var name_edit: LineEdit = menu.get_node("%WorldName")
	var balade: CheckBox = menu.get_node("%BaladeChoice")
	var voyage: CheckBox = menu.get_node("%VoyageChoice")
	var status: Label = menu.get_node("%Status")
	name_edit.text = TEST_WORLD
	name_edit.text_changed.emit(TEST_WORLD)
	check(not balade.disabled and not voyage.disabled and balade.button_pressed and not voyage.button_pressed
		and menu.selected_rules() == WS.RULES_BALADE, "nouveau monde : Balade choisie par défaut")
	check(status.text.begins_with("Nouveau monde"), "statut : « %s »" % status.text)
	voyage.button_pressed = true
	check(menu.selected_rules() == WS.RULES_VOYAGE and not balade.button_pressed, "Voyage au choix")
	balade.button_pressed = true
	# Un monde Voyage existe sous ce nom.
	WorldSave.load_or_create(TEST_WORLD, 5, WS.RULES_VOYAGE)
	name_edit.text_changed.emit(TEST_WORLD)
	check(balade.disabled and voyage.disabled and voyage.button_pressed and not balade.button_pressed,
		"monde existant : choix désactivé, ses règles cochées")
	check(status.text == "Le monde « %s » existe : il sera repris (règles : Voyage, sans vol libre · forces)." % TEST_WORLD,
		"statut : « %s »" % status.text)
	check(menu.selected_rules() == WS.RULES_BALADE, "le choix pour un nouveau monde n'a pas changé")
	# Jalon 10 (question 11) : un monde Voyage d'avant les forces du Passeur
	# propose un choix unique ; un monde du jalon 10 ou Balade, rien.
	var body_choice: Control = menu.get_node("%BodyChoice")
	var keep_body: CheckBox = menu.get_node("%KeepBody")
	var no_body: CheckBox = menu.get_node("%NoBody")
	check(not body_choice.visible and not menu.without_body(), "monde du jalon 10 : aucun choix des forces")
	var json_path := WorldSave.world_dir(TEST_WORLD).path_join("world.json")
	var wd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	wd.erase("body_offered")
	var wf := FileAccess.open(json_path, FileAccess.WRITE)
	wf.store_string(JSON.stringify(wd))
	wf.close()
	name_edit.text_changed.emit(TEST_WORLD)
	check(body_choice.visible and keep_body.button_pressed and not no_body.button_pressed and not menu.without_body(),
		"monde Voyage d'avant : choix montré, « Garder les forces » par défaut")
	no_body.button_pressed = true
	check(menu.without_body() and not keep_body.button_pressed, "« Voyage sans forces ni appétit » au choix")
	keep_body.button_pressed = true
	# world.json illisible : règles inconnues, aucune carte cochée.
	var world_json := WorldSave.world_dir(TEST_WORLD).path_join("world.json")
	var f := FileAccess.open(world_json, FileAccess.WRITE)
	f.store_string("{ pas du json")
	f.close()
	name_edit.text_changed.emit(TEST_WORLD)
	check(balade.disabled and voyage.disabled and not balade.button_pressed and not voyage.button_pressed,
		"monde illisible : choix désactivé, aucune carte cochée")
	check(status.text.contains("illisible") and status.text.contains("règles inconnues"), "statut : « %s »" % status.text)
	check(menu.selected_rules() == WS.RULES_BALADE, "monde illisible : le choix pour un nouveau monde n'a pas changé")
	name_edit.text = TEST_WORLD + "_neuf"
	name_edit.text_changed.emit(name_edit.text)
	check(not balade.disabled and balade.button_pressed and not voyage.button_pressed, "nouveau nom : choix rendu")
	check(not body_choice.visible, "nouveau monde : aucun choix des forces")
	# Vocabulaire (plan du jalon 10, §1) : aucun mot interdit à l'écran, ni
	# dans le menu, ni dans les textes du corps (tout le reste :
	# _test_vocabulary).
	var shown := PackedStringArray()
	for n: Node in menu.find_children("*", "", true, false):
		if n is Label:
			shown.append((n as Label).text)
		elif n is Button:
			shown.append((n as Button).text)
	var game_texts: Dictionary = (load("res://scenes/game.gd") as GDScript).get_script_constant_map()
	for k: String in ["VOYAGE_NOTICE_TITLE", "VOYAGE_NOTICE_TEXT", "HURT_NOTICE", "FAINT_TITLE", "FAINT_TEXT_BASE", "FAINT_TEXT_ARRIVAL"]:
		check(game_texts.get(k) is String, "texte du corps %s" % k)
		shown.append(str(game_texts.get(k, "")))
	var bad := _forbidden_words(shown)
	check(bad.is_empty() and _forbidden_words(PackedStringArray(["sans jamais tuer", "la santé", "Mort", "3 PV"])).size() == 4,
		"aucun mot interdit à l'écran (menu, corps) : %s" % [bad])
	menu.free()
	_cleanup_test_world()


## Vocabulaire (plan du jalon 10, §1) dans tout ce que le jeu peut écrire :
## les textes des données (content/waystone/) et ceux du code (textes entre
## guillemets de client/, scenes/, core/ et server/).
func _test_vocabulary() -> void:
	# Fragment gravé du jalon 9 : c'est la pierre qui « a faim d'ailleurs », une
	# image, pas une jauge.
	var allowed: Array[String] = ["waystone:fragment.04"]
	var dir := "res://content/waystone/"
	var files := 0
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() != "json":
			continue
		files += 1
		var texts := _content_texts(JSON.parse_string(FileAccess.get_file_as_string(dir + f)), allowed)
		var bad := _forbidden_words(texts)
		check(texts.size() > 10 and bad.is_empty(), "%s : %d textes, aucun mot interdit %s" % [f, texts.size(), bad])
	check(files >= 3, "les fichiers de content/waystone sont lus (%d)" % files)
	var sources: Array[String] = []
	for root_dir: String in ["res://client", "res://scenes", "res://core", "res://server"]:
		_scripts_in(root_dir, sources)
	var count := 0
	for path in sources:
		var texts := _source_texts(FileAccess.get_file_as_string(path))
		count += texts.size()
		var bad := _forbidden_words(texts)
		if not bad.is_empty():
			check(false, "%s : mots interdits à l'écran %s" % [path, bad])
	check(sources.size() > 50 and count > 1000, "textes du code relus (%d scripts, %d textes)" % [sources.size(), count])
	# Le contrôle lui-même.
	check(_forbidden_words(_source_texts("const A := \"On n'a jamais faim.\"\n\t## \"un animal\"\nvar b := \"animal_distance\""))
		== PackedStringArray(["faim"]), "un texte est relu ; ni les commentaires, ni les identifiants")
	check(_forbidden_words(_content_texts({"_comment": "animal", "a": {"b": ["de la viande"]}, "waystone:x": "faim"}, ["waystone:x"]))
		== PackedStringArray(["viande"]), "données : tous les niveaux, sauf les commentaires et l'exception")


## Tous les textes d'un JSON lu, sauf ses commentaires et les clés `allowed`.
static func _content_texts(v: Variant, allowed: Array) -> PackedStringArray:
	var out := PackedStringArray()
	if v is String:
		out.append(v)
	elif v is Array:
		for item: Variant in v:
			out.append_array(_content_texts(item, allowed))
	elif v is Dictionary:
		for k: String in v:
			if k != "_comment" and not allowed.has(k):
				out.append_array(_content_texts(v[k], allowed))
	return out


## Ajoute à `out` les scripts de `dir` et de ses sous-dossiers.
static func _scripts_in(dir: String, out: Array[String]) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "gd":
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_scripts_in(dir.path_join(d), out)


## Textes entre guillemets d'un script GDScript, hors lignes de commentaire ;
## sans les identifiants (« animal_distance », « waystone:axe »).
static func _source_texts(source: String) -> PackedStringArray:
	var literal := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var identifier := RegEx.create_from_string("^[a-z0-9_:.]*[_:][a-z0-9_:.]*$")
	var out := PackedStringArray()
	for line in source.split("\n"):
		if line.strip_edges().begins_with("#"):
			continue
		for m in literal.search_all(line):
			if identifier.search(m.get_string(1)) == null:
				out.append(m.get_string(1))
	return out


## Mots jamais écrits à l'écran (plan du jalon 10, §1) trouvés dans `texts`.
static func _forbidden_words(texts: PackedStringArray) -> PackedStringArray:
	var words := RegEx.create_from_string("(?i)(?<!\\p{L})(tuer|tue|tues|tué|tuée|mort|morts|morte|dégâts|santé|faim|viande|butin|animal|animaux|mob|mobs|points de vie)(?!\\p{L})")
	var pv := RegEx.create_from_string("(?<!\\p{L})PV(?!\\p{L})")
	var out := PackedStringArray()
	for t in texts:
		for m in words.search_all(t):
			out.append(m.get_string())
		if pv.search(t) != null:
			out.append("PV")
	return out


func _test_solo_spawn() -> void:
	_cleanup_test_world()
	var start := Time.get_ticks_msec()
	var player: Player = await _start_game()
	check(player != null, "le joueur local apparaît (infos du monde reçues via RPC)")
	if player == null:
		return
	print("    terrain chargé en %d ms" % (Time.get_ticks_msec() - start))
	check(_count_notifications("Règles du monde : Balade — vol libre permis.") == 1,
		"à l'entrée : une notification des règles du monde (%s)" % [_game.hud.get_notification_texts()])
	var shape := WorldShape.new(TEST_SEED)
	check(player.global_position.distance_to(shape.find_spawn_point()) < 0.01, "apparition au point calculé par le serveur")
	check(_game.world.shape.world_seed == TEST_SEED, "le monde est construit avec la seed du serveur")
	check(not player.waiting_for_terrain and _game.world.is_area_loaded(player.global_position), "le terrain est chargé sous le joueur")
	check(_game.server.get_player(WS.SERVER_PEER_ID) != null, "le serveur connaît le joueur local (peer 1)")
	await _frames(180)
	var h := shape.surface_height(floori(player.global_position.x), floori(player.global_position.z))
	check(absf(player.global_position.y - h) < 0.6, "le joueur tient sur le sol (y=%.2f, sol=%d)" % [player.global_position.y, h])
	check(player.is_on_floor(), "le joueur touche le sol")
	var sp: ServerPlayer = _game.server.get_player(WS.SERVER_PEER_ID)
	check(sp.position.distance_to(player.global_position) < 0.5, "le serveur reçoit la position du joueur")


## Sous WS.FALL_RESCUE_Y, le joueur remonte à une place libre de sa colonne
## (World.standing_y) : jamais dans un tronc ni dans un feuillage généré.
func _test_solo_fall_rescue() -> void:
	var player: Player = _game.local_player
	var world: World = _game.world
	var shape := world.shape
	var home := player.global_position
	# Arbre le plus proche de l'apparition.
	var c0 := WorldFeatures.cell_of(floori(home.x), WS.TREE_CELL)
	var c1 := WorldFeatures.cell_of(floori(home.z), WS.TREE_CELL)
	var tree := WorldFeatures.NONE
	for r in range(0, 20):
		for i in range(-r, r + 1):
			for c: Vector2i in [Vector2i(c0 + i, c1 - r), Vector2i(c0 + i, c1 + r), Vector2i(c0 - r, c1 + i), Vector2i(c0 + r, c1 + i)]:
				if tree.w == 0:
					tree = WorldFeatures.tree_cell(shape, c.x, c.y)
		if tree.w > 0:
			break
	check(tree.w > 0, "un arbre près de l'apparition")
	if tree.w == 0:
		return
	# Tronc, puis colonne sous le feuillage (distance 1).
	for col: Vector2i in [Vector2i(tree.x, tree.y), Vector2i(tree.x + 1, tree.y)]:
		var y := world.standing_y(col.x, col.y)
		var h := shape.surface_height(col.x, col.y)
		check(y >= h, "standing_y au-dessus de la surface en %s" % col)
		check(not Blocks.is_solid(world.get_block(Vector3i(col.x, y, col.y)))
			and not Blocks.is_solid(world.get_block(Vector3i(col.x, y + 1, col.y))),
			"standing_y : pieds et tête libres en %s (y=%d)" % [col, y])
	check(world.standing_y(tree.x, tree.y) > tree.w, "sur le tronc : au-dessus du feuillage")
	# Chute sous le monde, au-dessus du tronc.
	player.global_position = Vector3(tree.x + 0.5, WS.FALL_RESCUE_Y - 4.0, tree.y + 0.5)
	player.velocity = Vector3.ZERO
	await _frames(240)
	var feet := Vector3i(player.global_position.floor())
	check(player.global_position.y > shape.surface_height(tree.x, tree.y),
		"remonté au-dessus de la surface (y=%.2f)" % player.global_position.y)
	check(not Blocks.is_solid(world.get_block(feet)) and not Blocks.is_solid(world.get_block(feet + Vector3i.UP)),
		"pas coincé dans l'arbre (pieds en %s : %d)" % [feet, world.get_block(feet)])
	player.global_position = home
	player.velocity = Vector3.ZERO
	player.waiting_for_terrain = true
	await _frames(60)


func _test_solo_water() -> void:
	var player: Player = _game.local_player
	var world: World = _game.world
	var home := player.global_position
	# Cherche une colonne d'océan profond (fond à au moins 6 blocs sous la mer).
	var ocean := Vector3i(-1, 0, -1)
	for r in range(16, 200, 8):
		for d: Vector2i in [Vector2i(r, 0), Vector2i(-r, 0), Vector2i(0, r), Vector2i(0, -r)]:
			var x := floori(home.x) + d.x
			var z := floori(home.z) + d.y
			if world.shape.surface_height(x, z) < WS.SEA_LEVEL - 6:
				ocean = Vector3i(x, 0, z)
				break
		if ocean.x >= 0:
			break
	check(ocean.x >= 0, "océan trouvé près du point d'apparition")
	if ocean.x < 0:
		return
	player.global_position = Vector3(ocean.x + 0.5, WS.SEA_LEVEL + 4, ocean.z + 0.5)
	player.velocity = Vector3.ZERO
	player.waiting_for_terrain = true
	await _frames(240)
	check(player.global_position.y < WS.SEA_LEVEL - 1.0, "on coule dans l'eau (y=%.2f)" % player.global_position.y)
	check(player.in_water, "le joueur sait qu'il est dans l'eau")
	Input.action_press("jump")
	await _frames(300)
	Input.action_release("jump")
	check(player.global_position.y > WS.SEA_LEVEL - 2.0, "Espace fait remonter à la surface (y=%.2f)" % player.global_position.y)
	player.global_position = home
	player.velocity = Vector3.ZERO
	player.waiting_for_terrain = true
	await _frames(60)


func _test_solo_break_place() -> void:
	var player: Player = _game.local_player
	var world: World = _game.world
	var server: GameServer = _game.server
	await _frames(30)
	var feet := Vector3i(player.global_position.floor())
	var below := feet + Vector3i.DOWN
	var original := world.get_block(below)
	check(Blocks.is_breakable(original), "bloc cassable sous les pieds (%d)" % original)

	# Casser par le vrai chemin RPC (appel local au serveur, peer 1).
	server.request_break.rpc_id(WS.SERVER_PEER_ID, below, player.global_position)
	await _frames(2)
	check(world.get_block(below) == Blocks.AIR, "bloc cassé")
	check(world.edits.get_block(below) == Blocks.AIR, "cassure enregistrée dans les modifications")
	check(_game.inventory.get_count(Blocks.drop_of(original)) == 1, "le bloc arrive dans l'inventaire du client")
	check(server.get_player(WS.SERVER_PEER_ID).inventory.get_count(Blocks.drop_of(original)) == 1, "et dans celui du serveur")

	# Poser à côté du joueur, contre le sol.
	var spot: Variant = _find_place_spot(world, player)
	check(spot != null, "emplacement libre trouvé pour poser")
	if spot == null:
		return
	server.request_place.rpc_id(WS.SERVER_PEER_ID, spot, Blocks.drop_of(original), player.global_position)
	await _frames(2)
	check(world.get_block(spot) == Blocks.drop_of(original), "bloc posé")
	check(_game.inventory.get_count(Blocks.drop_of(original)) == 0, "bloc retiré de l'inventaire")
	_placed_spot = spot
	_broken_spot = below


var _placed_spot: Variant = null
var _broken_spot: Variant = null


func _find_place_spot(world: World, player: Player) -> Variant:
	var feet := Vector3i(player.global_position.floor())
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			for dy in range(-1, 3):
				var p := feet + Vector3i(dx, dy, dz)
				if absi(dx) <= 1 and absi(dz) <= 1:
					continue # trop près du corps
				if world.get_block(p) == Blocks.AIR and Blocks.is_solid(world.get_block(p + Vector3i.DOWN)):
					return p
	return null


func _test_solo_refusals() -> void:
	var player: Player = _game.local_player
	var world: World = _game.world
	var server: GameServer = _game.server
	var me := WS.SERVER_PEER_ID
	await _frames(60) # le joueur finit de tomber dans le trou creusé avant
	# Attendre que le serveur ait rattrapé la position du joueur (après la
	# téléportation du test de l'eau, elle converge à vitesse limitée).
	var n := 0
	while n < 600 and server.get_player(me).position.distance_to(player.global_position) > 0.3:
		await physics_frame
		n += 1
	check(server.get_player(me).position.distance_to(player.global_position) <= 0.3, "le serveur rattrape la position du joueur")
	var feet := Vector3i(player.global_position.floor())
	var before := world.edits.get_edit_count()
	check(server.handle_break(me, feet + Vector3i(40, 0, 0)) == "trop loin", "trop loin")
	check(server.handle_break(me, Vector3i(-1, 60, 5)) == "hors du monde", "hors du monde")
	check(server.handle_break(me, feet + Vector3i(0, 3, 0)) == "rien à casser", "on ne casse pas l'air")
	check(server.handle_break(4242, feet) == "joueur inconnu", "joueur inconnu")
	check(server.handle_place(me, feet + Vector3i(2, 0, 0), Blocks.WATER) == "bloc non posable", "eau non posable")
	check(server.handle_place(me, feet + Vector3i(2, 0, 0), Blocks.SAND) == "pas dans l'inventaire", "pas dans l'inventaire")
	server.get_player(me).inventory.add(Blocks.SAND, 2)
	var r := server.handle_place(me, feet, Blocks.SAND)
	check(r == "un joueur est là", "pas de bloc dans le joueur (%s ; joueur %s, serveur %s, pieds %s)"
		% [r, player.global_position, server.get_player(me).position, feet])
	check(server.handle_place(me, feet + Vector3i(0, -1, 0) if world.get_block(feet + Vector3i.DOWN) != Blocks.AIR else feet + Vector3i(0, -2, 0), Blocks.SAND) == "emplacement occupé",
		"pas de bloc sur un bloc")
	check(server.handle_place(me, feet + Vector3i(2, 5, 0), Blocks.SAND) == "rien pour s'appuyer", "pas en plein ciel")
	check(world.edits.get_edit_count() == before, "aucune action refusée n'a modifié le monde")
	check(server.get_player(me).inventory.get_count(Blocks.SAND) == 2, "aucune action refusée n'a consommé l'inventaire")
	var bottom := Vector3i(feet.x, 0, feet.z)
	check(server.handle_break(me, bottom) != "", "le fond du monde est protégé")


func _test_solo_edge_cases() -> void:
	var player: Player = _game.local_player
	var world: World = _game.world
	var server: GameServer = _game.server
	var me := WS.SERVER_PEER_ID
	var sp := server.get_player(me)
	var feet := Vector3i(player.global_position.floor())
	var edits_before := world.edits.get_edit_count()
	# Les envois réguliers de position sont coupés : on contrôle celle du serveur.
	player.set_physics_process(false)

	# 1. Inventaire plein : le serveur refuse de casser (le bloc serait perdu).
	var solid := feet + Vector3i.DOWN
	while solid.y > WS.MIN_BREAKABLE_Y and not Blocks.is_breakable(world.get_block(solid)):
		solid += Vector3i.DOWN
	var drop := Blocks.drop_of(world.get_block(solid))
	var had := sp.inventory.get_count(drop)
	sp.inventory.add(drop, WS.STACK_MAX)
	check(server.handle_break(me, solid) == "inventaire plein", "inventaire plein : refus")
	check(Blocks.is_breakable(world.get_block(solid)), "le bloc est toujours là")
	sp.inventory.remove(drop, WS.STACK_MAX - had)

	# 2. La demande porte la position du joueur : une position du serveur en
	# retard ne fait plus refuser une action légitime.
	var target := solid + Vector3i(-4, 0, 0)
	while target.y > WS.MIN_BREAKABLE_Y and not Blocks.is_breakable(world.get_block(target)):
		target += Vector3i.DOWN
	var real := player.global_position
	var stale := real + Vector3(5.0, 2.0, 0) # vue en retard (moins de 6 blocs/0,1 s)
	sp.position = stale
	check(server.handle_break(me, target) == "trop loin", "avec la position en retard : refus")
	sp.position = stale
	await create_timer(0.15).timeout # comme un envoi de position en retard de 0,15 s
	server.request_break.rpc_id(me, target, real)
	await process_frame
	await process_frame
	check(sp.position.distance_to(real) < 0.01, "la demande met la position du serveur à jour")
	check(world.get_block(target) == Blocks.AIR, "et l'action est acceptée")
	world.apply_block_change(target, world.shape.block_at(target.x, target.y, target.z)) # remet en place
	sp.inventory.remove(Blocks.drop_of(world.shape.block_at(target.x, target.y, target.z)))
	_game.receive_inventory(sp.inventory.to_network())

	# 3. Bloc changé pendant la génération de son chunk : réappliqué ensuite.
	var air := feet + Vector3i(2, 4, 0)
	var natural := world.shape.block_at(air.x, air.y, air.z)
	check(world.is_block_loaded(air), "zone chargée autour du joueur")
	world.edits.set_block(air, Blocks.STONE, natural) # chunk arrivé sans le changement
	world._pending[air] = Time.get_ticks_msec()
	world._apply_pending()
	check(world.get_voxel_tool().get_voxel(air) == Blocks.STONE, "changement réappliqué au chargement")
	check(world.get_pending_count() == 0, "plus rien en attente")
	world.apply_block_change(air, natural)
	var far := Vector3i(WS.WORLD_SIZE - 5, 100, WS.WORLD_SIZE - 5)
	check(not world.is_block_loaded(far), "zone lointaine non chargée")
	world.apply_block_change(far, Blocks.STONE)
	check(world.get_pending_count() == 1 and world.get_block(far) == Blocks.STONE, "changement hors zone : mis en attente, lu dans le registre")
	world.apply_block_change(far, world.shape.block_at(far.x, far.y, far.z))
	world._pending.clear()
	check(world.edits.get_edit_count() == edits_before, "état du monde inchangé après ce test")

	# 4. Retour d'un joueur dont l'ancienne connexion n'est pas encore vue
	# comme partie : la nouvelle prend sa place et retrouve son état.
	var ghost := ServerPlayer.new(4242, "Fantôme", "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa")
	ghost.inventory.add(Blocks.SAND, 7)
	server.players[4242] = ghost
	check(server._take_over_key(ghost.key) == 4242, "ancienne connexion remplacée")
	check(not server.players.has(4242), "et retirée des joueurs")
	var reloaded := ServerPlayer.new(5, "Fantôme", "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa")
	reloaded.load_dict(server.save.load_player(ghost.key))
	check(reloaded.inventory.get_count(Blocks.SAND) == 7, "son inventaire a été sauvegardé pour la nouvelle")
	check(server._take_over_key("joueur_inconnu") == 0, "clé libre : rien à remplacer")
	player.set_physics_process(true)


func _test_solo_join_rules() -> void:
	var server: GameServer = _game.server
	var me := WS.SERVER_PEER_ID
	var host_nick: String = _session.get_nickname()
	var uid := server.save.uid
	check(PlayerToken.is_valid(uid), "le monde a un identifiant")
	var tok := PlayerToken.proof(PlayerToken.generate(), uid)
	var host_proof := PlayerToken.proof(_session.get_player_token(), uid)
	check(server.get_player(me).nickname == host_nick, "l'hôte est entré avec son pseudo")
	check(server.check_join(9, WS.PROTOCOL_VERSION + 1, tok, "Ami") != "", "version différente refusée")
	check(server.check_join(9, WS.PROTOCOL_VERSION, "court", "Ami") != "", "preuve invalide refusée")
	check(server.check_join(9, WS.PROTOCOL_VERSION, _session.get_player_token(), "Ami") != "", "jeton brut refusé")
	check(server.check_join(9, WS.PROTOCOL_VERSION, tok, "x") != "", "pseudo invalide refusé")
	check(server.check_join(9, WS.PROTOCOL_VERSION, tok, host_nick.to_upper()) != "", "pseudo déjà en jeu refusé")
	check(server.check_join(9, WS.PROTOCOL_VERSION, host_proof, host_nick) != "",
		"même avec la preuve de l'hôte : on ne remplace jamais l'hôte")
	server.save.store_player(Nickname.key_of("Proprio"), {"proof": PlayerToken.proof(PlayerToken.generate(), uid)})
	check(server.check_join(9, WS.PROTOCOL_VERSION, tok, "Proprio") != "", "pseudo appartenant à un autre refusé")
	check(server.check_join(9, WS.PROTOCOL_VERSION, tok, "Nouveau venu") == "", "nouveau pseudo accepté")
	# Sauvegarde abîmée : ni nouveau joueur (elle serait écrasée), ni pseudo libre.
	var hurt_key := Nickname.key_of("Abime")
	var hurt_path := server.save.get_dir().path_join(WorldSave.player_file(hurt_key))
	server.save.store_player(hurt_key, {"inventory": {"1": 40}})
	var hurt := FileAccess.open(hurt_path, FileAccess.WRITE)
	hurt.store_string('{"inventory": {"1": 4')
	hurt.close()
	var hurt_refusal := server.check_join(9, WS.PROTOCOL_VERSION, tok, "Abime")
	check("illisible" in hurt_refusal and FileAccess.get_file_as_string(hurt_path) == '{"inventory": {"1": 4'
		and FileAccess.file_exists(hurt_path + ".corrompu"), "sauvegarde illisible : entrée refusée, fichier intact (%s)" % hurt_refusal)
	check(server.check_join(9, WS.PROTOCOL_VERSION, tok, "Nouveau venu", WS.WORLDGEN_VERSION - 1)
		.begins_with("Version du monde"), "autre version du générateur refusée")
	check(server.check_join(9, WS.PROTOCOL_VERSION, tok, "Nouveau venu", WS.WORLDGEN_VERSION) == "",
		"même version du générateur acceptée")
	var fp := _game.world.shape.fingerprint() as String
	check(_game.terrain_notice({"worldgen_version": WS.WORLDGEN_VERSION, "fingerprint": fp}, fp) == "",
		"même relief : pas d'avertissement")
	check(_game.terrain_notice({"worldgen_version": WS.WORLDGEN_VERSION - 1, "fingerprint": fp}, fp)
		.contains("autre version du monde"), "autre version du monde : message dédié")
	check(_game.terrain_notice({"worldgen_version": WS.WORLDGEN_VERSION, "fingerprint": "x"}, fp)
		.contains("machines différentes"), "empreinte différente : message machines")
	var saved := server.save.load_player(server.get_player(me).key)
	check(saved.get("proof", "") == host_proof and not saved.has("token"),
		"le pseudo de l'hôte lui est réservé dans la sauvegarde, sans son jeton")
	# Sauvegarde de l'hôte d'avant les pseudos : reprise une seule fois.
	server.save.store_player(GameServer.LEGACY_HOST_KEY, {"inventory": {"1": 5}})
	var legacy := server.save.load_player(GameServer.LEGACY_HOST_KEY)
	check(not legacy.is_empty(), "ancienne sauvegarde présente")
	server.save.archive_player(GameServer.LEGACY_HOST_KEY)
	check(server.save.load_player(GameServer.LEGACY_HOST_KEY).is_empty(), "mise de côté après reprise")


func _test_solo_remote_players() -> void:
	var player: Player = _game.local_player
	var hud: Hud = _game.hud
	var start := player.global_position + Vector3(3, 0, 0)
	_game.receive_player_joined({"id": 77, "nickname": "Ami", "state": [77, start, 0.0, 0.0]})
	var rp: RemotePlayer = _game.remote_players.get(77)
	check(rp != null and rp.get_label_text() == "Ami", "autre joueur affiché avec son pseudo")
	check(rp != null and rp.position.distance_to(start) < 0.01, "à sa position")
	check("Ami a rejoint la partie." in hud.get_notification_texts(), "message d'arrivée")
	_game.receive_player_joined({"id": WS.SERVER_PEER_ID, "nickname": "Moi", "state": [1, start, 0.0, 0.0]})
	check(not _game.remote_players.has(WS.SERVER_PEER_ID), "on ne s'affiche pas soi-même")
	var dest := start + Vector3(2, 0, 1)
	_game.receive_players_state([[77, dest, 1.0, 0.3], [WS.SERVER_PEER_ID, Vector3.ZERO, 0.0, 0.0]])
	await _frames(60)
	check(rp.position.distance_to(dest) < 0.05, "il se déplace en douceur jusqu'à sa nouvelle position")
	check(absf(rp.rotation.y - 1.0) < 0.05, "et tourne la tête / le corps")
	var far := start + Vector3(50, 0, 0)
	_game.receive_players_state([[77, far, 1.0, 0.3]])
	check(rp.position.distance_to(far) < 0.01, "téléportation : replacé d'un coup")
	_game.receive_player_left(77)
	check(not _game.remote_players.has(77), "départ : retiré")
	check("Ami a quitté la partie." in hud.get_notification_texts(), "message de départ")
	await _frames(2)
	check(not is_instance_valid(rp), "son personnage est supprimé")


func _test_solo_avatars() -> void:
	var player: Player = _game.local_player
	var world: World = _game.world
	var server: GameServer = _game.server
	var me := WS.SERVER_PEER_ID
	# Son propre Passeur : invisible en vue subjective, mais son ombre est là.
	var own := player.avatar
	check(own != null and own.is_inside_tree(), "le joueur local a son Passeur")
	check(own != null and own.get_shadow_mode() == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,
		"il ne projette que son ombre (ne bouche pas la vue)")
	check(own.appearance == _session.get_appearance(), "son apparence vient de son profil (vérifiée par le serveur)")
	# Bloc tenu : envoyé au serveur (case choisie), vu en main s'il l'a.
	await _frames(int(WS.HELD_SYNC_DELAY * 60.0) + 10)
	var sp := server.get_player(me)
	check(sp.held_choice == player.interaction.get_selected_block() or sp.held_choice == Blocks.AIR,
		"le serveur connaît le bloc choisi (%d / %d)" % [sp.held_choice, player.interaction.get_selected_block()])
	check(sp.held_block() == player.interaction.held_block(), "même bloc en main pour le serveur et pour soi")
	check(own.held == player.interaction.held_block(), "son Passeur le tient")
	# Geste joué tout de suite par son ombre, dès la demande.
	player.interaction.action_sent.emit(WS.GESTURE_PLACE)
	check(own.current_gesture() == WS.GESTURE_PLACE, "son ombre pose le bloc")

	# Un autre joueur : bloc tenu et gestes reçus, vérifiés.
	var spot := player.global_position
	_game.receive_player_joined({"id": 78, "nickname": "Berthe", "state": [78, spot, 0.0, 0.0, Blocks.PLANKS]})
	var rp: RemotePlayer = _game.remote_players.get(78)
	check(rp != null and rp.avatar != null, "un autre joueur a son Passeur")
	if rp == null:
		return
	check(rp.avatar.appearance == Appearance.from_nickname("Berthe"), "apparence tirée de son pseudo")
	check(rp.held_block == Blocks.PLANKS and rp.avatar.held == Blocks.PLANKS, "bloc tenu reçu et affiché")
	_game.receive_players_state([[78, spot, 0.0, 0.0, Blocks.WATER]])
	check(rp.held_block == Blocks.AIR, "bloc tenu invalide : main vide")
	_game.receive_players_state([[78, spot, 0.0, 0.0]])
	check(rp.held_block == Blocks.AIR, "ancien état (4 valeurs) accepté")
	_game.receive_player_gesture(78, WS.GESTURE_DIG)
	check(int(rp.gesture_counts.get(WS.GESTURE_DIG, 0)) == 1 and rp.avatar.current_gesture() == WS.GESTURE_DIG,
		"geste reçu : il creuse")
	_game.receive_player_gesture(78, 99)
	_game.receive_player_gesture(4321, WS.GESTURE_DIG)
	check(rp.gesture_counts.size() == 1, "geste inconnu ou d'un joueur inconnu ignoré")
	# Animations déduites de ses positions : il marche, puis s'arrête.
	await _frames(30)
	var seen := {}
	var start := spot
	for i in 60:
		var t := float(i) / 60.0
		_game.receive_players_state([[78, start + Vector3(WS.PLAYER_WALK_SPEED * t * 0.5, 0, 0), -PI / 2.0, 0.0]])
		await process_frame
		seen[rp.avatar.state] = true
	check(seen.has(AvatarMotion.State.WALK), "il marche quand sa position avance (%s)" % [seen.keys()])
	_game.receive_players_state([[78, spot, 0.0, 0.0]])
	await _frames(90)
	check(rp.avatar.state == AvatarMotion.State.IDLE, "arrêté sur le sol : au repos (%d)" % rp.avatar.state)
	# Loin : version simplifiée, sans ombre ; de retour près : détaillé, ombre.
	var away := spot + Vector3(WS.QUALITY_PRESETS[WS.QUALITY_HIGH]["avatar_lod_distance"] + 10.0, 0, 0)
	_game.receive_players_state([[78, away, 0.0, 0.0]])
	await _frames(3)
	check(rp.avatar.far and rp.avatar.get_shadow_mode() == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"au loin : version simplifiée, sans ombre")
	check(rp.avatar.triangle_count() <= WS.AVATAR_FAR_TRIANGLES_MAX + PasseurMesh.HELD_TRIANGLES, "au loin : peu de triangles")
	_game.receive_players_state([[78, spot + Vector3(2, 0, 0), 0.0, 0.0]])
	await _frames(3)
	check(not rp.avatar.far and rp.avatar.get_shadow_mode() == GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
		"de près : détaillé, avec son ombre")
	_game.receive_player_left(78)

	# Serveur : le geste n'est diffusé qu'après une action acceptée.
	var relayed: Array = []
	var on_gesture := func(peer: int, g: int) -> void: relayed.append([peer, g])
	server.gesture_relayed.connect(on_gesture)
	var feet := Vector3i(player.global_position.floor())
	server.handle_break(me, feet + Vector3i(40, 0, 0))
	server.handle_place(me, feet + Vector3i(2, 5, 0), Blocks.SAND)
	check(relayed.is_empty(), "action refusée : pas de geste")
	sp.inventory.add(Blocks.SAND, 1)
	var placed := false
	for d: Vector3i in [Vector3i(2, 0, 0), Vector3i(-2, 0, 0), Vector3i(0, 0, 2), Vector3i(0, 0, -2), Vector3i(2, 1, 0),
			Vector3i(-2, 1, 0), Vector3i(0, 1, 2), Vector3i(0, 1, -2), Vector3i(2, -1, 0), Vector3i(-2, -1, 0)]:
		if server.handle_place(me, feet + d, Blocks.SAND) == "":
			placed = true
			check(relayed == [[me, WS.GESTURE_PLACE]], "bloc posé : geste « poser » diffusé (%s)" % [relayed])
			check(server.handle_break(me, feet + d) == "", "on le recasse")
			check(relayed.size() == 2 and relayed[1] == [me, WS.GESTURE_DIG], "bloc cassé : geste « creuser » diffusé")
			break
	check(placed, "un emplacement pour poser autour du joueur")
	server.gesture_relayed.disconnect(on_gesture)


## Mon Passeur et émotes en partie : profil (aller-retour, absent, abîmé),
## apparence nettoyée par le serveur (liste des joueurs, world_info), autres
## joueurs affichés avec la leur, émotes validées puis relayées aux autres,
## émote en boucle montrée aux arrivants puis effacée, vue en troisième
## personne pendant qu'on est assis.
func _test_solo_passeur_emotes() -> void:
	var player: Player = _game.local_player
	var server: GameServer = _game.server
	var me := WS.SERVER_PEER_ID
	var nick: String = _session.get_nickname()
	# Profil : absent → allure du pseudo ; aller-retour ; abîmé → par défaut.
	var keep_profile: String = _session.profile
	_session.profile = "__test_passeur"
	var profile_path: String = _session._profile_path(_session.PROFILE_FILE)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile_path))
	check(_session.get_appearance() == Appearance.from_nickname(nick) and not _session.has_appearance(),
		"profil sans apparence : allure du pseudo")
	var mine := {"build": "waystone:fine", "haircut": "waystone:bonnet", "skin": Appearance.choices_of("skin")[4],
		"hair": Appearance.choices_of("hair")[1], "coat": "waystone:ardoise", "scarf": "waystone:corail",
		"trousers": "waystone:ecru", "souvenir": WS.SOUVENIR_NONE}
	check(_session.set_appearance(mine) == OK and _session.has_appearance(), "apparence enregistrée dans le profil")
	check(_session.get_appearance() == mine, "relue à l'identique")
	var odd := mine.duplicate()
	odd["coat"] = "waystone:fluo"
	_session.set_appearance(odd)
	check(_session.get_appearance()["coat"] == Appearance.from_nickname(nick)["coat"]
		and _session.get_appearance()["scarf"] == "waystone:corail", "valeur inconnue : jamais enregistrée")
	var hurt := FileAccess.open(profile_path, FileAccess.WRITE)
	hurt.store_string("[apparence]\nbuild=\"waystone:fine\"\ncoat = {{{ [[\n")
	hurt.close()
	check(_session.get_appearance() == Appearance.from_nickname(nick), "profil abîmé : allure du pseudo, sans erreur")
	hurt = FileAccess.open(profile_path, FileAccess.WRITE)
	hurt.store_string("[apparence]\nbuild=3\ncoat=\"waystone:prune\"\nchapeau=\"oui\"\n")
	hurt.close()
	var mixed: Dictionary = _session.get_appearance()
	check(mixed["coat"] == "waystone:prune" and mixed["build"] == Appearance.from_nickname(nick)["build"]
		and mixed.size() == WS.AVATAR_KEYS.size(), "profil retouché : valeurs connues gardées, le reste par défaut")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile_path))
	# Panneau « Mon Passeur » : choix, noms écrits, conseil sur l'écharpe,
	# au hasard (contrasté), allure du pseudo ; Annuler n'enregistre rien,
	# Valider enregistre dans le profil.
	var panel := AppearancePanel.new()
	root.add_child(panel)
	var dull := mine.duplicate()
	dull["coat"] = "waystone:marine"
	dull["scarf"] = "waystone:ciel"
	panel.open(dull, nick)
	await _frames(2)
	check(panel.visible and panel.preview_passeur() != null and panel.preview_passeur().appearance == dull,
		"panneau ouvert, aperçu du Passeur")
	check(panel.hint_text() == AppearancePanel.SCARF_HINT, "écharpe peu visible : conseil affiché")
	check(panel.choice_text("coat") == Appearance.name_of("waystone:marine"), "nom du choix écrit à droite")
	# Lignes de mots (carrure, coupe) : le bouton enfoncé dit déjà le choix,
	# pas de nom répété à droite.
	var words_ok := true
	for key: String in AppearancePanel.WORD_ROWS:
		if key in AppearancePanel.SHORT_ROWS:
			continue
		var row := panel.find_child("Row_" + key, true, false)
		words_ok = words_ok and row != null and panel.choice_text(key) == "" and row.find_child("Choix", true, false) == null
	check(words_ok, "carrure et coupe : pas de nom du choix répété à droite des boutons")
	panel.set_choice("scarf", "waystone:paille")
	panel.set_choice("coat", "waystone:fluo")
	check(panel.hint_text() == "" and panel.appearance["scarf"] == "waystone:paille"
		and panel.appearance["coat"] == "waystone:marine", "écharpe visible : plus de conseil ; choix inconnu ignoré")
	var random_ok := true
	for i in 20:
		panel.randomize_look()
		random_ok = random_ok and Appearance.scarf_visible(panel.appearance) and panel.hint_text() == ""
	check(random_ok, "au hasard : toujours une écharpe visible")
	panel.use_nickname_look()
	check(panel.appearance == Appearance.from_nickname(nick), "allure de mon pseudo")
	panel.cancel()
	check(not panel.visible and not _session.has_appearance(), "Annuler : rien d'enregistré")
	panel.open(mine, nick)
	panel.validate()
	check(not panel.visible and _session.get_appearance() == mine, "Valider : enregistrée dans le profil")
	panel.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile_path))
	_session.profile = keep_profile

	# Serveur : l'apparence reçue dans request_join est nettoyée, sinon
	# l'allure du pseudo ; elle part dans la liste des joueurs et world_info.
	var bad := {"coat": "waystone:fluo", "scarf": 12, "haircut": "waystone:bonnet", "chapeau": "x"}
	var guest := server.new_player(81, "", "Invité", bad)
	var clean := Appearance.sanitize(bad, "Invité")
	check(guest.appearance == clean and guest.appearance["haircut"] == "waystone:bonnet"
		and guest.appearance["coat"] == Appearance.from_nickname("Invité")["coat"], "apparence invalide nettoyée par le serveur")
	check(server.new_player(82, "", "Sans Habit", null).appearance == Appearance.from_nickname("Sans Habit"),
		"sans apparence : allure du pseudo")
	var info := server.world_info_for(guest, server.roster_for(81))
	check(info["appearance"] == clean, "world_info : son apparence nettoyée")
	var host_seen := false
	for entry: Dictionary in info["players"]:
		host_seen = host_seen or (entry["id"] == me and entry["appearance"] == server.get_player(me).appearance)
	check(host_seen, "world_info : les autres avec leur apparence")
	server.players[81] = guest
	var listed := false
	for entry: Dictionary in server.roster_for(99):
		listed = listed or (entry["id"] == 81 and entry["appearance"] == clean)
	server.players.erase(81)
	check(listed, "liste des joueurs : apparence nettoyée")

	# Client : un arrivant affiché avec son apparence (vérifiée encore).
	var spot := player.global_position + Vector3(3, 0, 0)
	_game.receive_player_joined({"id": 83, "nickname": "Berthe", "state": [83, spot, 0.0, 0.0], "appearance": mine})
	var rp: RemotePlayer = _game.remote_players.get(83)
	check(rp != null and rp.avatar.appearance == mine, "autre joueur : son apparence choisie")
	_game.receive_player_joined({"id": 84, "nickname": "Zoé", "state": [84, spot, 0.0, 0.0], "appearance": bad,
		"emote": "waystone:sit"})
	var rp2: RemotePlayer = _game.remote_players.get(84)
	check(rp2 != null and rp2.avatar.appearance == Appearance.sanitize(bad, "Zoé"), "apparence reçue invalide : nettoyée")
	check(rp2 != null and rp2.avatar.current_loop_emote() == "waystone:sit", "arrivé pendant qu'il est assis : assis")
	_game.receive_player_joined({"id": 85, "nickname": "Hugo", "state": [85, spot, 0.0, 0.0], "emote": "waystone:wave"})
	var rp3: RemotePlayer = _game.remote_players.get(85)
	check(rp3 != null and rp3.avatar.appearance == Appearance.from_nickname("Hugo") and rp3.avatar.current_emote() == "",
		"sans apparence : allure du pseudo ; émote ponctuelle ancienne : pas rejouée")
	# Le pseudo de celui qui est assis descend avec lui.
	rp2.world = null # sol plat : il reste assis
	await _frames(10)
	var standing_label := WS.PLAYER_HEIGHT + WS.REMOTE_LABEL_OFFSET
	check(rp2.avatar.current_loop_emote() == "waystone:sit" and rp2.get_label_height() < standing_label - 0.5,
		"assis : son pseudo descend avec lui (%.2f, debout %.2f)" % [rp2.get_label_height(), standing_label])
	check(is_equal_approx(rp.get_label_height(), standing_label), "debout : pseudo au-dessus de la tête")
	_game.receive_player_emote(83, "waystone:wave")
	check(int(rp.emote_counts.get("waystone:wave", 0)) == 1 and rp.avatar.current_emote() == "waystone:wave",
		"émote reçue : il salue")
	_game.receive_player_emote(83, "waystone:inexistante")
	_game.receive_player_emote(4321, "waystone:wave")
	check(rp.emote_counts.size() == 1, "émote inconnue ou d'un joueur inconnu ignorée")

	# Serveur : émotes validées, puis relayées aux autres seulement.
	var relayed: Array = []
	var on_emote := func(peer: int, key: String) -> void: relayed.append([peer, key])
	server.emote_relayed.connect(on_emote)
	var sp := server.get_player(me)
	sp.last_emote_ms = -1
	check(server.handle_emote(me, "waystone:inexistante") == Emotes.REFUSAL_UNKNOWN, "clé inconnue refusée")
	check(server.handle_emote(me, 5) == Emotes.REFUSAL_UNKNOWN, "mauvais type refusé")
	check(relayed.is_empty(), "rien de relayé")
	check(server.handle_emote(me, "waystone:wave") == "" and relayed == [[me, "waystone:wave"]], "émote valide relayée")
	check(server.handle_emote(me, "waystone:clap") == Emotes.REFUSAL_TOO_SOON and relayed.size() == 1,
		"deux émotes trop rapprochées : la seconde refusée")
	# À la barre : saluer oui, s'asseoir non.
	var helm := VehicleManager.RaftData.new()
	helm.id = 991
	helm.driver_peer = me
	server.vehicles.rafts[991] = helm
	sp.last_emote_ms = -1
	check(server.handle_emote(me, "waystone:sit") == Emotes.REFUSAL_HELM and relayed.size() == 1,
		"émote en boucle à la barre refusée")
	check(sp.emote == "", "rien de retenu")
	server.vehicles.rafts.erase(991)
	# Un autre joueur (83) salue : relayé à l'hôte (son Passeur salue chez lui),
	# jamais à lui-même.
	var other := ServerPlayer.new(83, "Berthe", "")
	other.position = spot
	server.players[83] = other
	var recipients := server.gesture_recipients(83)
	var counted := int(rp.emote_counts.get("waystone:clap", 0))
	var result := server.handle_emote(83, "waystone:clap")
	server.players.erase(83)
	check(result == "" and relayed.back() == [83, "waystone:clap"], "émote d'un autre relayée")
	check(not recipients.has(83) and recipients.has(me), "aux autres seulement")
	check(int(rp.emote_counts.get("waystone:clap", 0)) == counted + 1, "reçue par l'hôte : son Passeur applaudit")
	# Le serveur met fin à son émote en boucle (action, barre, base) : clé vide
	# relayée, l'hôte le voit se lever.
	server.players[83] = other
	other.last_emote_ms = -1
	check(server.handle_emote(83, "waystone:sit") == "" and rp.avatar.current_loop_emote() == "waystone:sit",
		"il s'assoit, vu par l'hôte")
	server._end_emote(other)
	server.players.erase(83)
	check(other.emote == "" and rp.avatar.current_loop_emote() == "", "fin annoncée par le serveur : il se lève chez l'hôte")
	_game.receive_player_emote(83, "")
	check(rp.avatar.current_loop_emote() == "", "clé vide sans émote en cours : rien")
	# Casser, poser ou fabriquer, même refusé, met fin à l'émote en boucle
	# (son écran l'a déjà levé) ; un déplacement aussi, sans message.
	var ended: Array = []
	var on_end := func(peer: int) -> void: ended.append(peer)
	server.emote_ended.connect(on_end)
	var far := Vector3i(sp.position.floor()) + Vector3i(0, 40, 0)
	var actions := {
		"fabriquer (refusé)": func() -> String: return server.handle_craft(me, "waystone:inexistante", 1),
		"casser (refusé)": func() -> String: return server.handle_break(me, far),
		"poser (refusé)": func() -> String: return server.handle_place(me, far, Blocks.STONE),
	}
	for what: String in actions:
		sp.last_emote_ms = -1
		server.handle_emote(me, "waystone:sit")
		var count := ended.size()
		var refusal: String = (actions[what] as Callable).call()
		check(not refusal.is_empty() and sp.emote == "" and ended.size() == count + 1 and ended.back() == me,
			"%s : il se lève, annoncé aux autres" % what)
	server.emote_ended.disconnect(on_end)
	# Émote en boucle : montrée à un arrivant, effacée après un déplacement.
	sp.last_emote_ms = -1
	check(server.handle_emote(me, "waystone:sit") == "" and sp.emote == "waystone:sit", "assis (serveur)")
	var host_entry := {}
	for entry: Dictionary in server.roster_for(99):
		if entry["id"] == me:
			host_entry = entry
	check(host_entry.get("emote", "") == "waystone:sit", "un arrivant le voit assis")
	sp.start_tracking(Time.get_ticks_msec() - 1000)
	server.handle_report_position(me, sp.position + Vector3(WS.EMOTE_LOOP_STOP_DISTANCE + 0.5, 0, 0), 0.0, 0.0, 0,
		Vector3.ZERO)
	check(sp.emote == "", "il se lève en marchant : effacée")
	server.emote_relayed.disconnect(on_emote)
	for id in [83, 84, 85]:
		_game.receive_player_left(id)

	# Joueur local : il s'assoit, la vue passe en troisième personne jusqu'au
	# premier pas ; deux émotes trop rapprochées : la seconde n'est pas jouée.
	await _frames(int(WS.EMOTE_MIN_INTERVAL * 60.0) + 5)
	var rig := player.camera_rig
	var was := rig.mode
	check(player.emote("waystone:sit") == "" and player.avatar.current_loop_emote() == "waystone:sit", "il s'assoit")
	check(player.emote("waystone:wave") == Emotes.REFUSAL_TOO_SOON, "trop tôt : refusée côté joueur aussi")
	await _frames(3)
	check(rig.has_reason(CameraRig.REASON_EMOTE) and rig.mode == CameraRig.Mode.THIRD, "assis : vu en troisième personne")
	player.avatar.stop_emote()
	await _frames(3)
	check(not rig.has_reason(CameraRig.REASON_EMOTE) and rig.mode == was, "relevé : vue d'avant")
	check(player.emote("waystone:inexistante") == Emotes.REFUSAL_UNKNOWN, "émote inconnue refusée par le joueur")
	await _frames(30)


func _test_solo_avatar_motion() -> void:
	var player: Player = _game.local_player
	var spot := player.global_position + Vector3(0, 30, 0)
	# Un radeau affiché qui avance à RAFT_SPEED (états à 10 Hz), loin au-dessus
	# du joueur ; un barreur et un passager distants, dont les positions dans
	# le monde ont le retard du réseau (0,4 s).
	var raft := Raft.new()
	raft.setup(990, "Essai")
	_game.vehicles.add_child(raft)
	_game.rafts[990] = raft
	var yaw := 0.6
	var fwd := Raft.forward_of(yaw)
	var lag := 0.4
	var deck := Vector3(0.6, WS.RAFT_DECK_HEIGHT, -0.9)
	var raft_at := func(t: float) -> Vector3: return spot + fwd * WS.RAFT_SPEED * maxf(t, 0.0)
	raft.set_state([990, raft_at.call(0.0), yaw, 79, 0], true)
	_game.receive_player_joined({"id": 79, "nickname": "Bastien", "state": [79, raft.seat_global_position(), yaw, 0.0, Blocks.AIR, 990,
		Raft.seat_local()]})
	_game.receive_player_joined({"id": 80, "nickname": "Yuki", "state": [80, Raft.transform_at(raft_at.call(0.0), yaw) * deck, yaw, 0.0,
		Blocks.AIR, 990, deck]})
	var driver: RemotePlayer = _game.remote_players[79]
	var passenger: RemotePlayer = _game.remote_players[80]
	var t0 := driver.clock()
	var next := 0.0
	var seat_ok := true
	var helm_ok := true
	var deck_ok := true
	var stand_ok := true
	var sat := false
	var seated_ok := true
	var worst := 0.0
	while driver.clock() - t0 < 2.5:
		var t := driver.clock() - t0
		if t > 0.5 and not sat:
			sat = true
			_game.receive_player_emote(80, "waystone:sit") # il s'assoit sur le pont
		elif sat:
			seated_ok = seated_ok and passenger.avatar.current_loop_emote() == "waystone:sit"
		if t >= next:
			next += 1.0 / WS.PLAYER_SYNC_RATE
			raft.set_state([990, raft_at.call(t), yaw, 79, 0])
			var late := Raft.transform_at(raft_at.call(t - lag), yaw)
			_game.receive_players_state([
				[79, late * Raft.seat_local(), yaw, 0.0, Blocks.AIR, 990, Raft.seat_local()],
				[80, late * deck, yaw + 0.3, 0.0, Blocks.AIR, 990, deck]])
		await process_frame
		if t > 0.5:
			var d := driver.position.distance_to(raft.seat_global_position())
			worst = maxf(worst, d)
			seat_ok = seat_ok and d < 0.2
			helm_ok = helm_ok and driver.avatar.state == AvatarMotion.State.HELM
			var pd := passenger.position.distance_to(raft.global_transform * deck)
			deck_ok = deck_ok and pd < 0.2
			stand_ok = stand_ok and passenger.avatar.state == AvatarMotion.State.IDLE
	check(raft.global_position.distance_to(spot) > WS.RAFT_SPEED, "le radeau a avancé")
	check(seat_ok, "barreur : assis à la barre du radeau qui avance (écart max %.2f)" % worst)
	check(helm_ok, "barreur : toujours dans l'allure « à la barre »")
	check(deck_ok and passenger.get_carrier() == raft, "passager : tenu au pont du radeau qui avance")
	check(stand_ok, "passager : debout au repos sur le pont (ni chute, ni marche)")
	check(sat and seated_ok, "passager : assis sur le pont du radeau qui avance, il le reste")
	# Un état sans radeau : il redevient libre.
	_game.receive_players_state([[80, passenger.position, yaw, 0.0, Blocks.AIR, 0, Vector3.ZERO]])
	check(passenger.get_carrier() == null, "état sans radeau : plus porté")
	_game.receive_player_left(79)
	_game.receive_player_left(80)
	_game.rafts.erase(990)
	raft.queue_free()

	# Vitesse à 10 Hz avec un état perdu, puis un état répété suivi d'un pas
	# double : l'allure ne change pas.
	for case: Array in [[WS.PLAYER_SPRINT_SPEED, AvatarMotion.State.RUN], [WS.PLAYER_WALK_SPEED, AvatarMotion.State.WALK]]:
		var speed: float = case[0]
		var start := player.global_position + Vector3(0, 30, 0)
		_game.receive_player_joined({"id": 81, "nickname": "Coureur", "state": [81, start, -PI / 2.0, 0.0, Blocks.AIR]})
		var rp: RemotePlayer = _game.remote_players[81]
		rp.world = null # sol plat (pas de relief sous ses pieds)
		var c0 := rp.clock()
		var tick := 0
		var last := start
		var same := true
		while rp.clock() - c0 < 2.5:
			var t := rp.clock() - c0
			if t >= tick / WS.PLAYER_SYNC_RATE:
				var p := start + Vector3(speed * tick / WS.PLAYER_SYNC_RATE, 0, 0)
				if tick == 9:
					pass # état perdu
				elif tick == 14:
					_game.receive_players_state([[81, last, -PI / 2.0, 0.0, Blocks.AIR]]) # rien de neuf
				else:
					_game.receive_players_state([[81, p, -PI / 2.0, 0.0, Blocks.AIR]])
					last = p
				tick += 1
			await process_frame
			if t > 0.6:
				same = same and rp.avatar.state == case[1]
		check(same, "%.1f blocs/s, états à 10 Hz (un perdu, un répété) : allure stable (%d)" % [speed, rp.avatar.state])
		_game.receive_player_left(81)
		await _frames(2)

	# Corps qui traîne : regarder un peu de côté ne fait tourner que la tête.
	var at := player.global_position + Vector3(2, 30, 0)
	_game.receive_player_joined({"id": 82, "nickname": "Curieux", "state": [82, at, 0.0, 0.0, Blocks.AIR]})
	var rp2: RemotePlayer = _game.remote_players[82]
	rp2.world = null
	await _frames(30)
	var glance := WS.AVATAR_BODY_TURN_THRESHOLD * 0.6
	for i in 60:
		_game.receive_players_state([[82, at, glance, 0.0, Blocks.AIR]])
		await process_frame
	check(absf(rp2.avatar.head_turn() - glance) < 0.05, "petit regard de côté : la tête seule tourne (%.2f)"
		% rp2.avatar.head_turn())
	var seen_step := false
	for i in 90:
		_game.receive_players_state([[82, at, glance + 1.2, 0.0, Blocks.AIR]])
		await process_frame
		seen_step = seen_step or rp2.avatar.state == AvatarMotion.State.WALK
	check(absf(rp2.avatar.head_turn()) < WS.AVATAR_BODY_TURN_DONE + 0.02, "grand écart : le corps a rattrapé le regard")
	check(seen_step, "il a tourné d'un petit pas sur place")
	check(rp2.avatar.state == AvatarMotion.State.IDLE, "puis il est au repos")
	_game.receive_player_left(82)
	await _frames(2)


func _test_solo_aim_and_break() -> void:
	var player: Player = _game.local_player
	var world: World = _game.world
	# Regarder droit vers le bas : le raycast doit viser le bloc sous les pieds.
	player.head.rotation.x = -PI / 2.0 + 0.02
	await _frames(3)
	var t: Variant = player.interaction.target
	check(t != null, "un bloc est visé")
	if t == null:
		return
	var aimed: Vector3i = t
	check(aimed.y < player.global_position.y and Blocks.is_solid(world.get_block(aimed)), "le bloc visé est le sol (%s)" % aimed)
	var before := world.edits.get_edit_count()
	check(player.interaction.try_break(), "action casser envoyée")
	await _frames(2)
	check(world.get_block(aimed) == Blocks.AIR, "le bloc visé est cassé")
	check(world.edits.get_edit_count() == before + 1, "une modification de plus")
	player.head.rotation.x = 0.0
	await _frames(90) # le joueur tombe dans le trou


## Roue des émotes ouverte : un clic (gardé ou non) ne casse ni ne pose
## rien, pendant comme après ; un bouton gardé avant de l'ouvrir ne répète
## plus l'action derrière elle. Les clics passent par Input (comme la souris).
func _test_solo_emote_wheel_clicks() -> void:
	var player: Player = _game.local_player
	var server: GameServer = _game.server
	var wheel: EmoteWheel = _game.hud.emote_wheel
	var actions: Array = []
	var on_action := func(peer: int, action: String, _pos: Vector3i, _refusal: String) -> void:
		actions.append([peer, action])
	server.block_action.connect(on_action)
	# Fenêtre de jeu ordinaire (sans affichage, elle est minuscule : la barre
	# de blocs y couvrirait le réticule et prendrait les clics).
	var window_size := root.size
	root.size = Vector2i(1280, 720)
	# Une pierre posée en l'air devant l'œil, sous le réticule (remise à
	# chaque coup) : le terrain reste tel quel. On se tourne vers un côté
	# dégagé.
	var yaw0 := player.rotation.y
	player.head.rotation.x = 0.3
	var stone := Vector3i.ZERO
	var clear := false
	for side in 8:
		player.rotation.y = yaw0 + (side % 4) * PI / 2.0
		player.head.rotation.x = 0.3 if side < 4 else 0.9
		await _frames(2)
		var cam := root.get_camera_3d()
		var fwd := -cam.global_transform.basis.z
		var ray := BlockInteraction.aim_ray(cam.global_position, fwd, player.camera.global_position)
		clear = true
		for k in 11:
			var c := Vector3i((ray[0] as Vector3 + fwd * (0.3 + 0.22 * k)).floor())
			clear = clear and _game.world.get_block(c) == Blocks.AIR
		if clear:
			stone = Vector3i((ray[0] as Vector3 + fwd * 2.5).floor())
			break
	check(clear, "un côté dégagé devant l'œil")
	var original: int = _game.world.get_block(stone)
	server._set_block(stone, Blocks.STONE)
	await _frames(3)
	check(player.interaction.target == stone, "la pierre est visée (%s, pierre %s)" % [player.interaction.target, stone])
	# Témoin : sans la roue, un clic casse (une fois).
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	await _frames(2)
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	await _frames(2)
	check(actions.size() == 1 and actions[0][1] == "casser", "sans la roue : un clic casse (%s)" % [actions])
	await _frames(30)
	actions.clear()
	server._set_block(stone, Blocks.STONE)
	await _frames(2)
	# Un clic sur « S'asseoir », gardé 0,3 s après la fermeture de la roue.
	player._last_emote_ms = -1
	var sit := Emotes.keys().find("waystone:sit")
	wheel.open()
	await _frames(1)
	var step := TAU / Emotes.keys().size()
	wheel.move_cursor(Vector2(sin(step * sit), -cos(step * sit)) * EmoteWheel.RADIUS * 0.7)
	check(wheel.selected == sit, "roue : « S'asseoir » choisi")
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	await _frames(2)
	check(not wheel.visible and player.avatar.current_loop_emote() == "waystone:sit", "le clic joue l'émote et ferme la roue")
	await _frames(int(0.3 * 60.0))
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	await _frames(2)
	check(actions.is_empty(), "clic sur la roue gardé : rien de cassé (%s)" % [actions])
	check(player.avatar.current_loop_emote() == "waystone:sit", "toujours assis")
	# Clic droit sur la roue (au centre) : rien de posé, la roue reste ouverte.
	wheel.open()
	await _frames(1)
	_mouse_button(MOUSE_BUTTON_RIGHT, true)
	await _frames(int(0.3 * 60.0))
	_mouse_button(MOUSE_BUTTON_RIGHT, false)
	await _frames(2)
	check(actions.is_empty() and wheel.visible, "clic droit sur la roue : rien de posé (%s)" % [actions])
	wheel.close()
	# Bouton gardé, puis roue ouverte : plus de coups derrière elle, ni après.
	player.avatar.stop_emote() # debout : de nouveau en première personne
	await _frames(60)
	server._set_block(stone, Blocks.STONE)
	await _frames(2)
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	await _frames(3)
	check(actions.size() == 1, "l'appui casse")
	wheel.open()
	await _frames(int(WS.BLOCK_ACTION_REPEAT * 60.0 * 3.0))
	wheel.close()
	await _frames(int(WS.BLOCK_ACTION_REPEAT * 60.0 * 2.0))
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	await _frames(2)
	check(actions.size() == 1, "bouton gardé pendant la roue : un seul coup, l'appui (%d)" % actions.size())
	server.block_action.disconnect(on_action)
	root.size = window_size
	server._set_block(stone, original)
	player.head.rotation.x = 0.0
	player.rotation.y = yaw0
	player.avatar.stop_emote()
	await _frames(30)


## Appui ou relâchement d'un bouton de la souris, comme s'il venait d'elle
## (par Input : l'état « bouton gardé » des actions suit).
func _mouse_button(button: MouseButton, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.button_mask = (MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if pressed else 0
	# Au centre de l'écran (sous le réticule), comme avec la souris prise.
	ev.position = root.get_visible_rect().size / 2.0
	ev.global_position = ev.position
	Input.parse_input_event(ev)


## Caméras en partie (jalon 8) : V, la caméra contre un mur, la visée en
## troisième personne (on casse le bloc du réticule), les bras en vue
## subjective, le mode photo. Profil de test (préférences retenues).
func _test_solo_cameras() -> void:
	var player: Player = _game.local_player
	var world: World = _game.world
	var server: GameServer = _game.server
	var hud: Hud = _game.hud
	var rig := player.camera_rig
	var me := WS.SERVER_PEER_ID
	var keep_profile: String = _session.profile
	_session.profile = "__test_cameras"
	var profile_path := "user://profil___test_cameras.cfg"
	check(rig != null and rig.is_inside_tree() and player.arms != null, "le joueur a ses caméras et ses bras")
	rig.set_preferred(CameraRig.Mode.FIRST)
	await _frames(2)
	check(rig.mode == CameraRig.Mode.FIRST and player.camera.current, "première personne : la caméra de tête")
	check(player.avatar.get_shadow_mode() == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,
		"première personne : le Passeur en ombre seule")
	check(player.arms.visible, "première personne : bras visibles")

	# Dans l'air libre, au-dessus du point de départ, regard vers -Z.
	var start := player.global_position
	var top := maxi(world.shape.surface_height(floori(start.x), floori(start.z)), WS.SEA_LEVEL)
	player.flying = true
	_teleport(player, Vector3(floorf(start.x) + 0.5, top + 25.0, floorf(start.z) + 0.5))
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _frames(10)
	var eye := player.head.global_position
	var cells_free := true
	for dx in range(-1, 3):
		for dy in range(-2, 3):
			for dz in range(-8, 5):
				cells_free = cells_free and world.get_block(Vector3i(eye.floor()) + Vector3i(dx, dy, dz)) == Blocks.AIR
	check(cells_free and world.is_area_loaded(eye, 4), "air libre et chargé autour du joueur")

	# V (touche physique) : troisième personne.
	root.push_input(_key(KEY_V))
	await _frames(3)
	check(rig.mode == CameraRig.Mode.THIRD and rig.camera.current and not player.camera.current,
		"V : troisième personne (caméra de CameraRig)")
	var cfg := ConfigFile.new()
	check(cfg.load(profile_path) == OK and cfg.get_value("options", "vue", "") == CameraRig.VIEW_THIRD,
		"vue retenue dans le profil ([options] vue)")
	check(player.avatar.get_shadow_mode() == GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
		"troisième personne : le Passeur se voit, avec son ombre")
	check(not player.arms.visible, "troisième personne : bras cachés")
	check(hud.hint_top_fraction() <= WS.HINT_THIRD_PERSON_TOP, "troisième personne : l'aide passe en haut de l'écran")
	eye = player.head.global_position
	var wanted := eye + Vector3(WS.THIRD_PERSON_SHOULDER.x, WS.THIRD_PERSON_SHOULDER.y, WS.THIRD_PERSON_DISTANCE)
	check(rig.camera.global_position.distance_to(wanted) < 0.05, "à l'épaule, %.1f blocs en arrière (%s)"
		% [WS.THIRD_PERSON_DISTANCE, rig.camera.global_position - eye])
	check(player.avatar.is_head_shown(), "de loin, la tête du Passeur se voit")

	# Un mur dans le dos : la caméra se rapproche aussitôt, sans le traverser ;
	# trop près, la tête se cache ; mur ôté, elle repart en douceur.
	var wall_z := floori(eye.z) + 1
	var wall: Array[Vector3i] = []
	for x in range(floori(eye.x) - 1, floori(eye.x) + 3):
		for y in range(floori(eye.y) - 2, floori(eye.y) + 3):
			wall.append(Vector3i(x, y, wall_z))
	for c in wall:
		server._set_block(c, Blocks.STONE)
	await _frames(2)
	var cam_pos := rig.camera.global_position
	check(cam_pos.z < wall_z and cam_pos.z >= eye.z - 0.001, "mur dans le dos : la caméra reste devant (z %.2f, mur %d)"
		% [cam_pos.z, wall_z])
	check(not Blocks.is_solid(world.get_block(Vector3i(cam_pos.floor()))), "jamais dans un bloc")
	check(not player.avatar.is_head_shown(), "trop près : la tête du Passeur se cache")
	for c in wall:
		server._set_block(c, Blocks.AIR)
	await _frames(2)
	var returning := rig.camera.global_position.z - eye.z
	check(returning < WS.THIRD_PERSON_DISTANCE - 0.5, "mur ôté : elle repart en douceur (%.2f)" % returning)
	await _frames(60)
	check(rig.camera.global_position.distance_to(wanted) < 0.05 and player.avatar.is_head_shown(),
		"puis retrouve son recul")

	# Visée depuis l'œil : bloc à 5 de l'œil sous le réticule visé et cassé ; à 7, non.
	var origin := Vector3(eye.x + WS.THIRD_PERSON_SHOULDER.x, eye.y + WS.THIRD_PERSON_SHOULDER.y, eye.z)
	var five := Vector3i(floori(origin.x), floori(origin.y), floori(eye.z - 5.0))
	server._set_block(five, Blocks.STONE)
	await _frames(2)
	check(player.interaction.target == five, "troisième personne : le bloc du réticule est visé (%s, attendu %s)"
		% [player.interaction.target, five])
	var stones := player.inventory.get_count(Blocks.STONE)
	check(player.interaction.try_break(), "casser en troisième personne")
	await _frames(3)
	check(world.get_block(five) == Blocks.AIR and player.inventory.get_count(Blocks.STONE) == stones + 1,
		"le serveur casse ce bloc-là (pierre ramassée)")
	var seven := Vector3i(floori(origin.x), floori(origin.y), floori(eye.z - 7.0))
	server._set_block(seven, Blocks.STONE)
	await _frames(2)
	check(player.interaction.target == null, "bloc à 7 de l'œil : hors de portée, rien de visé")
	server._set_block(seven, Blocks.AIR)
	# Un bloc entre la caméra (à 3,2 derrière) et le joueur n'est jamais visé.
	var cam_h := origin + Vector3(0, 0, WS.THIRD_PERSON_DISTANCE)
	var between := Vector3i(floori(origin.x), floori(origin.y), floori(eye.z + 1.5))
	server._set_block(between, Blocks.STONE)
	server._set_block(five, Blocks.STONE)
	var ray := BlockInteraction.aim_ray(cam_h, Vector3(0, 0, -1), eye)
	var tool := world.get_voxel_tool()
	var naive := tool.raycast(cam_h, Vector3(0, 0, -1), 10.0)
	var aimed := tool.raycast(ray[0], Vector3(0, 0, -1), ray[1])
	check(naive != null and naive.position == between, "(depuis la caméra, ce bloc serait touché)")
	check(aimed != null and aimed.position == five, "visée depuis l'œil : il est ignoré, le bloc devant est visé")
	server._set_block(between, Blocks.AIR)
	server._set_block(five, Blocks.AIR)

	# Bras en vue subjective (première personne).
	root.push_input(_key(KEY_V))
	await _frames(3)
	check(rig.mode == CameraRig.Mode.FIRST and player.camera.current and player.arms.visible, "V : retour à la première personne")
	check(hud.hint_top_fraction() > 0.5, "première personne : l'aide revient au-dessus de la barre")
	var arm_mat := player.arms._material
	check(arm_mat.shader == FirstPersonArms.VIEWMODEL_SHADER and arm_mat.render_priority > WS.EDGE_OVERLAY_RENDER_PRIORITY,
		"bras éclairés comme le monde, dessinés après le voile des arêtes")
	check(Hud.hotbar_rect(root.get_visible_rect().size).is_equal_approx(hud.hotbar.get_global_rect()),
		"place de la barre calculée = celle de l'interface (%s / %s)"
		% [Hud.hotbar_rect(root.get_visible_rect().size), hud.hotbar.get_global_rect()])
	# Lumière autour de l'œil : un bloc au-dessus cache le ciel, rien autour
	# en plein air.
	check(not player.is_blocked_towards(Vector3.UP, WS.FP_ARMS_COVER_HEIGHT) and not player.is_covered(),
		"plein air : rien ne cache le ciel")
	var roof := Vector3i(player.head.global_position.floor()) + Vector3i(0, 3, 0)
	server._set_block(roof, Blocks.STONE)
	await _frames(2)
	check(player.is_blocked_towards(Vector3.UP, WS.FP_ARMS_COVER_HEIGHT) and player.is_covered()
		and not player.is_blocked_towards(Vector3.DOWN + Vector3(0.0, 0.0, -0.01), 2.0),
		"un toit : le ciel est caché, pas ailleurs")
	server._set_block(roof, Blocks.AIR)
	await _frames(2)
	var arms := player.arms
	var headless_size := root.size
	root.size = Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"))
	await _frames(2)
	var cam := player.camera
	check(arms._layout_size == root.get_visible_rect().size and arms._layout_fov == cam.fov,
		"le bras suit la taille de l'écran et la focale (%s)" % arms._layout_size)
	eye = cam.global_position
	var hand := arms.hand_global_position()
	var real := cam.global_transform * arms.hand_unscaled_position()
	check(hand.distance_to(real) > 0.2, "le bras est mis à l'échelle autour de l'œil (main à %.2f de sa vraie place)"
		% hand.distance_to(real))
	var px := cam.unproject_position(hand).distance_to(cam.unproject_position(real))
	check(not cam.is_position_behind(hand) and px <= 1.0, "même image : la main au même pixel (écart %.2f px)" % px)
	var far_ok := true
	var near_ok := true
	var widest := 0.0
	for g: int in [0] + WS.GESTURES:
		for i in 11:
			for bob: Dictionary in [{}, {"stride": 1.0, "phase": i / 10.0}, {"swim": 1.0, "phase": i / 10.0},
					{"lower": i / 10.0}]:
				arms._apply_pose(FirstPersonArms.pose(g, i / 10.0, bob))
				var range_ := arms.distance_range(eye)
				widest = maxf(widest, range_.y)
				far_ok = far_ok and range_.y < WS.PLAYER_RADIUS
				near_ok = near_ok and eye.distance_to(arms.hand_global_position()) > cam.near
	check(far_ok, "le bras tient dans le corps : à moins de %.2f de l'œil (au plus %.3f)" % [WS.PLAYER_RADIUS, widest])
	check(near_ok, "la main est au-delà du plan proche")
	root.size = headless_size
	await process_frame
	player.interaction.action_sent.emit(WS.GESTURE_DIG)
	check(arms.current_gesture() == WS.GESTURE_DIG, "creuser : le bras frappe")
	var slot := player.interaction.selected_slot
	player.interaction.select_slot(slot + 1)
	check(arms._switch_t < 0.5, "changement de case : la main s'abaisse")
	player.interaction.select_slot(slot)
	await _frames(30)
	check(arms.held == player.interaction.held_block(), "puis tient le bloc de la case (%d / %d)"
		% [arms.held, player.interaction.held_block()])
	check(arms.triangle_count() <= WS.ARMS_MAX_TRIANGLES, "triangles bornés")
	player.waiting_for_terrain = true
	rig._update_avatar()
	check(not arms.visible, "bras cachés pendant le chargement")
	player.waiting_for_terrain = false
	rig._update_avatar()
	hud.open_pause()
	var arms_button: Button = hud.pause_panel.find_child("ArmsButton", true, false)
	check(arms_button != null and hud.get_arms_button_text() == "Bras visibles : oui", "réglage des bras dans la pause")
	arms_button.pressed.emit()
	await _frames(2)
	check(not rig.arms_shown and not arms.visible and hud.get_arms_button_text() == "Bras visibles : non", "bras coupés")
	cfg = ConfigFile.new()
	check(cfg.load(profile_path) == OK and cfg.get_value("options", "bras", true) == false, "retenu dans le profil ([options] bras)")
	arms_button.pressed.emit()
	hud.close_pause()
	await _frames(2)
	check(arms.visible, "bras de nouveau visibles")
	rig.set_preferred(CameraRig.Mode.THIRD)
	rig.load_preferences()
	check(rig.preferred == CameraRig.Mode.FIRST and rig.arms_shown, "préférences relues du profil")

	# Mode photo (P) : interface masquée, Passeur immobile, caméra libre bornée.
	_game.receive_player_joined({"id": 77, "nickname": "Noé", "state": [77, player.global_position + Vector3(2, 0, 0), 0.0, 0.0]})
	var rp: RemotePlayer = _game.remote_players.get(77)
	root.push_input(_key(KEY_P))
	await _frames(2)
	check(rig.mode == CameraRig.Mode.PHOTO and rig.camera.current, "P : mode photo")
	check(not hud.visible and not player.arms.visible, "interface et bras masqués")
	check(player.interaction.target == null and not player.interaction._highlight.visible, "rien n'est visé")
	check(player.avatar.get_shadow_mode() == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "le Passeur se voit")
	var feet := player.global_position
	var cam0 := rig.camera.global_position
	Input.action_press("move_forward")
	await _frames(30)
	Input.action_release("move_forward")
	check(Vector2(player.global_position.x - feet.x, player.global_position.z - feet.z).length() < 0.01,
		"le Passeur ne bouge plus")
	check(rig.camera.global_position.distance_to(cam0) > 1.0, "la caméra libre, si")
	check(server.get_player(me).position.distance_to(player.global_position) < 0.5, "sa position part toujours au serveur")
	for k: Key in [KEY_TAB, KEY_M, KEY_J, KEY_E]:
		root.push_input(_key(k))
	await _frames(2)
	check(not hud.bag_panel.visible and not hud.map_view.visible and not hud.journal_panel.visible
		and not hud.pause_panel.visible and not hud.base_panel.visible, "aucun panneau ne s'ouvre")
	root.push_input(_key(KEY_N))
	await process_frame
	check(rp != null and not rp.is_label_shown(), "N : pseudos masqués")
	eye = player.head.global_position
	rig.move_photo_camera(eye + Vector3(60, 0, 0))
	check(rig.camera.global_position.distance_to(eye) <= WS.PHOTO_MAX_DISTANCE + 0.001, "photo : rayon borné")
	var ground := Vector3(eye.x, top - 2.0, eye.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var inside_ok := true
	var through_ok := true
	for i in 60:
		var want := ground + Vector3(rng.randf_range(-20, 20), rng.randf_range(-10, 30), rng.randf_range(-20, 20)) \
			if i % 2 == 0 else eye + Vector3(rng.randf_range(-20, 20), rng.randf_range(-30, 5), rng.randf_range(-20, 20))
		rig.move_photo_camera(want)
		var c := rig.camera.global_position
		inside_ok = inside_ok and not Blocks.is_solid(world.get_block(Vector3i(c.floor())))
		var to := c - eye
		through_ok = through_ok and (to.length() < 0.001 or tool.raycast(eye, to.normalized(), to.length()) == null)
		inside_ok = inside_ok and c.distance_to(eye) <= WS.PHOTO_MAX_DISTANCE + 0.001
	check(inside_ok, "photo : jamais dans un bloc, toujours dans le rayon")
	check(through_ok, "photo : jamais de l'autre côté du terrain")
	var fov := rig.camera.fov
	for i in 20:
		rig.zoom(-1)
	check(is_equal_approx(rig.camera.fov, WS.PHOTO_FOV_MIN) and fov > WS.PHOTO_FOV_MIN, "molette : focale bornée")
	# Photo prise (sans affichage : image unie de la taille de l'écran).
	var shot: String = await rig.take_photo()
	check(shot.begins_with(WS.PHOTO_DIR) and FileAccess.file_exists(shot) and shot.get_file().begins_with("waystone_")
		and rig.photos_taken == 1, "photo enregistrée en PNG (%s)" % shot)
	if shot != "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(shot))
	root.push_input(_key(KEY_ESCAPE))
	await _frames(2)
	check(rig.mode == CameraRig.Mode.FIRST and player.camera.current and hud.visible and not hud.pause_panel.visible,
		"Échap : retour au jeu, sans ouvrir la pause")
	check(is_equal_approx(rig.camera.fov, player.camera.fov), "focale rendue")
	check(rp.is_label_shown(), "pseudos de nouveau affichés")
	check(_has_notification("Photo enregistrée."), "« Photo enregistrée. » au retour")
	# P ou Échap pendant l'enregistrement : la sortie attend la photo.
	rig.enter_photo()
	rig._capturing = true
	rig.leave_photo()
	check(rig.mode == CameraRig.Mode.PHOTO and not hud.visible, "sortie pendant la capture : interface encore masquée")
	var late: String = rig._finish_photo(Image.create(8, 8, false, Image.FORMAT_RGB8))
	check(late != "" and rig.mode == CameraRig.Mode.FIRST and hud.visible and rig.photos_taken == 1,
		"photo enregistrée, puis retour au jeu (comptée)")
	if late != "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(late))
	var photo_button: Button = hud.pause_panel.find_child("PhotoButton", true, false)
	hud.open_pause()
	photo_button.pressed.emit()
	await _frames(2)
	check(rig.mode == CameraRig.Mode.PHOTO and not hud.pause_panel.visible, "bouton « Mode photo » de la pause")
	root.push_input(_key(KEY_P))
	await _frames(2)
	check(rig.mode == CameraRig.Mode.FIRST, "P : sortie du mode photo")
	_game.receive_player_left(77)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile_path))
	_session.profile = keep_profile
	player.flying = false
	_teleport(player, start)
	await _frames(30)


func _test_solo_reload() -> void:
	var player: Player = _game.local_player
	var world: World = _game.world
	var expected_edits := world.edits.get_edit_count()
	var expected_inv: Dictionary = _game.inventory.to_network()
	# Entrées inconnues dans le fichier du joueur (barre et inventaire).
	var sp: ServerPlayer = _game.server.get_player(WS.SERVER_PEER_ID)
	var with_unknown := sp.to_dict()
	with_unknown["inventory"]["777"] = 5
	with_unknown["hotbar"].append("pack:fougere")
	sp.inventory.load_dict(with_unknown["inventory"])
	sp.hotbar_unknown = Hotbar.unknown_entries(with_unknown["hotbar"])
	await _frames(15) # dernière position envoyée au serveur
	var last_pos := player.global_position
	_stop_game() # sauvegarde, puis libère tout
	await process_frame

	var p2: Player = await _start_game()
	check(p2 != null, "la partie redémarre")
	if p2 == null:
		return
	var w2: World = _game.world
	check(w2.edits.get_edit_count() == expected_edits, "%d modification(s) rechargée(s) (attendu %d)" % [w2.edits.get_edit_count(), expected_edits])
	if _broken_spot != null:
		check(w2.get_block(_broken_spot) == Blocks.AIR, "le bloc cassé l'est toujours")
	if _placed_spot != null:
		check(Blocks.is_solid(w2.get_block(_placed_spot)), "le bloc posé est toujours là")
	check(_game.inventory.to_network() == expected_inv, "inventaire restauré")
	var sp2: ServerPlayer = _game.server.get_player(WS.SERVER_PEER_ID)
	check(sp2.inventory.get_unknown() == {"777": 5} and not _game.inventory.to_network().has("777"),
		"entrée inconnue de l'inventaire gardée par le serveur, jamais envoyée au joueur")
	check(sp2.hotbar_unknown.values() == ["pack:fougere"] and sp2.to_dict()["hotbar"].has("pack:fougere"),
		"entrée inconnue de la barre gardée")
	sp2.inventory.load_dict(sp2.inventory.to_network())
	sp2.hotbar_unknown = {}
	if _unknown_spot != null:
		var u: Vector3i = _unknown_spot
		check(w2.edits.get_raw_block(u) == UNKNOWN_TEST_ID and w2.get_block(u) == Blocks.UNKNOWN,
			"bloc inconnu toujours là après rechargement, id d'origine intact")
		w2.apply_block_change(u, w2.shape.block_at(u.x, u.y, u.z)) # nettoyage (test)
		_unknown_spot = null
	check(p2.global_position.distance_to(last_pos) < 1.0, "le joueur réapparaît où il était (%s vs %s)" % [p2.global_position, last_pos])


## Bloc inconnu placé par le test (id d'origine UNKNOWN_TEST_ID), vérifié au
## rechargement puis retiré.
const UNKNOWN_TEST_ID := 500
var _unknown_spot: Variant = null


func _test_solo_unknown_block() -> void:
	var player: Player = _game.local_player
	var world: World = _game.world
	var server: GameServer = _game.server
	var me := WS.SERVER_PEER_ID
	var spot: Variant = _find_place_spot(world, player)
	check(spot != null, "emplacement trouvé")
	if spot == null:
		return
	var pos: Vector3i = spot
	# Comme un monde ouvert par une version plus ancienne du jeu.
	world.apply_block_change(pos, UNKNOWN_TEST_ID)
	await _frames(2)
	check(world.get_block(pos) == Blocks.UNKNOWN, "montré comme bloc inconnu (%d)" % world.get_block(pos))
	check(world.edits.get_raw_block(pos) == UNKNOWN_TEST_ID, "id d'origine gardé")
	var refusal := server.handle_break(me, pos)
	check(refusal.begins_with("bloc inconnu") and "%d" % UNKNOWN_TEST_ID in refusal and "version" in refusal,
		"casser : refusé, avec son origine probable (%s)" % refusal)
	await _frames(2)
	check(_count_notifications("bloc inconnu") >= 1, "le joueur voit pourquoi")
	var sp: ServerPlayer = server.get_player(me)
	sp.inventory.add(Blocks.STONE, 1)
	check(not server.handle_place(me, pos, Blocks.STONE).is_empty(), "poser dessus : refusé")
	check(not server.handle_place(me, pos, Blocks.UNKNOWN).is_empty(), "poser un bloc inconnu : refusé")
	check(world.edits.get_raw_block(pos) == UNKNOWN_TEST_ID and world.get_block(pos) == Blocks.UNKNOWN,
		"toujours là, id d'origine intact")
	# Côté client : pas de prédiction (il ne disparaît pas un instant).
	var interaction := player.interaction
	interaction.target = pos
	check(interaction.try_break(), "le clic part au serveur (pour l'explication)")
	check(world.get_block(pos) == Blocks.UNKNOWN, "aucune prédiction locale")
	check(not interaction.try_break(), "clic maintenu : une seule explication")
	check(interaction.press_break(), "nouveau clic : explication redemandée")
	# Chunk d'un format plus récent (verrouillé) : rien n'y change.
	var c := ChunkEdits.chunk_of(pos)
	world.edits.lock_chunk(c)
	var locked := server.handle_break(me, pos)
	check("version plus récente" in locked and "morceau de monde" in locked, "chunk verrouillé : casser refusé (%s)" % locked)
	check("morceau de monde" in server.handle_place(me, pos, Blocks.STONE), "chunk verrouillé : poser refusé")
	world.edits._locked.erase(c) # (test seulement : un vrai verrou dure toute la partie)
	_unknown_spot = pos


## Un bloc incassable posé (pierre de chemin) : le serveur refuse de le
## casser et dit pourquoi, par un message tiré du nom du bloc ; rien ne
## change (inventaire, bloc). Le client n'en prédit pas la disparition.
func _test_solo_unbreakable_block() -> void:
	var player: Player = _game.local_player
	var world: World = _game.world
	var server: GameServer = _game.server
	var me := WS.SERVER_PEER_ID
	var spot: Variant = _find_place_spot(world, player)
	check(spot != null, "emplacement trouvé")
	if spot == null:
		return
	var pos: Vector3i = spot
	var natural := world.shape.block_at(pos.x, pos.y, pos.z)
	world.apply_block_change(pos, Blocks.WAYSTONE_DORMANT) # posé comme le fera le serveur (étape 3)
	await _frames(2)
	var sp: ServerPlayer = server.get_player(me)
	var before := sp.inventory.to_network()
	var refusal := server.handle_break(me, pos)
	check(refusal == "ne se casse pas (Pierre de chemin)", "casser : refusé, message tiré du nom du bloc (%s)" % refusal)
	await _frames(2)
	check(_count_notifications("Refusé : ne se casse pas (Pierre de chemin)") >= 1, "le joueur voit pourquoi")
	check(sp.inventory.to_network() == before and world.get_block(pos) == Blocks.WAYSTONE_DORMANT,
		"inventaire et bloc inchangés")
	sp.inventory.add(Blocks.STONE, 1)
	check(not server.handle_place(me, pos, Blocks.STONE).is_empty(), "poser dessus : refusé")
	check(not server.handle_place(me, pos + Vector3i.UP, Blocks.WAYSTONE_LIT).is_empty(), "poser une pierre : refusé")
	# Côté client : pas de prédiction, une explication par clic.
	# En solo, _predict ne fait rien (le joueur est le serveur) : on vérifie
	# donc qu'aucun geste de creuser ne part (il suit la prédiction dans
	# try_break) ; la prédiction elle-même est vérifiée par le client de
	# tools/run_net_test.sh sur le bloc inconnu.
	var interaction := player.interaction
	var gestures: Array[int] = []
	var on_gesture := func(g: int) -> void: gestures.append(g)
	interaction.action_sent.connect(on_gesture)
	interaction.target = pos
	check(interaction.press_break(), "le clic part au serveur (pour l'explication)")
	check(world.get_block(pos) == Blocks.WAYSTONE_DORMANT, "bloc toujours là (refusé par le serveur)")
	check(not interaction.try_break(), "clic maintenu : une seule explication")
	interaction.action_sent.disconnect(on_gesture)
	check(gestures.is_empty(), "aucun geste de creuser (pas de prédiction) : %s" % [gestures])
	await _frames(2)
	check(world.get_block(pos) == Blocks.WAYSTONE_DORMANT, "toujours là après la réponse du serveur")
	world.apply_block_change(pos, natural) # nettoyage (test)
	await _frames(2)



## Pierres de chemin en partie : le joueur reçoit les pierres et la Mère ; la
## Mère ne se casse pas ; dans la zone protégée on ne casse ni ne pose rien
## (refus expliqué, inventaire inchangé) ; juste à côté, si.
func _test_solo_waystones() -> void:
	var player: Player = _game.local_player
	var world: World = _game.world
	var server: GameServer = _game.server
	var me := WS.SERVER_PEER_ID
	var ks := server.waystone_keeper
	check(ks.is_active() and ks.state.mother.placed, "pierres posées dans le monde de test")
	if not ks.is_active() or not ks.state.mother.placed:
		return
	var client: Waystones = _game.waystones
	check(client.stones.size() == ks.state.stones.size() and client.mother != null
		and client.mother.pos == ks.state.mother.pos and player.waystones == client, "le joueur reçoit les pierres et la Mère")
	var m := ks.state.mother
	player.flying = true
	var side_z := m.pos.z - WS.MOTHER_GUARD_HALF - 1 # hors de la zone protégée
	_teleport(player, Vector3(m.pos.x + 0.5, world.standing_y(m.pos.x, side_z), side_z + 0.5))
	await _frames(5)
	var sp: ServerPlayer = server.get_player(me)
	sp.inventory.add(Blocks.STONE, 2)
	var before := sp.inventory.to_network()
	check(server.handle_break(me, m.heart()) == "ne se casse pas (Pierre-Mère)", "le cœur de la Mère ne se casse pas")
	await _frames(2)
	check(_count_notifications("Refusé : ne se casse pas (Pierre-Mère)") >= 1, "le joueur voit pourquoi (Mère)")
	# Le sol sous le bord de la zone protégée (hors du socle).
	var gx := m.pos.x + WS.MOTHER_GUARD_HALF
	var gz := m.pos.z
	var ground := Vector3i(gx, world.shape.surface_height(gx, gz) - 1, gz)
	var ground_block := world.get_block(ground)
	check(server.handle_break(me, ground) == WaystoneKeeper.GUARD_REFUSAL, "casser dans la zone protégée : refusé")
	var above := ground + Vector3i.UP
	check(server.handle_place(me, above, Blocks.STONE) == WaystoneKeeper.GUARD_REFUSAL, "poser dans la zone protégée : refusé")
	await _frames(2)
	check(_count_notifications("Refusé : " + WaystoneKeeper.GUARD_REFUSAL) >= 2, "le joueur voit pourquoi (zone protégée)")
	check(world.get_block(ground) == ground_block and Blocks.is_replaceable(world.get_block(above))
		and sp.inventory.to_network() == before, "blocs et inventaire inchangés")
	# Côté client : le clic part au serveur pour l'explication, sans prédiction.
	var interaction := player.interaction
	var gestures: Array[int] = []
	var on_gesture := func(g: int) -> void: gestures.append(g)
	interaction.action_sent.connect(on_gesture)
	interaction.target = ground
	check(interaction.press_break(), "clic dans la zone : envoyé au serveur")
	interaction.action_sent.disconnect(on_gesture)
	check(gestures.is_empty() and world.get_block(ground) == ground_block, "rien de prédit dans la zone protégée")
	await _frames(2)
	# Juste au-delà : permis.
	var ox := m.pos.x + WS.MOTHER_GUARD_HALF + 1
	var outside := Vector3i(ox, world.shape.surface_height(ox, gz), gz)
	check(not ks.state.guard_contains(outside), "case hors de la zone")
	var placed := server.handle_place(me, outside, Blocks.STONE)
	check(placed == "", "poser juste à côté : permis (%s)" % placed)
	if placed == "":
		check(server.handle_break(me, outside) == "", "et le reprendre")
	await _frames(2)
	# Base fondée autour de la Mère par une version plus ancienne (§4.4) :
	# gardée, mais la zone protégée se juge avant la base, pour les autres
	# comme pour son propriétaire ; juste au-delà, la base reprend la main.
	var base := BaseManager.BaseData.new()
	base.id = 9999
	base.owner_key = "berthe"
	base.owner_name = "Berthe"
	base.name = "Chez Berthe"
	base.totem = Vector3i(m.pos.x + WS.MOTHER_GUARD_HALF + 4, m.pos.y, m.pos.z)
	server.bases.bases[base.id] = base
	check(server.bases.base_at(gx, gz) == base and server.bases.base_at(ox, gz) == base, "base autour de la Mère (ancienne version)")
	check(server.handle_break(me, ground) == WaystoneKeeper.GUARD_REFUSAL
		and server.handle_place(me, outside, Blocks.STONE).begins_with("zone de la base"),
		"base d'un autre : zone de la pierre d'abord, puis la base")
	base.owner_key = sp.key
	check(server.handle_break(me, ground) == WaystoneKeeper.GUARD_REFUSAL
		and server.handle_place(me, above, Blocks.STONE) == WaystoneKeeper.GUARD_REFUSAL,
		"sa propre base : la zone de la pierre reste à tous")
	placed = server.handle_place(me, outside, Blocks.STONE)
	check(placed == "", "sa propre base, hors de la zone : permis (%s)" % placed)
	if placed == "":
		server.handle_break(me, outside)
	server.bases.remove(base.id)
	await _frames(2)


## Jalon 9, étape 4 : rallumer une pierre en partie (trouvée à 20 blocs,
## refus sans « Refusé : », offrande tout ou rien, fragment, témoins à 32
## blocs, voisine révélée, sauvegardes, aide et cartes de texte).
func _test_solo_waystone_offer() -> void:
	var player: Player = _game.local_player
	var world: World = _game.world
	var server: GameServer = _game.server
	var hud: Hud = _game.hud
	var me := WS.SERVER_PEER_ID
	var ks := server.waystone_keeper
	var sp: ServerPlayer = server.get_player(me)
	check(ks.is_active(), "pierres de chemin tenues")
	if not ks.is_active():
		return
	# La pierre endormie, jamais vue, la plus proche du joueur.
	var s: Waystones.Stone = null
	var keys := ks.state.stones.keys()
	keys.sort()
	for key: String in keys:
		var c: Waystones.Stone = ks.state.stones[key]
		if c.lit or c.found or Waystones.offering_id(c) < 0:
			continue
		if s == null or Waystones.horizontal_distance(sp.position, c.pos) < Waystones.horizontal_distance(sp.position, s.pos):
			s = c
	check(s != null, "une pierre endormie à rallumer")
	if s == null:
		return
	var key := s.key
	var top := s.top()
	var id := Waystones.offering_id(s)
	var centre := Vector3(s.pos.x + 0.5, s.pos.y + WS.WAYSTONE_HEIGHT + 2.0, s.pos.z + 0.5)
	var events: Array = []
	var on_waystone := func(k: String, event: String) -> void: events.append([k, event])
	_game.waystone_received.connect(on_waystone)
	var start := player.global_position
	var was_flying := player.flying
	player.flying = true
	server.set_physics_process(false) # les relevés du carnet, à la main

	# « Trouvée » : à 21 blocs non, à 20 oui ; une seule fois.
	_teleport(player, centre + Vector3(WS.WAYSTONE_FOUND_DISTANCE + 1.0, 0, 0))
	ks.player_sampled(sp)
	check(not s.found and not sp.journal.has(Journal.PIERRES, key), "à 21 blocs : pas trouvée")
	_teleport(player, centre + Vector3(WS.WAYSTONE_FOUND_DISTANCE, 0, 0))
	ks.player_sampled(sp)
	await _frames(2)
	check(s.found and s.found_by == sp.nickname and s.found_day == DayCycle.day_number(server.world_time)
		and sp.journal.has(Journal.PIERRES, key), "à 20 blocs : trouvée, dans son carnet")
	check(server.save.discoveries.by_of(Journal.PIERRES, key) == sp.nickname, "« trouvée d'abord par » lui")
	check(events == [[key, "found"]] and (_game.waystones.stones[key] as Waystones.Stone).found, "la carte de chacun la montre")
	var saved: Variant = server.save.load_waystones()
	check(saved is Dictionary and saved["stones"][key]["found"] == true, "trouvée : waystones.json écrit tout de suite")
	ks.player_sampled(sp)
	check(events.size() == 1, "annoncée une seule fois")
	check(_game.journal.has(Journal.PIERRES, key)
		and hud.entry_name_of(Journal.PIERRES, key) == Waystones.stone_name(s), "carnet du joueur : « %s »" % Waystones.stone_name(s))
	# Au même rythme que les contrées : un relevé par seconde au plus.
	var checks := ks.proximity_checks
	for i in 8:
		server.journal_keeper.tick(0.25)
	check(ks.proximity_checks - checks == 2, "deux relevés en 2 s (%d)" % (ks.proximity_checks - checks))

	# Devant la pierre, à portée.
	var spot := Vector3(s.pos.x + 2.5, s.pos.y + 1.0, s.pos.z + 0.5)
	_teleport(player, spot)
	check(server._check_common(sp, top) == "", "à portée de la pierre")
	var interaction := player.interaction
	sp.inventory.remove(id, sp.inventory.get_count(id))
	sp.inventory.add(id, s.amount - 2)
	server._send_inventory(sp)
	await _frames(2)
	interaction.target = top
	check(player.targeted_stone() == key, "la pierre visée")
	var hint := hud.hint_text()
	check(hint == "Cette pierre attend %s." % Waystones.need_text(id, s.amount, s.amount - 2) and "tu en as %d" % (s.amount - 2) in hint,
		"aide : « %s »" % hint)

	# Refus : rien de retiré, un message clair sans « Refusé : ».
	hud.clear_notifications()
	var before := sp.inventory.to_network()
	var refusals := {}
	refusals[WaystoneKeeper.OFFER_NEED % Waystones.need_text(id, s.amount, s.amount - 2)] = server.handle_offer(me, top)
	_teleport(player, spot + Vector3(WS.PLAYER_REACH + 3.0, 0, 0))
	refusals[WaystoneKeeper.OFFER_TOO_FAR] = server.handle_offer(me, top)
	_teleport(player, spot)
	sp.inventory.add(id, 2)
	var offering := s.offering
	s.offering = "monpack:amber"
	refusals[WaystoneKeeper.OFFER_UNKNOWN] = server.handle_offer(me, top)
	s.offering = offering
	var chunk := ChunkEdits.chunk_of(top)
	world.edits.lock_chunk(chunk)
	refusals[WaystoneKeeper.OFFER_LOCKED] = server.handle_offer(me, top)
	world.edits._locked.erase(chunk)
	ks.status = WaystoneKeeper.Status.UNREADABLE
	refusals[WaystoneKeeper.OFFER_ASLEEP] = server.handle_offer(me, top)
	ks.status = WaystoneKeeper.Status.ACTIVE
	var ground := Vector3i(s.pos.x + 2, s.pos.y - 1, s.pos.z)
	var not_a_stone := server.handle_offer(me, ground)
	await _frames(2)
	for expected: String in refusals:
		check(refusals[expected] == expected and _count_notifications(expected) >= 1, "refus : « %s »" % refusals[expected])
	check(not_a_stone == WaystoneKeeper.OFFER_NOT_A_STONE and _count_notifications(not_a_stone) == 0, "pas une pierre : aucun message")
	check(_count_notifications("Refusé") == 0, "jamais « Refusé : » devant une pierre")
	sp.inventory.remove(id, 2)
	check(sp.inventory.to_network() == before and not s.lit and world.get_block(top) == Blocks.WAYSTONE_DORMANT,
		"refusée : inventaire et pierre inchangés")

	# Offrande acceptée (par E, le client n'en prédit rien), avec des témoins.
	sp.inventory.add(id, 2 + 2)
	server._send_inventory(sp)
	await _frames(2)
	interaction.target = top
	hint = hud.hint_text()
	check(hint == "%s : offrir %d × %s (tu en as %d)" % [KeyLabels.of("interact"), s.amount, Blocks.get_display_name(id), s.amount + 2],
		"aide : « %s »" % hint)
	var witness := ServerPlayer.new(85, "Témoin", "")
	witness.position = Vector3(s.pos.x + 0.5 + WS.WAYSTONE_WITNESS_DISTANCE, s.pos.y + 1.0, s.pos.z + 0.5)
	var too_far := ServerPlayer.new(86, "Lointain", "")
	too_far.position = witness.position + Vector3(1, 0, 0)
	var rival := ServerPlayer.new(84, "Rivale", "")
	rival.position = spot + Vector3(0, 0, 1)
	var absent := ServerPlayer.new(87, "Absent", "")
	absent.position = Vector3(s.pos.x + 0.5, s.pos.y + 1.0, s.pos.z + 0.5 + WS.WAYSTONE_FOUND_DISTANCE)
	ks.see_stone(absent, key) # il l'a vue endormie, puis il est parti
	absent.position.z += 200.0
	var expected_fragment := ks.state.next_fragment(s.region)
	var neighbor := ks.state.neighbor_to_reveal(key)
	sp.last_emote_ms = -1
	server.handle_emote(me, "waystone:sit")
	check(sp.emote == "waystone:sit", "assis devant la pierre")
	var relit: Array = []
	var on_relit := func(k: String, by: String) -> void: relit.append([k, by])
	ks.relit.connect(on_relit)
	var cards := hud.text_cards_shown
	events.clear()
	# Qui est témoin : les présents à 32 blocs ou moins, sauf le donneur (des
	# faux joueurs ne reçoivent pas de RPC : ils sont retirés avant
	# l'offrande ; le carnet des témoins est vérifié plus bas, par relight
	# lui-même, l'hôte étant le témoin).
	for p: ServerPlayer in [witness, too_far, rival]:
		server.players[p.peer_id] = p
	var seen_by := ks.witnesses(key, sp)
	var rival_seen := ks.witnesses(key, rival)
	for p: ServerPlayer in [witness, too_far, rival]:
		server.players.erase(p.peer_id)
	check(seen_by == ([rival, witness] as Array[ServerPlayer]), "témoins : à 32 blocs oui, à 33 non, jamais le donneur")
	check(sp in rival_seen and not rival in rival_seen, "le donneur est témoin de l'offrande d'un autre")
	var sent := player.offers_sent
	player.interact()
	var second := server.handle_offer(me, top)
	ks.relit.disconnect(on_relit)
	check(player.offers_sent == sent + 1, "E sur la pierre : l'offrande part au serveur")
	check(s.lit and s.lit_by == sp.nickname and s.lit_day == DayCycle.day_number(server.world_time)
		and relit == [[key, sp.nickname]], "rallumée par lui")
	check(second == WaystoneKeeper.OFFER_LIT and sp.inventory.get_count(id) == 2,
		"deux offrandes à la suite : la seconde trouve la pierre allumée, rien retiré")
	check(sp.inventory.get_count(id) == 2, "offrande retirée, au bloc près")
	check(sp.emote == "", "l'offrande le lève")
	check(s.fragment == expected_fragment, "le fragment suivant du fil (%s)" % s.fragment)
	check(neighbor.is_empty() or (ks.state.stones[neighbor] as Waystones.Stone).revealed, "la voisine est révélée (%s)" % neighbor)
	check(world.get_block(top) == Blocks.WAYSTONE_LIT and world.edits.get_block(top) == Blocks.WAYSTONE_LIT
		and world.edits.find_lights_near(top, 0) == ([top] as Array[Vector3i]), "le haut s'allume (source de lumière)")
	saved = server.save.load_waystones()
	check(saved is Dictionary and saved["stones"][key]["lit"] == true and saved["stones"][key]["lit_by"] == sp.nickname
		and saved["stones"][key]["fragment"] == expected_fragment
		and int(saved["next_fragment"]) == ks.state.next_fragment_index, "waystones.json écrit tout de suite")
	var reread := ServerPlayer.new(5, sp.nickname, sp.proof)
	reread.load_dict(server.save.load_player(sp.key))
	check(reread.inventory.get_count(id) == 2 and reread.journal.has(Journal.FRAGMENTS, expected_fragment),
		"fichier du donneur écrit tout de suite")
	var sj := sp.journal
	check(sj.has(Journal.PIERRES, key) and sj.has(Journal.FRAGMENTS, expected_fragment)
		and sj.entry_of(Journal.FRAGMENTS, expected_fragment).get(Journal.ENTRY_STONE) == key
		and sj.has(Journal.SAVOIR_FAIRE, Journal.RELIGHT_STONE) and sj.has(Journal.ETAPES, Journal.FIRST_STONE),
		"carnet du donneur : la pierre, le fragment, le geste, l'étape")
	check(not absent.journal.has(Journal.FRAGMENTS, expected_fragment), "parti : rien")
	absent.position.z -= 200.0
	ks.player_sampled(absent)
	check(absent.journal.has(Journal.FRAGMENTS, expected_fragment), "revenu près d'elle : il lit le fragment")
	await _frames(3)
	var cs: Waystones.Stone = _game.waystones.stones[key]
	check(cs.lit and cs.fragment == expected_fragment and [key, "lit"] in events
		and (neighbor.is_empty() or [neighbor, "revealed"] in events), "le client reçoit la pierre et la voisine (%s)" % [events])
	check(player.inventory.get_count(id) == 2, "et son inventaire")
	check(_count_notifications(WaystoneKeeper.LIT_SELF) >= 1 and _count_notifications(WaystoneKeeper.OFFER_LIT) >= 1,
		"« Pierre de chemin rallumée. », puis « Cette pierre brûle déjà. »")
	check(hud.text_cards_shown == cards + 1 and hud.text_card().size() == 2
		and hud.text_card()[0] == CarnetContent.name_of(Journal.FRAGMENTS, expected_fragment)
		and hud.text_card()[1] == CarnetContent.text_of(Journal.FRAGMENTS, expected_fragment), "le fragment s'affiche en carte")
	check(_game.journal.has(Journal.FRAGMENTS, expected_fragment), "et dans son carnet à l'écran")

	# Pierre rallumée : relire ; la Pierre-Mère : l'écouter.
	interaction.target = top
	check(hud.hint_text() == "%s : relire la pierre" % KeyLabels.of("interact"), "aide : relire la pierre")
	sent = player.offers_sent
	player.interact()
	check(player.offers_sent == sent and hud.text_cards_shown == cards + 2
		and hud.text_card()[0] == CarnetContent.name_of(Journal.FRAGMENTS, expected_fragment), "E : le fragment relu, rien envoyé")
	var m := ks.state.mother
	if m.placed:
		_teleport(player, Vector3(m.pos.x + 0.5, m.pos.y + 8.0, m.pos.z + 0.5))
		ks.player_sampled(sp)
		interaction.target = m.heart()
		check(hud.hint_text() == "%s : écouter la Pierre-Mère" % KeyLabels.of("interact"), "aide : écouter la Mère")
		player.interact()
		check(hud.text_card()[0] == CarnetContent.name_of(Journal.PIERRES, WS.MOTHER_KEY)
			and hud.text_card()[1].begins_with("Brûlent déjà : "), "la Mère : « %s »" % hud.text_card()[1])
		check(sp.journal.has(Journal.PIERRES, WS.MOTHER_KEY), "la Mère est dans son carnet")
		await _test_offer_mother_blocks(m)
	await _test_offer_witnesses(s)
	_game.waystone_received.disconnect(on_waystone)
	server.set_physics_process(true)
	interaction.target = null
	_teleport(player, start)
	player.flying = was_flying
	await _frames(5)


## Rayons, allumage et habillage en partie (après _test_solo_waystone_offer,
## qui a rallumé une pierre) : le rayon de nuit, caché le jour ; l'allumage
## (lueur, lumière du bloc, puis le rayon) ; le menhir allumé en mid-poly.
func _test_solo_waystone_display() -> void:
	var player: Player = _game.local_player
	var server: GameServer = _game.server
	var beams: WaystoneBeams = _game.waystone_beams
	var lights: BlockLights = _game.block_lights
	check(beams != null and beams.waystones == _game.waystones and lights.beams == beams, "rayons : copie des pierres, lumières")
	check((_game.surface_props != null) == VisualSettings.props_enabled(), "habillage seulement avec les éléments mid-poly")
	check(WS.BEAM_PROXY_DISTANCE < player.camera.far, "rayon rapproché en deçà de la portée de la caméra (%d)" % player.camera.far)
	check(is_equal_approx(beams.max_distance, float(VisualSettings.get_value("beam_distance"))), "plafond du réglage de qualité")
	var lit: Waystones.Stone = null
	var keys: Array = _game.waystones.stones.keys()
	keys.sort()
	for key: String in keys:
		if (_game.waystones.stones[key] as Waystones.Stone).lit and lit == null:
			lit = _game.waystones.stones[key]
	check(lit != null, "une pierre rallumée")
	if lit == null:
		return
	var top := lit.top()
	var start := player.global_position
	var was_flying := player.flying
	var hour := server.world_time - floorf(server.world_time)
	player.flying = true
	_teleport(player, Vector3(lit.pos.x + 6.5, lit.pos.y + 3.0, lit.pos.z + 0.5))
	# Les allumages du test précédent, finis.
	beams.freeze_elapsed = WS.IGNITE_SPIRAL_SECONDS + WS.IGNITE_BEAM_SECONDS
	await _frames(1)
	beams.freeze_elapsed = -1.0
	# Rayons attendus : ceux de la copie, selon l'heure et la distance.
	var expected := func(daylight: float) -> int:
		var eye: Vector3 = player.camera.global_position
		var n := 0
		for b: Dictionary in WaystoneBeams.beams_of(_game.waystones):
			var c: Vector3i = b["cell"]
			var dist := Vector2(c.x + 0.5 - eye.x, c.z + 0.5 - eye.z).length()
			if WaystoneBeams.strength(daylight, b["always"]) * WaystoneBeams.distance_factor(dist, beams.max_distance, b["always"]) > 0.0:
				n += 1
		return n
	server.set_world_time(floorf(server.world_time) + 1.95)
	await _frames(3)
	var night: int = expected.call(_game.sky.daylight)
	check(_game.sky.daylight < WS.BEAM_NIGHT_DAYLIGHT and night >= 1 and beams.get_drawn_count() == night,
		"nuit : %d rayon(s) dessiné(s) (%d attendu(s))" % [beams.get_drawn_count(), night])
	var at_stone := -1
	for i in beams.get_drawn_count():
		var t: Transform3D = beams.get_drawn(i)["transform"]
		if t.origin.is_equal_approx(Vector3(top.x + 0.5, top.y + 1.0, top.z + 0.5)):
			at_stone = i
	check(at_stone >= 0 and is_equal_approx((beams.get_drawn(at_stone)["transform"] as Transform3D).basis.y.length(), WS.BEAM_HEIGHT)
		and (beams.get_drawn(at_stone)["custom"] as Color).a > 0.99, "le rayon franc sur la pierre rallumée")
	server.set_world_time(floorf(server.world_time) + 1.42)
	await _frames(3)
	check(_game.sky.daylight >= WS.BEAM_HIDE_DAYLIGHT and beams.get_drawn_count() == expected.call(_game.sky.daylight),
		"plein jour : rayons cachés, sauf la Mère embrasée (%d)" % beams.get_drawn_count())
	# Allumage (comme à receive_waystone « lit ») : la lueur et la lumière du
	# bloc montent, puis le rayon ; figé pour le vérifier.
	server.set_world_time(floorf(server.world_time) + 0.95)
	await _frames(3)
	lights.refresh()
	check(lights.get_sources().has(top), "la pierre rallumée éclaire")
	var visible_before := lights.get_visible_count()
	beams.ignite(top)
	check(beams.is_igniting(top) and beams.glow_part(top) < 0.5, "allumage : la lueur commence")
	beams.freeze_elapsed = 0.0
	await _frames(2)
	check(beams.get_drawn_count() == night - 1 and lights.get_visible_count() == visible_before - 1,
		"début : ni rayon ni lumière")
	beams.freeze_elapsed = WS.IGNITE_SPIRAL_SECONDS / 2.0
	await _frames(2)
	check(lights.get_visible_count() == visible_before and beams.get_drawn_count() == night - 1
		and is_equal_approx(beams.glow_part(top), 0.5), "la spirale et la lumière montent, pas encore le rayon")
	beams.freeze_elapsed = WS.IGNITE_SPIRAL_SECONDS + WS.IGNITE_BEAM_SECONDS / 2.0
	await _frames(2)
	var rising := -1
	for i in beams.get_drawn_count():
		if (beams.get_drawn(i)["transform"] as Transform3D).origin.is_equal_approx(Vector3(top.x + 0.5, top.y + 1.0, top.z + 0.5)):
			rising = i
	check(beams.get_drawn_count() == night and rising >= 0
		and is_equal_approx((beams.get_drawn(rising)["transform"] as Transform3D).basis.y.length(), WS.BEAM_HEIGHT / 2.0),
		"puis le rayon monte")
	beams.freeze_elapsed = WS.IGNITE_SPIRAL_SECONDS + WS.IGNITE_BEAM_SECONDS
	await _frames(2)
	beams.freeze_elapsed = -1.0
	check(not beams.is_igniting(top) and beams.glow_part(top) == 1.0 and beams.get_drawn_count() == night, "allumée")
	# Habillage (style mid-poly) : le menhir de la pierre, allumé, sans ombre à lui.
	var props: SurfaceProps = _game.surface_props
	if props != null:
		var waited := 0
		while not props.is_idle() and waited < 600:
			await process_frame
			waited += 1
		var found := 0
		for mmi in props.find_children("*", "MultiMeshInstance3D", true, false):
			if mmi.get_meta("kind") != PropMeshes.Kind.WAYSTONE_DRESS:
				continue
			var buf: PackedFloat32Array = mmi.multimesh.buffer
			for i in mmi.multimesh.instance_count:
				var o: int = i * SurfaceProps.FLOATS_PER_INSTANCE
				if floori(buf[o + 3]) == top.x and int(buf[o + 7]) == top.y and floori(buf[o + 11]) == top.z \
						and int(buf[o + 15]) % 2 == 1 and mmi.material_override == MidPolyStyle.dress_material() \
						and mmi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					found += 1
		check(found == 1, "le menhir allumé de la pierre (%d)" % found)
	# Le lendemain, à l'heure d'avant (les tests suivants comptent les nuits).
	server.set_world_time(floorf(server.world_time) + 1.0 + hour)
	_teleport(player, start)
	player.flying = was_flying
	await _frames(3)

## La Pierre-Mère s'écoute chez soi : une offrande qui lui arrive quand même
## (socle, fondation sous le socle) n'a pas de réponse ; la fondation
## s'écoute comme le reste de la Mère. Un bloc de pierre qui n'est la colonne
## d'aucune pierre connue (pierre d'un pack absent) : expliqué.
func _test_offer_mother_blocks(m: Waystones.Mother) -> void:
	var player: Player = _game.local_player
	var world: World = _game.world
	var server: GameServer = _game.server
	var hud: Hud = _game.hud
	var me := WS.SERVER_PEER_ID
	hud.clear_notifications()
	check(server.handle_offer(me, m.pos + Vector3i(1, 0, 0)) == WaystoneKeeper.OFFER_NOT_A_STONE, "socle de la Mère : pas une offrande")
	# Une fondation (sous le socle, au-dessus du sol), posée pour le test si
	# le socle est à plat.
	var under := m.pos + Vector3i(1, -1, 1)
	var under_block := world.get_block(under)
	var cm: Waystones.Mother = _game.waystones.mother
	var grounds := [m.ground, cm.ground]
	m.ground = mini(m.ground, under.y - 1)
	cm.ground = m.ground
	world.apply_block_change(under, Blocks.WAYSTONE_FOOT)
	player.interaction.target = under
	check(player.targeted_stone() == WS.MOTHER_KEY and hud.hint_text() == "%s : écouter la Pierre-Mère" % KeyLabels.of("interact"),
		"fondation de la Mère : on l'écoute aussi")
	var sent := player.offers_sent
	player.interact()
	check(player.offers_sent == sent and hud.text_card()[0] == CarnetContent.name_of(Journal.PIERRES, WS.MOTHER_KEY),
		"E sur la fondation : la Mère écoutée, rien envoyé")
	check(server.handle_offer(me, under) == WaystoneKeeper.OFFER_NOT_A_STONE, "fondation : pas une offrande")
	world.apply_block_change(under, under_block)
	m.ground = grounds[0]
	cm.ground = grounds[1]
	# Un haut de pierre seul, hors de toute colonne connue.
	var stray := m.pos + Vector3i(WS.MOTHER_GUARD_HALF + 3, 2, 0)
	var stray_block := world.get_block(stray)
	world.apply_block_change(stray, Blocks.WAYSTONE_DORMANT)
	var foreign := server.handle_offer(me, stray)
	world.apply_block_change(stray, stray_block)
	await _frames(2)
	check(foreign == WaystoneKeeper.OFFER_FOREIGN and _count_notifications(WaystoneKeeper.OFFER_FOREIGN) == 1,
		"bloc de pierre inconnue : expliqué (« %s »)" % foreign)
	check(_count_notifications(WaystoneKeeper.OFFER_NOT_A_STONE) == 0, "la Mère : aucun message")
	player.interaction.target = null


## Les témoins d'un rallumage, par la boucle de WaystoneKeeper.relight
## elle-même : Léa (absente de server.players : aucun RPC vers elle) rallume
## une pierre, l'hôte à 32 blocs en est témoin (la pierre et le fragment, pas
## le geste) ; elle en rallume une autre, l'hôte à 33 blocs ne reçoit rien.
## Deux offrandes à la même pierre : l'hôte arrive second, garde ses blocs, et
## il a déjà le fragment comme témoin. Un haut de pierre en conflit (un autre
## bloc posé) refuse l'offrande sans rien écraser. `done` : la pierre déjà
## rallumée par l'hôte.
func _test_offer_witnesses(done: Waystones.Stone) -> void:
	var player: Player = _game.local_player
	var world: World = _game.world
	var server: GameServer = _game.server
	var hud: Hud = _game.hud
	var me := WS.SERVER_PEER_ID
	var ks := server.waystone_keeper
	var sp: ServerPlayer = server.get_player(me)
	var picked: Array[Waystones.Stone] = []
	var keys := ks.state.stones.keys()
	keys.sort()
	for k: String in keys:
		var c: Waystones.Stone = ks.state.stones[k]
		if c != done and not c.lit and Waystones.offering_id(c) >= 0 and not sp.journal.has(Journal.PIERRES, k):
			picked.append(c)
		if picked.size() == 2:
			break
	check(picked.size() == 2, "deux autres pierres endormies")
	if picked.size() < 2:
		return
	var near := picked[0]
	var far := picked[1]
	var lea := ServerPlayer.new(88, "Léa", "")
	lea.position = Vector3(near.pos.x + 1.5, near.pos.y + 1.0, near.pos.z + 0.5)
	hud.clear_notifications()

	# L'hôte à 32 blocs : témoin.
	_teleport(player, Vector3(near.pos.x + 0.5 + WS.WAYSTONE_WITNESS_DISTANCE, near.pos.y + 3.0, near.pos.z + 0.5))
	check(Waystones.horizontal_distance(sp.position, near.pos) == WS.WAYSTONE_WITNESS_DISTANCE, "l'hôte à 32 blocs")
	var frag := ks.state.next_fragment(near.region)
	ks.relight(near.key, lea)
	check(near.lit and near.lit_by == "Léa" and lea.journal.has(Journal.FRAGMENTS, frag)
		and lea.journal.has(Journal.ETAPES, Journal.FIRST_STONE), "rallumée par Léa, son carnet")
	var sj := sp.journal
	check(sj.has(Journal.FRAGMENTS, frag) and sj.entry_of(Journal.FRAGMENTS, frag).get(Journal.ENTRY_STONE) == near.key
		and sj.has(Journal.PIERRES, near.key) and sj.entry_of(Journal.PIERRES, near.key).get(Journal.ENTRY_AT) == [near.pos.x, near.pos.z],
		"témoin à 32 blocs : la pierre et le fragment, par relight")
	check(server.save.discoveries.by_of(Journal.PIERRES, near.key) == "Léa"
		and server.save.discoveries.by_of(Journal.FRAGMENTS, frag) == "Léa", "le donneur d'abord : « trouvée d'abord par » Léa")
	# L'hôte arrive second à la même pierre, son offrande en main : refusée,
	# rien retiré.
	var id := Waystones.offering_id(near)
	_teleport(player, Vector3(near.pos.x + 2.5, near.pos.y + 1.0, near.pos.z + 0.5))
	sp.inventory.add(id, near.amount)
	var have := sp.inventory.get_count(id)
	check(server.handle_offer(me, near.top()) == WaystoneKeeper.OFFER_LIT and sp.inventory.get_count(id) == have,
		"seconde offrande à la même pierre : « brûle déjà », blocs gardés")
	sp.inventory.remove(id, near.amount)

	# Haut en conflit (un autre bloc posé là, gardé au démarrage) : refusée.
	var top := far.top()
	world.apply_block_change(top, Blocks.PLANKS)
	_teleport(player, Vector3(far.pos.x + 2.5, far.pos.y + 1.0, far.pos.z + 0.5))
	id = Waystones.offering_id(far)
	sp.inventory.add(id, far.amount)
	have = sp.inventory.get_count(id)
	var conflict := server.handle_offer(me, far.pos)
	check(conflict == WaystoneKeeper.OFFER_CONFLICT and not far.lit and world.edits.get_raw_block(top) == Blocks.PLANKS
		and sp.inventory.get_count(id) == have, "haut en conflit : refusée (« %s »), planche gardée" % conflict)
	sp.inventory.remove(id, far.amount)
	world.apply_block_change(top, Blocks.WAYSTONE_DORMANT)

	# L'hôte à 33 blocs : rien.
	_teleport(player, Vector3(far.pos.x + 0.5 + WS.WAYSTONE_WITNESS_DISTANCE + 1.0, far.pos.y + 3.0, far.pos.z + 0.5))
	frag = ks.state.next_fragment(far.region)
	ks.relight(far.key, lea)
	check(far.lit and lea.journal.has(Journal.FRAGMENTS, frag) and not sj.has(Journal.FRAGMENTS, frag)
		and not sj.has(Journal.PIERRES, far.key), "à 33 blocs : rien dans son carnet")
	await _frames(3)
	check(_count_notifications("Léa a rallumé la ") == 2 and _count_notifications(WaystoneKeeper.OFFER_LIT) == 1
		and _count_notifications(WaystoneKeeper.OFFER_CONFLICT) == 1, "messages : « Léa a rallumé… », refus doux")
	check(_count_notifications("Refusé") == 0, "jamais « Refusé : » devant une pierre")


## La carte de texte d'un fragment reçu en marchant (lu en passant à 20
## blocs, témoin qui court) reste lisible tant que le joueur ne s'arrête pas ;
## arrêté, elle s'efface au premier pas (après le temps de lecture minimal).
func _test_solo_text_card_steps() -> void:
	var player: Player = _game.local_player
	var hud: Hud = _game.hud
	var start := player.global_position
	var was_flying := player.flying
	player.flying = true
	_teleport(player, start + Vector3(0, 6, 0))
	await _frames(2)
	hud.show_text_card("Entre deux pierres", "Une pierre seule ne sert à rien.")
	# Déjà là depuis un moment : seul le premier pas compte.
	hud._text_since_ms -= int((WS.FRAGMENT_CARD_MIN_READ + 1.0) * 1000.0)
	for i in 12:
		_teleport(player, player.global_position + Vector3(0.5, 0, 0))
		await _frames(1)
	check(hud.text_card().size() == 2 and not hud._text_leaving and not hud._text_settled,
		"reçue en marchant : la carte reste (6 blocs parcourus)")
	# Il s'arrête pour lire, puis repart.
	await _frames(2)
	hud._text_still_ms -= int(WS.FRAGMENT_CARD_STILL_TIME * 1000.0) + 1
	await _frames(2)
	check(hud._text_settled and not hud._text_leaving and hud.text_card().size() == 2, "arrêté : la carte reste")
	_teleport(player, player.global_position + Vector3(0.4, 0, 0))
	await _frames(2)
	check(not hud._text_leaving, "un pas de moins d'un bloc : elle reste")
	_teleport(player, player.global_position + Vector3(WS.FRAGMENT_CARD_STEP, 0, 0))
	await _frames(2)
	check(hud._text_leaving, "premier pas après l'arrêt : elle s'efface")
	_teleport(player, start)
	player.flying = was_flying
	await _frames(3)


var _raft_spot := Vector3.ZERO


## Cherche, en spirale autour du point d'apparition, un endroit où un radeau
## flotte et peut avancer (vers -Z) d'au moins `run` blocs.
## Place le joueur (et sa position côté serveur) d'un coup.
func _teleport(player: Player, pos: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	var sp: ServerPlayer = _game.server.get_player(WS.SERVER_PEER_ID)
	sp.position = pos
	sp.start_tracking(Time.get_ticks_msec())


func _test_solo_raft() -> void:
	var player: Player = _game.local_player
	var server: GameServer = _game.server
	var vm := server.vehicles
	var me := WS.SERVER_PEER_ID
	var spot: Variant = vm.find_open_water(player.global_position, 12.0)
	check(spot != null, "de l'eau navigable trouvée près du point d'apparition")
	if spot == null:
		return
	_raft_spot = spot
	check(not vm.can_float_at(server.spawn_point, 0.0), "pas de radeau sur la terre ferme")
	player.flying = true
	_teleport(player, spot + Vector3(0, 4, 5))
	await _frames(5)

	# Appeler le radeau.
	check(server.handle_summon_raft(me, spot + Vector3(40, 0, 0), 0.0) == "trop loin", "trop loin : refus")
	check(server.handle_summon_raft(me, Vector3(NAN, 0, 0), 0.0) != "", "position invalide : refus")
	check(server.handle_summon_raft(me, spot, 0.0) == "", "radeau appelé sur l'eau")
	await _frames(2)
	check(vm.rafts.size() == 1 and _game.rafts.size() == 1, "un radeau, côté serveur et affiché")
	var raft: Raft = _game.rafts.values()[0]
	check(raft.global_position.distance_to(Vector3(spot.x, Raft.float_height(), spot.z)) < 0.01, "posé à fleur d'eau")
	check(raft.structure.get_block_count() == WS.RAFT_WIDTH * WS.RAFT_LENGTH, "pont de planches")
	check(raft.get_child_count() > WS.RAFT_WIDTH * WS.RAFT_LENGTH, "maillage et collisions construits")
	var deck_mesh: MeshInstance3D = null
	for child in raft.get_children():
		if child is MeshInstance3D:
			deck_mesh = child
	if deck_mesh != null:
		var box: AABB = deck_mesh.get_global_transform() * deck_mesh.mesh.get_aabb()
		check(box.position.y > WS.SEA_LEVEL - 1.0 and box.end.y > WS.SEA_LEVEL + 0.5,
			"le pont dépasse de l'eau (maillage de %.2f à %.2f)" % [box.position.y, box.end.y])
		check(box.size.is_equal_approx(Vector3(WS.RAFT_WIDTH, 1, WS.RAFT_LENGTH)), "maillage aux dimensions du radeau")
		check(box.get_center().distance_to(raft.global_position + Vector3(0, 0.5, 0)) < 0.01, "maillage centré sur le radeau")
	check(server.handle_summon_raft(me, spot + Vector3(0, 0, -1), 0.0) == "", "le rappeler le déplace")
	check(vm.rafts.size() == 1, "toujours un seul radeau par joueur")
	var other := VehicleManager.RaftData.new()
	other.id = 9998
	other.owner_key = "j_quelqu_un"
	other.position = spot + Vector3(0, 0, -(WS.RAFT_MIN_SPACING - 1.0))
	vm.rafts[other.id] = other
	check(server.handle_summon_raft(me, spot, 0.0)
		== "trop près d'un autre radeau", "pas d'appel collé à un autre radeau")
	other.driver_peer = 4243
	check(server.handle_drive(me, other.id) == "quelqu'un est déjà à la barre",
		"pas de barre sur le radeau d'un autre déjà piloté")
	vm.rafts.erase(other.id)
	# Comme un vrai RPC : reçu hors du pas de physique (image « idle »).
	await process_frame
	server.handle_summon_raft(me, spot, 0.0)
	await _frames(2)
	var spot_float := Vector3(spot.x, Raft.float_height(), spot.z)
	check(raft.global_position.distance_to(spot_float) < 0.01, "rappelé, le radeau saute à sa place (sans glisser)")
	var body_xf: Transform3D = PhysicsServer3D.body_get_state(raft.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM)
	check(body_xf.origin.distance_to(spot_float) < 0.01, "son corps physique aussi")
	# Un passager ne suit pas le radeau rappelé ailleurs (pas de vitesse
	# déduite du saut).
	player.flying = false
	_teleport(player, spot_float + Vector3(0, 1.2, 0))
	await _frames(30)
	check(player.is_on_floor(), "passager debout sur le radeau")
	var passenger_before := player.global_position
	await process_frame
	server.handle_summon_raft(me, spot + Vector3(0, 0, -8), 0.0)
	await _frames(20)
	var passenger_moved := player.global_position - passenger_before
	check(Vector2(passenger_moved.x, passenger_moved.z).length() < 1.0,
		"rappelé ailleurs, le radeau n'emporte pas son passager (%s)" % passenger_moved)
	check(raft.global_position.distance_to(spot_float + Vector3(0, 0, -8)) < 0.01, "le radeau est à sa nouvelle place")
	await _frames(5)
	check(raft.collision_layer != 0, "ses collisions sont rétablies")
	player.flying = true
	_teleport(player, spot + Vector3(0, 4, 5))
	await process_frame
	server.handle_summon_raft(me, spot, 0.0)
	await _frames(3)
	# Un état d'un placement précédent, arrivé en retard, est ignoré.
	var current: Array = vm.rafts[raft.raft_id].state()
	var stale := current.duplicate()
	stale[1] = spot_float + Vector3(0, 0, -8)
	stale[4] = int(current[4]) - 1
	raft.set_state(stale)
	await _frames(10)
	check(raft.global_position.distance_to(spot_float) < 0.01, "état d'un ancien placement ignoré")
	var newer := current.duplicate()
	newer[1] = spot_float + Vector3(0, 0, -2)
	newer[4] = int(current[4]) + 1
	raft.set_state(newer)
	await _frames(1)
	check(raft.global_position.distance_to(spot_float + Vector3(0, 0, -2)) < 0.01, "nouveau placement : le radeau saute")
	raft.set_state(current.duplicate())
	check(raft._placement == int(current[4]) + 1, "et n'accepte plus l'ancien numéro")
	await process_frame
	server.handle_summon_raft(me, spot, 0.0)
	await _frames(3)
	check(raft.global_position.distance_to(spot_float) < 0.01, "rappelé à sa place")
	vm.rafts[raft.raft_id].driver_peer = 4242
	check(server.handle_summon_raft(me, spot, 0.0) == "" and vm.rafts[raft.raft_id].driver_peer == 0,
		"rappeler son radeau retire la barre à celui qui la tenait")

	# Prendre la barre (trop loin, puis à côté).
	_teleport(player, spot + Vector3(0, 4, 9))
	check(server.handle_drive(me, raft.raft_id) == "trop loin du radeau", "barre : trop loin")
	check(server.handle_drive(me, 999) == "radeau inconnu", "barre : radeau inconnu")
	player.flying = false
	_teleport(player, raft.seat_global_position())
	vm.rafts[raft.raft_id].driver_peer = 4242
	check(server.handle_drive(me, raft.raft_id) == "", "on prend la barre (le propriétaire la reprend)")
	check(vm.rafts[raft.raft_id].driver_peer == me, "c'est bien nous qui la tenons")
	await _frames(2)
	check(player.driving_raft == raft, "le joueur sait qu'il tient la barre")
	await process_frame
	check(player.camera_rig.mode == CameraRig.Mode.THIRD and player.camera_rig.camera.current,
		"à la barre : troisième personne")
	await _frames(5)
	var helm_cam := player.camera_rig.camera.global_position - player.head.global_position
	check(helm_cam.length() > WS.THIRD_PERSON_DISTANCE and helm_cam.y > 0.5,
		"à la barre : plus haut et plus loin (%s)" % helm_cam)
	check(server.handle_summon_raft(me, spot, 0.0) != "", "pas d'appel pendant qu'on tient la barre")
	check(not player.arms.visible, "à la barre : pas de bras en vue subjective")
	player.camera_rig.toggle_view()
	await process_frame
	check(player.camera_rig.mode == CameraRig.Mode.FIRST and not player.arms.visible,
		"V à la barre : première personne, bras cachés (les mains sont sur la rame)")
	player.camera_rig.toggle_view()
	await process_frame
	check(player.camera_rig.mode == CameraRig.Mode.THIRD, "V encore : retour à la troisième personne")

	# Naviguer : la touche « avancer » devient une consigne pour le radeau.
	var start: Vector3 = vm.rafts[raft.raft_id].position
	Input.action_press("move_forward")
	# Le Passeur local est assis là où les autres le voient (RemotePlayer :
	# la place du barreur, Raft.seat_global_position), même radeau en marche :
	# à l'image, pas en retard d'un pas de physique ; hanches au-dessus du pont.
	var seat_gap := 0.0
	var hips_ok := true
	# Mesuré après les _process de l'image (ce que l'écran montre), avant le
	# pas de physique suivant.
	var shown := _after_process_probe()
	var until := Engine.get_physics_frames() + 150
	while Engine.get_physics_frames() < until:
		await shown.done
		var seat := raft.seat_global_position()
		seat_gap = maxf(seat_gap, player.avatar.global_position.distance_to(seat))
		hips_ok = hips_ok and (player.avatar.global_transform * player.avatar.joint_transform("hips")).origin.y \
			> raft.global_position.y + WS.RAFT_DECK_HEIGHT
	Input.action_release("move_forward")
	var data: VehicleManager.RaftData = vm.rafts[raft.raft_id]
	check(start.z - data.position.z > 3.0, "le radeau avance vers l'avant (%.1f blocs)" % (start.z - data.position.z))
	# Même sans pas de physique du joueur après celui du radeau (image lente,
	# outil de captures) : placé à l'image, pas au pas de physique.
	player.set_physics_process(false)
	for i in 30:
		vm.set_input(me, 1.0, 0.0, Time.get_ticks_msec())
		await shown.done
		seat_gap = maxf(seat_gap, player.avatar.global_position.distance_to(raft.seat_global_position()))
	player.set_physics_process(true)
	shown.queue_free()
	check(seat_gap < 0.02, "à la barre, radeau en marche : le Passeur local est sur la place du barreur (écart max %.3f)" % seat_gap)
	check(hips_ok, "à la barre : ses hanches restent au-dessus du pont")
	check(absf(data.position.y - Raft.float_height()) < 0.001, "et reste à fleur d'eau")
	# Une fois le radeau arrêté (la décélération prend moins de deux secondes).
	await _frames(150)
	check(raft.global_position.distance_to(data.position) < 0.5, "l'affichage suit le serveur")
	check(player.global_position.distance_to(raft.seat_global_position()) < 0.05, "le barreur reste à sa place")
	Input.action_press("move_left")
	await _frames(40)
	Input.action_release("move_left")
	check(data.yaw > 0.2, "Q fait tourner à gauche (%.2f rad)" % data.yaw)

	# Lâcher la barre.
	server.request_stop_driving.rpc_id(me)
	await _frames(2)
	check(player.driving_raft == null and data.driver_peer == 0, "barre lâchée")
	await process_frame
	check(player.camera_rig.mode == CameraRig.Mode.FIRST and player.camera.current, "barre lâchée : première personne")
	await _frames(int(WS.RAFT_INPUT_TIMEOUT * 60) + 120)
	check(absf(data.speed) < 0.05, "sans barreur, le radeau s'arrête")

	# Un barreur qui s'éloigne lâche la barre.
	_teleport(player, data.position + Vector3(0, 1.2, 0))
	player.camera_rig.set_preferred(CameraRig.Mode.THIRD)
	check(server.handle_drive(me, raft.raft_id) == "", "reprendre la barre")
	await _frames(2)
	check(player.camera_rig.mode == CameraRig.Mode.THIRD, "déjà en troisième personne : on y reste à la barre")
	player.flying = true
	# Côté client, le barreur est collé à sa place : on simule un client
	# qui s'en est éloigné quand même (désynchronisé ou trafiqué).
	player.driving_raft = null
	_teleport(player, data.position + Vector3(0, 4, WS.RAFT_HELM_RELEASE_DISTANCE + 2.0))
	await _frames(3)
	check(data.driver_peer == me, "un peu loin un instant : on garde la barre (retard des positions)")
	await _frames(int(WS.RAFT_HELM_RELEASE_DELAY * 60) + 10)
	check(data.driver_peer == 0 and player.driving_raft == null, "trop loin trop longtemps : barre lâchée")
	check(player.camera_rig.mode == CameraRig.Mode.THIRD and not player.camera_rig.has_reason(CameraRig.REASON_HELM),
		"barre lâchée : retour au mode d'avant (troisième personne)")
	player.camera_rig.set_preferred(CameraRig.Mode.FIRST)
	player.flying = false

	# Pas de bloc posé dans un radeau (il serait bloqué pour de bon).
	var under := Vector3i(floori(data.position.x), WS.SEA_LEVEL, floori(data.position.z))
	check(vm.occupies_block(under) and vm.occupies_block(under + Vector3i.DOWN), "le radeau occupe l'eau sous son pont")
	check(not vm.occupies_block(under + Vector3i.UP), "mais pas le bloc au-dessus")
	check(not vm.occupies_block(under + Vector3i(8, 0, 0)), "ni un bloc à côté")

	# Échouer : la simulation refuse d'entrer sur la terre.
	var beach := RaftDataProbe.new()
	check(beach.run(vm, server.spawn_point), "un radeau poussé vers la terre s'arrête au bord")

	# Passager : debout sur le pont pendant qu'un autre (simulé) barre.
	_teleport(player, data.position + Vector3(0, 1.2, 0))
	await _frames(30)
	check(player.is_on_floor(), "le joueur tient debout sur le pont")
	var before_player := player.global_position
	var before_raft := data.position
	# Il s'assoit sur le pont : il le reste pendant que le radeau avance (chez
	# lui comme sur le serveur).
	player._last_emote_ms = -1
	server.get_player(me).last_emote_ms = -1
	check(player.emote("waystone:sit") == "", "passager : il s'assoit sur le pont")
	await _frames(2)
	var seated_ok := true
	data.driver_peer = 4242
	for i in 90:
		vm.set_input(4242, 1.0, 0.0, Time.get_ticks_msec())
		await physics_frame
		seated_ok = seated_ok and player.avatar.current_loop_emote() == "waystone:sit" \
			and server.get_player(me).emote == "waystone:sit"
	vm.stop_driving(4242)
	await _frames(30)
	check(seated_ok and player.avatar.current_loop_emote() == "waystone:sit"
		and server.get_player(me).emote == "waystone:sit",
		"passager assis sur le radeau qui avance : il le reste (joueur et serveur)")
	player.avatar.stop_emote()
	server.get_player(me).clear_emote()
	var raft_moved := data.position - before_raft
	var player_moved := player.global_position - before_player
	check(raft_moved.length() > 1.0, "le radeau a bougé (%.1f)" % raft_moved.length())
	check(Vector2(player_moved.x, player_moved.z).distance_to(Vector2(raft_moved.x, raft_moved.z)) < 0.6,
		"le passager est emporté avec lui (%s / %s)" % [player_moved, raft_moved])

	# Deux radeaux ne se rentrent pas dedans.
	var saved_rafts := vm.rafts
	vm.rafts = {}
	var target := VehicleManager.RaftData.new()
	target.id = 9001
	target.owner_key = "j_cible"
	target.position = Vector3(spot.x, Raft.float_height(), spot.z - 11.0)
	var mover := VehicleManager.RaftData.new()
	mover.id = 9002
	mover.owner_key = "j_moteur"
	mover.position = Vector3(spot.x, Raft.float_height(), spot.z)
	mover.driver_peer = 4244
	vm.rafts[target.id] = target
	vm.rafts[mover.id] = mover
	for i in 300:
		vm.set_input(4244, 1.0, 0.0, Time.get_ticks_msec())
		vm.step(1.0 / 30.0, Time.get_ticks_msec())
	var gap := mover.position.distance_to(target.position)
	check(gap >= WS.RAFT_MIN_SPACING - 0.01 and spot.z - mover.position.z > 2.0 and mover.speed == 0.0,
		"un radeau s'arrête devant un autre (écart %.2f)" % gap)
	# Coincé entre deux : s'éloigner du plus proche ne permet pas de foncer
	# dans celui de devant.
	vm.rafts.erase(target.id)
	mover.position = Vector3(spot.x, Raft.float_height(), spot.z)
	var behind := VehicleManager.RaftData.new()
	behind.id = 9003
	behind.position = mover.position + Vector3(0, 0, 3.0)
	var ahead := VehicleManager.RaftData.new()
	ahead.id = 9004
	ahead.position = mover.position + Vector3(0, 0, -4.0)
	vm.rafts[behind.id] = behind
	vm.rafts[ahead.id] = ahead
	mover.speed = WS.RAFT_SPEED
	vm.set_input(4244, 1.0, 0.0, Time.get_ticks_msec())
	vm.step(1.0 / 30.0, Time.get_ticks_msec())
	check(mover.position.is_equal_approx(Vector3(spot.x, Raft.float_height(), spot.z)) and mover.speed == 0.0,
		"pas de rapprochement d'un radeau, même si un autre est plus près")
	vm.rafts = saved_rafts

	# Côté client : pas de « prendre la barre » sur le radeau d'un autre déjà piloté.
	var foreign := Raft.new()
	foreign.owner_name = "Quelqu'un"
	foreign.driver_peer = 4245
	check(not player.can_take_helm(foreign), "barre d'un autre radeau piloté : pas proposée")
	foreign.driver_peer = 0
	check(player.can_take_helm(foreign), "radeau libre : barre proposée")
	foreign.owner_name = player.nickname.to_upper()
	foreign.driver_peer = 4245
	check(player.can_take_helm(foreign), "son propre radeau : on peut reprendre la barre")
	foreign.free()

	# Un client (serveur non démarré) ignore ces RPC sans erreur.
	var idle_server := GameServer.new()
	idle_server.request_raft_input(1.0, 0.0)
	idle_server.request_stop_driving()
	check(not idle_server.is_running(), "RPC de radeau ignorés par un serveur arrêté")
	idle_server.free()


## Sonde : un radeau placé dans l'eau la plus proche d'un point de terre, poussé
## vers la terre, doit s'arrêter avant.
class RaftDataProbe:
	const RUN_UP := 8

	func _open_water(vm: VehicleManager, p: Vector3, dir: Vector3) -> bool:
		for k in RUN_UP + 1:
			if not vm.can_float_at(p + dir * k, 0.0):
				return false
		return true

	func run(vm: VehicleManager, land: Vector3) -> bool:
		# Partir de la terre et reculer vers l'eau le long de +Z (puis des autres axes).
		for dir: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT]:
			# Première eau assez large pour s'éloigner du bord de 8 blocs et
			# prendre de l'élan (on passe les mares).
			var p := Vector3(land.x, Raft.float_height(), land.z)
			var found := false
			for i in 600:
				p += dir
				if _open_water(vm, p, dir):
					found = true
					break
			if not found:
				continue
			p += dir * RUN_UP
			var r := VehicleManager.RaftData.new()
			r.id = 9999
			r.position = p
			# Le cap qui pointe vers la terre (direction -dir).
			r.yaw = atan2(dir.x, dir.z)
			r.driver_peer = 4243
			vm.rafts[r.id] = r
			for i in 600:
				vm.set_input(4243, 1.0, 0.0, Time.get_ticks_msec())
				vm.step(1.0 / 30.0, Time.get_ticks_msec())
			var ok := vm.can_float_at(r.position, r.yaw) and r.speed == 0.0 \
				and r.position.distance_to(p) > 2.0
			vm.rafts.erase(r.id)
			return ok
		return false


func _test_solo_raft_reload() -> void:
	var raft_count: int = _game.server.vehicles.rafts.size()
	check(raft_count == 1, "un radeau avant de quitter")
	var pos: Vector3 = _game.server.vehicles.rafts.values()[0].position
	_stop_game()
	await process_frame
	var p2: Player = await _start_game()
	check(p2 != null, "la partie redémarre")
	if p2 == null:
		return
	await _frames(2)
	check(_game.server.vehicles.rafts.size() == 1, "radeau rechargé côté serveur")
	check(_game.rafts.size() == 1, "et affiché")
	if _game.rafts.size() == 1:
		var r: Raft = _game.rafts.values()[0]
		check(r.global_position.distance_to(pos) < 0.01, "à la même place")
		check(r.driver_peer == 0, "sans barreur")


func _test_base_rules() -> void:
	var t := Vector3i(100, 70, 100)
	var h := WS.BASE_ZONE_HALF
	check(BaseZone.contains(t, 100 + h, 100 - h) and not BaseZone.contains(t, 101 + h, 100),
		"zone : carré de %d blocs centré sur le totem" % (2 * h + 1))
	check(BaseZone.overlaps(t, t + Vector3i(2 * h, 0, 0)) and not BaseZone.overlaps(t, t + Vector3i(2 * h + 1, 0, 0)),
		"zones : chevauchement détecté au bloc près")
	check(BaseZone.rect(t).size == Vector2i(2 * h + 1, 2 * h + 1), "zone : rectangle pour la carte")
	check(BaseZone.clean_name("  Mon\tport  ") == "Monport", "nom de base nettoyé")
	check(BaseZone.clean_name("x".repeat(100)).length() == WS.BASE_NAME_MAX_LENGTH, "nom de base tronqué")
	check(BaseZone.clean_name("   ") == "", "nom vide refusé")
	var t_name := Time.get_ticks_msec()
	var huge := BaseZone.clean_name(" " + "y".repeat(2_000_000))
	check(huge.length() == WS.BASE_NAME_MAX_LENGTH and Time.get_ticks_msec() - t_name < 200,
		"nom démesuré : tronqué sans tout lire (%d ms)" % (Time.get_ticks_msec() - t_name))
	var d_spawn := WS.BASE_ZONE_HALF + WS.BASE_SPAWN_CLEARANCE
	check(BaseZone.too_close_to_spawn(Vector3i(100 + d_spawn, 70, 100), Vector2i(100, 100))
		and not BaseZone.too_close_to_spawn(Vector3i(100 + d_spawn + 1, 70, 100), Vector2i(100, 100))
		and not BaseZone.too_close_to_spawn(Vector3i(100, 70, 100 - d_spawn - 1), Vector2i(100, 100)),
		"marge autour du point d'apparition, au bloc près")

	var proof := PlayerToken.proof("jeton-alice-123", "monde")
	var alice := ServerPlayer.new(10, "Alice", proof)
	var bob := ServerPlayer.new(11, "Bob", PlayerToken.proof("jeton-bob-12345", "monde"))
	var bm := BaseManager.new()
	check(bm.creation_refusal(alice, t) == "", "première base acceptée")
	var a1 := bm.create(alice, t)
	check(a1.name == "Base de Alice" and a1.owner_key == alice.key and a1.totem == t, "nom par défaut")
	check(bm.creation_refusal(alice, t + Vector3i(10, 0, 0)).begins_with("trop près de ta base"),
		"pas deux bases qui se chevauchent (les siennes)")
	check(bm.creation_refusal(bob, t + Vector3i(0, 0, 2 * h)) == "trop près de la base « Base de Alice » (Alice)",
		"ni celle d'un autre (message clair)")
	check(bm.creation_refusal(alice, Vector3i(-5, 70, 5)) == "hors du monde", "pas hors du monde")
	var guarded := BaseManager.new()
	guarded.set_spawn(Vector3(t) + Vector3(0.5, 0, 0.5))
	check(guarded.creation_refusal(alice, t + Vector3i(d_spawn, 0, 0)) == "trop près du point de départ du monde"
		and guarded.creation_refusal(alice, t + Vector3i(d_spawn + 1, 0, 0)) == "",
		"pas de base autour du point de départ du monde")
	check(bm.set_guest(alice, a1.id, "z".repeat(1_000_000), true) == "pseudo invalide", "pseudo démesuré refusé")
	var a2 := bm.create(alice, t + Vector3i(200, 0, 0))
	check(a2.name == "Base de Alice 2" and a2.id != a1.id, "deuxième base numérotée")
	check(bm.base_at(t.x + h, t.z) == a1 and bm.base_at(t.x + h + 1, t.z) == null, "base_at")
	check(bm.base_with_totem(t) == a1 and bm.base_with_totem(t + Vector3i.UP) == null, "base_with_totem")

	# Droits : seuls le propriétaire et ses invités construisent dans la zone.
	var inside := t + Vector3i(5, -3, -5)
	check(bm.build_refusal(alice.key, inside) == "", "le propriétaire construit chez lui")
	check(bm.build_refusal(bob.key, inside) == "zone de la base « Base de Alice » (Alice)", "un autre non")
	check(bm.build_refusal(bob.key, Vector3i(500, 70, 500)) == "", "hors des zones : libre")
	check(bm.set_guest(bob, a1.id, "Bob", true) == "seul le propriétaire choisit les invités", "Bob ne s'invite pas")
	check(bm.set_guest(alice, a1.id, "bob", true) == "", "Alice invite Bob")
	check(bm.build_refusal(bob.key, inside) == "" and a1.is_member(bob.key), "l'invité construit")
	check(bm.build_refusal(bob.key, a2.totem) != "", "mais seulement dans la base où il est invité")
	check(bm.set_guest(alice, a1.id, "BOB", true).ends_with("déjà invité"), "pas deux fois (sans tenir compte des majuscules)")
	check(bm.set_guest(alice, a1.id, "Alice", true) == "c'est ta base", "pas soi-même")
	check(bm.set_guest(alice, a1.id, "!", true) == "pseudo invalide", "pseudo invalide")
	check(bm.set_guest(alice, 999, "Léa", true) == "base inconnue", "base inconnue")
	check(bm.rename(bob, a1.id, "Chez Bob") == "seul le propriétaire peut la renommer", "Bob ne renomme pas")
	check(bm.rename(alice, a1.id, "  Le Port ") == "" and a1.name == "Le Port", "Alice renomme")
	check(bm.rename(alice, a1.id, " ") == "nom vide", "pas de nom vide")
	for i in WS.BASE_MAX_GUESTS - 1:
		bm.set_guest(alice, a1.id, "Invite %d" % i, true)
	check(bm.set_guest(alice, a1.id, "Encore un", true).ends_with("invités au plus"), "nombre d'invités limité")

	# Sauvegarde et rechargement.
	var reloaded := BaseManager.new()
	reloaded.load_save(JSON.parse_string(JSON.stringify(bm.to_save())))
	var r1 := reloaded.get_base(a1.id)
	check(reloaded.bases.size() == 2 and r1 != null and r1.name == "Le Port" and r1.totem == t
		and r1.is_member(bob.key) and r1.guests[bob.key] == "bob", "bases relues de bases.json")
	var r3 := reloaded.create(bob, Vector3i(900, 70, 900))
	check(r3.id > a2.id, "les numéros de base reprennent après le rechargement")
	reloaded.load_save([{"id": 0, "owner_key": "j_x", "totem": [1, 2, 3]}, {"id": 5, "totem": [1, 2]}, "n'importe quoi"])
	check(reloaded.bases.is_empty(), "entrées invalides de bases.json ignorées")
	reloaded.load_save(JSON.parse_string(JSON.stringify(bm.to_save()["bases"])))
	check(reloaded.bases.size() == 2, "ancien format de bases.json (liste seule) relu")
	reloaded.load_save(null)
	check(reloaded.bases.is_empty(), "bases.json absent ou illisible : aucune base")
	# Un numéro de base retirée ne resert jamais, même après rechargement.
	var counter := BaseManager.new()
	counter.create(alice, Vector3i(100, 70, 100))
	var last := counter.create(alice, Vector3i(300, 70, 100))
	counter.remove(last.id)
	var counter2 := BaseManager.new()
	counter2.load_save(JSON.parse_string(JSON.stringify(counter.to_save())))
	check(counter2.create(bob, Vector3i(500, 70, 100)).id > last.id, "numéro d'une base retirée pas réutilisé")
	check(bm.set_guest(alice, a1.id, "bob", false) == "" and not a1.is_member(bob.key), "retirer un invité")
	check(bm.set_guest(alice, a1.id, "bob", false).ends_with("n'est pas invité"), "pas deux fois")

	# Limite douce du nombre de bases.
	var many := BaseManager.new()
	for i in WS.BASE_MAX_PER_PLAYER:
		many.create(alice, Vector3i(50 + i * 40, 70, 50))
	check(many.creation_refusal(alice, Vector3i(50, 70, 1500)).begins_with("tu as déjà"), "nombre de bases limité")
	check(many.creation_refusal(bob, Vector3i(50, 70, 1500)) == "", "par joueur")

	# Point de réapparition sauvegardé avec le joueur.
	alice.home_base = a1.id
	var copy := ServerPlayer.new(10, "Alice", proof)
	copy.load_dict(JSON.parse_string(JSON.stringify(alice.to_dict())))
	check(copy.home_base == a1.id, "base de réapparition sauvegardée avec le joueur")

	# Totem : posé sans inventaire, jamais ramassé.
	check(Blocks.is_unlimited(Blocks.TOTEM) and not Blocks.is_placeable(Blocks.TOTEM)
		and Hotbar.DEFAULT[Hotbar.TOTEM_SLOT] == Blocks.TOTEM, "le totem est dans la barre, sans compter")
	check(not Inventory.new().can_add(Blocks.TOTEM), "on ne ramasse pas de totem")


func _test_map_image() -> void:
	var shape := WorldShape.new(TEST_SEED)
	var img := MapView.build_image(shape)
	var n := WS.WORLD_SIZE / WS.MAP_SCALE
	check(img.get_width() == n and img.get_height() == n, "carte : %d × %d pixels" % [n, n])
	var corner := img.get_pixel(0, 0)
	check(corner.b > corner.r and corner.b > corner.g, "carte : océan bleu au bord")
	var s := shape.find_spawn_point()
	var land := img.get_pixel(int(s.x) / WS.MAP_SCALE, int(s.z) / WS.MAP_SCALE)
	check(not (land.b > land.r and land.b > land.g), "carte : terre au point d'apparition")
	check(MapView.build_image(shape).get_data() == img.get_data(), "carte : même seed, même image")
	# Teinte des biomes : la forêt est plus verte et plus sombre que la plaine.
	var forest := MapView.land_color(Biomes.FOREST, Blocks.GRASS)
	var plains := MapView.land_color(Biomes.PLAINS, Blocks.GRASS)
	check(forest.get_luminance() < plains.get_luminance(), "carte : forêt plus sombre que la plaine")
	check(forest.g / (forest.r + forest.g + forest.b) > plains.g / (plains.r + plains.g + plains.b),
		"carte : forêt plus verte que la plaine")
	# Sur l'image même : un pixel de forêt et un de plaine (terrain plat autour).
	var px := {}
	for z in range(1, n):
		for x in range(1, n):
			var col := shape.column(x * WS.MAP_SCALE, z * WS.MAP_SCALE)
			if (col.y == Biomes.FOREST or col.y == Biomes.PLAINS) and col.z == Blocks.GRASS and not px.has(col.y) \
					and shape.surface_height((x - 1) * WS.MAP_SCALE, z * WS.MAP_SCALE) == col.x:
				px[col.y] = img.get_pixel(x, z)
	check(px.size() == 2 and px[Biomes.FOREST].is_equal_approx(Color(forest.to_html(false)))
		and px[Biomes.PLAINS].is_equal_approx(Color(plains.to_html(false))), "carte : pixels teintés par biome")
	var legend := MapView.legend_entries()
	check(legend.size() == 5, "carte : légende de 5 biomes")
	check(legend[0]["text"] == "Forêt — bois" and legend[2]["text"] == "Marais — mousse luisante", "carte : textes de légende")
	# La légende ne cache pas la carte quand l'écran a de la marge ; sinon elle
	# passe dans le coin bas droit, sur un fond.
	var view := MapView.new()
	var font := ThemeDB.fallback_font
	view.size = Vector2(1280, 720)
	var r := view.map_rect()
	var box := view.legend_rect(font, r, legend)
	check(not box.intersects(r) and box.end.x <= view.size.x and box.end.y <= r.end.y + 0.01,
		"carte : légende dans la marge, hors de l'image")
	view.size = Vector2(720, 720)
	r = view.map_rect()
	box = view.legend_rect(font, r, legend)
	check(r.encloses(box) and is_equal_approx(box.end.x, r.end.x) and is_equal_approx(box.end.y, r.end.y),
		"carte : écran étroit, légende dans le coin bas droit")
	view.free()


# --- Pierres de chemin à l'écran (jalon 9, étape 5) ---------------------------------------

## Pierres d'un monde pour les tests de l'écran : 6 pierres (une par contrée
## terrestre, plus un îlot), dont une trouvée par Tom (marais), une rallumée
## par Léa (forêt), une rallumée par Tom (plaine) ; la Mère posée. Copie du
## client (comme reçue du serveur).
func _screen_waystones() -> Waystones:
	var stone := func(region: String, biome: String, pos: Array, offering: String, amount: int) -> Dictionary:
		return {"pos": pos, "biome": biome, "region": region, "offering": offering, "amount": amount}
	var d := {"stones": {
		"waystone:stone.3_5": stone.call("waystone:marsh", "waystone:marsh", [842, 71, 1360], "waystone:clay", 6),
		"waystone:stone.4_4": stone.call("waystone:forest", "waystone:forest", [1184, 67, 1120], "waystone:sand", 5),
		"waystone:stone.2_2": stone.call("waystone:plains", "waystone:plains", [600, 66, 610], "waystone:log", 5),
		"waystone:stone.5_3": stone.call("waystone:beach", "waystone:beach", [1320, 64, 912], "waystone:glowmoss", 4),
		"waystone:stone.6_6": stone.call("waystone:mountains", "waystone:mountains", [1600, 98, 1650], "waystone:clay", 5),
		"waystone:stone.1_7": stone.call("waystone:islets", "waystone:beach", [300, 64, 1800], "waystone:coal_ore", 4),
	}, "mother": {"pos": [1018, 68, 1041], "ground": 67}}
	var ws := Waystones.from_save(d)
	var marsh: Waystones.Stone = ws.stones["waystone:stone.3_5"]
	marsh.found = true
	marsh.found_by = "Tom"
	marsh.found_day = 3
	var forest: Waystones.Stone = ws.stones["waystone:stone.4_4"]
	forest.found = true
	forest.found_by = "Léa"
	forest.found_day = 4
	forest.lit = true
	forest.lit_by = "Léa"
	forest.lit_day = 5
	forest.fragment = "waystone:fragment.01"
	var plains: Waystones.Stone = ws.stones["waystone:stone.2_2"]
	plains.found = true
	plains.found_by = "Tom"
	plains.found_day = 6
	plains.lit = true
	plains.lit_by = "Tom"
	plains.lit_day = 6
	plains.fragment = "waystone:fragment.02"
	var beach: Waystones.Stone = ws.stones["waystone:stone.5_3"]
	beach.revealed = true
	beach.zone = Vector2(1290.0, 940.0)
	return Waystones.from_network(ws.to_network())


func _test_journal_stones_tab() -> void:
	var ws := _screen_waystones()
	var tab := JournalPanel.Tab.STONES
	check(JournalPanel.TAB_NAMES[tab] == "Pierres" and JournalPanel.TAB_CATEGORIES[tab] == Journal.PIERRES
		and JournalPanel.TAB_NAMES[JournalPanel.Tab.TRAVELS] == "Voyages" and JournalPanel.TAB_NAMES.size() == 5
		and JournalPanel.TAB_COLOR_KEYS.size() == 5, "cinquième onglet « Pierres », entre Savoir-faire et Voyages")
	# Monde sans pierres : rien à remplir.
	check(JournalPanel.page_entries(tab, Journal.new(), false).is_empty()
		and JournalPanel.page_entries(tab, Journal.new(), false, Waystones.from_network(null)).is_empty(),
		"monde sans pierres : onglet vide")
	# Carnet vide, monde avec pierres : la Mère au crayon, une page au crayon
	# par contrée terrestre qui a une pierre, un fragment au crayon.
	var empty := JournalPanel.page_entries(tab, Journal.new(), false, ws)
	var keys: Array = empty.map(func(e: Dictionary) -> String: return e["key"])
	var hints := PackedStringArray()
	for e in empty:
		check(not e["noted"], "carnet vide : %s au crayon" % e["key"])
		hints.append(JournalPanel.entry_hint(e))
	check(keys[0] == WS.MOTHER_KEY and empty[0]["group"] == "" and keys.slice(1, 6) == WS.JOURNAL_LAND_REGIONS
		and empty[empty.size() - 1]["group"] == JournalPanel.GROUP_FRAGMENTS and empty.size() == 7,
		"la Mère, cinq contrées, un fragment (%s)" % [keys])
	check(hints[1] == "Quelque part en forêt, une pierre dort." and hints[2] == "Quelque part dans les plaines, une pierre dort."
		and hints[5] == "Quelque part sur les plages, une pierre dort."
		and hints[0] == CarnetContent.hint_of(Journal.PIERRES, WS.MOTHER_KEY), "pages au crayon : %s" % [hints])
	var digits := RegEx.create_from_string("[0-9%/]")
	check(digits.search("\n".join(hints)) == null, "jamais le nombre de pierres du monde")
	# Le carnet de Léa : la Mère, la pierre du marais (trouvée d'abord par
	# Tom), celle de la forêt (rallumée par elle), un fragment.
	var j := Journal.new()
	j.note(Journal.PIERRES, WS.MOTHER_KEY, {"day": 1})
	j.note(Journal.PIERRES, "waystone:stone.3_5", {"day": 4})
	j.note(Journal.PIERRES, "waystone:stone.4_4", {"day": 4})
	j.note(Journal.PIERRES, "waystone:stone.1_7", {"day": 2})
	j.note(Journal.FRAGMENTS, "waystone:fragment.01", {"day": 5, Journal.ENTRY_STONE: "waystone:stone.4_4"})
	j.note(Journal.SAVOIR_FAIRE, Journal.RELIGHT_STONE, {"day": 5})
	var full := JournalPanel.page_entries(tab, j, false, ws)
	var groups := PackedStringArray()
	var fkeys := PackedStringArray()
	for e in full:
		fkeys.append(e["key"])
		if groups.is_empty() or groups[groups.size() - 1] != e["group"]:
			groups.append(e["group"])
	check(fkeys == PackedStringArray([WS.MOTHER_KEY, "waystone:stone.4_4", "waystone:plains", "waystone:stone.3_5",
		"waystone:mountains", "waystone:beach", "waystone:stone.1_7", "waystone:fragment.01"]),
		"Mère, pierres par contrée (crayon pour les autres), îlots, fragment (%s)" % [fkeys])
	check(groups == PackedStringArray(["", "Forêt", "Plaine", "Marais", "Montagne", "Plage", "Îlots", JournalPanel.GROUP_FRAGMENTS]),
		"intertitres : %s" % [groups])
	check(JournalPanel.entry_name(Journal.PIERRES, "waystone:stone.3_5", ws) == "Pierre de chemin du marais"
		and JournalPanel.entry_name(Journal.PIERRES, "waystone:stone.9_9", ws) == "Pierre de chemin lointaine"
		and JournalPanel.entry_name(Journal.PIERRES, WS.MOTHER_KEY, ws) == "La Pierre-Mère", "noms remplis")
	check(JournalPanel.stone_mark_kind("waystone:stone.4_4", ws) == JournalMark.Kind.DIAMOND_LIT
		and JournalPanel.stone_mark_kind("waystone:stone.3_5", ws) == JournalMark.Kind.DIAMOND
		and JournalPanel.stone_mark_kind("waystone:stone.9_9", null) == JournalMark.Kind.DIAMOND
		and JournalPanel.stone_mark_kind(WS.MOTHER_KEY, ws) == JournalMark.Kind.STAR, "symboles : losange vide, plein, étoile")
	var asleep := JournalPanel.entry_text(Journal.PIERRES, "waystone:stone.3_5", ws)
	var lit := JournalPanel.entry_text(Journal.PIERRES, "waystone:stone.4_4", ws)
	check("6 × Argile" in asleep and "dans les plaines" in asleep and lit.begins_with("Rallumée par Léa, le jour 5")
		and JournalPanel.entry_text(Journal.PIERRES, "waystone:stone.9_9", ws) == "",
		"texte : endormie « %s », rallumée « %s »" % [asleep, lit])
	var lines := JournalPanel.stone_detail_lines("waystone:stone.4_4", j, ws, 4)
	check(lines == PackedStringArray(["Elle brûle de nouveau.", "Elle garde un fragment : « La pierre t'a reconnu ».",
		"Trouvée pour la première fois : jour 4."]), "détail d'une pierre rallumée : %s" % [lines])
	# La Mère : en mots, les cinq contrées nommées, jamais un compte.
	var status := ws.mother_status()
	check(status == "Elle attend encore — Brûlent : forêt, plaine. Dorment : marais, montagne, plage."
		and RegEx.create_from_string("[0-9]").search(status) == null, "la Mère : « %s »" % status)
	var mother_lines := JournalPanel.stone_detail_lines(WS.MOTHER_KEY, j, ws, 1)
	check(mother_lines[0] == status and mother_lines[1] == "Vue pour la première fois : jour 1.", "détail de la Mère : %s" % [mother_lines])
	var quiet := Waystones.from_network({"stones": [], "mother": {"pos": Vector3i(1, 2, 3)}})
	check(quiet.mother_status() == "Elle attend encore — Dorment : forêt, plaine, marais, montagne, plage."
		and Waystones.from_network(null).mother_status() == "", "aucune ne brûle ; sans Mère : rien")
	var quiet_keys: Array = JournalPanel.page_entries(tab, Journal.new(), false, quiet).map(
		func(e: Dictionary) -> String: return e["key"])
	check(quiet_keys == [WS.MOTHER_KEY], "une Mère sans pierres : elle seule, ni contrée ni fragment au crayon (%s)" % [quiet_keys])
	# « Trouvée d'abord par » (pierres), « Lu d'abord par » (fragments).
	var disc := Discoveries.new()
	disc.claim(Journal.PIERRES, "waystone:stone.3_5", "Tom", 3)
	disc.claim(Journal.FRAGMENTS, "waystone:fragment.01", "Léa", 5)
	check(JournalPanel.discovery_line(disc, Journal.PIERRES, "waystone:stone.3_5", "Léa", false) == "Trouvée d'abord par Tom, jour 3."
		and JournalPanel.discovery_line(disc, Journal.FRAGMENTS, "waystone:fragment.01", "Léa", true)
			== "Tu es le premier Passeur à l'avoir lu.", "trouvée, lu : au féminin, au masculin")
	check(JournalPanel.fragment_read_text(j.entry_of(Journal.FRAGMENTS, "waystone:fragment.01"), 5, ws)
		== "Lu le jour 5, sur la pierre de chemin de la forêt.", "fragment : où on l'a lu")
	# Page d'une contrée : l'état de ses pierres, sans nombre.
	check(JournalPanel.region_stone_text("waystone:marsh", j, ws) == "Pierre de chemin : endormie."
		and JournalPanel.region_stone_text("waystone:forest", j, ws) == "Pierre de chemin : rallumée."
		and JournalPanel.region_stone_text("waystone:plains", j, ws) == "", "contrée : « Pierre de chemin : endormie. »")
	# Journal daté : le rallumage par soi, calculé, après les pierres et avant
	# les fragments ; celui d'un autre, non.
	var log := JournalPanel.dated_log_texts(j, ws, "léa")
	check(log[0]["day"] == "Jour 5" and log[0]["lines"][0] == CarnetContent.log_of(Journal.SAVOIR_FAIRE, Journal.RELIGHT_STONE)
		and log[0]["lines"][1] == "Rallumé la pierre de chemin de la forêt."
		and str(log[0]["lines"][2]).begins_with("Lu un fragment gravé"), "jour 5 : %s" % [log[0]])
	var all_lines := ""
	for d in log:
		all_lines += "\n".join(d["lines"]) + "\n"
	check(not "Rallumé la pierre de chemin de la plaine" in all_lines, "le rallumage d'un autre n'est pas dans mon journal")
	var tom := Journal.new()
	tom.note(Journal.PIERRES, "waystone:stone.2_2", {"day": 2})
	var tom_log := JournalPanel.dated_log_texts(tom, ws, "Tom")
	check(tom_log.size() == 2 and tom_log[0]["day"] == "Jour 6" and tom_log[0]["lines"] == PackedStringArray(
		["Rallumé la pierre de chemin de la plaine."]), "un jour de rallumage sans autre entrée : ajouté (%s)" % [tom_log])
	# Le panneau : construit sans erreur (vide, plein, pierres d'un autre monde),
	# aucun total ni pourcentage.
	var panel := JournalPanel.new()
	root.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.size = Vector2(1280, 720)
	panel.setup(Journal.new(), disc, func() -> bool: return false, Vector3(1024, 70, 1024), "Léa")
	panel.open_journal()
	panel.select_tab(tab)
	check(JournalPanel.NO_STONES_TEXT in "\n".join(panel.get_list_texts()), "sans pierres : « %s »" % JournalPanel.NO_STONES_TEXT)
	panel.waystones = ws
	panel.select_tab(tab)
	var texts := "\n".join(panel.get_texts())
	check("……  « Quelque part dans le marais, une pierre dort. »" in texts and "La Pierre-Mère" not in texts,
		"carnet vide : pages au crayon")
	panel.journal = j
	var all_texts := PackedStringArray()
	panel.select_tab(tab)
	for i in panel.entry_count():
		panel.select_entry(i)
		all_texts.append_array(panel.get_texts())
	var joined := "\n".join(all_texts)
	check("La Pierre-Mère" in joined and "Brûlent : forêt, plaine." in joined and "Trouvée d'abord par Tom, jour 3." in joined
		and "Pierre de chemin de la forêt" in joined and "La pierre t'a reconnu" in joined and "Îlots" in joined,
		"carnet de Léa : Mère, pierres, fragment")
	check(not "%" in joined and not "/" in joined and not " sur 5" in joined and not "30" in joined, "aucun total ni pourcentage")
	# Un autre onglet s'ouvre en haut : la ligne au crayon d'une contrée porte
	# la clé de la contrée, mais l'entrée choisie dans Contrées ne la suit pas.
	var travel := Journal.new()
	travel.note(Journal.CONTREES, "waystone:forest", {"day": 1, "at": [1100, 1024]})
	travel.note(Journal.CONTREES, "waystone:beach", {"day": 2, "at": [1300, 912]})
	panel.journal = travel
	panel.select_tab(JournalPanel.Tab.REGIONS)
	check(panel.selected == 0 and panel.selected_key() == "waystone:forest", "Contrées : la forêt en tête")
	panel.select_tab(tab)
	check(panel.selected == 0 and panel.selected_key() == WS.MOTHER_KEY,
		"depuis Contrées (forêt choisie) : Pierres s'ouvre sur la Mère (%d, %s)" % [panel.selected, panel.selected_key()])
	var beach_row := -1
	for i in panel.entry_count():
		panel.select_entry(i)
		if panel.selected_key() == "waystone:beach":
			beach_row = i
			break
	panel.refresh()
	check(beach_row > 0 and panel.selected == beach_row and panel.selected_key() == "waystone:beach",
		"carnet mis à jour : la ligne au crayon choisie le reste")
	panel.select_tab(JournalPanel.Tab.REGIONS)
	check(panel.selected == 0 and panel.selected_key() == "waystone:forest",
		"depuis Pierres (plage au crayon choisie) : Contrées s'ouvre en haut")
	var other := Journal.new()
	other.note(Journal.PIERRES, "waystone:stone.77_77", {"day": 1})
	other.note(Journal.PIERRES, "monpack:stone.1_1", {"day": 1})
	other.note(Journal.FRAGMENTS, "waystone:fragment.99", {"day": 1})
	panel.journal = other
	panel.select_tab(tab)
	var other_texts := PackedStringArray()
	for i in panel.entry_count():
		panel.select_entry(i)
		other_texts.append_array(panel.get_texts())
	check("Pierre de chemin lointaine" in "\n".join(other_texts) and JournalPanel.GROUP_ELSEWHERE in "\n".join(other_texts)
		and not "monpack" in "\n".join(other_texts), "pierre d'un autre monde : « lointaine », sous « Ailleurs »")
	panel.close_journal()
	panel.free()


func _test_waystone_pistes() -> void:
	var ws := _screen_waystones()
	var none := Waystones.from_network({"stones": [], "mother": null})
	var all := CarnetContent.pistes()
	var keys_of := func(list: Array) -> Array: return list.map(func(p: Dictionary) -> String: return p["key"])
	check("waystone:piste.waystones" in keys_of.call(Hud.pistes_for_world(all, ws))
		and not "waystone:piste.waystones" in keys_of.call(Hud.pistes_for_world(all, none))
		and not "waystone:piste.waystones" in keys_of.call(Hud.pistes_for_world(all, null))
		and Hud.pistes_for_world(all, none).size() == all.size() - 1, "monde sans pierres : la piste des pierres est sautée")
	var j := Journal.new()
	for cat_key: Array in [[Journal.MATIERES, "waystone:log"], [Journal.MATIERES, "waystone:sand"],
			[Journal.SAVOIR_FAIRE, "waystone:planks"], [Journal.SAVOIR_FAIRE, "waystone:workbench"],
			[Journal.SAVOIR_FAIRE, Journal.FOUND_BASE], [Journal.SAVOIR_FAIRE, Journal.SUMMON_RAFT],
			[Journal.SAVOIR_FAIRE, Journal.TAKE_HELM], [Journal.SAVOIR_FAIRE, Journal.LIGHT_NIGHT]]:
		j.note(cat_key[0], cat_key[1])
	check(Journal.next_piste(j, 0.4, Hud.pistes_for_world(all, ws)).get("key") == "waystone:piste.waystones"
		and Journal.next_piste(j, 0.4, Hud.pistes_for_world(all, none)).get("key") == "waystone:piste.journal",
		"avec des pierres : la piste des pierres ; sans : celle du carnet")
	# Une Mère reçue mais aucune pierre (places toutes sautées) : la piste
	# des pierres ne pourrait jamais être faite, elle est sautée aussi.
	var mother_only := Waystones.from_network({"stones": [], "mother": {"pos": null}})
	check(mother_only.has_any() and not "waystone:piste.waystones" in keys_of.call(Hud.pistes_for_world(all, mother_only))
		and Journal.next_piste(j, 0.4, Hud.pistes_for_world(all, mother_only)).get("key") == "waystone:piste.journal",
		"une Mère sans pierres : la piste des pierres est sautée, celle du carnet vient")
	# Annonce aux anciens : pistes finies, aucune pierre de chemin au carnet,
	# un monde avec des pierres.
	var vet := Journal.new()
	vet.pistes_done = true
	check(Hud.veteran_notice_due(vet, ws) and not Hud.veteran_notice_due(vet, none) and not Hud.veteran_notice_due(vet, null)
		and not Hud.veteran_notice_due(vet, mother_only)
		and not Hud.veteran_notice_due(Journal.new(), ws) and not Hud.veteran_notice_due(null, ws), "ancien, monde avec pierres")
	vet.note(Journal.PIERRES, WS.MOTHER_KEY)
	check(Hud.veteran_notice_due(vet, ws), "la Pierre-Mère seule : l'annonce quand même")
	vet.note(Journal.PIERRES, "waystone:stone.3_5")
	check(not Hud.veteran_notice_due(vet, ws), "déjà une pierre au carnet : jamais")
	check(KeyLabels.placeholders(Hud.VETERAN_NOTICE_TEXT) == PackedStringArray(["toggle_map"])
		and WS.VETERAN_NOTICE_DELAY > 0.0, "l'annonce cite la touche de la carte")


func _test_map_waystones() -> void:
	# 0 pierre : rien ; monde sans état : rien, pas de légende des pierres.
	check(MapView.waystone_layer(null).is_empty() and MapView.waystone_layer(Waystones.from_network(null)).is_empty(),
		"sans pierres : rien sur la carte")
	check(MapView.legend_entries().size() == 5 and MapView.legend_entries(true).size() == 5 + MapView.LEGEND_STONES.size(),
		"légende : les biomes, puis les symboles des pierres")
	var symbols: Array = MapView.legend_entries(true).slice(5).map(func(e: Dictionary) -> String: return e["symbol"])
	check(symbols == [MapView.LAYER_STONE, MapView.LAYER_STONE_LIT, MapView.LAYER_MOTHER, MapView.LAYER_ZONE],
		"légende : losange, losange plein, étoile, zone tramée")
	# 1 pierre, seulement révélée : sa zone, jamais la pierre ; la Mère.
	var one := Waystones.from_network({"stones": [{"key": "waystone:stone.3_5", "pos": Vector3i(842, 71, 1360),
		"region": "waystone:marsh", "biome": "waystone:marsh", "offering": Blocks.CLAY, "amount": 6,
		"zone": Vector2(870.0, 1330.0), "revealed": true}], "mother": {"pos": Vector3i(1018, 68, 1041)}})
	var layer := MapView.waystone_layer(one)
	check(layer.size() == 2 and layer[0]["kind"] == MapView.LAYER_ZONE and is_equal_approx(layer[0]["x"], 870.0)
		and is_equal_approx(layer[0]["z"], 1330.0) and layer[1]["kind"] == MapView.LAYER_MOTHER,
		"une pierre révélée : sa zone (centre de la zone, pas la pierre), et la Mère (%s)" % [layer])
	check(MapView.hover_text(layer[0], one) == "" and MapView.hover_text(layer[1], one) == "La Pierre-Mère — attend encore",
		"survol : la zone n'a pas de nom ; la Mère attend")
	(one.stones["waystone:stone.3_5"] as Waystones.Stone).revealed = false
	check(MapView.waystone_layer(one).size() == 1, "ni révélée ni trouvée : rien (seulement la Mère)")
	one.mother.placed = false
	check(MapView.waystone_layer(one).is_empty(), "Mère sans bloc : pas d'étoile")
	# Le monde de l'écran : zones, losanges vides et pleins, étoile.
	var ws := _screen_waystones()
	layer = MapView.waystone_layer(ws)
	var kinds := {}
	for e in layer:
		kinds[e["kind"]] = (kinds.get(e["kind"], []) as Array) + [e["key"]]
	check(kinds[MapView.LAYER_ZONE] == ["waystone:stone.5_3"] and kinds[MapView.LAYER_STONE] == ["waystone:stone.3_5"]
		and kinds[MapView.LAYER_STONE_LIT] == ["waystone:stone.2_2", "waystone:stone.4_4"]
		and kinds[MapView.LAYER_MOTHER] == [WS.MOTHER_KEY] and layer[0]["kind"] == MapView.LAYER_ZONE,
		"zones dessous, puis losanges, puis l'étoile (%s)" % [kinds])
	var by_key := {}
	for e in layer:
		by_key[e["key"]] = e
	check(MapView.hover_text(by_key["waystone:stone.4_4"], ws) == "Pierre de chemin de la forêt — rallumée par Léa, jour 5"
		and MapView.hover_text(by_key["waystone:stone.3_5"], ws) == "Pierre de chemin du marais — attend 6 × Argile",
		"survol : « %s »" % MapView.hover_text(by_key["waystone:stone.3_5"], ws))
	ws.mother.lit = true
	ws.mother.lit_day = 30
	check(MapView.waystone_layer(ws).back()["kind"] == MapView.LAYER_MOTHER_LIT
		and MapView.hover_text(MapView.waystone_layer(ws).back(), ws) == "La Pierre-Mère — embrasée, jour 30", "Mère embrasée : étoile pleine")
	# 31 pierres (une contrée de plus que le monde de test) : seules les
	# révélées (ni trouvées ni rallumées) ont une zone, la liste est entière.
	var list: Array = []
	for i in 31:
		var e := {"key": "waystone:stone.%d_%d" % [i % 8, i / 8], "pos": Vector3i(64 + i * 60, 70, 100 + (i % 7) * 250),
			"region": "waystone:plains", "biome": "waystone:plains", "offering": Blocks.LOG, "amount": 5,
			"zone": Vector2(80 + i * 60, 120 + (i % 7) * 250), "revealed": i % 3 == 0, "found": i % 5 == 0, "lit": i % 10 == 0}
		list.append(e)
	var many := Waystones.from_network({"stones": list, "mother": {"pos": Vector3i(1018, 68, 1041)}})
	layer = MapView.waystone_layer(many)
	var zones := 0
	var marks := 0
	var zone_ok := true
	for e in layer:
		if e["kind"] == MapView.LAYER_ZONE:
			zones += 1
			var s: Waystones.Stone = many.stones[e["key"]]
			zone_ok = zone_ok and s.revealed and not s.found and not s.lit
		elif e["kind"] != MapView.LAYER_MOTHER:
			marks += 1
	var want_zones := 0
	var want_marks := 0
	for i in 31:
		if i % 5 == 0 or i % 10 == 0:
			want_marks += 1
		elif i % 3 == 0:
			want_zones += 1
	check(many.stones.size() == 31 and zone_ok and zones == want_zones and marks == want_marks
		and layer.size() == want_zones + want_marks + 1, "31 pierres : %d zones, %d losanges, la Mère" % [zones, marks])
	# Dessin sans erreur (Control hors écran) ; survol épinglé.
	var view := MapView.new()
	root.add_child(view)
	view.set_anchors_preset(Control.PRESET_TOP_LEFT) # sans affichage, la fenêtre fait 64 px
	view.size = Vector2(1280, 720)
	view.pinned_hover = "waystone:stone.3_5"
	check(view.hovered_entry(MapView.waystone_layer(_screen_waystones()))["key"] == "waystone:stone.3_5", "survol épinglé")
	view.pinned_hover = WS.MOTHER_KEY
	check(view.hovered_entry([{"kind": MapView.LAYER_ZONE, "key": WS.MOTHER_KEY, "x": 1.0, "z": 1.0}]).is_empty(),
		"une zone ne se survole pas")
	view.pinned_hover = ""
	# Sous la souris : nommée, mais pas tant qu'elle n'a pas bougé depuis
	# l'ouverture (libérée au milieu de l'écran, sur la Mère).
	var mouse := view.get_local_mouse_position()
	var mr := view.map_rect()
	var under := (mouse - mr.position) / mr.size * float(WS.WORLD_SIZE)
	var at_mouse: Array[Dictionary] = [{"kind": MapView.LAYER_MOTHER, "key": WS.MOTHER_KEY, "x": under.x, "z": under.y}]
	view.visible = false
	view.visible = true
	check(view.hovered_entry(at_mouse).is_empty(), "la souris n'a pas bougé depuis l'ouverture : aucun nom")
	view._open_mouse = mouse + Vector2(5, 5)
	check(view.hovered_entry(at_mouse).get("key") == WS.MOTHER_KEY, "la souris a bougé : la Mère survolée")
	var font := ThemeDB.fallback_font
	var r := view.map_rect()
	var box := view.legend_rect(font, r, MapView.legend_entries(true))
	check(not box.intersects(r) and box.end.x <= view.size.x and box.position.y >= 0.0,
		"légende avec les pierres : dans la marge, dans l'écran (%s)" % [box])
	# Nom d'une pierre survolée : à droite du symbole, gardé dans le cadre de
	# la carte, retourné à gauche au bord droit, vers le haut au bord bas.
	var tip_size := font.get_string_size("Pierre de chemin du marais — rallumée par Voyageur 225, jour 3",
		HORIZONTAL_ALIGNMENT_LEFT, -1, MapView.LABEL_FONT_SIZE)
	var inner := r.grow(-MapView.TOOLTIP_MARGIN)
	var rad := WS.MAP_STONE_RADIUS
	var spots := [Vector2(r.position.x + 40.0, r.get_center().y), Vector2(r.end.x - 20.0, r.get_center().y), Vector2(r.get_center().x, r.end.y - 5.0),
		r.end - Vector2(3.0, 3.0), r.position + Vector2(3.0, 3.0)]
	var tips: Array[Rect2] = []
	var inside_ok := true
	for at: Vector2 in spots:
		var tip := MapView.tooltip_rect(at, rad, tip_size, r)
		tips.append(tip)
		inside_ok = inside_ok and inner.encloses(tip) and tip.size.x > tip_size.x and tip.size.y > tip_size.y
	check(inside_ok, "nom survolé : toujours dans le cadre de la carte, avec sa marge (%s)" % [tips])
	check(tips[0].position.x >= spots[0].x + rad and tips[1].end.x <= spots[1].x - rad
		and tips[2].end.y <= spots[2].y - rad and tips[3].end.x <= spots[3].x - rad and tips[3].end.y <= spots[3].y - rad
		and tips[4].position.y >= spots[4].y + rad,
		"nom survolé : à droite du symbole, à gauche au bord droit, au-dessus au bord bas, dessous au bord haut")
	check(not "{" in KeyLabels.fill(MapView.TITLE) and KeyLabels.fill(MapView.TITLE).contains(KeyLabels.of("toggle_map")),
		"titre : touches selon le clavier (%s)" % KeyLabels.fill(MapView.TITLE))
	view.free()


func _test_solo_bases() -> void:
	var player: Player = _game.local_player
	var server: GameServer = _game.server
	var me := WS.SERVER_PEER_ID
	var shape: WorldShape = _game.world.shape
	var sp: ServerPlayer = server.get_player(me)
	var s := server.spawn_point
	player.flying = false
	_teleport(player, s)
	await _frames(20)
	var cz := floori(s.z)
	var near_spawn := _ground_cell(Vector2i(floori(s.x) + 2, cz))
	check(server.handle_place(me, near_spawn, Blocks.TOTEM) == "trop près du point de départ du monde",
		"pas de base autour du point de départ du monde")
	check(server.bases.bases.is_empty(), "(aucune base créée)")
	# Première terre assez loin du point de départ (et dont la zone ne touche
	# aucune pierre de chemin).
	var cx := floori(s.x) + WS.BASE_ZONE_HALF + WS.BASE_SPAWN_CLEARANCE + 1
	while shape.surface_height(cx, cz) <= WS.SEA_LEVEL + 1 \
			or server.bases.creation_refusal(sp, _ground_cell(Vector2i(cx, cz))) != "":
		cx += 1
	var totem := _ground_cell(Vector2i(cx, cz))
	var by_totem := Vector3(totem) + Vector3(0.5, 3.0, 3.5)
	player.flying = true
	_teleport(player, by_totem)
	await _frames(3)
	var stone_before := sp.inventory.get_count(Blocks.STONE)

	# Fonder une base en posant un totem.
	check(server.handle_place(me, totem, Blocks.TOTEM) == "", "totem posé")
	await _frames(3)
	check(_game.world.get_block(totem) == Blocks.TOTEM, "le totem est dans le monde")
	check(server.bases.bases.size() == 1, "une base côté serveur")
	var base: BaseManager.BaseData = server.bases.bases.values()[0]
	var nick: String = sp.nickname
	check(base.owner_key == sp.key and base.name == "Base de %s" % nick, "à mon nom")
	check(_game.bases.has(base.id) and _game.bases[base.id]["totem"] == totem, "connue du client")
	check(sp.home_base == base.id and _game.home_base == base.id, "première base = point de réapparition")
	check(sp.inventory.get_count(Blocks.STONE) == stone_before and sp.inventory.get_count(Blocks.TOTEM) == 0,
		"le totem ne coûte rien")
	check(_game.bases_root.get_child_count() == 1, "étiquette au-dessus du totem")
	check(_has_notification("fondée"), "message de fondation")
	await _frames(2)
	check(_has_notification("Tu entres dans"), "entrée dans la zone annoncée")
	var second := server.handle_place(me, _ground_cell(Vector2i(totem.x + 3, totem.z + 3)), Blocks.TOTEM)
	check(second.begins_with("trop près"), "pas de deuxième totem dans la zone (%s)" % second)

	# Viser le totem : aide et panneau.
	player.interaction.target = totem
	check(int(player.targeted_base().get("id", 0)) == base.id, "totem visé reconnu")
	check(_game.hud.hint_text().begins_with("E : gérer la base"), "aide : gérer la base")
	check(server.handle_base_rename(me, base.id, "Le Port") == "", "renommer")
	(sp.journal.entries[Journal.SAVOIR_FAIRE] as Dictionary).erase(Journal.WELCOME_GUEST)
	check(server.handle_base_guest(me, base.id, "", true) != ""
		and not sp.journal.has(Journal.SAVOIR_FAIRE, Journal.WELCOME_GUEST),
		"invitation refusée : pas de « Accueillir » au carnet")
	check(server.handle_base_guest(me, base.id, "Léa", true) == "", "inviter Léa")
	check(sp.journal.has(Journal.SAVOIR_FAIRE, Journal.WELCOME_GUEST), "savoir-faire : accueillir un invité")
	await _frames(2)
	check(_game.bases[base.id]["name"] == "Le Port" and _game.bases[base.id]["guests"] == ["Léa"],
		"changements reçus par le client")
	check(_game.bases_root.get_child(0).text.begins_with("Le Port"), "étiquette à jour")
	_game.hud.open_base_panel(base.id)
	var texts: PackedStringArray = _game.hud.base_panel.get_texts()
	check(_game.hud.base_panel.visible and "Le Port" in texts and "  Léa" in texts and "Inviter" in texts
		and "Renommer" in texts, "panneau de base : nom, invités, actions (%s)" % ", ".join(texts))
	check(texts.has("C'est ton point de réapparition (H pour y revenir)."), "panneau : point de réapparition")
	server.handle_base_guest(me, base.id, "Léa", false)
	await _frames(2)
	check(not "  Léa" in _game.hud.base_panel.get_texts(), "le panneau suit les changements")
	_game.hud.base_panel.close_panel()

	# Zone d'un autre joueur (simulé) : on n'y touche pas sans invitation.
	var bob := ServerPlayer.new(4301, "Bob", PlayerToken.proof("jeton-bob-12345", "monde"))
	var bx := cx + 4 * WS.BASE_ZONE_HALF
	while server.bases.creation_refusal(bob, Vector3i(bx, shape.surface_height(bx, cz), cz)) != "":
		bx += 1
	var bob_totem := Vector3i(bx, shape.surface_height(bx, cz), cz)
	check(server.bases.creation_refusal(bob, bob_totem) == "", "place pour la base de Bob")
	var bob_base := server.bases.create(bob, bob_totem)
	server._set_block(bob_totem, Blocks.TOTEM)
	server._broadcast_base(bob_base)
	player.flying = true
	_teleport(player, Vector3(bob_totem) + Vector3(2.5, 1.0, 2.5))
	await _frames(3)
	var bob_cell := bob_totem + Vector3i(1, 0, 0)
	while _game.world.get_block(bob_cell) != Blocks.AIR:
		bob_cell += Vector3i.UP
	sp.inventory.add(Blocks.STONE, 5)
	check(server.handle_place(me, bob_cell, Blocks.STONE).begins_with("zone de la base"), "poser chez Bob : refusé")
	check(server.handle_break(me, bob_cell + Vector3i.DOWN).begins_with("zone de la base"), "casser chez Bob : refusé")
	check(server.handle_break(me, bob_totem) == "seul Bob peut retirer ce totem", "son totem non plus")
	check(server.handle_set_home(me, bob_base.id) == "tu n'es pas invité dans cette base", "pas de réapparition chez Bob")
	await _frames(2)
	check(_has_notification("Refusé : zone de la base"), "le refus est expliqué")
	player.interaction.target = bob_totem
	check(_game.hud.hint_text() == "E : base « Base de Bob » de Bob", "aide sur le totem d'un autre")
	check(server.bases.set_guest(bob, bob_base.id, nick, true) == "", "Bob m'invite")
	server._broadcast_base(bob_base)
	await _frames(2)
	check(player.is_member_of(_game.bases[bob_base.id]), "le client sait qu'il est invité")
	check(server.handle_place(me, bob_cell, Blocks.STONE) == "", "invité : je construis chez Bob")
	check(server.handle_set_home(me, bob_base.id) == "", "et peux y réapparaître")
	check(sp.home_base == bob_base.id, "réapparition chez Bob")
	check(server.handle_break(me, bob_totem) == "seul Bob peut retirer ce totem", "mais pas retirer son totem")
	server.handle_break(me, bob_cell)

	# Bob retire sa base : je reviens au point de départ du monde.
	server._set_block(bob_totem, Blocks.AIR)
	server._remove_base(bob_base)
	await _frames(2)
	check(not _game.bases.has(bob_base.id) and sp.home_base == 0 and _game.home_base == 0,
		"base disparue : plus de réapparition là-bas")
	server.handle_set_home(me, base.id)

	# Rentrer à la base (H).
	_teleport(player, Vector3(totem) + Vector3(60, 20, 60))
	check(server.handle_go_home(me) == "", "rentrer à la base")
	await _frames(3)
	var home := server.home_position(base)
	check(Vector2(home.x - totem.x - 0.5, home.z - totem.z - 0.5).length() <= WS.BASE_RESPAWN_SEARCH * 1.5,
		"réapparition à côté du totem")
	check(player.global_position.distance_to(home) < 0.6 and sp.position.distance_to(home) < 0.01,
		"le joueur y est (client et serveur)")
	var feet := Vector3i(home.floor())
	check(_game.world.get_block(feet) == Blocks.AIR and Blocks.is_solid(_game.world.get_block(feet + Vector3i.DOWN)),
		"debout sur le sol, pas dans un bloc")
	# Totem enfoui (aucune place libre autour) : on réapparaît au-dessus, à l'air.
	var buried := BaseManager.BaseData.new()
	buried.totem = Vector3i(totem.x, totem.y - 30, totem.z)
	var up := server.home_position(buried)
	var up_cell := Vector3i(up.floor())
	check(up_cell.x == totem.x and up_cell.z == totem.z and up_cell.y > buried.totem.y
		and _game.world.get_block(up_cell) == Blocks.AIR and _game.world.get_block(up_cell + Vector3i.UP) == Blocks.AIR,
		"totem enfoui : réapparition au-dessus, à l'air libre (%s)" % up)
	player.flying = false

	# Carte.
	_game.hud.set_map_visible(true)
	var t0 := Time.get_ticks_msec()
	while not _game.hud.map_view.is_ready() and Time.get_ticks_msec() - t0 < 10000:
		await process_frame
	check(_game.hud.map_view.is_ready(), "carte prête")
	var mv: MapView = _game.hud.map_view
	var r := mv.map_rect()
	check(mv.world_to_screen(0, 0).is_equal_approx(r.position)
		and mv.world_to_screen(WS.WORLD_SIZE, WS.WORLD_SIZE).is_equal_approx(r.end), "carte : coordonnées")
	# H marche aussi carte ouverte (la carte libère la souris).
	_teleport(player, Vector3(totem) + Vector3(60, 20, 60))
	var h_event := InputEventAction.new()
	h_event.action = "go_home"
	h_event.pressed = true
	_game.hud._unhandled_input(h_event)
	check(not mv.visible, "H ferme la carte")
	await _frames(3)
	check(sp.position.distance_to(home) < 0.01, "et ramène à la base")
	_game.hud.set_map_visible(false)

	# Retirer son totem : la base disparaît.
	var keep := base.id
	check(server.handle_break(me, totem) == "", "retirer son totem")
	await _frames(2)
	check(server.bases.bases.is_empty() and not _game.bases.has(keep), "la base disparaît")
	check(sp.home_base == 0 and _game.home_base == 0, "plus de point de réapparition")
	check(sp.inventory.get_count(Blocks.TOTEM) == 0, "le totem ne va pas dans l'inventaire")
	check(_game.bases_root.get_child_count() == 0 or _game.bases_root.get_child(0).is_queued_for_deletion(),
		"étiquette retirée")
	check(server.handle_go_home(me) == "" and sp.position.distance_to(server.spawn_point) < 0.01,
		"sans base, on rentre au point de départ du monde")
	await _frames(3)

	# Base pour le test de rechargement.
	_teleport(player, by_totem)
	check(server.handle_place(me, totem, Blocks.TOTEM) == "", "nouveau totem")
	var reload_id: int = server.bases.bases.keys()[0]
	check(reload_id > keep, "un numéro de base retirée ne resert pas")
	server.handle_base_guest(me, reload_id, "Léa", true)
	_bases_reload_totem = totem
	_bases_removed_id = keep
	# Base dont le totem a disparu (arrêt brutal d'une ancienne version) :
	# oubliée au rechargement (voir _test_solo_bases_reload).
	var ghost_owner := ServerPlayer.new(4302, "Fantôme", PlayerToken.proof("jeton-fantome-1", "monde"))
	_bases_ghost_id = server.bases.create(ghost_owner, Vector3i(totem.x + 200, totem.y, totem.z)).id


## Bloc d'air posé sur le sol de la colonne `c`.
func _ground_cell(c: Vector2i) -> Vector3i:
	var cell := Vector3i(c.x, _game.world.shape.surface_height(c.x, c.y), c.y)
	while _game.world.get_block(cell) != Blocks.AIR:
		cell += Vector3i.UP
	while not Blocks.is_solid(_game.world.get_block(cell + Vector3i.DOWN)):
		cell += Vector3i.DOWN
	return cell


var _bases_reload_totem := Vector3i.ZERO
var _bases_removed_id := 0
var _bases_ghost_id := 0


func _test_solo_bases_reload() -> void:
	var before: BaseManager.BaseData = _game.server.bases.bases.values()[0]
	var id := before.id
	_stop_game()
	await process_frame
	var p2: Player = await _start_game()
	check(p2 != null, "la partie redémarre")
	if p2 == null:
		return
	await _frames(2)
	var sp: ServerPlayer = _game.server.get_player(WS.SERVER_PEER_ID)
	var after: BaseManager.BaseData = _game.server.bases.get_base(id)
	check(after != null and after.totem == _bases_reload_totem and after.guests.values() == ["Léa"],
		"base rechargée (totem, invités)")
	check(sp.home_base == id and _game.home_base == id, "point de réapparition rechargé")
	check(_game.bases.has(id), "base envoyée au client à l'arrivée")
	check(_game.world.get_block(_bases_reload_totem) == Blocks.TOTEM, "totem toujours là")
	check(_game.server.bases.get_base(_bases_ghost_id) == null and not _game.bases.has(_bases_ghost_id),
		"base sans totem oubliée au rechargement")

	# Point de réapparition périmé (base retirée pendant l'absence) : remis à 0.
	sp.home_base = _bases_removed_id
	_stop_game()
	await process_frame
	var p3: Player = await _start_game()
	check(p3 != null, "la partie redémarre encore")
	if p3 == null:
		return
	await _frames(2)
	sp = _game.server.get_player(WS.SERVER_PEER_ID)
	check(sp.home_base == 0 and _game.home_base == 0,
		"point de réapparition d'une base retirée entre-temps : oublié au retour")

	# bases.json illisible : rien n'est réécrit ni remis à zéro (à réparer à la main).
	sp.home_base = id
	var bases_path: String = _game.server.save.get_dir().path_join("bases.json")
	_stop_game()
	await process_frame
	var garbled := FileAccess.open(bases_path, FileAccess.WRITE)
	garbled.store_string("[{\"id\": ")
	garbled.close()
	var p4: Player = await _start_game()
	check(p4 != null, "la partie démarre malgré bases.json illisible")
	if p4 == null:
		return
	await _frames(2)
	sp = _game.server.get_player(WS.SERVER_PEER_ID)
	check(_game.server.bases.bases.is_empty() and sp.home_base == id,
		"bases.json illisible : pas de base, mais les points de réapparition sont gardés")
	_game.server.save_all()
	check(FileAccess.get_file_as_string(bases_path) == "[{\"id\": ", "et le fichier n'est pas écrasé")


func _test_solo_hotbar_bag() -> void:
	var player: Player = _game.local_player
	var server: GameServer = _game.server
	var me := WS.SERVER_PEER_ID
	var sp: ServerPlayer = server.get_player(me)
	var hud: Hud = _game.hud
	var inter := player.interaction
	var bag := hud.bag_panel
	inter.flush_hotbar_sync()
	check(sp.hotbar == inter.hotbar.slots, "barre du client = barre gardée par le serveur")
	# Départ connu : inventaire vide, barre par défaut.
	sp.inventory.load_dict({})
	server._send_inventory(sp)
	inter.setup_hotbar(Hotbar.DEFAULT, _game.inventory)
	check(not inter.is_hotbar_sync_pending(), "barre par défaut, inventaire vide : rien à envoyer")
	check(hud.get_hotbar_counts().size() == WS.HOTBAR_SIZE, "le HUD montre %d cases" % WS.HOTBAR_SIZE)

	# Un bloc ramassé va dans la première case vide.
	sp.inventory.add(Blocks.GLOWMOSS, 3)
	sp.inventory.add(Blocks.STONE, 2)
	server._send_inventory(sp)
	await _frames(1)
	check(inter.hotbar.slots[4] == Blocks.GLOWMOSS, "bloc ramassé rangé dans la première case vide")
	var counts := hud.get_hotbar_counts()
	check(counts[0] == "2" and counts[1] == "0" and counts[4] == "3" and counts[5] == "" and counts[8] == "∞",
		"HUD : nombres, case à 0, case vide, totem (%s)" % ", ".join(counts))
	check(inter.is_hotbar_sync_pending() and sp.hotbar[4] != Blocks.GLOWMOSS,
		"pas envoyée tout de suite au serveur (au plus une fois par %.1f s)" % WS.HOTBAR_SYNC_DELAY)
	inter.select_slot(4)
	check(inter.get_selected_block() == Blocks.GLOWMOSS and hud.get_slot_label_text() == "Mousse luisante",
		"case choisie : nom du bloc au-dessus de la barre")
	var start := Time.get_ticks_msec()
	while inter.is_hotbar_sync_pending() and Time.get_ticks_msec() - start < 3000:
		await process_frame
	var waited := (Time.get_ticks_msec() - start) / 1000.0
	check(sp.hotbar == inter.hotbar.slots and waited >= WS.HOTBAR_SYNC_DELAY * 0.8,
		"barre envoyée au serveur après %.1f s" % waited)
	while hud.get_slot_label_text() != "" and Time.get_ticks_msec() - start < 4000:
		await process_frame
	check(hud.get_slot_label_text() == "", "le nom du bloc s'efface")
	# Case vide ou bloc à 0 : rien à poser.
	for slot in [6, 1]:
		inter.select_slot(slot)
		inter.target_place = Vector3i(player.global_position.floor()) + Vector3i(2, 0, 0)
		check(not inter.try_place(), "case %d (%s) : rien à poser" % [slot + 1, hud.slot_name(slot)])
	check(hud.slot_name(6) == "case vide (Tab : sac)", "nom d'une case vide")

	# Le sac (Tab).
	root.push_input(_key(KEY_TAB))
	await process_frame
	check(bag.visible, "Tab ouvre le sac")
	check(bag.block_ids() == [Blocks.STONE, Blocks.GLOWMOSS], "le sac montre les blocs possédés (%s)" % [bag.block_ids()])
	# Sac ouvert (souris libre) : un clic sur une case de la barre la choisit,
	# au milieu (pastille) comme au bord. Sans affichage, la fenêtre fait 64 px :
	# on lui donne la taille du jeu le temps de ces vérifications.
	var headless_size := root.size
	root.size = Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"))
	await process_frame
	var slot_rect: Rect2 = hud._slots[5]["panel"].get_global_rect()
	_click(slot_rect.get_center())
	await process_frame
	check(inter.selected_slot == 5, "sac ouvert : clic au milieu de la case 6 (case choisie : %d)" % (inter.selected_slot + 1))
	_click(hud._slots[7]["panel"].get_global_rect().position + Vector2(3, 3))
	await process_frame
	check(inter.selected_slot == 7, "sac ouvert : clic au bord de la case 8 (case choisie : %d)" % (inter.selected_slot + 1))
	var texts := bag.get_texts()
	check("Mousse luisante" in texts and "3 — case 5" in texts and "2 — case 1" in texts,
		"sac : nom, nombre et case de la barre (%s)" % ", ".join(texts))
	bag.hover(Blocks.GLOWMOSS)
	check("Mousse luisante — 3 — se trouve : marais" in bag.get_texts(), "survol : où le trouver")
	check(BagPanel.info_text(Blocks.CLAY, 2) == "Argile — 2 — se trouve : plaine"
		and BagPanel.info_text(Blocks.LOG, 1) == "Tronc — 1 — se trouve : forêt"
		and BagPanel.info_text(Blocks.DIRT, 5) == "Terre — 5", "textes « se trouve »")
	# Les touches ne vont pas au jeu : M n'ouvre pas la carte, E rien ; 1 à 9
	# choisissent la case.
	var probe := KeyProbe.new()
	root.add_child(probe)
	for k: Key in [KEY_M, KEY_E, KEY_W, KEY_B, KEY_H, KEY_SPACE, KEY_F]:
		root.push_input(_key(k))
	await process_frame
	check(not hud.map_view.visible and bag.visible, "sac ouvert : M n'ouvre pas la carte")
	check(probe.seen == 0, "sac ouvert : aucune touche ne va au jeu (%d reçue(s))" % probe.seen)
	root.push_input(_key(KEY_3))
	await process_frame
	check(inter.selected_slot == 2, "sac ouvert : la touche 3 choisit la case 3")
	check(bag.click_item(Blocks.GLOWMOSS) and inter.hotbar.slots[2] == Blocks.GLOWMOSS
		and inter.hotbar.slots[4] == Blocks.GRASS, "clic : le bloc va dans la case choisie (échange)")
	await process_frame
	check("3 — case 3" in bag.get_texts() and hud.get_hotbar_counts()[2] == "3", "sac et barre à jour")
	inter.select_slot(Hotbar.TOTEM_SLOT)
	await process_frame
	check(not bag.click_item(Blocks.STONE) and inter.hotbar.slots[Hotbar.TOTEM_SLOT] == Blocks.TOTEM,
		"la case 9 garde le totem")
	check(bag.get_texts()[1].begins_with("La case 9 garde le totem"), "et le sac le dit")
	root.push_input(_key(KEY_ESCAPE))
	await process_frame
	check(not bag.visible and not hud.pause_panel.visible, "Échap ferme le sac (sans ouvrir la pause)")
	root.push_input(_key(KEY_TAB))
	await process_frame
	root.push_input(_key(KEY_TAB))
	await process_frame
	check(not bag.visible, "Tab ferme le sac")
	var seen := probe.seen
	root.push_input(_key(KEY_E))
	await process_frame
	check(probe.seen == seen + 1, "sac fermé : les touches vont de nouveau au jeu")
	probe.free()
	hud.set_map_visible(true)
	hud.open_bag()
	check(not hud.map_view.visible and bag.visible, "ouvrir le sac ferme la carte")
	bag.close_bag()
	# Sac vide.
	var inv_before := sp.inventory.to_save()
	sp.inventory.load_dict({})
	server._send_inventory(sp)
	hud.open_bag()
	await process_frame
	check(bag.block_ids().is_empty() and "Ton sac est vide : casse des blocs pour les ramasser." in bag.get_texts(),
		"sac vide : message")
	bag.close_bag()
	# Tous les blocs posables : le sac reste au-dessus du nom du bloc et de la
	# barre ; sur un écran trop bas, la grille défile.
	for id: int in Blocks.PLACEABLE:
		sp.inventory.add(id, 1)
	server._send_inventory(sp)
	hud.open_bag()
	await process_frame
	await process_frame
	var screen := root.get_visible_rect()
	var bag_rect := bag.get_panel_rect()
	var label_top: float = screen.size.y - WS.HOTBAR_LABEL_BOTTOM_OFFSET
	check(bag.block_ids().size() == Blocks.PLACEABLE.size(), "sac plein : %d blocs" % bag.block_ids().size())
	# Chaque nom tient dans sa case (« Mosaïque de nacre » s'écrit plus petit) ;
	# un bloc de plus par ligne si la fenêtre le permet.
	var font := bag.get_theme_default_font()
	var too_wide := Blocks.PLACEABLE.filter(func(id: int) -> bool:
		var named := Blocks.get_display_name(id)
		return font.get_string_size(named, HORIZONTAL_ALIGNMENT_LEFT, -1, BagPanel.item_font_size(named, font)).x > BagPanel.ITEM_SIZE.x)
	check(too_wide.is_empty() and BagPanel.item_font_size("Pierre", font) == BagPanel.ITEM_FONT_SIZE, "noms dans leur case (trop longs : %s)" % [too_wide])
	check(bag._grid.columns == (BagPanel.COLUMNS_WIDE if screen.size.x >= bag_rect.size.x and screen.size.x >= 1280.0 else BagPanel.COLUMNS)
		and bag_rect.size.x <= maxf(screen.size.x, 1280.0), "%d blocs par ligne en %s" % [bag._grid.columns, screen.size])
	check(bag_rect.position.y >= 0.0 and bag_rect.end.y <= label_top
		and bag_rect.end.y <= hud.hotbar.get_global_rect().position.y,
		"sac plein : au-dessus du nom du bloc (sac %s, nom à y=%.0f, écran %s)" % [bag_rect, label_top, screen.size])
	if screen.size.y >= float(ProjectSettings.get_setting("display/window/size/viewport_height")):
		check(not bag.is_grid_scrolling(), "sac plein : la grille tient sans défiler en %s" % screen.size)
	bag.offset_top = screen.size.y - WS.BAG_BOTTOM_OFFSET - 300.0 # écran bas
	await process_frame
	await process_frame
	bag_rect = bag.get_panel_rect()
	var room := Rect2(0.0, bag.offset_top, screen.size.x, screen.size.y - bag.offset_top - WS.BAG_BOTTOM_OFFSET)
	check(bag.is_grid_scrolling() and room.encloses(bag_rect),
		"écran bas : la grille défile et le sac tient (sac %s, place %s)" % [bag_rect, room])
	var slot_before := inter.selected_slot
	_wheel(bag._scroll.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	await process_frame
	check(inter.selected_slot == slot_before and bag._scroll.scroll_vertical > 0,
		"écran bas : la molette sur la grille la fait défiler (case %d, défilement %d)"
		% [inter.selected_slot + 1, bag._scroll.scroll_vertical])
	bag.offset_top = WS.HUD_MARGIN
	bag.close_bag()
	root.size = headless_size
	sp.inventory.load_dict(inv_before)
	server._send_inventory(sp)
	inter.select_slot(0)


func _test_hotbar_saved() -> void:
	var server: GameServer = _game.server
	var me := WS.SERVER_PEER_ID
	var sp: ServerPlayer = server.get_player(me)
	_game.local_player.interaction.flush_hotbar_sync()
	# Le serveur ne garde qu'une barre valide.
	var sent := PackedInt32Array([Blocks.GLOWMOSS, Blocks.TOTEM, Blocks.GLOWMOSS, 999, Blocks.STONE])
	var expected := PackedInt32Array([Blocks.GLOWMOSS, Blocks.AIR, Blocks.AIR, Blocks.AIR, Blocks.STONE,
		Blocks.AIR, Blocks.AIR, Blocks.AIR, Blocks.TOTEM])
	check(server.handle_set_hotbar(4999, sent) == "joueur inconnu", "joueur inconnu : refusé")
	server.request_set_hotbar.rpc_id(me, sent)
	check(sp.hotbar == expected, "request_set_hotbar : barre rendue valide (%s)" % sp.hotbar)
	server.save_all()
	var stored: Variant = server.save.load_player(sp.key).get("hotbar")
	check(stored is Array and Hotbar.sanitize(stored) == expected, "barre écrite dans le fichier du joueur")
	var as_keys: Array = []
	for id in expected:
		as_keys.append(Blocks.text_key(id))
	check(stored == as_keys, "barre écrite en clés texte sur le disque (%s)" % [stored])
	_stop_game()
	await process_frame
	var p2: Player = await _start_game()
	check(p2 != null, "la partie redémarre")
	if p2 == null:
		return
	check(_game.server.get_player(me).hotbar == expected, "barre relue par le serveur")
	check(p2.interaction.hotbar.slots == expected, "barre reçue à l'arrivée (world_info) : %s" % p2.interaction.hotbar.slots)


## Écart perçu entre deux couleurs, de 0 à 1 (approximation « redmean » : le
## vert compte plus, le rouge et le bleu selon la teinte), plus l'écart
## d'opacité (une bordure absente contre une bordure présente).
func _color_gap(a: Color, b: Color) -> float:
	var r := (a.r + b.r) / 2.0
	var dr := a.r - b.r
	var dg := a.g - b.g
	var db := a.b - b.b
	return sqrt((2.0 + r) * dr * dr + 4.0 * dg * dg + (3.0 - r) * db * db) / 3.0 + absf(a.a - b.a)


## Première pastille de bloc sous `node` (null s'il n'y en a pas).
func _swatch_in(node: Node) -> BlockSwatch:
	if node == null:
		return null
	if node is BlockSwatch:
		return node
	for c in node.get_children():
		var found := _swatch_in(c)
		if found != null:
			return found
	return null


## Donne au joueur local (côté serveur) exactement l'inventaire `counts`
## ({id de bloc ou clé d'objet: nombre}) et l'envoie au client.
func _set_inventory(counts: Dictionary) -> void:
	var sp: ServerPlayer = _game.server.get_player(WS.SERVER_PEER_ID)
	var d := {}
	for e: Variant in counts:
		d[str(e)] = counts[e]
	sp.inventory.load_dict(d)
	_game.server._send_inventory(sp)


func _count_notifications(part: String) -> int:
	var n := 0
	for text in _game.hud.get_notification_texts():
		if part in text:
			n += 1
	return n


func _test_solo_craft() -> void:
	var player: Player = _game.local_player
	var server: GameServer = _game.server
	var me := WS.SERVER_PEER_ID
	var sp: ServerPlayer = server.get_player(me)
	var world: World = _game.world
	var hud: Hud = _game.hud
	var bag := hud.bag_panel
	var results: Array = []
	var on_craft := func(peer: int, key: String, refusal: String) -> void: results.append([peer, key, refusal])
	server.craft_action.connect(on_craft)
	var inv_start := sp.inventory.to_save()

	# Un coin de terre ferme loin du départ, sans établi ni totem autour, où une
	# base pourrait naître (pour le totem plus bas).
	var s := server.spawn_point
	var spot := Vector3i(-1, -1, -1)
	for dx in range(WS.BASE_ZONE_HALF + WS.BASE_SPAWN_CLEARANCE + 8, 600, 3):
		for c: Vector2i in [Vector2i(floori(s.x) - dx, floori(s.z) + 24), Vector2i(floori(s.x), floori(s.z) - dx)]:
			if spot.x >= 0 or world.shape.surface_height(c.x, c.y) <= WS.SEA_LEVEL + 1:
				continue
			var cell := _ground_cell(c)
			if world.edits.find_blocks_near(cell, 3 * WS.CRAFT_STATION_REACH,
					[Blocks.WORKBENCH, Blocks.TOTEM, Blocks.CAMPFIRE] as Array[int]).is_empty() \
					and server.bases.creation_refusal(sp, cell) == "":
				spot = cell
	check(spot.x >= 0, "un endroit libre pour fabriquer")
	if spot.x < 0:
		return
	player.flying = true
	_teleport(player, Vector3(spot) + Vector3(0.5, 2.0, 0.5))
	await _frames(3)

	# Sans établi : planches, puis l'établi lui-même.
	_set_inventory({Blocks.LOG: 2})
	check(server.handle_craft(me, "planks", 1) == "", "planches : sans établi")
	check(sp.inventory.get_count(Blocks.LOG) == 1 and sp.inventory.get_count(Blocks.PLANKS) == 4, "1 tronc -> 4 planches")
	check(results.back() == [me, "planks", ""], "signal craft_action (réussite)")
	await _frames(1)
	check(_game.inventory.get_count(Blocks.PLANKS) == 4, "le client reçoit son inventaire")
	check(player.interaction.hotbar.slots.has(Blocks.PLANKS), "les planches vont dans la barre")
	check(server.handle_craft(me, "workbench", 1) == "" and sp.inventory.get_count(Blocks.WORKBENCH) == 1
		and sp.inventory.get_count(Blocks.PLANKS) == 0, "établi fabriqué avec 4 planches")
	# Le verre demande un établi.
	_set_inventory({Blocks.WORKBENCH: 1, Blocks.SAND: 6, Blocks.COAL_ORE: 2, Blocks.LOG: 1})
	var before := sp.inventory.to_save()
	check(server.handle_craft(me, "glass", 1) == Recipes.station_refusal("bench"), "verre sans établi : refusé")
	check(sp.inventory.to_save() == before, "refus : inventaire intact")
	await _frames(1)
	check(_has_notification("Fabrication : %s." % Recipes.station_refusal("bench")), "le refus est expliqué au joueur")
	check(hud._notifications.get_index() > bag.get_index(), "les messages s'affichent devant le sac")

	# Le sac, loin de tout établi : colonne Fabrication.
	_set_inventory({Blocks.WORKBENCH: 1, Blocks.SAND: 6, Blocks.COAL_ORE: 2, Blocks.PLANKS: 2})
	hud.open_bag()
	await _frames(2)
	var bench_hint: String = Recipes.STATION_NEAR["bench"]
	check(not bag.is_station_ok("bench"), "sac : pas d'établi à portée")
	var texts := bag.get_recipe_texts("lantern")
	check("Lanterne ×2" in texts and "Verre 0/1" in texts and "Mousse luisante 0/1 (marais)" in texts
		and "Planches 2/1" in texts and bench_hint in texts,
		"lanterne : possédé/requis, biome manquant, établi (%s)" % ", ".join(texts))
	check(bag.get_ingredient_color("lantern", Blocks.PLANKS) == BagPanel.ENOUGH_COLOR
		and bag.get_ingredient_color("lantern", Blocks.GLOWMOSS) == BagPanel.MISSING_COLOR, "vert si assez, gris sinon")
	check(bag.get_recipe_button("lantern", 1).disabled and bag.get_recipe_button("glass", 1).disabled
		and bag.get_recipe_button("planks", 1).disabled, "boutons grisés : ingrédients ou établi manquants")
	check(not bench_hint in bag.get_recipe_texts("planks"), "planches : pas besoin d'établi")
	check(bag.get_recipe_row("planks") != null and Recipes.LIST.size() == bag._recipe_list.get_child_count(),
		"toutes les recettes sont affichées")
	bag.close_bag()

	# Poser l'établi à côté (comme un vrai bloc : il passe par le serveur).
	var bench := _ground_cell(Vector2i(spot.x + 3, spot.z))
	check(server.handle_place(me, bench, Blocks.WORKBENCH) == "", "établi posé")
	check(world.edits.get_block(bench) == Blocks.WORKBENCH, "l'établi est une modification du monde")
	# Distance (Tchebychev) entre le bloc des yeux et l'établi : yeux 2 blocs
	# au-dessus de lui, puis d blocs à l'est.
	for d in [3, WS.CRAFT_STATION_REACH]:
		_teleport(player, Vector3(bench) + Vector3(d + 0.5, 2.5 - WS.PLAYER_EYE_HEIGHT, 0.5))
		check(server.handle_craft(me, "glass", 1) == "", "verre avec un établi à %d blocs" % d)
	check(sp.inventory.get_count(Blocks.GLASS) == 6 and sp.inventory.get_count(Blocks.SAND) == 0
		and sp.inventory.get_count(Blocks.COAL_ORE) == 0, "2 × (3 sable + 1 charbon) -> 6 verres")
	_set_inventory({Blocks.SAND: 3, Blocks.COAL_ORE: 1})
	for d in [WS.CRAFT_STATION_REACH + 1, 6]:
		_teleport(player, Vector3(bench) + Vector3(d + 0.5, 2.5 - WS.PLAYER_EYE_HEIGHT, 0.5))
		check(server.handle_craft(me, "glass", 1) == Recipes.station_refusal("bench"), "établi à %d blocs : trop loin" % d)
	check(sp.inventory.get_count(Blocks.SAND) == 3, "trop loin : inventaire intact")
	# La position envoyée avec la demande compte (comme pour casser et poser).
	_teleport(player, Vector3(bench) + Vector3(8.5, 0.5, 0.5))
	await _frames(20) # le serveur bride les sauts de position : on lui laisse le temps
	server.request_craft.rpc_id(me, "glass", 1, Vector3(bench) + Vector3(2.5, 2.5 - WS.PLAYER_EYE_HEIGHT, 0.5))
	check(results.back() == [me, "glass", ""], "request_craft : position du clic, établi à portée")

	# Près de l'établi : chaque recette, avec juste ses ingrédients.
	player.flying = true
	_teleport(player, Vector3(bench) + Vector3(2.5, 2.0, 0.5))
	await _frames(3)
	# La cuisine demande un feu de camp, pas l'établi.
	var hearth := bench + Vector3i.UP
	_set_inventory({"waystone:egg": 1})
	before = sp.inventory.to_save()
	check(server.handle_craft(me, "baked_egg", 1) == "il faut être près d'un feu de camp"
		and sp.inventory.to_save() == before, "œuf cuit près de l'établi seul : refusé, l'œuf reste")
	server._set_block(hearth, Blocks.CAMPFIRE)
	for r: Dictionary in Recipes.LIST:
		_set_inventory(r["in"])
		var refusal := server.handle_craft(me, r["key"], 1)
		check(refusal == "" and sp.inventory.count_of(r["out"]) == r["n"] and sp.inventory.to_save().size() == 1,
			"%s : fabriqué(e) (%s, %s)" % [r["key"], refusal, sp.inventory.to_save()])
	server._set_block(hearth, Blocks.AIR)
	# Lots : 64 d'un coup, pas 65 ; inventaire plein.
	_set_inventory({Blocks.LOG: WS.CRAFT_MAX_BATCH + 1})
	check(server.handle_craft(me, "planks", WS.CRAFT_MAX_BATCH) == ""
		and sp.inventory.get_count(Blocks.PLANKS) == 4 * WS.CRAFT_MAX_BATCH, "%d fabrications d'un coup" % WS.CRAFT_MAX_BATCH)
	before = sp.inventory.to_save()
	check(server.handle_craft(me, "planks", WS.CRAFT_MAX_BATCH + 1) != "" and sp.inventory.to_save() == before,
		"%d fabrications : refusé, rien ne change" % (WS.CRAFT_MAX_BATCH + 1))
	_set_inventory({Blocks.LOG: 1, Blocks.PLANKS: WS.STACK_MAX - 1})
	before = sp.inventory.to_save()
	check(server.handle_craft(me, "planks", 1) == Recipes.REFUSAL_FULL and sp.inventory.to_save() == before,
		"inventaire plein : refusé, le tronc reste")
	# Demandes hostiles, comme un client modifié les enverrait (RPC).
	_set_inventory({Blocks.LOG: 3, Blocks.SAND: 3, Blocks.COAL_ORE: 1})
	before = sp.inventory.to_save()
	var n_results := results.size()
	var hostile := [["", 1], ["inconnue", 1], ["PLANKS", 1], ["x".repeat(10000), 1], ["planks", 0], ["planks", -3],
		["planks", 1 << 62], ["planks", -(1 << 62)], ["planks", WS.CRAFT_MAX_BATCH + 1], ["planks", 3 + 1]]
	for h: Array in hostile:
		server.request_craft.rpc_id(me, h[0], h[1], player.global_position)
	var all_refused := results.size() == n_results + hostile.size()
	for i in range(n_results, results.size()):
		if results[i][2] == "":
			all_refused = false
	check(all_refused and sp.inventory.to_save() == before,
		"clé inconnue, 0, négatif, énorme, trop d'un coup, pas assez : refusés, inventaire intact")
	check(results[n_results][2] == Recipes.REFUSAL_UNKNOWN and results[n_results + 5][2].begins_with("nombre"),
		"raisons : %s / %s" % [results[n_results][2], results[n_results + 5][2]])
	check(server.handle_craft(4999, "planks", 1) == "joueur inconnu", "joueur inconnu : refusé")

	# Le sac près de l'établi : bouton ×1, inventaire reçu du serveur.
	# (La boucle ci-dessus a déjà annoncé la lanterne : on l'oublie pour revoir l'annonce.)
	var lantern_note := "Nouvelle recette possible : Lanterne"
	_set_inventory({Blocks.GLASS: 1, Blocks.PLANKS: 1})
	hud._recipes_known.erase("lantern")
	var notes := _count_notifications(lantern_note)
	_set_inventory({Blocks.GLASS: 1, Blocks.PLANKS: 1, Blocks.GLOWMOSS: 1})
	await _frames(1)
	check(_count_notifications(lantern_note) == notes + 1, "« %s »" % lantern_note)
	notes = _count_notifications(lantern_note)
	_set_inventory({Blocks.GLASS: 1, Blocks.PLANKS: 1})
	_set_inventory({Blocks.GLASS: 1, Blocks.PLANKS: 1, Blocks.GLOWMOSS: 1})
	await _frames(1)
	check(_count_notifications(lantern_note) <= notes, "annoncée une seule fois par session")
	# Plusieurs d'un coup : un seul message.
	for key in ["planks", "campfire"]:
		hud._recipes_known.erase(key)
	_set_inventory({Blocks.LOG: 2, Blocks.STONE: 3})
	await _frames(1)
	check(_count_notifications("Nouvelles recettes possibles : Planches, Feu de camp") == 1,
		"plusieurs recettes d'un coup : un seul message")
	# À l'arrivée (Hud.setup, inventaire du serveur déjà chargé), ce que
	# l'inventaire permet déjà n'est pas annoncé ; le reste, si.
	_set_inventory({Blocks.LOG: 2, Blocks.STONE: 3})
	await _frames(1)
	hud.remember_current_recipes()
	var known: Array = hud._recipes_known.keys()
	known.sort()
	check(known == ["campfire", "planks"], "à l'arrivée : planches et feu de camp déjà connus (%s)" % [known])
	var any_notes := _count_notifications("possible")
	_set_inventory({Blocks.LOG: 2, Blocks.STONE: 3, Blocks.DIRT: 1})
	await _frames(1)
	check(_count_notifications("possible") == any_notes, "rien d'annoncé pour ce qu'on pouvait déjà faire en arrivant")
	_set_inventory({Blocks.GLASS: 1, Blocks.PLANKS: 1, Blocks.GLOWMOSS: 1})
	await _frames(1)
	check(_count_notifications(lantern_note) == notes + 1, "la lanterne, devenue possible ensuite, est annoncée")
	_set_inventory({Blocks.GLASS: 1, Blocks.PLANKS: 1, Blocks.GLOWMOSS: 1})
	hud.open_bag()
	await _frames(2)
	check(bag.is_station_ok("bench") and not bench_hint in bag.get_recipe_texts("lantern"),
		"sac : établi à portée, plus de mention")
	var b1 := bag.get_recipe_button("lantern", 1)
	var b5 := bag.get_recipe_button("lantern", WS.CRAFT_BATCH_BUTTON)
	check(b1 != null and not b1.disabled and b5 != null and b5.disabled, "×1 possible, ×%d non" % WS.CRAFT_BATCH_BUTTON)
	b1.pressed.emit()
	await _frames(2)
	check(_game.inventory.get_count(Blocks.LANTERN) == 2 and _game.inventory.get_count(Blocks.GLASS) == 0,
		"clic sur ×1 : 2 lanternes reçues du serveur")
	check(bag.block_ids().has(Blocks.LANTERN), "la lanterne apparaît dans le sac")
	check(bag.get_recipe_button("lantern", 1).disabled, "plus d'ingrédients : ×1 grisé")
	# Un autre joueur casse l'établi : le sac le voit (vérification régulière).
	server._set_block(bench, Blocks.AIR)
	var t0 := Time.get_ticks_msec()
	while bag.is_station_ok("bench") and Time.get_ticks_msec() - t0 < 3000:
		await process_frame
	check(not bag.is_station_ok("bench") and bench_hint in bag.get_recipe_texts("lantern"),
		"établi cassé : la mention revient")
	# Tout le sac tient à l'écran du jeu (1280 × 720), au-dessus de la barre.
	var headless_size := root.size
	root.size = Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"))
	var full := {}
	for id: int in Blocks.PLACEABLE:
		full[id] = 1
	_set_inventory(full)
	await _frames(3)
	# Pastilles bordées dans le sac, les recettes et la barre.
	var lantern_sw := _swatch_in(bag.find_child("Item_lantern", true, false))
	var sand_sw := _swatch_in(bag.find_child("Item_sand", true, false))
	var fire_sw := _swatch_in(bag.get_recipe_row("campfire"))
	var totem_sw: BlockSwatch = hud._slots[Hotbar.TOTEM_SLOT]["swatch"]
	check(lantern_sw != null and lantern_sw.get_border_color() == Blocks.get_def(Blocks.LANTERN)["frame"]
		and sand_sw != null and sand_sw.get_border_color().a == 0.0
		and sand_sw.get_fill_color() == Blocks.swatch_color(Blocks.SAND),
		"sac : la lanterne a un cadre, pas le sable")
	check(fire_sw != null and fire_sw.block_id == Blocks.CAMPFIRE
		and fire_sw.get_border_color() == Blocks.swatch_border(Blocks.CAMPFIRE)
		and totem_sw.block_id == Blocks.TOTEM and totem_sw.get_border_color().a == 0.0,
		"recette du feu de camp bordée, totem de la barre sans bordure")
	var screen := root.get_visible_rect()
	var rect := bag.get_panel_rect()
	check(screen.encloses(rect) and rect.end.y <= screen.size.y - WS.BAG_BOTTOM_OFFSET and not bag.is_grid_scrolling(),
		"sac et fabrication tiennent en %s, les blocs sans défiler (sac %s, défilement : %s)"
		% [screen.size, rect, bag.is_grid_scrolling()])
	# Depuis la cuisine (jalon 10), les recettes sont trop nombreuses pour la
	# hauteur : elles défilent à la molette, et gardent leur place quand
	# l'inventaire change.
	if bag.is_recipe_list_scrolling():
		var list: ScrollContainer = bag._recipe_scroll
		for i in 12:
			_wheel(list.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN)
		await _frames(2)
		var last := bag.get_recipe_row(Recipes.LIST[Recipes.LIST.size() - 1]["key"])
		var at := list.scroll_vertical
		check(at > 0 and list.get_global_rect().grow(1.0).encloses(last.get_global_rect()),
			"recettes : la molette va jusqu'à la dernière (défilement %d, ligne %s dans %s)"
			% [at, last.get_global_rect(), list.get_global_rect()])
		full[Blocks.DIRT] = 2
		_set_inventory(full)
		await _frames(3)
		check(list.scroll_vertical == at, "recettes : la place gardée quand l'inventaire change (%d, %d)"
			% [at, list.scroll_vertical])
	root.size = headless_size
	bag.close_bag()

	# Le totem d'une base sert d'établi.
	_set_inventory({Blocks.SAND: 3, Blocks.COAL_ORE: 1})
	_teleport(player, Vector3(spot) + Vector3(0.5, 2.0, 2.5))
	check(server.handle_craft(me, "glass", 1) == Recipes.station_refusal("bench"), "(plus d'établi)")
	check(server.handle_place(me, spot, Blocks.TOTEM) == "", "totem posé")
	check(server.handle_craft(me, "glass", 1) == "", "verre près d'un totem")
	check(server.handle_break(me, spot) == "", "totem retiré")

	server.craft_action.disconnect(on_craft)
	sp.inventory.load_dict(inv_start)
	server._send_inventory(sp)
	player.flying = false


## Objets en partie : glaner dans un feuillage d'origine (une fois par jour, pas
## dans un bloc posé), annonce, carnet, sac (provisions, outils, note en
## Balade), cuisine au feu de camp.
func _test_solo_items() -> void:
	check(WS.PROTOCOL_VERSION >= 24, "protocole 24 ou plus (objets par clé, postes par clé)")
	var player: Player = _game.local_player
	var server: GameServer = _game.server
	var world: World = _game.world
	var hud: Hud = _game.hud
	var bag := hud.bag_panel
	var me := WS.SERVER_PEER_ID
	var sp: ServerPlayer = server.get_player(me)
	var inv_start := sp.inventory.to_save()
	var back := player.global_position
	var berries := "waystone:berries"

	# Trois feuillages d'origine : deux à baies, un sans rien.
	var full: Array[Vector3i] = []
	var plain := Vector3i(-1, -1, -1)
	var s := server.spawn_point
	for r in range(0, 160):
		for c: Vector2i in [Vector2i(r, r / 2), Vector2i(-r, r / 3), Vector2i(r / 2, -r), Vector2i(-r / 3, r), Vector2i(-r, -r), Vector2i(r, -r / 4)]:
			var x := floori(s.x) + c.x
			var z := floori(s.z) + c.y
			var h := world.shape.surface_height(x, z)
			for y in range(h, h + 20):
				var pos := Vector3i(x, y, z)
				if world.shape.block_at(x, y, z) != Blocks.LEAVES or world.edits.get_raw_block(pos) >= 0 or full.has(pos) \
						or server.waystone_keeper.build_refusal(pos) != "" or server.bases.build_refusal(sp.key, pos) != "":
					continue
				if Glean.item_at(TEST_SEED, Blocks.LEAVES, pos) == "":
					plain = pos
				elif full.size() < 2:
					full.append(pos)
		if full.size() == 2 and plain.x >= 0:
			break
	check(full.size() == 2 and plain.x >= 0, "des feuillages autour du départ (%s, %s)" % [full, plain])
	if full.size() < 2 or plain.x < 0:
		return
	player.flying = true
	_set_inventory({})
	var entries_before := sp.journal.to_save()
	_reset_journal()
	sp.glean = null
	hud.clear_notifications()
	_teleport(player, Vector3(plain) + Vector3(0.5, 1.5, 0.5))
	check(server.handle_break(me, plain) == "" and sp.inventory.to_save() == {"waystone:leaves": 1}, "feuillage sans baies : le bloc seul (%s)" % sp.inventory.to_save())
	_teleport(player, Vector3(full[0]) + Vector3(0.5, 1.5, 0.5))
	check(server.handle_break(me, full[0]) == "" and sp.inventory.to_save() == {"waystone:leaves": 2, berries: 1}, "feuillage à baies : le bloc et une baie (%s)" % sp.inventory.to_save())
	check(sp.journal.has(Journal.MATIERES, berries) and sp.journal.stat(Journal.STAT_GATHERED) == 2.0, "première baie notée au carnet ; seuls les blocs comptent comme ramassés")
	await _frames(1)
	check(_game.inventory.get_item(berries) == 1 and _game.journal.has(Journal.MATIERES, berries), "client : baie reçue et notée")
	check(_has_notification("+ 1 Baies"), "annonce : « + 1 Baies » (%s)" % [hud.get_notification_texts()])
	# Reposé à l'identique, la modification disparaît : le bloc est de nouveau
	# « d'origine », mais on a déjà glané là aujourd'hui.
	check(server.handle_place(me, full[0], Blocks.LEAVES) == "" and world.edits.get_raw_block(full[0]) < 0, "feuillage reposé : plus aucune modification")
	check(server.handle_break(me, full[0]) == "" and sp.inventory.get_item(berries) == 1, "recassé le même jour : pas d'autre baie")
	check(server.handle_place(me, full[0], Blocks.LEAVES) == "", "(reposé)")
	server.set_world_time(server.world_time + 1.0)
	check(server.handle_break(me, full[0]) == "" and sp.inventory.get_item(berries) == 2, "le lendemain : une baie de nouveau")
	await _frames(1)
	check(_has_notification("+ 2 Baies") and _count_notifications("Baies") == 2, "l'annonce encore à l'écran s'allonge : « + 2 Baies » (%s)" % [hud.get_notification_texts()])
	# Un bloc posé par un joueur ne se glane pas.
	_teleport(player, Vector3(full[1]) + Vector3(0.5, 1.5, 0.5))
	server._set_block(full[1], Blocks.MUD)
	check(server.handle_break(me, full[1]) == "" and sp.inventory.get_item(berries) == 2
		and sp.inventory.get_item("waystone:mushroom") == 0, "bloc posé puis recassé : rien à glaner")
	# Plafond du jour atteint : le bloc, sans la baie.
	server._set_block(full[1], Blocks.LEAVES)
	sp.glean = {"day": DayCycle.day_number(server.world_time), "n": WS.GLEAN_DAILY_MAX}
	check(world.edits.get_raw_block(full[1]) < 0 and server.handle_break(me, full[1]) == "" and sp.inventory.get_item(berries) == 2,
		"plafond du jour : le bloc seul")
	server._set_block(full[1], Blocks.LEAVES)
	server._set_block(full[0], Blocks.LEAVES)
	server._set_block(plain, Blocks.LEAVES)
	sp.glean = null
	sp.journal.load_save(entries_before)
	_game.journal.load_save(sp.journal.to_network())

	# Le sac : les blocs à part, provisions puis outils, note en Balade.
	_set_inventory({Blocks.STONE: 2, berries: 3, "waystone:seeds": 4, "waystone:axe": 1})
	hud.open_bag()
	await _frames(2)
	check(bag.block_ids() == [Blocks.STONE] and bag.item_keys(false) == [berries, "waystone:seeds"] and bag.item_keys(true) == ["waystone:axe"],
		"blocs, provisions et trouvailles, outils (%s, %s, %s)" % [bag.block_ids(), bag.item_keys(false), bag.item_keys(true)])
	var texts := _label_texts(bag)
	check(BagPanel.PROVISIONS_TITLE in texts and BagPanel.TOOLS_TITLE in texts and "Baies" in texts and "Hache" in texts
		and BagPanel.NO_HUNGER_NOTE in texts, "sections du sac, note de la Balade (%s)" % [texts])
	check(_forbidden_words(texts).is_empty(), "aucun mot interdit dans le sac (%s)" % [_forbidden_words(texts)])
	var cell := bag.find_child("Provision_%s" % BagPanel.node_key(berries), true, false) as Control
	check(cell != null and not cell is BaseButton and cell.tooltip_text == "Baies — 3 — se glane : feuillage", "une case, pas un bouton (rien dans la barre)")
	bag.hover(berries)
	check(bag._info.text == "Baies — 3 — se glane : feuillage", "survol : « %s »" % bag._info.text)
	bag.hover(Blocks.STONE)
	check(bag._info.text == "Pierre — 2", "survol d'un bloc après un objet : « %s »" % bag._info.text)
	bag.hover(null)
	var tart_texts := bag.get_recipe_texts("berry_tart")
	check("Tourte aux baies ×1" in tart_texts and "Baies 3/4 (feuillage)" in tart_texts and "Œuf 0/1" in tart_texts
		and Recipes.STATION_NEAR["fire"] in tart_texts, "tourte : ingrédients et feu de camp qui manquent (%s)" % [tart_texts])
	check(bag.get_ingredient_color("seed_cake", "waystone:seeds") == BagPanel.ENOUGH_COLOR
		and bag.get_ingredient_color("berry_tart", berries) == BagPanel.MISSING_COLOR, "ingrédients en vert ou en gris")
	check(bag.recipe_order()[0]["key"] == "planks", "sans poste à portée : l'ordre des recettes")
	# En Voyage, pas de note : la nourriture y sert à manger.
	var rules_before := bag.rules
	bag.rules = WorldRules.with_preset(WS.RULES_VOYAGE)
	bag._rebuild_grid()
	check(not BagPanel.NO_HUNGER_NOTE in _label_texts(bag), "Voyage : pas de note")
	bag.rules = rules_before
	# Aucune provision, aucun bloc.
	_set_inventory({"waystone:axe": 1})
	await _frames(1)
	texts = _label_texts(bag)
	check(not BagPanel.PROVISIONS_TITLE in texts and BagPanel.TOOLS_TITLE in texts and not bag._empty_label.visible, "un outil seul : sa section, sac pas vide")
	_set_inventory({})
	await _frames(1)
	check(bag._empty_label.visible and not BagPanel.TOOLS_TITLE in _label_texts(bag), "sac vide : dit une fois")

	# Un feu de camp à portée : la cuisine passe devant, et se fait.
	var spot := full[0] + Vector3i(0, 30, 0)
	_teleport(player, Vector3(spot) + Vector3(0.5, 0.0, 2.5))
	_set_inventory({berries: 4, "waystone:egg": 1})
	server._set_block(spot, Blocks.CAMPFIRE)
	var t0 := Time.get_ticks_msec()
	while not bag.is_station_ok("fire") and Time.get_ticks_msec() - t0 < 3000:
		await process_frame
	check(bag.is_station_ok("fire") and not bag.is_station_ok("bench"), "sac : feu de camp à portée")
	var order: Array = bag.recipe_order().map(func(r: Dictionary) -> String: return r["key"])
	check(order.slice(0, 4) == ["baked_egg", "berry_tart", "seed_cake", "planks"] and order.size() == Recipes.LIST.size()
		and bag._recipe_list.get_child(0) == bag.get_recipe_row("baked_egg"), "recettes du feu d'abord (%s)" % [order])
	check(not Recipes.STATION_NEAR["fire"] in bag.get_recipe_texts("berry_tart"), "feu à portée : plus de mention")
	hud.clear_notifications()
	bag.get_recipe_button("berry_tart", 1).pressed.emit()
	await _frames(2)
	check(_game.inventory.to_save() == {"waystone:berry_tart": 1} and "Tourte aux baies" in _label_texts(bag._items_box),
		"tourte cuite au feu, dans les provisions (%s)" % _game.inventory.to_save())
	check(_has_notification("+ 1 Tourte aux baies") and sp.journal.has(Journal.SAVOIR_FAIRE, "waystone:berry_tart"), "annoncée et notée au carnet")
	bag.close_bag()
	server._set_block(spot, Blocks.AIR)
	server.set_world_time(server.world_time - 1.0)
	sp.inventory.load_dict(inv_start)
	server._send_inventory(sp)
	_teleport(player, back)
	player.flying = false


## Textes de toutes les étiquettes visibles sous `node`.
func _label_texts(node: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for l: Label in node.find_children("*", "Label", true, false):
		if not l.is_queued_for_deletion():
			out.append(l.text)
	return out


## Règles du monde et compteur de jours dans la partie solo (monde de test
## en Balade) : règles reçues, ligne du pause, ligne du jour, carte de
## l'aube, garde-fou du serveur appliqué selon les règles.
func _test_solo_rules_and_days() -> void:
	var server: GameServer = _game.server
	var sky: SkyController = _game.sky
	var hud: Hud = _game.hud
	var player: Player = _game.local_player
	var me := WS.SERVER_PEER_ID
	var sp: ServerPlayer = server.get_player(me)
	var info := server.world_info_for(sp, [])
	check(info.get("rules") == {"preset": WS.RULES_BALADE, "values": {WS.RULE_FREE_FLIGHT: true,
		WS.RULE_WAYSTONES: true, WS.RULE_OFFERING_RANGE: [4, 6], WS.RULE_BODY: false, WS.RULE_APPETITE: false,
		WS.RULE_ANIMALS: false}},
		"world_info : règles du monde (%s)" % [info.get("rules")])
	check(_game.world_rules.preset == WS.RULES_BALADE and player.rules.free_flight(), "client : Balade reçue")
	check(hud.get_rules_line() == "Règles du monde : Balade", "menu pause : « %s »" % hud.get_rules_line())
	# Ligne du jour, en haut à gauche ; cachée quand F3 est ouvert.
	server.set_world_time(floorf(server.world_time) + 0.5)
	await _frames(2)
	check(hud.day_line_text() == DayCycle.day_line_text(sky.time) and hud.day_line_text().ends_with("· midi"),
		"ligne du jour : « %s »" % hud.day_line_text())
	hud.debug_label.visible = true
	await _frames(2)
	check(hud.day_line_text() == "", "cachée quand F3 est ouvert")
	hud.debug_label.visible = false
	await _frames(2)
	check(hud.day_line_text() != "", "de retour quand F3 se ferme")
	# Plusieurs jours sautés d'un coup : une seule carte de l'aube.
	var cards := hud.dawn_cards_shown
	server.set_world_time(floorf(server.world_time) + 3.4)
	await _frames(2)
	check(hud.dawn_cards_shown == cards + 1, "saut de trois jours : une seule carte (%d)" % (hud.dawn_cards_shown - cards))
	check(hud.dawn_card_text() == "Jour %d" % DayCycle.day_number(server.world_time), "carte : « %s »" % hud.dawn_card_text())
	# L'heure qui recule (commande d'administration) : pas de carte.
	server.set_world_time(server.world_time - 1.0)
	await _frames(2)
	check(hud.dawn_cards_shown == cards + 1, "l'heure qui recule ne montre pas de carte")
	# Garde-fou : en Balade, rien n'est bridé ; en Voyage, le serveur bride.
	var far := sp.position + Vector3(WS.PLAYER_FLY_SPEED, 0, 0)
	var keep_rules := server.save.rules
	var keep_pos := sp.position
	for rules_case: Array in [[WS.RULES_BALADE, true], [WS.RULES_VOYAGE, false]]:
		server.save.rules = WorldRules.with_preset(rules_case[0])
		sp.position = keep_pos
		sp.start_tracking(Time.get_ticks_msec() - 1000)
		server._update_position(me, far)
		var moved := Vector2(sp.position.x - keep_pos.x, sp.position.z - keep_pos.z).length()
		check((moved > WS.VOYAGE_MAX_HORIZONTAL_SPEED + 0.5) == rules_case[1],
			"serveur, %s : %.1f blocs acceptés en 1 s" % [rules_case[0], moved])
	server.save.rules = keep_rules
	sp.position = player.global_position
	sp.start_tracking(Time.get_ticks_msec())


## Compte les touches qui arrivent jusqu'au jeu (_unhandled_input).
class KeyProbe extends Node:
	var seen := 0

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventKey:
			seen += 1


# --- Cycle jour/nuit et lumières en partie solo (jalon 6) ------------------------------

func _test_solo_time() -> void:
	var server: GameServer = _game.server
	var sky: SkyController = _game.sky
	var hud: Hud = _game.hud
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	# L'heure avance côté serveur : DAY_LENGTH secondes par jour.
	var t0 := server.world_time
	var steps := 30
	await _frames(steps)
	var advanced := server.world_time - t0
	var expected := steps / float(Engine.physics_ticks_per_second) / WS.DAY_LENGTH
	check(absf(advanced - expected) < 2.0 / Engine.physics_ticks_per_second / WS.DAY_LENGTH,
		"l'heure avance de %.7f jour en %d pas (attendu %.7f)" % [advanced, steps, expected])
	check(server.world_info_for(sp, []).get("time") == server.world_time, "world_info contient l'heure")
	check(sky.running and absf(sky.time - server.world_time) < WS.TIME_SNAP,
		"l'horloge du client suit le serveur (%f / %f)" % [sky.time, server.world_time])

	# La nuit : le serveur change l'heure, le client se recale d'un coup.
	var night := floorf(server.world_time) + 0.95
	var falls := _count_notifications(SkyController.NIGHTFALL_TEXT)
	server.set_world_time(night)
	await _frames(2)
	check(absf(sky.time - night) < 1e-3, "recalage immédiat sur un grand écart (%f)" % sky.time)
	check(sky.daylight == 0.0 and sky.is_night(), "nuit pleine")
	check(not _game.get_node("Sun").visible and _game.get_node("Moon").visible
		and is_equal_approx(_game.get_node("Moon").light_energy, WS.MOON_ENERGY), "soleil couché, lune levée")
	var env: Environment = _game.get_node("WorldEnvironment").environment
	check(is_equal_approx(env.ambient_light_energy, WS.NIGHT_AMBIENT * SkyController.ambient_factor()), "la nuit reste claire (ambiance %.2f)" % env.ambient_light_energy)
	check(env.adjustment_enabled and is_equal_approx(env.adjustment_saturation, WS.NIGHT_SATURATION)
		and env.ambient_light_color.s <= WS.NIGHT_LIGHT_MAX_SATURATION, "nuit : couleurs éteintes, ambiance bleu-gris")
	var mat := env.sky.sky_material as ProceduralSkyMaterial
	check(mat.sky_top_color.get_luminance() < WS.SKY_DAY_TOP.get_luminance() * 0.5
		and env.fog_light_color == mat.sky_horizon_color, "ciel de nuit, brouillard de la couleur de l'horizon")
	check(_count_notifications(SkyController.NIGHTFALL_TEXT) == falls + 1, "« La nuit tombe » annoncé une fois")
	check(hud._debug_text().contains("Heure : " + DayCycle.clock_text(sky.time)), "debug : « %s »" % DayCycle.clock_text(sky.time))
	# Petit écart : rattrapé en douceur, sans saut.
	sky.time -= WS.TIME_SNAP * 0.5
	var behind := sky.time
	_game.receive_time(server.world_time)
	check(sky.time == behind, "petit écart : pas de saut")
	var t_start := Time.get_ticks_msec()
	while absf(sky.time - (server.world_time)) > WS.TIME_SNAP * 0.1 and Time.get_ticks_msec() - t_start < 10000:
		await process_frame
	check(absf(sky.time - server.world_time) <= WS.TIME_SNAP * 0.1, "petit écart rattrapé (%f / %f)" % [sky.time, server.world_time])
	check(_count_notifications(SkyController.NIGHTFALL_TEXT) == falls + 1, "pas de nouvelle annonce en se recalant")
	# Une heure envoyée par le serveur (toutes les TIME_SYNC_INTERVAL secondes).
	sky.time += 0.3
	server._broadcast_time()
	await _frames(1)
	check(absf(sky.time - server.world_time) < WS.TIME_SNAP, "heure reçue par receive_time (%f)" % sky.time)
	check(server._time_timer.wait_time == WS.TIME_SYNC_INTERVAL and not server._time_timer.is_stopped(),
		"envoi régulier de l'heure")

	# Le jour revient : la carte de l'aube (et plus de notification).
	var rises := hud.dawn_cards_shown
	server.set_world_time(floorf(server.world_time) + 1.5)
	await _frames(2)
	check(sky.daylight == 1.0 and not sky.is_night() and _game.get_node("Sun").visible
		and not _game.get_node("Moon").visible, "plein jour : soleil, pas de lune")
	check(hud.dawn_cards_shown == rises + 1 and hud.dawn_card_text() == "Jour %d" % DayCycle.day_number(sky.time),
		"carte de l'aube montrée une fois (« %s »)" % hud.dawn_card_text())
	check(_count_notifications(SkyController.DAWN_TEXT) == 0, "« Le soleil se lève » n'est plus une notification")
	check(is_equal_approx(env.ambient_light_energy, WS.DAY_AMBIENT * SkyController.ambient_factor())
		and env.adjustment_saturation == 1.0, "ambiance de jour, couleurs du jour")
	server.set_world_time(-5.0)
	check(server.world_time >= 0.0, "heure négative refusée")

	# Sauvegardée avec le monde, relue au rechargement.
	server.set_world_time(5.25)
	server.save_all()
	var stored: Variant = JSON.parse_string(FileAccess.get_file_as_string(server.save.get_dir().path_join("world.json")))
	check(stored is Dictionary and absf(float(stored.get("world_time", -1.0)) - 5.25) < 1e-3,
		"heure écrite dans world.json (%s)" % [stored.get("world_time") if stored is Dictionary else null])
	var saved: float = server.save.world_time
	_stop_game()
	await process_frame
	var p2: Player = await _start_game()
	check(p2 != null, "la partie redémarre")
	if p2 == null:
		return
	check(_game.server.save.world_time == saved, "heure relue (%f)" % _game.server.save.world_time)
	check(_game.server.world_time >= saved and _game.server.world_time - saved < 0.01,
		"le monde reprend à son heure (%f)" % _game.server.world_time)
	check(absf(_game.sky.time - _game.server.world_time) < WS.TIME_SNAP, "le client la reçoit à l'arrivée")


func _test_solo_surface_props() -> void:
	if not VisualSettings.props_enabled():
		return
	var props: SurfaceProps = _game.surface_props
	check(props != null, "éléments décoratifs actifs")
	if props == null:
		return
	var player: Player = _game.local_player
	var server: GameServer = _game.server
	var world: World = _game.world
	var waited := 0
	while (props.get_chunk_count() < 9 or not props.is_idle()) and waited < 600:
		await process_frame
		waited += 1
	check(props.get_chunk_count() >= 9, "carrés calculés autour du joueur (%d)" % props.get_chunk_count())
	# Boules de feuillage de près : sans fondu (une boule en fondu est
	# transparente, les arêtes des troncs derrière apparaîtraient à travers).
	var near_blobs := 0
	var faded_near := 0
	for mmi in props.find_children("*", "MultiMeshInstance3D", true, false):
		if mmi.get_meta("kind") == PropMeshes.Kind.LEAF_BLOB and mmi.visibility_range_begin == 0.0:
			near_blobs += 1
			if mmi.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED \
					or mmi.visibility_range_end_margin != 0.0:
				faded_near += 1
	check(near_blobs > 0 and faded_near == 0, "boules proches sans fondu (%d/%d)" % [faded_near, near_blobs])
	# Ombres des éléments : en détail à moins de props_shadow_chunks carrés du
	# joueur ; au-delà, celle de la boule simple (ombre seule), aucune pour
	# les roseaux et les troncs à pans ; les boules lointaines ont toujours la leur.
	var shadow_chunks: int = VisualSettings.get_value("props_shadow_chunks")
	var here := SurfaceProps.chunk_key(floori(player.global_position.x), floori(player.global_position.z))
	var far_mesh := PropMeshes.get_mesh(PropMeshes.Kind.LEAF_BLOB_FAR)
	var lod: float = VisualSettings.get_value("leaf_lod_distance")
	var eye: Vector3 = player.camera.global_position
	var counts := {"near": 0, "far": 0, "proxy": 0, "proxy_in_range": 0}
	var shadow_wrong := 0
	# Carrés dont les boules fines, au-delà des ombres détaillées, sont à
	# portée de dessin (centre de leur boîte à moins de leaf_lod_distance de
	# la caméra) : chacun doit avoir son ombre seule.
	var fine_in_range := {}
	var proxy_keys := {}
	var fine_blobs := 0
	var bound_wrong := 0
	for mmi in props.find_children("*", "MultiMeshInstance3D", true, false):
		var k: Vector2i = mmi.get_parent().get_meta("key")
		var ring := maxi(absi(k.x - here.x), absi(k.y - here.y))
		var near := ring <= shadow_chunks
		var casts: bool = mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var expected := false
		var in_range: bool = (mmi.global_transform * mmi.get_aabb().get_center()).distance_to(eye) < lod
		if mmi.has_meta("shadow_proxy"):
			expected = SurfaceProps.shadow_proxy_needed(ring, shadow_chunks, lod)
			casts = mmi.visible and mmi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY \
				and mmi.multimesh.mesh == far_mesh
			proxy_keys[k] = true
			if casts:
				counts["proxy"] += 1
				if in_range:
					counts["proxy_in_range"] += 1
		elif mmi.get_meta("kind") == PropMeshes.Kind.LEAF_BLOB and mmi.multimesh.mesh != far_mesh:
			fine_blobs += 1
			if not near and in_range:
				fine_in_range[k] = true
			# Borne de shadow_proxy_needed : centre de la boîte au moins à
			# (anneau - 1) carrés du joueur, moins le débord d'une couronne.
			var c: Vector3 = mmi.global_transform * mmi.get_aabb().get_center()
			var flat := Vector2(c.x - player.global_position.x, c.z - player.global_position.z).length()
			if flat < float((ring - 1) * WS.PROPS_CHUNK) - WS.PROPS_CROWN_OVERHANG:
				bound_wrong += 1
		if not mmi.has_meta("shadow_proxy") and SurfaceProps.SHADOW_KINDS.has(mmi.get_meta("kind")):
			expected = near or mmi.multimesh.mesh == far_mesh
			if casts:
				counts["near" if near else "far"] += 1
		if casts != expected:
			shadow_wrong += 1
	check(counts["near"] > 0 and counts["proxy"] > 0 and shadow_wrong == 0,
		"ombres : détaillées près du joueur, simples au-delà (%s, %d erreurs)" % [counts, shadow_wrong])
	var missing := 0
	for k: Vector2i in fine_in_range:
		if not proxy_keys.has(k):
			missing += 1
	check(missing == 0, "ombre seule là où des boules fines sont à portée hors des ombres détaillées"
		+ " (%d à portée, %d manquantes)" % [counts["proxy_in_range"], missing])
	check(fine_blobs > 0 and bound_wrong == 0,
		"boules fines : centre de la boîte au-delà de la borne de l'ombre seule (%d/%d)" % [bound_wrong, fine_blobs])
	# Une colonne avec un élément, hors de toute base, la plus proche (le
	# joueur s'en approche : l'endroit où l'a laissé le test précédent
	# dépend des lumières déjà posées, pierres rallumées comprises).
	var me := WS.SERVER_PEER_ID
	var p := Vector3i(player.global_position.floor())
	var target := Vector3i(-1, -1, -1)
	for r in range(1, 25):
		for dx in range(-r, r + 1):
			for dz: int in [-r, r]:
				if target.x >= 0:
					continue
				var x := p.x + dx
				var z := p.z + dz
				if props.has_ground_prop_at(x, z) and server.bases.base_at(x, z) == null:
					target = Vector3i(x, world.shape.surface_height(x, z) - 1, z)
	check(target.x >= 0, "un élément près du joueur (%s)" % p)
	if target.x < 0:
		return
	player.flying = true
	_teleport(player, Vector3(target.x + 0.5, target.y + 2.0, target.z + 2.5))
	check(server.handle_break(me, target) == "", "à portée de l'élément")
	await _frames(2)
	check(world.get_block(target) == Blocks.AIR, "bloc dessous cassé")
	waited = 0
	while props.has_ground_prop_at(target.x, target.z) and waited < 120:
		await process_frame
		waited += 1
	check(not props.has_ground_prop_at(target.x, target.z), "l'élément a disparu (%d images)" % waited)
	check(waited <= 10, "et vite (%d images)" % waited)


func _test_block_lights() -> void:
	var player: Player = _game.local_player
	var server: GameServer = _game.server
	var world: World = _game.world
	var me := WS.SERVER_PEER_ID
	var lights: BlockLights = _game.block_lights
	var sources := Blocks.light_sources()
	check(lights.get_light_count() == WS.MAX_BLOCK_LIGHTS, "réserve de %d lumières" % WS.MAX_BLOCK_LIGHTS)
	var row := WS.MAX_BLOCK_LIGHTS + 3
	# Une rangée de terre ferme loin de toute source et de toute base.
	var s := server.spawn_point
	var start := Vector3i(-1, -1, -1)
	for dx in range(WS.BASE_ZONE_HALF + WS.BASE_SPAWN_CLEARANCE + 8, 800, 7):
		for c: Vector2i in [Vector2i(floori(s.x) + dx, floori(s.z) - 40), Vector2i(floori(s.x) - dx, floori(s.z) + 40)]:
			if start.x >= 0:
				continue
			var ok := true
			for i in row:
				var cell := _ground_cell(c + Vector2i(i, 0))
				if not WorldShape.is_inside(cell.x, cell.z) or world.shape.surface_height(c.x + i, c.y) <= WS.SEA_LEVEL + 1 \
						or server.bases.base_at(cell.x, cell.z) != null:
					ok = false
					break
			var first := _ground_cell(c)
			if ok and world.edits.find_blocks_near(first, 2 * WS.BLOCK_LIGHT_VIEW, sources).is_empty():
				start = first
	check(start.x >= 0, "un endroit sans lumière")
	if start.x < 0:
		return
	server.set_world_time(floorf(server.world_time) + 0.95)
	player.flying = true
	_teleport(player, Vector3(start) + Vector3(0.5, 2.0, 2.5))
	await _frames(3)
	check(lights.get_sources().is_empty() and lights.get_visible_count() == 0, "aucune source autour : aucune lumière")

	# Une lanterne posée (par le serveur) éclaire, cassée elle s'éteint.
	_set_inventory({Blocks.LANTERN: row})
	check(server.handle_place(me, start, Blocks.LANTERN) == "", "lanterne posée")
	await _frames(2)
	check(lights.get_sources() == ([start] as Array[Vector3i]) and lights.get_visible_count() == 1,
		"la lanterne éclaire (%s)" % [lights.get_sources()])
	var lamp: OmniLight3D = null
	for c in lights.get_children():
		if c is OmniLight3D and c.visible:
			lamp = c
	var def := Blocks.light_of(Blocks.LANTERN)
	check(lamp != null and lamp.position.is_equal_approx(Vector3(start) + Vector3(0.5, 0.5, 0.5))
		and lamp.light_color.is_equal_approx(def["color"]) and is_equal_approx(lamp.omni_range, def["range"])
		and is_equal_approx(lamp.light_energy, def["energy"]) and not lamp.shadow_enabled,
		"lumière au centre du bloc, couleur, portée et énergie de la lanterne, sans ombres")
	if VisualSettings.midpoly() and VisualSettings.get_value("halo"):
		check(lights.get_halo_count() == 1, "style mid-poly : la lanterne a son halo la nuit")
	check(server.handle_break(me, start) == "", "lanterne cassée")
	await _frames(2)
	check(lights.get_sources().is_empty() and lights.get_visible_count() == 0, "lanterne cassée : plus de lumière")

	# Plus de sources que de lumières : les plus proches sont éclairées.
	for i in row:
		var cell := _ground_cell(Vector2i(start.x + i, start.z))
		_teleport(player, Vector3(cell) + Vector3(0.5, 2.0, 2.5))
		check(server.handle_place(me, cell, Blocks.LANTERN) == "", "lanterne %d posée" % i)
	_teleport(player, Vector3(start) + Vector3(0.5, 2.0, 2.5))
	await _frames(2)
	lights.refresh()
	var lit := lights.get_sources()
	check(lit.size() == WS.MAX_BLOCK_LIGHTS and lights.get_visible_count() == WS.MAX_BLOCK_LIGHTS,
		"%d sources : %d lumières (au plus %d)" % [row, lights.get_visible_count(), WS.MAX_BLOCK_LIGHTS])
	var eye := player.global_position
	var farthest_lit := 0.0
	var sorted := true
	for i in lit.size():
		var d := (Vector3(lit[i]) - eye).length()
		sorted = sorted and d >= farthest_lit - 1e-4
		farthest_lit = maxf(farthest_lit, d)
	var closer_unlit := 0
	for pos in world.edits.find_blocks_near(Vector3i(eye.floor()), WS.BLOCK_LIGHT_VIEW, sources):
		if not lit.has(pos) and (Vector3(pos) - eye).length() < farthest_lit - 1e-4:
			closer_unlit += 1
	check(sorted and closer_unlit == 0, "les plus proches d'abord (%d source(s) plus proche(s) sans lumière)" % closer_unlit)

	# Le jour, elles s'éteignent.
	server.set_world_time(floorf(server.world_time) + 1.5)
	await _frames(2)
	check(lights.get_visible_count() == 0 and lights.get_sources().size() == WS.MAX_BLOCK_LIGHTS
		and lights.get_halo_count() == 0, "plein jour : lumières et halos cachés (sources gardées)")
	server.set_world_time(floorf(server.world_time) + 0.8)
	await _frames(2)
	var dusk_energy := 0.0
	for c in lights.get_children():
		if c is OmniLight3D and c.visible:
			dusk_energy = maxf(dusk_energy, c.light_energy)
	check(lights.get_visible_count() == WS.MAX_BLOCK_LIGHTS and dusk_energy > 0.0 and dusk_energy < def["energy"],
		"au crépuscule : allumées, moins fort (%.2f)" % dusk_energy)

	# Loin des sources : plus rien (relevé quand le joueur s'est déplacé).
	_teleport(player, Vector3(start) + Vector3(0.5 - 3 * WS.BLOCK_LIGHT_VIEW, 40.0, 0.5))
	var t0 := Time.get_ticks_msec()
	while not lights.get_sources().is_empty() and Time.get_ticks_msec() - t0 < 5000:
		await process_frame
	check(lights.get_sources().is_empty() and lights.get_visible_count() == 0, "loin des lanternes : aucune lumière")
	_teleport(player, Vector3(start) + Vector3(0.5, 2.0, 2.5))
	t0 = Time.get_ticks_msec()
	while lights.get_sources().is_empty() and Time.get_ticks_msec() - t0 < 5000:
		await process_frame
	check(lights.get_sources().size() == WS.MAX_BLOCK_LIGHTS, "de retour : elles se rallument")

# --- Carnet de route en partie solo (jalon 8) ------------------------------------------

## Remet à zéro le carnet du joueur local (serveur et copie du client) et les
## découvertes du monde, de jour (jour de voyage déjà compté).
func _reset_journal() -> void:
	var server: GameServer = _game.server
	var sp: ServerPlayer = server.get_player(WS.SERVER_PEER_ID)
	sp.journal = Journal.new()
	sp.journal.last_day = DayCycle.day_number(server.world_time)
	_game.journal.load_save(null)
	server.save.discoveries = Discoveries.new()
	_game.discoveries.load_save(null)
	server.journal_keeper._watches[WS.SERVER_PEER_ID] = JournalKeeper.RegionWatch.new()


## Attend que le HUD montre le coin du jour (terrain chargé, F3 fermé), et
## qu'une piste faite juste avant ait fini de s'effacer.
func _wait_day_line() -> void:
	var t0 := Time.get_ticks_msec()
	while (_game.hud.day_line_text() == "" or _game.local_player.waiting_for_terrain
			or _game.hud.is_piste_finishing()) and Time.get_ticks_msec() - t0 < 30000:
		await process_frame
	await _frames(3)


## Messages du carnet (« Carnet : … ✎ ») qui nomment `entry_name`.
func _carnet_notifications(entry_name: String) -> int:
	var n := 0
	for text in _game.hud.get_notification_texts():
		if text.begins_with("Carnet : ") and entry_name in text:
			n += 1
	return n


## Le serveur tient le carnet : chaque événement accepté (et seulement
## accepté) y est noté, envoyé au joueur, gardé à la sauvegarde ; pistes du
## HUD calculées de la copie du client.
func _test_solo_journal() -> void:
	var server: GameServer = _game.server
	var keeper: JournalKeeper = server.journal_keeper
	var hud: Hud = _game.hud
	var player: Player = _game.local_player
	var world: World = _game.world
	var me := WS.SERVER_PEER_ID
	var sp: ServerPlayer = server.get_player(me)
	check(WS.PROTOCOL_VERSION >= 14, "protocole 14 ou plus (carnet de route)")
	check(keeper != null and keeper.get_parent() == server, "le serveur tient le carnet (JournalKeeper)")
	var s := server.spawn_point
	player.flying = true
	_teleport(player, s + Vector3(0, 1, 0)) # au-dessus du bloc à casser
	server.set_world_time(floorf(server.world_time) + 1.4)
	_reset_journal()
	hud.set_pistes_shown(true)
	await _wait_day_line()

	# Nouveau joueur : carnet vide, première piste « casser ».
	var info := server.world_info_for(sp, [])
	check(info.get("journal") is Dictionary and info["journal"].get("entries") is Dictionary
		and info.get("discoveries") is Dictionary and info.get("had_guests") is bool,
		"world_info : journal, discoveries, had_guests")
	check(hud.piste_key() == "waystone:piste.break", "première piste : casser (%s)" % hud.piste_key())
	check(hud.piste_text().contains("clic gauche") and not hud.piste_text().contains("{"),
		"touche réelle dans la piste : « %s »" % hud.piste_text())
	var piste_line := hud.top_left.get_node_or_null("PisteLine")
	check(piste_line != null and piste_line.get_index() > hud.top_left.get_node("DayLine").get_index(),
		"la piste est sous la ligne du jour")
	# Le soir : la piste du soir passe devant ; le jour revenu, elle attend.
	server.set_world_time(floorf(server.world_time) + WS.PISTE_EVENING_PHASE + 0.04)
	await _wait_day_line()
	check(hud.piste_key() == "waystone:piste.evening", "le soir : piste du soir (%s)" % hud.piste_key())
	server.set_world_time(floorf(server.world_time) + 1.4)
	await _wait_day_line()
	check(hud.piste_key() == "waystone:piste.break", "le jour revenu : de nouveau « casser »")
	_reset_journal()

	# Casser : la matière, « ramassés » +1, copie du client, notification.
	_set_inventory({})
	var below := _ground_cell(Vector2i(floori(s.x), floori(s.z))) + Vector3i.DOWN
	var original := world.get_block(below)
	var drop := Blocks.drop_of(original)
	var drop_key := Blocks.text_key(drop)
	check(Blocks.is_breakable(original) and Journal.is_material(drop), "bloc cassable sous les pieds (%s)" % drop_key)
	server.request_break.rpc_id(me, below, sp.position)
	await _frames(2)
	check(sp.journal.has(Journal.MATIERES, drop_key), "serveur : matière notée (%s)" % drop_key)
	check(sp.journal.stat(Journal.STAT_GATHERED) == 1.0, "serveur : un bloc ramassé")
	check(_game.journal.has(Journal.MATIERES, drop_key), "client : copie à jour")
	var drop_name := CarnetContent.name_of(Journal.MATIERES, drop_key)
	check(_carnet_notifications(drop_name) == 1, "notification « Carnet : %s ✎ » (%s)" % [drop_name, hud.get_notification_texts()])
	check(server.save.discoveries.by_of(Journal.MATIERES, drop_key) == sp.nickname
		and _game.discoveries.by_of(Journal.MATIERES, drop_key) == sp.nickname,
		"découvert d'abord par %s (serveur et client)" % sp.nickname)
	await _frames(2)
	check(hud.is_piste_finishing() and hud.piste_key() == "waystone:piste.break", "piste faite : trait d'encre")
	var t_fade := Time.get_ticks_msec()
	while hud.is_piste_finishing() and Time.get_ticks_msec() - t_fade < 5000:
		await process_frame
	await _frames(3)
	check(hud.piste_key() == "waystone:piste.wood", "puis la suivante : le bois (%s)" % hud.piste_key())
	check(_carnet_notifications(drop_name) == 1, "une seule notification pour cette matière")
	# Le même bloc reposé puis recassé : rien de nouveau, mais compté.
	check(server.handle_place(me, below, drop) == "", "bloc reposé")
	check(sp.journal.stat(Journal.STAT_PLACED) == 1.0, "serveur : un bloc posé")
	check(not sp.journal.has(Journal.SAVOIR_FAIRE, Journal.LIGHT_NIGHT), "un bloc qui n'éclaire pas : pas de « Allumer la nuit »")
	check(server.handle_break(me, below) == "", "recassé")
	await _frames(2)
	check(sp.journal.stat(Journal.STAT_GATHERED) == 2.0 and _carnet_notifications(drop_name) == 1,
		"déjà notée : pas de nouvelle notification")
	server.handle_place(me, below, drop)
	# Refusé : rien.
	var far_cell := below + Vector3i(40, 0, 0)
	check(server.handle_break(me, far_cell) == "trop loin" and sp.journal.stat(Journal.STAT_GATHERED) == 2.0,
		"cassure refusée : rien de noté")

	# Entrées qui se suivent de près : un seul message.
	await create_timer(WS.JOURNAL_NOTIFY_GROUP + 0.2).timeout
	var carnet_before := _count_notifications("Carnet : ")
	_game.receive_journal_entry(Journal.ETAPES, Journal.ONE_KM, {Journal.ENTRY_DAY: 1})
	_game.receive_journal_entry(Journal.ETAPES, Journal.LONG_VOYAGE, {Journal.ENTRY_DAY: 1})
	var grouped := Hud.carnet_notice(PackedStringArray([CarnetContent.name_of(Journal.ETAPES, Journal.ONE_KM),
		CarnetContent.name_of(Journal.ETAPES, Journal.LONG_VOYAGE)]))
	check(_count_notifications("Carnet : ") == carnet_before + 1 and _has_notification(grouped),
		"deux entrées de suite : « %s »" % grouped)
	# Au plus WS.JOURNAL_NOTIFY_MAX_NAMES noms par message : au-delà, un nouveau.
	var more: Array[String] = [Journal.ONE_WEEK, Journal.ALL_REGIONS, Journal.UNDERGROUND, Journal.WORLD_EDGE]
	var names := PackedStringArray([CarnetContent.name_of(Journal.ETAPES, Journal.ONE_KM),
		CarnetContent.name_of(Journal.ETAPES, Journal.LONG_VOYAGE)])
	for key in more:
		_game.receive_journal_entry(Journal.ETAPES, key, {Journal.ENTRY_DAY: 1})
		names.append(CarnetContent.name_of(Journal.ETAPES, key))
	var first_group := Hud.carnet_notice(names.slice(0, WS.JOURNAL_NOTIFY_MAX_NAMES))
	var next_group := Hud.carnet_notice(names.slice(WS.JOURNAL_NOTIFY_MAX_NAMES, 2 * WS.JOURNAL_NOTIFY_MAX_NAMES))
	check(WS.JOURNAL_NOTIFY_MAX_NAMES == 3 and _count_notifications("Carnet : ") == carnet_before + 2
		and _has_notification(first_group) and _has_notification(next_group),
		"six entrées de suite : deux messages de trois noms (%s)" % [hud.get_notification_texts()])
	# Annonces masquées (captures) : noté quand même, sans message.
	hud.carnet_notices_shown = false
	_game.receive_journal_entry(Journal.ETAPES, Journal.FIRST_NIGHT, {Journal.ENTRY_DAY: 1})
	check(_game.journal.has(Journal.ETAPES, Journal.FIRST_NIGHT) and _count_notifications("Carnet : ") == carnet_before + 2,
		"annonces masquées : noté, sans message")
	hud.carnet_notices_shown = true
	hud.clear_notifications()
	check(hud.get_notification_texts().is_empty(), "messages effacés")
	_game.journal.load_save(sp.journal.to_network()) # la copie suit le serveur

	# Fabriquer : la recette ; refusée : rien ; produit d'une recette : pas une matière.
	# La découverte du monde part avant l'entrée du carnet (même canal fiable) :
	# quand le message « Carnet : Planches » s'affiche, elle est déjà connue.
	# Messages effacés juste avant : l'entrée ne peut pas être regroupée avec
	# un message du carnet encore affiché (Hud.journal_noted), elle crée son
	# propre message, quelles que soient les étapes d'avant.
	hud.clear_notifications()
	var by_at_notice := []
	var on_notice := func(node: Node) -> void:
		if node is Label and (node as Label).text.begins_with("Carnet : "):
			by_at_notice.append(_game.discoveries.by_of(Journal.SAVOIR_FAIRE, "waystone:planks"))
	var notices := hud.get_node("Notifications")
	notices.child_entered_tree.connect(on_notice)
	_set_inventory(Recipes.find("planks")["in"])
	check(server.handle_craft(me, "planks", 1) == "", "planches fabriquées")
	notices.child_entered_tree.disconnect(on_notice)
	check(by_at_notice == [sp.nickname],
		"découverte des planches reçue avant l'entrée du carnet (%s)" % [by_at_notice])
	check(sp.journal.has(Journal.SAVOIR_FAIRE, "waystone:planks"), "savoir-faire : planches")
	check(not sp.journal.has(Journal.MATIERES, Blocks.text_key(Blocks.PLANKS)), "les planches ne sont pas une matière")
	_set_inventory({})
	check(server.handle_craft(me, "workbench", 1) != "", "établi refusé (pas de planches)")
	check(not sp.journal.has(Journal.SAVOIR_FAIRE, "waystone:workbench"), "fabrication refusée : rien de noté")
	await _frames(2)
	check(_game.journal.has(Journal.SAVOIR_FAIRE, "waystone:planks"), "client : planches notées")

	# Fonder une base (totem) : « Fonder sa base », pas « Allumer la nuit » ;
	# une lanterne : « Allumer la nuit ».
	var shape: WorldShape = world.shape
	var cz := floori(s.z)
	var cx := floori(s.x) - (WS.BASE_ZONE_HALF + WS.BASE_SPAWN_CLEARANCE + 1)
	while shape.surface_height(cx, cz) <= WS.SEA_LEVEL + 1:
		cx -= 1
	var totem := _ground_cell(Vector2i(cx, cz))
	_teleport(player, Vector3(totem) + Vector3(0.5, 3.0, 3.5))
	await _frames(3)
	var bases_before := server.bases.bases.size()
	var refusal := server.handle_place(me, totem, Blocks.TOTEM)
	check(refusal == "", "totem posé (%s)" % refusal)
	check(sp.journal.has(Journal.SAVOIR_FAIRE, Journal.FOUND_BASE), "savoir-faire : fonder sa base")
	check(not sp.journal.has(Journal.SAVOIR_FAIRE, Journal.LIGHT_NIGHT), "le totem n'allume pas la nuit")
	var lamp := _ground_cell(Vector2i(totem.x + 1, totem.z + 1))
	_set_inventory({Blocks.LANTERN: 1})
	refusal = server.handle_place(me, lamp, Blocks.LANTERN)
	check(refusal == "", "lanterne posée (%s)" % refusal)
	check(sp.journal.has(Journal.SAVOIR_FAIRE, Journal.LIGHT_NIGHT), "savoir-faire : allumer la nuit")
	check(not sp.journal.has(Journal.MATIERES, Blocks.text_key(Blocks.LANTERN)), "la lanterne n'est pas une matière")
	server.handle_break(me, lamp)
	server.handle_break(me, totem)
	check(server.bases.bases.size() == bases_before, "(base de l'essai retirée)")
	_set_inventory({})

	# Radeau : appeler, prendre la barre ; aide aux touches réelles ; distance en radeau.
	if _raft_spot != null:
		var spot: Vector3 = _raft_spot
		_teleport(player, spot + Vector3(0, 4, 5))
		await _frames(3)
		check(server.handle_summon_raft(me, spot, 0.0) == "", "radeau appelé")
		check(sp.journal.has(Journal.SAVOIR_FAIRE, Journal.SUMMON_RAFT), "savoir-faire : appeler le radeau")
		var raft := server.vehicles.raft_of_owner(sp.key)
		await _frames(3)
		var raft_node: Raft = _game.rafts.get(raft.id)
		player.flying = false
		_teleport(player, raft_node.seat_global_position())
		await _frames(2)
		check(server.handle_drive(me, raft.id) == "", "à la barre")
		check(sp.journal.has(Journal.SAVOIR_FAIRE, Journal.TAKE_HELM), "savoir-faire : prendre la barre")
		await _frames(3)
		var hint := hud.hint_text()
		check(hint.contains("lâcher la barre") and hint.contains(KeyLabels.of("interact"))
			and hint.contains(KeyLabels.of("move_forward")) and not hint.contains("{"),
			"aide de la barre aux touches réelles : « %s »" % hint)
		var raft_before := sp.journal.stat(Journal.STAT_BY_RAFT)
		var foot_before := sp.journal.stat(Journal.STAT_ON_FOOT)
		sp.start_tracking(Time.get_ticks_msec() - 1000)
		server._update_position(me, sp.position + Vector3(3, 0, 0))
		check(is_equal_approx(sp.journal.stat(Journal.STAT_BY_RAFT) - raft_before, 3.0)
			and sp.journal.stat(Journal.STAT_ON_FOOT) == foot_before,
			"à la barre : 3 blocs comptés en radeau (%.2f)" % (sp.journal.stat(Journal.STAT_BY_RAFT) - raft_before))
		server.request_stop_driving()
		player.flying = true
		await _frames(3)
	else:
		check(false, "pas d'eau trouvée pour l'essai du radeau")

	# À pied : la distance acceptée seulement ; un retour à la base (H) n'en
	# ajoute pas, ni la position périmée envoyée juste après.
	_teleport(player, s + Vector3(0, 1, 0))
	await _frames(5)
	var t_off := Time.get_ticks_msec()
	while sp.raft_id != 0 and Time.get_ticks_msec() - t_off < 3000:
		await physics_frame
	check(sp.raft_id == 0, "descendu du radeau")
	player.set_physics_process(false)
	sp.position = s
	sp.start_tracking(Time.get_ticks_msec() - 1000)
	var foot := sp.journal.stat(Journal.STAT_ON_FOOT)
	server._update_position(me, s + Vector3(5, 0, 0))
	check(is_equal_approx(sp.journal.stat(Journal.STAT_ON_FOOT) - foot, 5.0), "5 blocs à pied")
	foot = sp.journal.stat(Journal.STAT_ON_FOOT)
	var before_home := sp.position
	server.handle_go_home(me)
	check(sp.journal.has(Journal.SAVOIR_FAIRE, Journal.GO_HOME), "savoir-faire : rentrer")
	server._update_position(me, before_home + Vector3(30, 0, 0))
	check(sp.journal.stat(Journal.STAT_ON_FOOT) == foot, "retour à la base et position refusée : rien ajouté")
	check(sp.journal.stat(Journal.STAT_HIGHEST) >= floori(s.y) and sp.journal.stat(Journal.STAT_FARTHEST) >= 5.0,
		"plus haut point et plus loin du départ relevés")
	sp.journal.stats[Journal.STAT_ON_FOOT] = WS.JOURNAL_KM - 1.0
	sp.position = s
	sp.start_tracking(Time.get_ticks_msec() - 1000)
	server._update_position(me, s + Vector3(2, 0, 0))
	check(sp.journal.has(Journal.ETAPES, Journal.ONE_KM), "étape : un kilomètre à pied")
	# Un kilomètre en radeau : « Long voyage », sans toucher la distance à pied.
	check(not sp.journal.has(Journal.ETAPES, Journal.LONG_VOYAGE), "pas encore de long voyage")
	sp.journal.stats[Journal.STAT_BY_RAFT] = WS.JOURNAL_KM - 1.0
	foot = sp.journal.stat(Journal.STAT_ON_FOOT)
	var from := sp.position
	sp.position = from + Vector3(2, 0, 0)
	keeper.moved(sp, from, true, true)
	check(sp.journal.has(Journal.ETAPES, Journal.LONG_VOYAGE) and sp.journal.stat(Journal.STAT_ON_FOOT) == foot,
		"étape : un kilomètre en radeau (à pied inchangé)")
	# Le bord du monde : pas au point de départ, oui à deux blocs du bord.
	sp.position = s
	keeper.moved(sp, sp.position, true, false)
	check(not sp.journal.has(Journal.ETAPES, Journal.WORLD_EDGE), "pas de bord du monde au point de départ")
	sp.position = Vector3(WS.PLAYER_BORDER_MARGIN + 2.0, s.y, WS.WORLD_SIZE * 0.5)
	check(WorldShape.edge_factor(floori(sp.position.x), floori(sp.position.z)) <= WS.WORLD_EDGE_FACTOR,
		"(deux blocs du bord : facteur de bord assez bas)")
	keeper.moved(sp, sp.position, true, false)
	check(sp.journal.has(Journal.ETAPES, Journal.WORLD_EDGE), "étape : le bord du monde")
	sp.position = s
	# Une semaine : au WS.JOURNAL_WEEK_DAYS-ième jour de voyage, pas avant.
	var today := DayCycle.day_number(server.world_time)
	sp.journal.stats[Journal.STAT_DAYS] = float(WS.JOURNAL_WEEK_DAYS - 2)
	sp.journal.last_day = today - 1
	keeper.count_day(sp)
	check(not sp.journal.has(Journal.ETAPES, Journal.ONE_WEEK), "six jours : pas encore une semaine")
	sp.journal.last_day = today - 1
	keeper.count_day(sp)
	check(sp.journal.stat(Journal.STAT_DAYS) == float(WS.JOURNAL_WEEK_DAYS)
		and sp.journal.has(Journal.ETAPES, Journal.ONE_WEEK), "étape : une semaine sur l'île")
	player.set_physics_process(true)
	_teleport(player, s)
	await _frames(3)

	# La nuit tombe : première nuit ; un nouveau jour : un jour de voyage.
	var t := floorf(server.world_time) + 0.4
	server.set_world_time(t)
	var days := sp.journal.stat(Journal.STAT_DAYS)
	server.set_world_time(floorf(t) + DayCycle.nightfall_phase() + 0.01)
	check(sp.journal.has(Journal.ETAPES, Journal.FIRST_NIGHT), "étape : première nuit")
	server.set_world_time(floorf(t) + 1.4)
	check(sp.journal.stat(Journal.STAT_DAYS) == days + 1.0
		and sp.journal.last_day == DayCycle.day_number(server.world_time), "nouveau jour : un jour de voyage de plus")
	server.set_world_time(floorf(t) + 1.5)
	check(sp.journal.stat(Journal.STAT_DAYS) == days + 1.0, "même jour : pas compté deux fois")

	# Contrées : un relevé par seconde au plus ; notée après 3 s au même endroit.
	server.set_physics_process(false)
	var region := keeper.region_at(sp.position)
	check(not region.is_empty(), "contrée au point de départ (%s)" % region)
	sp.journal.entries[Journal.CONTREES].clear()
	keeper._watches[me] = JournalKeeper.RegionWatch.new()
	var samples := keeper.samples_taken
	for i in 4:
		keeper.tick(0.25)
	check(keeper.samples_taken == samples + 1, "4 × 0,25 s : un seul relevé")
	for i in 11:
		keeper.tick(0.25)
	check(not sp.journal.has(Journal.CONTREES, region), "pas encore notée après 3,75 s")
	keeper.tick(0.25)
	check(sp.journal.has(Journal.CONTREES, region) and keeper.samples_taken == samples + 4,
		"notée après 4 s (4 relevés)")
	check(sp.journal.entry_of(Journal.CONTREES, region).get(Journal.ENTRY_AT) == [floori(sp.position.x), floori(sp.position.z)],
		"avec l'endroit")
	var noted_count := sp.journal.count(Journal.CONTREES)
	for i in 20:
		keeper.tick(0.25)
	check(sp.journal.count(Journal.CONTREES) == noted_count, "une seule fois")
	server.set_physics_process(true)

	# Un autre joueur qui trouve la même chose ne prend pas la découverte.
	var other := ServerPlayer.new(4322, "Autre", "")
	var firsts: Array = []
	var on_noted := func(_id: int, _cat: String, _key: String, first: bool) -> void: firsts.append(first)
	keeper.noted.connect(on_noted)
	check(keeper.note(other, Journal.MATIERES, drop_key), "noté dans le carnet de l'autre")
	keeper.noted.disconnect(on_noted)
	check(firsts == [false] and server.save.discoveries.by_of(Journal.MATIERES, drop_key) == sp.nickname,
		"découvert d'abord par : inchangé (%s)" % server.save.discoveries.by_of(Journal.MATIERES, drop_key))
	# Le tour des contrées : à la cinquième contrée terrestre, pas avant.
	var walker := ServerPlayer.new(4324, "Marcheur", "")
	check(WS.JOURNAL_LAND_REGIONS.size() == 5, "cinq contrées terrestres")
	for i in 4:
		keeper.note(walker, Journal.CONTREES, WS.JOURNAL_LAND_REGIONS[i])
	check(not walker.journal.has_all_land_regions() and not walker.journal.has(Journal.ETAPES, Journal.ALL_REGIONS),
		"quatre contrées : pas encore le tour")
	keeper.note(walker, Journal.CONTREES, WS.JOURNAL_LAND_REGIONS[4])
	check(walker.journal.has_all_land_regions() and walker.journal.has(Journal.ETAPES, Journal.ALL_REGIONS),
		"étape : le tour des contrées")
	var newcomer := ServerPlayer.new(4323, "Nouveau", "")
	check(newcomer.journal.count(Journal.MATIERES) == 0
		and Journal.next_piste(newcomer.journal, 0.4).get("key") == "waystone:piste.break", "nouveau venu : carnet vide")

	# Joueur d'avant le carnet : repris de son inventaire, de sa base, de sa contrée.
	var saved := sp.to_dict()
	saved.erase("journal")
	var veteran := ServerPlayer.new(4321, sp.nickname, sp.proof)
	veteran.load_dict(saved)
	check(veteran.journal_missing, "sauvegarde sans carnet repérée")
	var held := {}
	held[str(Blocks.STONE)] = 3
	held[str(Blocks.PLANKS)] = 2
	veteran.inventory.load_dict(held)
	var discoveries_before: Dictionary = server.save.discoveries.to_save()
	keeper.player_joined(veteran)
	keeper.player_left(veteran.peer_id)
	var vj := veteran.journal
	check(vj.has(Journal.MATIERES, Blocks.text_key(Blocks.STONE)) and not vj.has(Journal.MATIERES, Blocks.text_key(Blocks.PLANKS)),
		"ancien : matières de l'inventaire (%s)" % [vj.keys_of(Journal.MATIERES)])
	check(vj.has(Journal.SAVOIR_FAIRE, Journal.FOUND_BASE) == (server.bases.count_of(veteran.key) > 0), "ancien : base fondée s'il en a une")
	var vregion := keeper.region_at(veteran.position)
	check(vregion.is_empty() or vj.has(Journal.CONTREES, vregion), "ancien : sa contrée (%s)" % vregion)
	check(vj.pistes_done and vj.stat(Journal.STAT_DAYS) == 1.0 and not veteran.journal_missing, "ancien : plus de pistes, un jour")
	check(server.save.discoveries.to_save() == discoveries_before, "ancien : aucune découverte réclamée")

	# Pistes masquées depuis le menu pause, retenu dans le profil.
	var keep_profile: String = _session.profile
	_session.profile = "__test_pistes"
	var profile_path := "user://profil___test_pistes.cfg"
	hud.set_pistes_shown(true)
	check(hud.get_pistes_button_text() == "Pistes : affichées", "bouton : « %s »" % hud.get_pistes_button_text())
	var pistes_button: Button = hud.find_child("PistesButton", true, false)
	pistes_button.pressed.emit()
	await _frames(2)
	check(not hud.pistes_shown and hud.get_pistes_button_text() == "Pistes : masquées" and hud.piste_text() == "",
		"masquées : « %s »" % hud.get_pistes_button_text())
	var cfg := ConfigFile.new()
	check(cfg.load(profile_path) == OK and cfg.get_value("options", "pistes", true) == false
		and not FileAccess.file_exists(profile_path + ".tmp"), "retenu dans le profil ([options] pistes)")
	check(_session.get_pistes_shown() == false, "relu du profil")
	pistes_button.pressed.emit()
	check(hud.pistes_shown and _session.get_pistes_shown(), "de nouveau affichées")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile_path))
	_session.profile = keep_profile

	# Sauvegardé avec le joueur et le monde, relu au rechargement (serveur et client).
	var journal_saved := sp.journal.to_save()
	var discoveries_saved: Dictionary = server.save.discoveries.to_save()
	server.save_all()
	var pfile := server.save.get_dir().path_join(WorldSave.player_file(sp.key))
	var pdata: Variant = JSON.parse_string(FileAccess.get_file_as_string(pfile))
	check(pdata is Dictionary and pdata.get("journal") is Dictionary, "carnet écrit dans %s" % WorldSave.player_file(sp.key))
	var wdata := _read_world_json()
	check(wdata.get("discoveries") is Dictionary and wdata.has("had_guests"), "découvertes écrites dans world.json")
	_stop_game()
	await process_frame
	var p2: Player = await _start_game()
	check(p2 != null, "la partie redémarre")
	if p2 == null:
		return
	var sp2: ServerPlayer = _game.server.get_player(me)
	var all_kept := true
	for cat: String in Journal.CATEGORIES:
		for key: String in journal_saved["entries"][cat]:
			if not sp2.journal.has(cat, key):
				all_kept = false
			if CarnetContent.has_entry(cat, key) and not _game.journal.has(cat, key):
				all_kept = false
	check(all_kept and sp2.journal.count(Journal.MATIERES) > 0, "carnet relu (serveur et client)")
	check(is_equal_approx(sp2.journal.stat(Journal.STAT_ON_FOOT), float(journal_saved["stats"][Journal.STAT_ON_FOOT]))
		and _game.journal.stat(Journal.STAT_ON_FOOT) == sp2.journal.stat(Journal.STAT_ON_FOOT), "statistiques relues")
	check(_game.server.save.discoveries.by_of(Journal.MATIERES, drop_key) == sp.nickname
		and _game.discoveries.by_of(Journal.MATIERES, drop_key) == sp.nickname, "découvertes relues (serveur et client)")
	check(_game.server.save.discoveries.to_save().size() == discoveries_saved.size(), "toutes les catégories de découvertes")


## Le carnet à l'écran en partie : J ouvre et ferme ; le sac et la carte le
## ferment, J les ferme ; Échap ferme ; bouton du menu pause ; carnet à jour
## demandé à l'ouverture (bridé, au seul demandeur) ; dernière piste.
func _test_solo_journal_panel() -> void:
	var hud: Hud = _game.hud
	var server: GameServer = _game.server
	var panel := hud.journal_panel
	var me := WS.SERVER_PEER_ID
	var sp: ServerPlayer = server.get_player(me)
	await _wait_day_line()
	check(panel != null and not panel.visible, "carnet fermé au départ")
	# J ouvre, J ferme ; Échap ferme.
	var asked: int = _game.journals_received
	root.push_input(_key(KEY_J))
	await _frames(3)
	check(panel.visible and not hud.bag_panel.visible and not hud.map_view.visible, "J ouvre le carnet")
	check(hud.day_line_text() == "" and not hud.hotbar.visible, "le carnet ouvert cache le coin du jour et la barre")
	check(not hud._notifications.visible, "le carnet ouvert cache les messages (ils passeraient sur ses onglets)")
	check(_game.journals_received == asked + 1, "carnet à jour reçu à l'ouverture")
	check("\n".join(panel.get_texts()).contains("Carnet de route de %s" % _session.get_nickname()), "au nom du joueur")
	var tab := panel.tab
	var right := InputEventKey.new()
	right.keycode = KEY_RIGHT
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	root.push_input(right)
	await _frames(1)
	check(panel.tab == (tab + 1) % JournalPanel.TAB_NAMES.size(), "→ : onglet suivant")
	root.push_input(_key(KEY_J))
	await _frames(2)
	check(not panel.visible, "J ferme le carnet")
	# Le HUD se règle dans son _process, après ce signal : il faut le suivant.
	await process_frame
	await process_frame
	check(hud._notifications.visible, "les messages reviennent à la fermeture du carnet")
	root.push_input(_key(KEY_J))
	await _frames(2)
	root.push_input(_key(KEY_ESCAPE))
	await _frames(2)
	check(not panel.visible and not hud.pause_panel.visible, "Échap ferme le carnet (sans ouvrir la pause)")
	# Jamais deux panneaux : J ferme le sac, Tab ferme le carnet (et ouvre le sac).
	root.push_input(_key(KEY_TAB))
	await _frames(2)
	check(hud.bag_panel.visible, "Tab : sac ouvert")
	root.push_input(_key(KEY_J))
	await _frames(2)
	check(panel.visible and not hud.bag_panel.visible, "J ferme le sac et ouvre le carnet")
	root.push_input(_key(KEY_TAB))
	await _frames(2)
	check(not panel.visible and hud.bag_panel.visible, "Tab ferme le carnet et ouvre le sac")
	hud.bag_panel.close_bag()
	# La carte : J la ferme ; M ferme le carnet (et ouvre la carte).
	hud.set_map_visible(true)
	root.push_input(_key(KEY_J))
	await _frames(2)
	check(panel.visible and not hud.map_view.visible, "J ferme la carte et ouvre le carnet")
	root.push_input(_key(KEY_M))
	await _frames(2)
	check(not panel.visible and hud.map_view.visible, "M ferme le carnet et ouvre la carte")
	hud.set_map_visible(false)
	# Bouton du menu pause.
	var button: Button = hud.find_child("JournalButton", true, false)
	check(button != null and button.text == "Carnet de route (J)", "bouton « Carnet de route (J) » dans la pause")
	hud.open_pause()
	button.pressed.emit()
	await _frames(2)
	check(panel.visible and not hud.pause_panel.visible, "le bouton ouvre le carnet")
	panel.close_journal()
	# request_journal : au seul demandeur, bridé ; joueur inconnu : rien.
	await create_timer(WS.JOURNAL_REQUEST_INTERVAL + 0.1).timeout
	var received: int = _game.journals_received
	check(server.handle_journal_request(me), "carnet envoyé")
	check(not server.handle_journal_request(me), "redemandé aussitôt : bridé")
	check(not server.handle_journal_request(4400), "joueur inconnu : rien")
	await _frames(2)
	check(_game.journals_received == received + 1, "une seule réponse, au demandeur")
	await create_timer(WS.JOURNAL_REQUEST_INTERVAL + 0.1).timeout
	check(server.handle_journal_request(me), "après %.0f s : de nouveau" % WS.JOURNAL_REQUEST_INTERVAL)
	# Ce qu'envoie le serveur est son carnet (copie du client remplacée).
	sp.journal.add_stat(Journal.STAT_PLACED, 7)
	await create_timer(WS.JOURNAL_REQUEST_INTERVAL + 0.1).timeout
	hud.open_journal()
	await _frames(3)
	check(_game.journal.stat(Journal.STAT_PLACED) == sp.journal.stat(Journal.STAT_PLACED), "chiffres à jour à l'ouverture")
	panel.close_journal()
	# request_pistes_done : pistes_done pour ce joueur ; inconnu : rien.
	sp.journal.pistes_done = false
	check(server.handle_pistes_done(me) and sp.journal.pistes_done, "request_pistes_done : plus de pistes")
	check(not server.handle_pistes_done(4400), "joueur inconnu : rien")
	# La dernière piste (« ouvre ton carnet ») : faite en ouvrant le carnet.
	sp.journal.pistes_done = false
	var all_done := {"entries": {Journal.MATIERES: {"waystone:log": {"day": 1}, "waystone:sand": {"day": 1}},
		Journal.SAVOIR_FAIRE: {}}}
	for key in ["waystone:planks", "waystone:workbench", Journal.FOUND_BASE, Journal.SUMMON_RAFT, Journal.TAKE_HELM,
			Journal.LIGHT_NIGHT]:
		all_done["entries"][Journal.SAVOIR_FAIRE][key] = {"day": 1}
	_game.journal.load_save(all_done)
	hud.set_pistes_shown(true)
	server.set_world_time(floorf(server.world_time) + 1.4)
	await _wait_day_line()
	# Jalon 9 : dans un monde avec des pierres, celle des pierres d'abord ; la
	# Pierre-Mère ne la fait pas, une pierre de chemin si.
	check(hud.piste_key() == "waystone:piste.waystones" and hud.piste_text().contains("(%s)" % KeyLabels.of("toggle_map")),
		"piste des pierres affichée (%s : %s)" % [hud.piste_key(), hud.piste_text()])
	all_done["entries"][Journal.PIERRES] = {WS.MOTHER_KEY: {"day": 1}}
	_game.journal.load_save(all_done)
	await _frames(3)
	check(hud.piste_key() == "waystone:piste.waystones" and not hud.is_piste_finishing(), "la Pierre-Mère vue : pas encore")
	all_done["entries"][Journal.PIERRES]["waystone:stone.4_4"] = {"day": 1}
	_game.journal.load_save(all_done)
	await _frames(3)
	check(hud.is_piste_finishing(), "une pierre de chemin vue : la piste se raye")
	var t_stone := Time.get_ticks_msec()
	while hud.is_piste_finishing() and Time.get_ticks_msec() - t_stone < 5000:
		await process_frame
	await _frames(3)
	check(hud.piste_key() == "waystone:piste.journal", "piste du carnet affichée (%s)" % hud.piste_key())
	await create_timer(WS.JOURNAL_REQUEST_INTERVAL + 0.1).timeout
	hud.open_journal()
	await _frames(3)
	check(sp.journal.pistes_done and _game.journal.pistes_done, "carnet ouvert : pistes_done (serveur et copie)")
	panel.close_journal()
	await _frames(3)
	check(hud.is_piste_finishing() and hud.piste_key() == "waystone:piste.journal", "dernière piste : trait d'encre")
	var t_fade := Time.get_ticks_msec()
	while hud.is_piste_finishing() and Time.get_ticks_msec() - t_fade < 5000:
		await process_frame
	await _frames(3)
	check(hud.piste_key() == "" and hud.piste_text() == "", "plus de piste ensuite")
	# Annonce aux anciens (jalon 9) : regardée une fois par session ; un
	# nouveau monde n'y a pas droit. Pistes finies sans pierre au carnet :
	# une carte de texte, une seule fois.
	check(hud.veteran_notice_checked and not hud.veteran_notice_shown, "début de partie : pas d'annonce aux anciens")
	var kept: Dictionary = _game.journal.to_save()
	var cards: int = hud.text_cards_shown
	_game.journal.load_save({"entries": {Journal.PIERRES: {WS.MOTHER_KEY: {"day": 1}}}, "pistes_done": true})
	hud.veteran_notice_checked = false
	hud._veteran_wait = 0.0
	await create_timer(WS.VETERAN_NOTICE_DELAY + 0.3).timeout
	check(hud.veteran_notice_shown and hud.text_cards_shown == cards + 1
		and hud.text_card()[0] == Hud.VETERAN_NOTICE_TITLE and hud.text_card()[1].contains("(%s)" % KeyLabels.of("toggle_map")),
		"ancien sans pierre : l'annonce (%s)" % [hud.text_card()])
	await create_timer(WS.VETERAN_NOTICE_DELAY + 0.3).timeout
	check(hud.text_cards_shown == cards + 1, "une seule fois par session")
	_game.journal.load_save(kept)
	# Monde : point d'arrivée reçu.
	check(_game.arrival.is_equal_approx(server.spawn_point), "point d'arrivée reçu avec le monde")


## Constante de scenes/game.gd (pas de class_name : Session y est inconnu
## avec -s).
func _game_const(name: String) -> Variant:
	return (_game.get_script() as Script).get_script_constant_map()[name]


## Carte de texte `title` affichée, ou en attente.
func _text_card_has(title: String, text := "") -> bool:
	var hud: Hud = _game.hud
	var cards: Array[PackedStringArray] = hud.queued_text_cards()
	if not hud.text_card().is_empty():
		cards.push_front(hud.text_card())
	for c in cards:
		if c[0] == title and (text.is_empty() or c[1] == text):
			return true
	return false


## Ouvre le carnet sur la page de la Pierre-Mère (onglet Pierres) ; textes
## de la page de droite.
func _open_mother_page() -> String:
	var hud: Hud = _game.hud
	var panel := hud.journal_panel
	await create_timer(WS.JOURNAL_REQUEST_INTERVAL + 0.1).timeout
	hud.open_journal()
	await _frames(3)
	panel.select_tab(JournalPanel.Tab.STONES)
	for i in panel.entry_count():
		panel.select_entry(i)
		if panel.selected_key() == WS.MOTHER_KEY:
			break
	await _frames(2)
	return "\n".join(panel.get_detail_texts())


## Jalon 9, étape 7, en partie : la Pierre-Mère s'embrase devant le joueur
## (carte de texte après celle affichée, cœur et rayon, étape et épilogue),
## l'aurore passe la nuit qui suit (jamais le jour, ni la nuit d'après), la
## carte de l'aube d'après le dit ; le carnet montre l'épilogue et « Revoir
## l'aurore » (ciel assombri chez soi, sans annonce de la nuit) ; un absent
## l'apprend à son retour, une fois ; un joueur venu après voit la Mère
## embrasée, sans épilogue.
func _test_solo_mother() -> void:
	var server: GameServer = _game.server
	var hud: Hud = _game.hud
	var k := server.waystone_keeper
	var me := WS.SERVER_PEER_ID
	var sp: ServerPlayer = server.get_player(me)
	var m := k.state.mother if k != null and k.state != null else null
	check(m != null and k.is_active() and m.placed and not m.lit, "partie : la Mère dort encore")
	if m == null or m.lit or not m.placed:
		return
	var aurora: Aurora = _game.aurora
	var sky: SkyController = _game.sky
	var voiles: MeshInstance3D = aurora.get_node("Voiles")
	# Le lendemain à midi : embrasée de jour, l'aurore la nuit qui suit.
	var f := floorf(server.world_time) + 1.0
	server.set_world_time(f + 0.5)
	await _frames(3)
	# Une pierre endormie de chaque biome terrestre qui ne brûle pas encore,
	# rallumée par Léa (pas dans la partie : ni savoir-faire ni carte chez soi).
	var burning := {}
	var keys := k.state.stones.keys()
	keys.sort()
	for key: String in keys:
		var s: Waystones.Stone = k.state.stones[key]
		if s.lit:
			burning[s.biome] = true
	var todo: Array[String] = []
	for b in Waystones.land_biome_keys():
		if burning.has(b):
			continue
		for key: String in keys:
			var s: Waystones.Stone = k.state.stones[key]
			if s.biome == b and k._top_dormant(s):
				todo.append(key)
				break
	check(not todo.is_empty(), "des biomes dorment encore (%d)" % todo.size())
	var events: Array[String] = []
	var on_mother := func(ev: String) -> void: events.append(ev)
	_game.mother_received.connect(on_mother)
	var lea := ServerPlayer.new(88, "Léa", "")
	var title: String = _game_const("MOTHER_LIT_TITLE")
	for i in todo.size():
		k.relight(todo[i], lea)
		if i < todo.size() - 1:
			check(not m.lit, "pas avant le cinquième biome")
	await _frames(2)
	_game.mother_received.disconnect(on_mother)
	var cm: Waystones.Mother = _game.waystones.mother
	check(m.lit and events == ["lit"] and cm.lit and cm.lit_day == m.lit_day and cm.lit_time == m.lit_time
		and is_equal_approx(m.lit_time, f + 0.5) and m.participants.has("Léa"),
		"embrasée : receive_mother « lit », copie à jour (jour %d)" % cm.lit_day)
	check(_game.world.get_block(m.heart()) == Blocks.MOTHER_LIT and _game.waystone_beams.is_igniting(m.heart()),
		"le cœur s'embrase chez soi, puis son rayon doré")
	check(_text_card_has(title, _game_const("MOTHER_LIT_TEXT")), "carte « %s » (affichée ou après la carte en cours)" % title)
	# Une carte déjà affichée (le fragment de la cinquième pierre) n'est pas
	# coupée : celle de l'embrasement suit.
	if hud.text_card().is_empty() or hud.text_card()[0] != title:
		hud._text_card.visible = false
		await _frames(3)
	check(hud.text_card().size() == 2 and hud.text_card()[0] == title and hud.queued_text_cards().is_empty(),
		"puis montrée : %s" % [hud.text_card()])
	var e := sp.journal.entry_of(Journal.ETAPES, Journal.MOTHER_LIT)
	check(e.get(Journal.ENTRY_ABSENT) == false and e.get(Journal.ENTRY_LIT_DAY) == m.lit_day
		and _game.journal.has(Journal.ETAPES, Journal.MOTHER_LIT)
		and FileAccess.get_file_as_string(WorldSave.world_dir(TEST_WORLD).path_join(WorldSave.player_file(sp.key)))
			.contains(Journal.MOTHER_LIT), "l'étape et son épilogue au carnet (serveur, copie, fichier)")
	# L'aurore : pas de jour ; la nuit qui suit ; le lever : « La Pierre-Mère
	# brûle. » ; pas la nuit d'après.
	await _frames(2)
	check(aurora.shown_strength == 0.0 and not voiles.visible, "de jour : pas d'aurore")
	server.set_world_time(f + 0.9)
	await _frames(3)
	check(aurora.shown_strength > 0.8 and voiles.visible and voiles.global_position.is_equal_approx(
		root.get_camera_3d().global_position), "la nuit : l'aurore (%.2f)" % aurora.shown_strength)
	var cards := hud.dawn_cards_shown
	server.set_world_time(f + 1.3)
	await _frames(3)
	check(hud.dawn_cards_shown == cards + 1 and hud.dawn_card_subtitle() == Aurora.DAWN_TEXT,
		"le lever qui suit : « %s »" % hud.dawn_card_subtitle())
	check(aurora.shown_strength == 0.0, "le jour revenu : plus d'aurore")
	server.set_world_time(f + 1.9)
	await _frames(3)
	check(aurora.shown_strength == 0.0 and not voiles.visible, "la nuit d'après : pas d'aurore")
	server.set_world_time(f + 2.3)
	await _frames(3)
	check(hud.dawn_cards_shown == cards + 2 and hud.dawn_card_subtitle() == SkyController.DAWN_TEXT,
		"le lever d'après : comme tous les jours")
	# Le carnet : page de la Mère, son épilogue et « Revoir l'aurore ».
	var detail: String = await _open_mother_page()
	var panel := hud.journal_panel
	check(detail.contains(JournalPanel.EPILOGUE_TITLE) and detail.contains(JournalPanel.epilogue_of(_game.journal, _session.get_nickname()))
		and detail.contains(JournalPanel.AURORA_BUTTON_TEXT) and not detail.contains(JournalPanel.MOTHER_BEFORE_TEXT)
		and detail.contains("brûle") and panel.aurora_button() != null, "carnet : l'épilogue et « Revoir l'aurore »")
	check(detail.contains("Étaient du voyage") and detail.contains("Léa") and not detail.contains("{"),
		"épilogue rempli (compagnons : %s)" % [m.participants])
	var replays := aurora.replays
	var nightfalls := _count_notifications(SkyController.NIGHTFALL_TEXT)
	panel.aurora_button().pressed.emit()
	await _frames(2)
	check(not panel.visible and aurora.replays == replays + 1 and aurora.is_replaying()
		and _has_notification(_game_const("AURORA_REPLAY_NOTICE")), "« Revoir l'aurore » : le carnet se ferme, elle passe")
	aurora.freeze_replay = WS.AURORA_REPLAY_SECONDS / 2.0
	await _frames(3)
	check(sky.dim == 1.0 and sky.daylight < 0.01 and aurora.shown_strength > 0.9 and voiles.visible,
		"en plein jour : le ciel s'assombrit, l'aurore passe")
	aurora.freeze_replay = -1.0
	aurora._replay_start = -1
	await _frames(3)
	check(sky.dim == 0.0 and sky.daylight > 0.5 and aurora.shown_strength == 0.0 and not aurora.is_replaying()
		and _count_notifications(SkyController.NIGHTFALL_TEXT) == nightfalls, "fini : le jour revient, sans « La nuit tombe. »")
	# Entrée sur la page de la Mère : pareil.
	await _open_mother_page()
	root.push_input(_key(KEY_ENTER))
	await _frames(2)
	check(not panel.visible and aurora.replays == replays + 2, "Entrée : revoir l'aurore")
	aurora._replay_start = -1
	await _frames(2)

	# Absent ce soir-là : il l'apprend à son retour (« Pendant ton absence… »),
	# une fois.
	var lit_day := m.lit_day
	var host_key := sp.key
	var host_file := WorldSave.world_dir(TEST_WORLD).path_join(WorldSave.player_file(host_key))
	_stop_game()
	await process_frame
	var ws_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_ws_file()))
	ws_data["mother"]["absent_keys"] = [host_key.validate_filename()]
	_ws_store_file(JSON.stringify(ws_data))
	var pd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(host_file))
	(pd["journal"]["entries"][Journal.ETAPES] as Dictionary).erase(Journal.MOTHER_LIT)
	# (Et la Mère jamais approchée : sa page reste à l'encre, épilogue compris.)
	(pd["journal"]["entries"][Journal.PIERRES] as Dictionary).erase(WS.MOTHER_KEY)
	var pf := FileAccess.open(host_file, FileAccess.WRITE)
	pf.store_string(JSON.stringify(pd))
	pf.close()
	var p2: Player = await _start_game()
	check(p2 != null, "la partie redémarre")
	if p2 == null:
		return
	hud = _game.hud
	var absent_text: String = _game_const("MOTHER_ABSENT_TEXT") % lit_day
	var mother_name := CarnetContent.name_of(Journal.PIERRES, WS.MOTHER_KEY)
	var waited := 0
	while not (hud.text_card().size() == 2 and hud.text_card()[1] == absent_text) and waited < 120:
		await process_frame
		waited += 1
	check(hud.text_card().size() == 2 and hud.text_card()[0] == mother_name and hud.text_card()[1] == absent_text,
		"au retour : « %s »" % absent_text)
	var back: Dictionary = _game.journal.entry_of(Journal.ETAPES, Journal.MOTHER_LIT)
	check(back.get(Journal.ENTRY_ABSENT) == true and back.get(Journal.ENTRY_LIT_DAY) == lit_day
		and JournalPanel.epilogue_of(_game.journal).contains("Tu n'étais pas là"), "l'épilogue « absent » au carnet")
	check(Journal.entry_day(back) == lit_day and DayCycle.day_number(_game.server.world_time) > lit_day,
		"revenu le jour %d : l'étape datée du jour de l'embrasement (%d), comme l'épilogue"
		% [DayCycle.day_number(_game.server.world_time), Journal.entry_day(back)])
	# Pas coupée : l'annonce aux anciens attend la fin de « Pendant ton absence… ».
	hud.queue_text_card(Hud.VETERAN_NOTICE_TITLE, "…")
	await _frames(3)
	check(hud.text_card().size() == 2 and hud.text_card()[1] == absent_text and hud.queued_text_cards().size() == 1,
		"une carte venue ensuite attend son tour")
	hud._text_queue.clear()
	detail = await _open_mother_page()
	check(detail.contains(JournalPanel.EPILOGUE_TITLE) and detail.contains("Tu n'étais pas là")
		and detail.contains(JournalPanel.AURORA_BUTTON_TEXT) and not detail.contains("Page encore blanche"),
		"sa page de la Mère : l'épilogue « absent » et le bouton")
	hud.journal_panel.close_journal()
	_stop_game()
	await process_frame
	await _start_game()
	hud = _game.hud
	await _frames(30)
	check(not _text_card_has(mother_name, absent_text) and _game.journal.has(Journal.ETAPES, Journal.MOTHER_LIT),
		"la fois d'après : plus rien")
	check(_game.waystones.mother.lit and _game.waystones.mother.lit_time > 0.0
		and _game.world.get_block(_game.waystones.mother.heart()) == Blocks.MOTHER_LIT, "rouverte : la Mère embrasée")

	# Venu après : la Mère embrasée, pas d'épilogue, la ligne « Elle brûlait
	# déjà à ton arrivée. » et le bouton.
	var nick: String = _session._nickname
	_stop_game()
	await process_frame
	_session._nickname = "Nouvelle"
	await _start_game()
	hud = _game.hud
	var sp3: ServerPlayer = _game.server.get_player(me)
	check(sp3 != null and sp3.nickname == "Nouvelle" and not sp3.journal.has(Journal.ETAPES, Journal.MOTHER_LIT)
		and not _game.journal.has(Journal.ETAPES, Journal.MOTHER_LIT), "venue après : pas d'étape")
	check(not JournalPanel.stamp_keys(_game.journal, _game.waystones).has(Journal.MOTHER_LIT), "venue après : pas ce tampon")
	# (Approchée ou non : la page est à l'encre.)
	detail = await _open_mother_page()
	check(detail.contains(JournalPanel.MOTHER_BEFORE_TEXT) and detail.contains(JournalPanel.AURORA_BUTTON_TEXT)
		and not detail.contains(JournalPanel.EPILOGUE_TITLE) and not detail.contains("Page encore blanche"),
		"venue après : « %s » et le bouton" % JournalPanel.MOTHER_BEFORE_TEXT)
	hud.journal_panel.close_journal()
	_session._nickname = nick


## Clic gauche (pressé puis relâché) à la position `pos` de l'écran.
func _click(pos: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = pos
	move.global_position = pos
	root.push_input(move)
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = pos
		e.global_position = pos
		e.pressed = pressed
		root.push_input(e)


## Cran de molette (MOUSE_BUTTON_WHEEL_UP ou _DOWN) au point `pos`.
func _wheel(pos: Vector2, button: MouseButton) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.position = pos
		e.global_position = pos
		e.pressed = pressed
		root.push_input(e)


## Touche pressée, telle que l'envoie le clavier (code et touche physique).
func _key(key: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = key
	e.physical_keycode = key
	e.pressed = true
	return e


func _has_notification(part: String) -> bool:
	for text in _game.hud.get_notification_texts():
		if part in text:
			return true
	return false


# --- Utilitaires -------------------------------------------------------------

func _cleanup_test_world() -> void:
	_remove_world(TEST_WORLD)


func _remove_world(world_name: String) -> void:
	_remove_dir(WorldSave.world_dir(world_name))


func _remove_dir(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		_remove_dir(dir.path_join(sub))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
