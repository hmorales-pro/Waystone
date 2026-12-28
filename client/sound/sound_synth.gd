class_name SoundSynth
extends RefCounted
## Calcul d'un son (jalon 12) : une recette de `content/waystone/sons.json` devient des
## échantillons, sans aucun fichier audio. Pur, sans nœud ni état modifiable : appelé
## dans des fils (SoundBank). Même recette, même variante : mêmes échantillons partout.
##
## Un son est une somme de couches (SoundCatalog.KINDS) :
## - noise : du bruit filtré (vent, eau, herbe) ; crunch le fait crisser, waves le fait
##   aller et venir comme des vagues, gust comme des rafales ;
## - grains : de petits éclats au hasard (gravier, braises, feuilles sèches) ;
## - modes : des résonances qui s'éteignent (bois, pierre, coquille) ;
## - tone : une note, ou plusieurs (chants, appels, chocs sourds quand elle glisse) ;
## - drip : des bulles et des gouttes ;
## - creak : du bois qui travaille ;
## - trill : des insectes.
##
## Tout son est adouci pareil à la fin : graves inaudibles retirés, aigus arrondis,
## crête égale, bords en pente, boucles cousues.

## Pas (échantillons) auquel les filtres et les enveloppes lentes sont recalculés.
const BLOCK := 32
const NOISE_SIZE := 1 << 16
## Décroissance d'une enveloppe : `decay` est le temps mis à perdre 40 dB.
const FADE := 4.6
## Crête des échantillons gardés ; le niveau du catalogue s'applique en jouant.
const PEAK := 0.89
const EDGE_IN := 0.001
const EDGE_OUT := 0.006
## Couture d'une boucle : sa fin est fondue sur son début.
const SEAM := 0.5

static var _noise := PackedFloat32Array()


## À appeler avant de lancer des fils : le bruit commun, lu ensuite sans verrou.
static func prepare() -> void:
	if not _noise.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var n := PackedFloat32Array()
	n.resize(NOISE_SIZE)
	for i in NOISE_SIZE:
		n[i] = rng.randf() * 2.0 - 1.0
	_noise = n


## Échantillons (de -1 à 1) de la variante `variant` du son `key`, de définition `def`
## (déjà bornée par SoundCatalog).
static func render(def: Dictionary, key: String, variant: int) -> PackedFloat32Array:
	prepare()
	var rng := RandomNumberGenerator.new()
	rng.seed = SeedUtil.hash_text("%s#%d" % [key, variant])
	var rate: int = def["rate"]
	var loops: bool = def["loop"] > 0.0
	var seconds: float = def["loop"] if loops else def["dur"]
	var n := roundi(seconds * rate)
	var seam := roundi(SEAM * rate) if loops else 0
	var out := PackedFloat32Array()
	out.resize(n)
	for layer: Dictionary in def["layers"]:
		# `one` : ce qui se répète déjà juste (éclats, notes) ; `wild` : le bruit, à coudre.
		var one := PackedFloat32Array()
		one.resize(n)
		var wild := PackedFloat32Array()
		var kind: String = layer["kind"]
		if kind == "noise" or (loops and kind == "tone"):
			wild.resize(n + seam)
		match kind:
			"noise": _noise_layer(wild, layer, rng, rate, seconds, loops)
			"grains": _grains(one, layer, rng, rate, seconds, loops)
			"modes": _modes(one, layer, rng, rate, loops)
			"tone": _tone(one, wild, layer, rng, rate, seconds, loops, variant)
			"drip": _drips(one, layer, rng, rate, seconds, loops)
			"creak": _creak(one, layer, rng, rate, loops)
			"trill": _trill(one, layer, rng, rate, seconds)
		if not wild.is_empty():
			for i in n:
				one[i] += wild[i]
			for i in seam:
				var k := float(i) / seam
				one[i] += wild[i] * (sin(k * PI / 2.0) - 1.0) + wild[n + i] * cos(k * PI / 2.0)
		# `amp` est la crête de la couche : un bruit filtré et une note se comparent.
		var top := _top(one)
		if top > 0.000001:
			var gain: float = layer["amp"] / top
			for i in n:
				out[i] += one[i] * gain
	if def["space"] > 0.0:
		_space(out, def["space"], rate, loops)
	_finish(out, def["soft"], rate, loops)
	return out


