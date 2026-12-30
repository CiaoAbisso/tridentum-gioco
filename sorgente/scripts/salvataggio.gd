class_name Salvataggio
extends RefCounted
## Partite salvate. Alla ripresa la partita riparte dalla stessa mappa (dipende solo da cfg) e poi
## ogni unità, edificio, risorsa e conto torna com'era: da lì in poi prosegue identica.

const CARTELLA := "user://salvataggi/"
const AUTO := "automatico"
const VERSIONE := 3  # da aumentare quando un cambiamento rende illeggibili i file vecchi
const MASSIMO := 20  # partite salvate a mano: oltre, si perde la più vecchia

## Cose che non si salvano: dati fissi ricavati dal tipo e stato della sola interfaccia.
const SALTA := ["d", "lv", "selected", "sid", "case_mie"]
const PARTITA := ["tick", "factions", "pending", "cmd_log", "game_time", "season_offset", "cur_season", "aval_t", "avalanches",
	"market_t", "tenuta", "gloria", "end_t", "stat_t", "neve_a", "neve", "alert_t", "alert_pos", "groups"]


# ---------------------------------------------------------------- file

static func percorso(nome: String) -> String:
	return CARTELLA + nome + ".dat"


## Salva su disco. Senza nome crea un salvataggio nuovo con data e ora.
static func salva(g: Game, nome := "") -> bool:
	if g.game_over or not Game.replay.is_empty() or not Game.cfg["started"]:
		return false
	DirAccess.make_dir_recursive_absolute(CARTELLA)
	if nome == "":
		nome = "partita_%d" % int(Time.get_unix_time_from_system() * 1000.0)
	# prima un file provvisorio: se il computer si spegne a metà, il salvataggio vecchio resta buono
	var file := FileAccess.open(percorso(nome) + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_var({"versione": VERSIONE, "titolo": "%s contro %s, %s" % [Data.fazione(0)["short"], " e ".join(range(1, Data.NEUTRALI).map(func(f): return Data.fazione(f)["short"])), Mappa.dati()["nome"]],
		"minuto": int(g.game_time / 60.0), "stagione": Data.SEASONS[g.season()], "quando": Time.get_datetime_string_from_system()})
	file.store_var(stato(g))
	file.close()
	if DirAccess.rename_absolute(percorso(nome) + ".tmp", percorso(nome)) != OK:
		return false
	if nome != AUTO:
		for v in elenco().filter(func(e): return e["nome"] != AUTO).slice(MASSIMO):
			elimina(v["nome"])
	return true


## Le partite salvate, dalla più recente: nome, titolo, minuto, stagione, quando.
static func elenco() -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(CARTELLA) if DirAccess.dir_exists_absolute(CARTELLA) else PackedStringArray():
		if not f.ends_with(".dat"):
			continue
		var file := FileAccess.open(CARTELLA + f, FileAccess.READ)
		var v = file.get_var() if file != null and file.get_length() > 8 else null
		if typeof(v) == TYPE_DICTIONARY and v.get("versione", 0) == VERSIONE:
			v["nome"] = f.trim_suffix(".dat")
			out.append(v)
	out.sort_custom(func(a, b): return a["quando"] > b["quando"] or (a["quando"] == b["quando"] and a["nome"] > b["nome"]))
	return out


static func elimina(nome: String) -> void:
	if FileAccess.file_exists(percorso(nome)):
		DirAccess.remove_absolute(percorso(nome))


## Prepara la ripresa: la partita riparte appena la scena viene ricaricata.
static func carica(nome: String) -> bool:
	var file := FileAccess.open(percorso(nome), FileAccess.READ)
	if file == null:
		return false
	var testa = file.get_var()
	if typeof(testa) != TYPE_DICTIONARY or testa.get("versione", 0) != VERSIONE:
		return false
	var v = file.get_var()
	if typeof(v) != TYPE_DICTIONARY or not v.has("cfg"):
		return false
	Game.replay = {}
	Game.ripresa = v
	return true


# ---------------------------------------------------------------- stato

static func stato(g: Game) -> Dictionary:
	var s := {"mappe": g.mappe_v, "cfg": Game.cfg.duplicate(), "next_sid": Game.next_sid, "partita": {}, "risorse": [], "entita": [], "fissi": [], "ia": [],
		"rng": g.rng.state, "rng_eventi": g.eventi.caso.state, "eventi": g.eventi.stato.duplicate(true), "trucchi": g.trucchi.stato.duplicate(true), "acceso": g.eventi.acceso,
		"nebbia": g.fog.maps.duplicate(true), "vista": [g.visuale.posto, g.visuale.zoom],
		"ordine": [_sid(g.units), _sid(g.buildings)]}
	for k in PARTITA:
		s["partita"][k] = _chiudi(g, g.get(k))
	for e in g.entities.get_children():  # l'ordine dei nodi è l'ordine in cui agiscono
		if not e is Entity or e.dead or e.is_queued_for_deletion():
			continue
		if e is Luogo or e is Paesaggio:
			s["fissi"].append([e.sid, _campi(g, e)])
		else:
			s["entita"].append([0 if e is Unit else 1, e.sid, _campi(g, e)])
	for r in g.resources:  # sono migliaia: solo l'essenziale
		s["risorse"].append([r.sid, r.res_type, r.cell, r.amount, r.start_amount, r.variant, r.kind, r.type_id])
	for a in g.ais:
		s["ia"].append(_campi(g, a))
	# le griglie differiscono solo dove c'è una porta
	var m := PackedByteArray()
	m.resize(Game.W * Game.H)
	var griglia: AStarGrid2D = g.grids[0]
	for y in Game.H:
		for x in Game.W:
			if griglia.is_point_solid(Vector2i(x, y)):
				m[y * Game.W + x] = 1
	s["griglia"] = m
	s["porte"] = []
	s["tempra"] = true
	for b in g.buildings:
		if b.is_gate():
			for c in b.cells():
				s["porte"].append([c, range(Data.NEUTRALI + 1).map(func(f): return g.grids[f].is_point_solid(c))])
	return s


static func _sid(l: Array) -> Array:
	return l.map(func(e): return e.sid)


static func _campi(g: Game, e: Object) -> Dictionary:
	var out := {}
	for p in e.get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and not p["name"] in SALTA:
			out[p["name"]] = _chiudi(g, e.get(p["name"]))
	if e is Node2D:
		out["position"] = e.position
	return out


## Un valore pronto per il file: chi punta a un'entità diventa il suo numero.
static func _chiudi(g: Game, v) -> Variant:
	match typeof(v):
		TYPE_OBJECT:
			return {"#": v.sid} if is_instance_valid(v) and v is Entity and g.by_id.get(v.sid) == v else null
		TYPE_ARRAY:
			return v.map(func(x): return _chiudi(g, x))
		TYPE_DICTIONARY:
			var out := {}
			for k in v:
				out[k] = _chiudi(g, v[k])
			return out
	return v


static func _apri(g: Game, v) -> Variant:
	match typeof(v):
		TYPE_ARRAY:
			return v.map(func(x): return _apri(g, x))
		TYPE_DICTIONARY:
			if v.has("#") and v.size() == 1:
				return g.by_id.get(v["#"])
			var out := {}
			for k in v:
				out[k] = _apri(g, v[k])
			return out
	return v


## Rimette la partita com'era. Va chiamata a partita appena preparata con la stessa cfg.
static func applica(g: Game, s: Dictionary) -> void:
	for e in g.units + g.buildings + g.resources:
		g.by_id.erase(e.sid)
		if not e is Unit:
			for c in ([e.cell] if e is ResourceNode else e.cells()):
				g.occ[c.y * Game.W + c.x] = null
		e.get_parent().remove_child(e)
		e.free()
	g.trucchi.stato = s.get("trucchi", {})
	g.units.clear()
	g.buildings.clear()
	g.resources.clear()
	g.per_zona.clear()
	for r in s["fissi"]:  # i luoghi storici arrivati a partita iniziata
		if not g.by_id.has(r[0]) and Mappa.ha_luogo(r[1].get("type_id", "")):
			var l := g._nuovo_luogo(r[1]["type_id"])
			g.by_id.erase(l.sid)
			l.sid = r[0]
			g.by_id[l.sid] = l
			g._in_scena(l)
	# prima esistono tutti, poi si riempiono: così ogni riferimento trova il suo
	for r in s["entita"]:
		var v: Dictionary = r[2]
		var e: Entity = [Unit, Building][r[0]].new()
		e.sid = r[1]
		match r[0]:
			0:
				e.setup(v["type_id"], v["faction"], v["position"])
			1:
				e.setup(v["type_id"], v["cell"], v["faction"], v["built"])
		g.by_id[e.sid] = e
		g.entities.add_child(e)
	for r in s["risorse"]:
		var e := ResourceNode.new()
		e.sid = r[0]
		e.setup(r[1], r[2], r[4], r[5])
		e.amount = r[3]
		e.kind = r[6]
		e.type_id = r[7]
		g.by_id[e.sid] = e
		g.zolla(e.cell).add_child(e)
		g.resources.append(e)
		g._in_zona(e)
	for r in s["entita"]:
		_riempi(g, g.by_id[r[1]], r[2])
	for r in s["entita"]:
		if r[0] == 1 and g.by_id[r[1]].milano:
			var b: Building = g.by_id[r[1]]
			var vita := b.hp
			b.diventa_milano()
			b.hp = vita
	for r in s["fissi"]:
		if g.by_id.get(r[0]) != null:
			_riempi(g, g.by_id[r[0]], r[1])
	g.units = s["ordine"][0].map(func(i): return g.by_id[i])
	g.buildings = s["ordine"][1].map(func(i): return g.by_id[i])
	for e in g.buildings + g.luoghi:  # nei salvataggi vecchi chi era morto al riparo teneva ancora il posto
		e.garrison = e.garrison.filter(func(u): return Game.alive(u))
	for e in g.buildings:
		for c in e.cells():
			g.occ[c.y * Game.W + c.x] = e
	for e in g.resources:
		g.occ[e.cell.y * Game.W + e.cell.x] = e
		if not g.headless:
			g.fog.aggiungi_scena(e, e.cell)
	for u in g.units:
		u.reset_physics_interpolation()
	var muri: PackedByteArray = s["griglia"]
	for f in Data.NEUTRALI + 1:
		for y in Game.H:
			for x in Game.W:
				g.grids[f].set_point_solid(Vector2i(x, y), muri[y * Game.W + x] == 1)
		for p in s["porte"]:
			g.grids[f].set_point_solid(p[0], p[1][f])
	for k in PARTITA:
		g.set(k, _apri(g, s["partita"][k]))
	if not s.has("tempra"):  # i salvataggi vecchi non conoscevano la resistenza per era
		for b in g.buildings:
			b.rinnova()
	# nei salvataggi vecchi un'era o una ricerca poteva restare bloccata dopo la caduta dell'edificio
	for f in Data.NEUTRALI:
		var code: Array = []
		for b in g.buildings + g.luoghi + g.borghi:
			if b.faction == f:
				code.append_array(b.queue)
		if not "@eta" in code:
			g.factions[f]["aging"] = false
		for id in g.factions[f]["techs"].keys():
			if g.factions[f]["techs"][id] == 1 and not "#" + id in code:
				g.factions[f]["techs"].erase(id)
	g.rng.state = s["rng"]
	g.eventi.caso.state = s["rng_eventi"]
	g.eventi.stato = s["eventi"]
	g.eventi.acceso = s["acceso"]
	g.fog.maps = s["nebbia"]
	g.fog.ricalcola()
	for i in g.ais.size():
		if i < s["ia"].size():
			_riempi(g, g.ais[i], s["ia"][i])
	Game.next_sid = s["next_sid"]
	g.path_partial = false
	g._build_minimap_image()
	g.hud.minimap_dirty = true
	g.suolo.imposta(g.cur_season == 2, g.neve_a)
	g.fog.visto.fill(255)
	g.fog._show()
	g._redraw_scenery()
	g.visuale.imposta_zoom(s["vista"][1])
	g.visuale.vai(s["vista"][0])
	if g.eventi.stato[g.me]["scelta"] > 0.0:  # la scelta sul processo è ancora aperta
		g.hud.schede.mostra("streghe", {})


static func _riempi(g: Game, e: Object, v: Dictionary) -> void:
	for k in v:
		e.set(k, _apri(g, v[k]))
