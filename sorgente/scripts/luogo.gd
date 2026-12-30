class_name Luogo
extends Building
## Il luogo storico della partita: un posto vero del Trentino, presidiato da soldati del computer.
## Si sfonda la porta, si sconfiggono i difensori e si resta lì accanto coi soldati: passa di mano.
## L'altro giocatore può riprenderselo allo stesso modo. La vita del luogo è quella della sua porta.
## Chi lo tiene addestra le sue unità speciali. Non si può distruggere e non sta nella lista degli edifici.

var angolo := Vector2i.ZERO
var difensori: Array = []
var presa := 0.0  # secondi di conquista già accumulati
var chi_prende := -1
var passo_t := 0.0
var freccia_t := 0.0
var colpito := -100.0
var assediante := -1
var porta_vista := true  # la porta disegnata adesso è intatta

static var _porte := {}


func setup_luogo(id: String, a: Vector2i) -> void:
	var v: Dictionary = Data.LUOGHI[id]
	type_id = id
	var qui := Mappa.nome_luogo(id)
	d = {"name": qui[0], "desc": qui[1], "size": 3, "lati": v["lati"], "trains": [v["unit"]], "stars": v["stars"]}
	lati = v["lati"]
	size = 3
	angolo = a
	cell = a
	faction = Data.NEUTRALI
	built = true
	progress = 1.0
	max_hp = float(v["gate_hp"])
	hp = max_hp
	position = (Vector2(a) + Vector2(lati) * 0.5) * Data.TILE
	if not Game.inst.headless:
		Arte.fette(self, modello(), lati, func(): return [sprite_name(), 1.0] + _toppa())


## Nome dell'immagine.
func modello() -> String:
	return {"miniere": "miniera"}.get(type_id, type_id)


## Dati della porta: "toppa" = angolo dell'immagine della porta sfondata, "porta" = dove sta, in caselle dal centro del luogo.
func dati_porta() -> Dictionary:
	if _porte.is_empty():
		_porte = JSON.parse_string(FileAccess.get_file_as_string("res://arte/porte.json"))
	return _porte.get(modello(), {})


## Porta sfondata da disegnare sopra il luogo: [immagine, angolo]. Vuoto se la porta regge.
func _toppa() -> Array:
	var q := dati_porta()
	if not porta_aperta() or q.is_empty():
		return []
	return [modello() + "_rotta_%d" % Data.popoli[faction] + ("_n" if Game.inst.neve else ""), Vector2(q["toppa"][0], q["toppa"][1])]


func difesa() -> Dictionary:
	return Data.LUOGHI[type_id]["guards"]


func frecce() -> int:
	return Data.LUOGHI[type_id]["arrows"]


func soldati_per_prenderlo() -> int:
	return Data.PRESA_SOLDATI


func tempo_per_prenderlo() -> float:
	return Data.PRESA_TEMPO


func porta_aperta() -> bool:
	return hp <= 0.0


func schiera() -> void:
	var g := Game.inst
	var posti := _posti()
	var i := 0
	for t in difesa():
		for k in difesa()[t]:
			if posti.is_empty():
				return
			# sparsi tutto attorno, sempre negli stessi posti a parità di partita
			var c: Vector2i = posti[(i * 7) % posti.size()]
			posti.erase(c)
			difensori.append(g.spawn_unit(t, Data.NEUTRALI, Data.cell_center(c)))
			i += 1


func _posti() -> Array:
	var g := Game.inst
	var out: Array = []
	var r := Rect2i(angolo, lati)
	for y in range(r.position.y - 3, r.end.y + 3):
		for x in range(r.position.x - 3, r.end.x + 3):
			var c := Vector2i(x, y)
			if not r.grow(1).has_point(c) and g.walkable(c, Data.NEUTRALI) and g.raggiunte.has(c):  # mai in un angolo chiuso
				out.append(c)
	return out


func difensori_vivi() -> int:
	return difensori.filter(func(u): return Game.alive(u)).size()


func die() -> void:
	pass