## Les mêmes en 16 bits, prêts pour AudioStreamWAV. `wide` (boucles) : l'oreille droite
## entend la même boucle une demi-longueur plus loin, ce qui l'étale autour de soi.
static func to_bytes(samples: PackedFloat32Array, wide := false) -> PackedByteArray:
	var n := samples.size()
	var step := 4 if wide else 2
	var b := PackedByteArray()
	b.resize(n * step)
	var half := n >> 1
	for i in n:
		b.encode_s16(i * step, roundi(clampf(samples[i], -1.0, 1.0) * 32767.0))
		if wide:
			b.encode_s16(i * 4 + 2, roundi(clampf(samples[(i + half) % n], -1.0, 1.0) * 32767.0))
	return b


# --- Couches ---------------------------------------------------------------------------

static func _pick(rng: RandomNumberGenerator, span: Array) -> float:
	return lerpf(span[0], span[1], rng.randf())


## Bruit filtré entre deux fréquences (deux fois 12 dB par octave, en pente douce : c'est
## ce qui le fait sonner comme de l'air et non comme un sifflet).
static func _noise_layer(buf: PackedFloat32Array, l: Dictionary, rng: RandomNumberGenerator, rate: int, seconds: float, loops: bool) -> void:
	var from := 0 if loops else roundi(l["at"] * rate)
	var attack: float = maxf(l["attack"], 0.0005)
	var hold: float = l["hold"]
	var decay: float = maxf(l["decay"], 0.002)
	var length := buf.size() - from
	if not loops:
		length = mini(length, roundi((attack + hold + decay * 1.5) * rate))
	var band: Array = l["band"]
	var band_to: Array = l["band_to"]
	var amp: float = l["amp"]
	var crunch: Array = l["crunch"]
	var gust: float = l["gust"]
	var waves := _wave_list(l["waves"], rng, seconds) if loops and l["waves"] > 0 else []
	var phases := [rng.randf(), rng.randf(), rng.randf(), rng.randf()]
	var at := rng.randi() % NOISE_SIZE
	var l1 := 0.0
	var l2 := 0.0
	var h1 := 0.0
	var h2 := 0.0
	var grit := 1.0
	var grit_to := 1.0
	var grit_left := 0
	var level := 0.0
	var i := 0
	while i < length:
		var t := float(i) / rate
		var env := 1.0
		if not loops:
			env = _envelope(t + float(BLOCK) / rate * 0.5, attack, hold, decay)
		var open := 1.0 # ce que le filtre laisse passer d'aigu : fort = plus clair
		if gust > 0.0:
			var g := _gust(t / seconds, phases)
			env *= 1.0 - gust * (1.0 - g)
			open = lerpf(1.0, 0.45 + 0.55 * g, gust)
		if not waves.is_empty():
			var w := _wave_level(waves, fposmod(t, seconds), seconds)
			env *= w
			open = 0.3 + 0.7 * w
		var k := clampf(t / maxf(attack + hold + decay, 0.001), 0.0, 1.0) if not loops else 0.0
		var hi := lerpf(band[1], band_to[1], k) * open
		var lo := lerpf(band[0], band_to[0], k)
		var a := 1.0 - exp(-TAU * hi / rate)
		var b := 1.0 - exp(-TAU * lo / rate)
		var stop := mini(BLOCK, length - i)
		var step := (env - level) / stop
		for j in stop:
			var x := _noise[(at + i + j) & (NOISE_SIZE - 1)]
			l1 += a * (x - l1)
			l2 += a * (l1 - l2)
			h1 += b * (l2 - h1)
			var y := l2 - h1
			h2 += b * (y - h2)
			level += step
			buf[from + i + j] += (y - h2) * level * grit * amp
		if crunch[0] > 0.0:
			# Le grain change au rythme demandé, d'un coup vers le haut, doucement vers le bas.
			grit_left -= stop
			if grit_left <= 0:
				grit_left = maxi(1, roundi(rate / crunch[0] * rng.randf_range(0.5, 1.5)))
				grit_to = 1.0 - crunch[1] * rng.randf()
			grit += (grit_to - grit) * (0.8 if grit_to > grit else 0.45)
		i += stop


