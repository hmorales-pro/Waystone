class_name Gleaner
extends RefCounted
## Glanage côté serveur (jalon 10) : donne l'objet que cache un bloc d'origine
## qu'un joueur vient de casser (tirage pur : core/glean.gd).
##
## Le tirage seul ne suffirait pas : reposer le même bloc à sa place efface la
## modification (ChunkEdits.set_block), il redevient « d'origine » et
## redonnerait le même objet à l'infini. Deux gardes, sans rien écrire dans
## le monde :
## - une position déjà glanée ce jour-là ne donne plus rien, à personne
##   (mémoire du serveur, vidée quand le jour change) ;
## - un joueur glane au plus WS.GLEAN_DAILY_MAX objets par jour de jeu
##   (compteur dans son fichier : il tient après un redémarrage).
## Refus toujours muets : le glanage est une surprise, jamais un dû.

## Positions glanées pendant le jour `_day` (Vector3i -> vrai).
var _taken := {}
var _day := -1


## Le joueur `p` vient de casser le bloc d'origine `block_id` en `pos`, le
## jour `day` du monde de seed `world_seed` : met l'objet trouvé dans son
## inventaire et renvoie sa clé, ou "" s'il n'y a rien (ou plus rien, ou plus
## de place : la position reste alors à glaner).
func glean(p: ServerPlayer, world_seed: int, block_id: int, pos: Vector3i, day: int) -> String:
	if day != _day:
		_day = day
		_taken.clear()
	var item := Glean.item_at(world_seed, block_id, pos)
	if item.is_empty() or _taken.has(pos) or Glean.count_on(p.glean, day) >= WS.GLEAN_DAILY_MAX \
			or not p.inventory.can_add_item(item):
		return ""
	p.inventory.add_item(item)
	p.glean = Glean.count_one(p.glean, day)
	_taken[pos] = true
	return item