func take_damage(amount: float, attacker) -> void:
	if porta_aperta() or not is_instance_valid(attacker) or not Data.nemici(attacker.faction, faction):
		return
	var g := Game.inst
	if faction != Data.NEUTRALI:
		amount /= 1.0 + g.fx(faction, "wall_hp")
	hp = maxf(0.0, hp - amount)
	colpito = g.game_time
	assediante = attacker.faction
	if faction == g.me:
		g.alert(position)
	if porta_aperta():
		if g.me in [faction, assediante]:
			g.hud.annuncia("%s: la porta è sfondata." % d["name"])


func _physics_process(delta: float) -> void:
	var g := Game.inst
	if g.paused or g.game_over:
		return
	if porta_vista == porta_aperta():
		porta_vista = not porta_aperta()
		queue_redraw()
	if faction != Data.NEUTRALI:
		super(delta)
	_frecce(delta)
	passo_t -= delta
	if passo_t > 0.0:
		return
	passo_t = 0.5
	_conta_presenti()


## Le feritoie tirano ai soldati nemici finché la porta regge. I difensori neutrali lasciano stare esploratori e villici di passaggio.
func _frecce(delta: float) -> void:
	freccia_t -= delta
	var n := frecce()
	if freccia_t > 0.0 or n == 0 or porta_aperta():
		return
	freccia_t = 0.5
	var g := Game.inst
	var r := Data.FRECCE_GITTATA * Data.TILE
	var tiri := 0
	for u in g.units_near(position, r + maxi(lati.x, lati.y) * 0.5 * Data.TILE):
		if not Data.nemici(u.faction, faction) or (faction == Data.NEUTRALI and not u.disturba()) or edge_distance(u.position) > r:
			continue
		g.effects.add_arrow(position + Vector2(tiri * 14 - 20, 0), u.position)
		u.take_damage(g.danno_tiro(u, Data.FRECCE_DANNO + g.fx(faction, "pierce")), self)
		tiri += 1
		if tiri >= n:
			break
	if tiri > 0:
		freccia_t = Data.FRECCE_OGNI


func _conta_presenti() -> void:
	var g := Game.inst
	var quiete := g.game_time - colpito > Data.LUOGO_QUIETE
	var vivi := difensori_vivi() if faction == Data.NEUTRALI else 0
	if quiete and hp < max_hp and (vivi > 0 or faction != Data.NEUTRALI):
		hp = minf(max_hp, hp + Data.PORTA_RIPARA * 0.5)
	if vivi > 0:
		presa = 0.0
		for u in difensori:
			if Game.alive(u) and g.game_time - u.colpito > Data.LUOGO_QUIETE:
				u.hp = minf(u.max_hp, u.hp + Data.DIFENSORI_CURA * 0.5)
		return
	if not porta_aperta():
		presa = 0.0
		return
	var vicini: Array = []
	vicini.resize(Data.NEUTRALI + 1)
	vicini.fill(0)
	for u in g.units_near(position, (Data.PRESA_RAGGIO + maxi(lati.x, lati.y) * 0.5) * Data.TILE + 40.0):
		if u.is_military() and u.type_id != "esploratore" and edge_distance(u.position) <= Data.PRESA_RAGGIO * Data.TILE:
			vicini[u.faction] += 1
	var chi := -1
	for f in Data.NEUTRALI:  # passa di mano solo se lì accanto c'è un esercito solo
		if Data.nemici(f, faction) and vicini[f] >= soldati_per_prenderlo() and range(Data.NEUTRALI).all(func(q): return not Data.nemici(q, f) or vicini[q] == 0):
			chi = f
	if chi < 0:
		presa = maxf(0.0, presa - 1.0)
		return
	if chi != chi_prende:
		chi_prende = chi
		presa = 0.0
	colpito = g.game_time  # finché qualcuno lo sta prendendo la porta non si ripara
	presa += 0.5
	if presa >= tempo_per_prenderlo():
		presa = 0.0
		hp = max_hp * Data.PORTA_PRESA
		g.on_luogo_preso(self, chi)


func sprite_name() -> String:
	return modello() + "_%d" % Data.popoli[faction] + ("_n" if Game.inst.neve else "")


func _draw() -> void:
	for f in get_children():  # cambia la stagione o il padrone: si ridisegnano tutte le fette
		f.queue_redraw()