static func _envelope(t: float, attack: float, hold: float, decay: float) -> float:
	if t < attack:
		return 0.5 - 0.5 * cos(PI * t / attack)
	return 1.0 if t < attack + hold else exp(-FADE * (t - attack - hold) / decay)


## Rafales : trois balancements lents qui tombent juste au bout de la boucle.
static func _gust(part: float, phases: Array) -> float:
	return clampf(0.5 + 0.28 * sin(TAU * (part + phases[0])) + 0.18 * sin(TAU * (2.0 * part + phases[1]))
		+ 0.12 * sin(TAU * (5.0 * part + phases[2])) + 0.06 * sin(TAU * (11.0 * part + phases[3])), 0.0, 1.0)


## Vagues d'une boucle : [instant du sommet, hauteur, montée, descente], jamais régulières.
static func _wave_list(count: int, rng: RandomNumberGenerator, seconds: float) -> Array:
	var out := []
	var gap := seconds / count
	for i in count:
		out.append([(i + rng.randf_range(-0.18, 0.18)) * gap, rng.randf_range(0.6, 1.0), gap * rng.randf_range(0.3, 0.42), gap * rng.randf_range(0.55, 0.75)])
	return out


static func _wave_level(waves: Array, t: float, seconds: float) -> float:
	var level := 0.07
	for w: Array in waves:
		var d := wrapf(t - w[0], -seconds / 2.0, seconds / 2.0)
		if d < 0.0:
			var r := maxf(1.0 + d / w[2], 0.0)
			level += w[1] * r * r * (3.0 - 2.0 * r)
		else:
			level += w[1] * exp(-2.6 * d / w[3])
	return minf(level, 1.0)


## Petits éclats : un filtre qui résonne, frappé par une pincée de bruit. Beaucoup de
## faibles, peu de forts, comme dans la nature.
static func _grains(buf: PackedFloat32Array, l: Dictionary, rng: RandomNumberGenerator, rate: int, seconds: float, loops: bool) -> void:
	var size := buf.size()
	var count: int = l["n"]
	for g in count:
		var t: float = rng.randf() * seconds if loops else l["at"] + pow(rng.randf(), 1.4) * l["spread"]
		var hz := _pick(rng, l["hz"])
		var length: float = l["len"] * rng.randf_range(0.6, 1.6)
		var loud: float = l["amp"] * pow(rng.randf(), 2.2 if loops else 1.2)
		var r := exp(-FADE / (length * rate))
		var turn := TAU * hz / rate
		var c := 2.0 * r * cos(turn)
		var burst := clampi(roundi(length * rate * 0.35), 4, 90)
		var gain := loud * sin(turn) / sqrt(float(burst)) * 2.0
		var y1 := 0.0
		var y2 := 0.0
		var from := roundi(t * rate)
		var at := rng.randi() % NOISE_SIZE
		for i in roundi(length * rate * 1.3):
			var x := 0.0
			if i < burst:
				x = _noise[(at + i) & (NOISE_SIZE - 1)] * sin(PI * i / burst)
			var y := c * y1 - r * r * y2 + x
			y2 = y1
			y1 = y
			var p := from + i
			if p >= size:
				if not loops:
					break
				p %= size
			buf[p] += y * gain


## Résonances d'un objet qu'on frappe : une par fréquence, chacune son extinction. Le
## coup (`strike`) est arrondi : du bois sous la main, jamais une cloche.
static func _modes(buf: PackedFloat32Array, l: Dictionary, rng: RandomNumberGenerator, rate: int, loops: bool) -> void:
	var hz: Array = l["hz"]
	var decays: Array = l["decays"]
	var amps: Array = l["amps"]
	var shift := rng.randf_range(0.955, 1.045)
	for m in hz.size():
		var d: float = decays[mini(m, decays.size() - 1)]
		var a: float = (amps[mini(m, amps.size() - 1)] if not amps.is_empty() else 1.0 / (1.0 + 0.6 * m)) * rng.randf_range(0.7, 1.15)
		_ping(buf, roundi(l["at"] * rate), hz[m] * shift * rng.randf_range(0.985, 1.015), d, a * l["amp"], l["strike"], rate, loops)


