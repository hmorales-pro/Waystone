class_name AnimalSnapshot
## Instantané des bêtes (jalon 10) : le seul message serveur → client qui les
## concerne, construit pour chaque joueur WS.ANIMAL_SYNC_RATE fois par seconde
## (server/animal_keeper.gd), lu par client/animals/animal_field.gd. Logique
## pure : un tableau d'états vers des octets, et retour.
##
## En-tête (WS.ANIMAL_SNAPSHOT_HEADER_BYTES octets) : version du format (1),
## nombre de bêtes (1), numéro de paquet (2). Puis, par bête
## (WS.ANIMAL_SNAPSHOT_ENTRY_BYTES octets, petit-boutiste) :
##   0  id réseau (2) ; 2  génération (1) ; 3  espèce (1 : rang dans la table
##   de world_info["animals"]["species"]) ; 4  x (2) ; 6  z (2) ; 8  y (2) ;
##   10 cap (1 : 256 pas) ; 11 activité (4 bits bas) et drapeaux (4 bits hauts).
##
## Les positions sont des entiers NON signés : 2 048 blocs × 16 = 32 768 ne
## tient pas dans un entier signé de 2 octets.
##
## Il se suffit à lui-même : aucun message « entrée » ou « sortie » ; une bête
## apparaît au premier état reçu, et s'efface quand il n'en vient plus.

const VERSION := 1
const YAW_STEPS := 256
const BYTE_MAX := 0xFF
const SHORT_MAX := 0xFFFF
const ACTIVITY_MASK := 0x0F
const FLAG_SHIFT := 4

## Ce que la bête pense DU DESTINATAIRE (jamais des autres joueurs) : elle se
## méfie de lui (coup, chasse) ; son présent est prêt pour lui (étape 6 du
## jalon 10) ; elle le suit (étape 11). Le quatrième bit est réservé : ignoré
## à la lecture.
const FLAG_WARY := 1
const FLAG_GIFT := 2
const FLAG_FOLLOWS := 4
const FLAGS_KNOWN := FLAG_WARY | FLAG_GIFT | FLAG_FOLLOWS


## État d'une bête : ce que porte l'instantané.
class State:
	var net_id := 0
	var generation := 0
	## Rang de l'espèce dans la table reçue avec le monde.
	var species := 0
	## Pieds.
	var pos := Vector3.ZERO
	var yaw := 0.0
	## AnimalBrain.Activity.
	var activity := 0
	var flags := 0


## Taille d'un paquet de `count` bêtes, en octets.
static func byte_size(count: int) -> int:
	return WS.ANIMAL_SNAPSHOT_HEADER_BYTES + count * WS.ANIMAL_SNAPSHOT_ENTRY_BYTES


## Table des espèces envoyée avec le monde : les clés du registre `reg`,
## triées, au plus WS.ANIMAL_SPECIES_MAX (les suivantes n'ont pas de rang).
static func species_table(reg: Dictionary) -> Array[String]:
	return Animals.keys(reg).slice(0, WS.ANIMAL_SPECIES_MAX)


## Vrai si l'état tient dans le format : numéro et espèce dans leurs bornes.
static func fits(s: State) -> bool:
	return s.net_id > 0 and s.net_id <= SHORT_MAX and s.species >= 0 and s.species < WS.ANIMAL_SPECIES_MAX


## Octets du paquet numéro `packet` (repris modulo 65 536) : les états dans
## l'ordre donné, au plus WS.ANIMAL_SNAPSHOT_MAX. Un état qui ne tient pas dans
## le format (fits) est laissé de côté.
static func encode(states: Array[State], packet: int) -> PackedByteArray:
	var kept: Array[State] = []
	for s in states:
		if kept.size() >= WS.ANIMAL_SNAPSHOT_MAX:
			break
		if fits(s):
			kept.append(s)
	var out := PackedByteArray()
	out.resize(byte_size(kept.size()))
	out[0] = VERSION
	out[1] = kept.size()
	out.encode_u16(2, packet & SHORT_MAX)
	var at := WS.ANIMAL_SNAPSHOT_HEADER_BYTES
	for s in kept:
		out.encode_u16(at, s.net_id)
		out[at + 2] = s.generation & BYTE_MAX
		out[at + 3] = s.species
		out.encode_u16(at + 4, quantize(s.pos.x, WS.ANIMAL_POS_SCALE))
		out.encode_u16(at + 6, quantize(s.pos.z, WS.ANIMAL_POS_SCALE))
		out.encode_u16(at + 8, quantize(s.pos.y, WS.ANIMAL_Y_SCALE))
		out[at + 10] = posmod(roundi(s.yaw * YAW_STEPS / TAU), YAW_STEPS)
		out[at + 11] = (s.activity & ACTIVITY_MASK) | ((s.flags & FLAGS_KNOWN) << FLAG_SHIFT)
		at += WS.ANIMAL_SNAPSHOT_ENTRY_BYTES
	return out


## Coordonnée `v` en entier non signé de 2 octets, `scale` pas par bloc.
static func quantize(v: float, scale: int) -> int:
	return clampi(roundi(v * scale), 0, SHORT_MAX)


## Lit un paquet : {"packet": numéro, "states": Array[State]}, ou {} s'il est
## d'un autre format ou mal formé (rien de reçu n'est cru sans contrôle).
static func decode(data: PackedByteArray) -> Dictionary:
	if data.size() < WS.ANIMAL_SNAPSHOT_HEADER_BYTES or data[0] != VERSION:
		return {}
	var count := data[1]
	if count > WS.ANIMAL_SNAPSHOT_MAX or data.size() != byte_size(count):
		return {}
	var states: Array[State] = []
	var at := WS.ANIMAL_SNAPSHOT_HEADER_BYTES
	for i in count:
		var s := State.new()
		s.net_id = data.decode_u16(at)
		s.generation = data[at + 2]
		s.species = data[at + 3]
		s.pos = Vector3(float(data.decode_u16(at + 4)) / WS.ANIMAL_POS_SCALE,
			float(data.decode_u16(at + 8)) / WS.ANIMAL_Y_SCALE, float(data.decode_u16(at + 6)) / WS.ANIMAL_POS_SCALE)
		s.yaw = wrapf(data[at + 10] * TAU / YAW_STEPS, -PI, PI)
		s.activity = data[at + 11] & ACTIVITY_MASK
		s.flags = (data[at + 11] >> FLAG_SHIFT) & FLAGS_KNOWN
		states.append(s)
		at += WS.ANIMAL_SNAPSHOT_ENTRY_BYTES
	return {"packet": data.decode_u16(2), "states": states}


## Vrai si la génération `a` d'un numéro est plus récente que `b` (un octet,
## qui revient à zéro) : la bête précédente s'est endormie depuis.
static func is_newer_generation(a: int, b: int) -> bool:
	var ahead := (a - b) & BYTE_MAX
	return ahead > 0 and ahead <= BYTE_MAX / 2


## Vrai si le paquet `a` suit le paquet `b` (deux octets, qui reviennent à
## zéro).
static func is_newer_packet(a: int, b: int) -> bool:
	var ahead := (a - b) & SHORT_MAX
	return ahead > 0 and ahead <= SHORT_MAX / 2