static func _ping(buf: PackedFloat32Array, from: int, hz: float, decay: float, amp: float, strike: float, rate: int, loops: bool) -> void:
	var size := buf.size()
	var r := exp(-FADE / (decay * rate))
	var turn := TAU * hz / rate
	var c := 2.0 * r * cos(turn)
	var y1 := sin(turn) * r * amp
	var y2 := 0.0
	var soft := maxi(1, roundi(strike * rate))
	for i in roundi(decay * rate * 1.4):
		var p := from + i
		if p >= size:
			if not loops:
				return
			p %= size
		buf[p] += y2 if i >= soft else y2 * (0.5 - 0.5 * cos(PI * i / soft))
		var y := c * y1 - r * r * y2
		y2 = y1
		y1 = y


## Une note, ou plusieurs (`notes` : [instant, Hz au début, Hz à la fin, durée, force]).
## `breath` y mêle un souffle de même hauteur : c'est ce qui la rend vivante. Dans une
## boucle, la note tombe juste au bout, et `beat` la fait respirer lentement.
static func _tone(buf: PackedFloat32Array, wild: PackedFloat32Array, l: Dictionary, rng: RandomNumberGenerator, rate: int, seconds: float, loops: bool, variant: int) -> void:
	if loops:
		_chant(buf, wild, l, rng, rate, seconds)
		return
	var shift := 1.0 if variant == 0 or l["steady"] else rng.randf_range(0.95, 1.05)
	var partials: Array = l["partials"]
	var formants: Array = l["formants"]
	var wobble: Array = l["vibrato"]
	var tremor: Array = l["tremor"]
	var breath: float = l["breath"]
	var breath_a := 1.0 - exp(-TAU * l["breath_hz"] / rate)
	var breath_gain := 1.0 / sqrt(breath_a / (2.0 - breath_a)) * 1.7
	var size := buf.size()
	for note: Array in l["notes"]:
		var late := 0.0 if l["steady"] else rng.randf_range(0.0, 0.012) * minf(variant, 1.0)
		var from := roundi((l["at"] + note[0] + late) * rate)
		var f0: float = note[1] * shift
		var f1: float = note[2] * shift
		var length := roundi(note[3] * rate)
		var loud: float = note[4] * l["amp"]
		var amps := partials.duplicate()
		if not formants.is_empty():
			amps = _by_formants(formants, (f0 + f1) / 2.0)
		while amps.size() > 1 and maxf(f0, f1) * amps.size() > rate * 0.42:
			amps.pop_back()
		var count := amps.size()
		var phase := 0.0
		var air := 0.0
		var at := rng.randi() % NOISE_SIZE
		var rise: float = maxf(l["attack"], 0.001) * rate
		var fall: float = l["release"] * length
		var ring: float = l["ring"]
		for i in length:
			var p := from + i
			if p >= size:
				break
			var k := float(i) / length
			var t := float(i) / rate
			var f := lerpf(f0, f1, k * k * (3.0 - 2.0 * k) if ring <= 0.0 else 1.0 - exp(-7.0 * k))
			if wobble[1] > 0.0:
				f *= 1.0 + wobble[1] * minf(k * 3.0, 1.0) * sin(TAU * wobble[0] * t)
			phase += TAU * f / rate
			var env := 1.0
			if i < rise:
				env = 0.5 - 0.5 * cos(PI * i / rise)
			if ring > 0.0:
				env *= exp(-FADE * t / ring)
			var left := length - i
			if left < fall:
				env *= 0.5 - 0.5 * cos(PI * left / fall)
			if tremor[1] > 0.0:
				env *= 1.0 - tremor[1] * (0.5 + 0.5 * sin(TAU * tremor[0] * t))
			var y := 0.0
			for m in count:
				y += amps[m] * sin(phase * (m + 1))
			if breath > 0.0:
				air += breath_a * (_noise[(at + i) & (NOISE_SIZE - 1)] - air)
				y *= 1.0 - breath + breath * air * breath_gain
			buf[p] += y * env * loud


static func _by_formants(formants: Array, f: float) -> Array:
	var out := []
	for m in range(1, 25):
		var hz := f * m
		if hz > 4800.0:
			break
		var a := 0.0
		for w: Array in formants:
			var d: float = (hz - w[0]) / w[1]
			a += w[2] / (1.0 + d * d)
		out.append(a / sqrt(float(m)))
	return out


## Note tenue d'une boucle : chaque harmonique fait un nombre entier de tours, et a une
## voisine à `beat` tours de là ; un souffle étroit l'enveloppe.
static func _chant(buf: PackedFloat32Array, wild: PackedFloat32Array, l: Dictionary, rng: RandomNumberGenerator, rate: int, seconds: float) -> void:
	var n := buf.size()
	var partials: Array = l["partials"]
	var breath: float = l["breath"]
	for note: Array in l["notes"]:
		for m in partials.size():
			var turns := roundi(note[1] * (m + 1) * seconds)
			var a: float = partials[m] * note[4] * l["amp"]
			var slow := TAU * (1 + (m * 2 + 1) % 3) / n
			var slow_at := rng.randf() * TAU
			for side in 2:
				var turn: float = TAU * (turns + side * l["beat"] * (m + 1)) / n
				var c := 2.0 * cos(turn)
				var start := rng.randf() * TAU
				var y1 := sin(start - turn)
				var y2 := sin(start - 2.0 * turn)
				for i in n:
					var y := c * y1 - y2
					y2 = y1
					y1 = y
					buf[i] += y * a * 0.5 * (0.72 + 0.28 * sin(slow * i + slow_at))
			if breath > 0.0:
				var b := 1.0 - exp(-TAU * l["breath_hz"] / rate)
				var gain := breath * a * 2.0 / sqrt(b / (2.0 - b))
				var at := rng.randi() % NOISE_SIZE
				var air := 0.0
				var air2 := 0.0
				var t := TAU * turns / n
				for i in wild.size():
					air += b * (_noise[(at + i) & (NOISE_SIZE - 1)] - air)
					air2 += b * (air - air2)
					wild[i] += air2 * gain * sin(t * i)


## Gouttes et bulles : une note très brève qui monte en s'éteignant.
static func _drips(buf: PackedFloat32Array, l: Dictionary, rng: RandomNumberGenerator, rate: int, seconds: float, loops: bool) -> void:
	var size := buf.size()
	for d in int(l["n"]):
		var t: float = rng.randf() * seconds if loops else l["at"] + rng.randf() * l["spread"]
		var hz := _pick(rng, l["hz"])
		var length: float = l["len"] * rng.randf_range(0.6, 1.5) * sqrt(l["hz"][0] / hz)
		var loud: float = l["amp"] * rng.randf_range(0.15, 1.0)
		var from := roundi(t * rate)
		var count := roundi(length * rate)
		var phase := 0.0
		var rise := maxi(2, roundi(0.0025 * rate))
		for i in count:
			var p := from + i
			if p >= size:
				if not loops:
					break
				p %= size
			var k := float(i) / count
			phase += TAU * hz * (1.0 + (l["rise"] - 1.0) * k * k) / rate
			buf[p] += sin(phase) * loud * exp(-FADE * k) * minf(float(i) / rise, 1.0)


## Bois qui travaille : il glisse et s'accroche, à un rythme qui change (`rates`, coups
## par seconde), et chaque accroc fait résonner la fibre.
static func _creak(buf: PackedFloat32Array, l: Dictionary, rng: RandomNumberGenerator, rate: int, loops: bool) -> void:
	var t := 0.0
	var hold: float = l["hold"]
	var hz: Array = l["hz"]
	while t < hold:
		var k := t / hold
		var loud := sin(PI * pow(k, 0.7)) * rng.randf_range(0.35, 1.0) * float(l["amp"])
		for m in hz.size():
			_ping(buf, roundi((l["at"] + t) * rate), hz[m] * lerpf(1.0, l["glide"], k) * rng.randf_range(0.97, 1.03),
				l["decays"][mini(m, l["decays"].size() - 1)], loud / (1.0 + 0.7 * m), l["strike"], rate, loops)
		t += rng.randf_range(0.65, 1.4) / lerpf(l["rates"][0], l["rates"][1], k)


## Insectes : de courtes stridulations rondes, espacées sans régularité.
static func _trill(buf: PackedFloat32Array, l: Dictionary, rng: RandomNumberGenerator, rate: int, seconds: float) -> void:
	var size := buf.size()
	var t: float = rng.randf() * l["every"][0]
	while t < seconds - 0.4:
		var loud: float = l["amp"] * rng.randf_range(0.45, 1.0)
		var hz: float = _pick(rng, l["hz"])
		for p in rng.randi_range(l["pulses"][0], l["pulses"][1]):
			var from := roundi((t + p * l["gap"]) * rate)
			var count := roundi(l["len"] * rate)
			var turn := TAU * hz / rate
			for i in count:
				var s := sin(PI * i / count)
				buf[(from + i) % size] += (sin(turn * i) + 0.18 * sin(2.0 * turn * i)) * s * s * loud
		t += _pick(rng, l["every"])


# --- Finition ----------------------------------------------------------------------------

## Un peu d'espace autour du son : quatre échos amortis, comme au bord d'un bois. Calculé
## une fois ici, il ne coûte rien en jeu.
static func _space(buf: PackedFloat32Array, amount: float, rate: int, loops: bool) -> void:
	var n := buf.size()
	var wet := PackedFloat32Array()
	wet.resize(n)
	for ms: float in [29.7, 37.1, 41.1, 53.3]:
		var line := PackedFloat32Array()
		var size := roundi(ms * 0.0017 * rate)
		line.resize(size)
		var back := pow(10.0, -3.0 * size / rate / 1.5) # s'éteint en une seconde et demie
		var low := 0.0
		var at := 0
		for pass_ in 2 if loops else 1:
			var last: bool = not loops or pass_ == 1
			for i in n:
				var y := line[at]
				low += 0.35 * (y - low)
				line[at] = buf[i] + low * back
				at += 1
				if at == size:
					at = 0
				if last:
					wet[i] += low
	# Deux passes tout droit étalent les échos.
	for ms: float in [5.0, 1.7]:
		var size := roundi(ms * 0.001 * rate)
		var line := PackedFloat32Array()
		line.resize(size)
		var at := 0
		for i in n:
			var x := wet[i]
			var y := line[at] - 0.6 * x
			line[at] = x + 0.6 * y
			at = (at + 1) % size
			wet[i] = y
	for i in n:
		buf[i] += wet[i] * amount * 0.4


static func _finish(buf: PackedFloat32Array, soft: float, rate: int, loops: bool) -> void:
	var n := buf.size()
	var a := 1.0 - exp(-TAU * soft / rate)
	var b := 1.0 - exp(-TAU * 28.0 / rate)
	var low := 0.0
	var deep := 0.0
	if loops: # les filtres partent de l'état où la boucle les laisse
		for i in range(n - mini(n, rate / 2), n):
			low += a * (buf[i] - low)
			deep += b * (low - deep)
	for i in n:
		low += a * (buf[i] - low)
		deep += b * (low - deep)
		buf[i] = low - deep
	if not loops:
		var mean := 0.0
		for v in buf:
			mean += v
		mean /= n
		for i in n:
			buf[i] -= mean
		var head := roundi(EDGE_IN * rate)
		var tail := roundi(EDGE_OUT * rate)
		for i in mini(head, n):
			buf[i] *= float(i) / head
		for i in mini(tail, n):
			buf[n - 1 - i] *= float(i) / tail
	var top := _top(buf)
	if top <= 0.000001:
		return
	var gain := PEAK / top
	for i in n:
		buf[i] *= gain


static func _top(buf: PackedFloat32Array) -> float:
	var top := 0.0
	for v in buf:
		top = maxf(top, absf(v))
	return top
