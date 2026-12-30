class_name Eventi
extends RefCounted
## Gli eventi oscuri: tasse e malcontento, peste, rivolte contadine, processi alle streghe.
## Fa parte della simulazione: un passo al secondo, sempre nello stesso ordine e con un caso seminato,
## così due computer collegati vedono gli stessi eventi. Le schede a schermo sono in scheda_evento.gd.

var g: Game
var caso := RandomNumberGenerator.new()
## Per ogni fazione, vedi _nuovo().
var stato: Array = []
var acceso := true


func _init(gioco: Game) -> void:
	g = gioco
	acceso = Game.cfg.get("eventi", true)
	caso.seed = hash([Game.SEED, int(Game.cfg.get("partita", 1)), "eventi"])
	for f in Data.NEUTRALI:
		stato.append({"tasse": 0, "malcontento": 0.0, "paura": 0.0, "sospetto": 0.0, "fame_da": -1000.0,
			"mugugno": false, "sciopero": false, "colmo": 0.0, "rivolta": false, "tregua": 0.0,
			"peste": false, "pausa_peste": 0.0, "morti": 0, "processione": 0.0,
			"scelta": 0.0, "pausa_streghe": 0.0, "processi": 0})


func passo() -> void:
	for f in Data.NEUTRALI:
		_tasse(f)
	if not acceso:
		return
	_contagio()
	for f in Data.NEUTRALI:
		_peste(f)
		_umori(f)
		_rivolta(f)
		_streghe(f)


# ================================================================ tasse e umori

func _tasse(f: int) -> void:
	var s: Dictionary = stato[f]
	if s["tasse"] > 0 and not s["sciopero"]:
		var n := 0
		for u in g.units:
			if u.faction == f and u.is_worker():
				n += 1
		g.factions[f]["res"]["argento"] += n * float(Data.TASSE[s["tasse"]]["argento"])


func cambia_tasse(f: int) -> void:
	stato[f]["tasse"] = (int(stato[f]["tasse"]) + 1) % Data.TASSE.size()
	g.say(f, "Tasse: %s." % Data.TASSE[stato[f]["tasse"]]["nome"].to_lower())


## Dove tende il malcontento con le condizioni di adesso.
func meta_malcontento(f: int) -> float:
	var s: Dictionary = stato[f]
	var m: float = Data.TASSE[s["tasse"]]["malcontento"]
	if g.is_hungry(f):
		m += 25.0 + minf(30.0, float(g.factions[f]["hungry"]) * 0.25)
	var tot := 0
	var mal := 0
	for u in g.units:
		if u.faction == f and u.is_worker():
			tot += 1
			if u.malato > 0.0:
				mal += 1
	if tot > 0:
		m += 60.0 * mal / tot
	m += float(s["paura"]) * 0.2
	for b in g.buildings:
		if b.faction == f and b.built and b.d.has("concordia"):
			m -= float(b.d["concordia"])
	return clampf(m - float(Data.fazione(f).get("concordia", 0.0)), 0.0, 100.0)


func _umori(f: int) -> void:
	var s: Dictionary = stato[f]
	if g.is_hungry(f):
		s["fame_da"] = g.game_time
		if g.factions[f]["hungry"] >= Data.FAMINE_GRACE:
			s["paura"] += 0.3
		if int(g.factions[f]["hungry"]) == int(Data.FAMINE_GRACE):
			_scheda(f, "carestia")
	s["paura"] = clampf(move_toward(s["paura"], s["sospetto"], 0.06), 0.0, 100.0)
	var meta := meta_malcontento(f)
	s["malcontento"] = move_toward(s["malcontento"], meta, 0.3 if meta > s["malcontento"] else 0.4)
	var m: float = s["malcontento"]
	if m >= Data.MUGUGNO and not s["mugugno"]:
		s["mugugno"] = true
		g.say(f, "Nelle osterie si mormora contro di te: il malcontento cresce.")
	elif m < Data.MUGUGNO - 10.0:
		s["mugugno"] = false
	if m >= Data.SCIOPERO and not s["sciopero"]:
		s["sciopero"] = true
		g.say(f, "I villici incrociano le braccia: lavorano a metà e non pagano le tasse.")
	elif m < Data.SCIOPERO - 10.0:
		s["sciopero"] = false


## Quanto rende chi lavora, con gli umori di adesso.
func lavoro(f: int) -> float:
	if f >= Data.NEUTRALI or not acceso:
		return 1.0
	return 0.5 if stato[f]["sciopero"] else (0.9 if stato[f]["mugugno"] else 1.0)


## Il signore ascolta le richieste dei contadini: costa argento e toglie le tasse, ma ferma tutto senza sangue.
func concedi(f: int) -> void:
	var s: Dictionary = stato[f]
	var no := problema_concedi(f)
	if no != "":
		g.say(f, no)
		return
	g.pay(f, Data.CONCESSIONE)
	s["malcontento"] = maxf(0.0, s["malcontento"] - 45.0)
	s["tasse"] = 0
	s["colmo"] = 0.0
	s["tregua"] = 180.0
	for u in ribelli(f):
		_torna_villico(u)
	if s["rivolta"]:
		s["rivolta"] = false
		_scheda(f, "accordo")
	else:
		g.say(f, "Hai ascoltato le richieste delle comunità: le tasse sono tolte e gli animi si calmano.")


func problema_concedi(f: int) -> String:
	if stato[f]["malcontento"] < Data.MUGUGNO and not stato[f]["rivolta"]:
		return "Nessuno ha richieste da farti."
	if not g.can_afford(f, Data.CONCESSIONE):
		return g.missing_text(f, Data.CONCESSIONE)
	return ""


# ================================================================ peste

## Quante case stanno strette una all'altra, da 0 a 1.
func affollamento(f: int) -> float:
	var case := _case(f)
	if case.size() < 4:
		return 0.0
	var strette := 0
	for a in case:
		var vicine := 0
		for b in case:
			if a != b and a.position.distance_to(b.position) < 4.0 * Data.TILE:
				vicine += 1
		if vicine >= 2:
			strette += 1
	return float(strette) / case.size()


func _case(f: int) -> Array:
	return g.buildings.filter(func(b): return b.faction == f and b.type_id == "casa" and b.built and not b.dead)


func malati(f: int) -> Array:
	return g.units.filter(func(u): return u.faction == f and u.malato > 0.0)


func infette(f: int) -> Array:
	return g.buildings.filter(func(b): return b.faction == f and b.infetta > 0.0)


## Una volta al secondo per fazione: la peste può arrivare, si aggrava, finisce.
func _peste(f: int) -> void:
	var s: Dictionary = stato[f]
	s["processione"] = maxf(0.0, s["processione"] - 1.0)
	s["pausa_peste"] = maxf(0.0, s["pausa_peste"] - 1.0)
	if not s["peste"]:
		if g.game_time > Data.PESTE_DA and s["pausa_peste"] <= 0.0 and int(g.game_time) % 10 == 0:
			var q := affollamento(f) * 0.012
			if g.buildings.any(func(b): return b.faction == f and b.built and b.d.get("market", false)):
				q += 0.006  # arriva con le merci
			q *= [1.0, 1.5, 1.2, 0.3][g.season()]
			if caso.randf() < q:
				scoppia_peste(f)
		return
	for b in infette(f):
		b.infetta = maxf(0.0, b.infetta - 1.0)
		b.queue_redraw()
		if b.infetta <= 0.0:
			b.chiusa = false
			b.sana_fino = g.game_time + 240.0
			continue
		if int(b.infetta) % 15 != 0 or b.chiusa:
			continue
		for u in g.units_near(b.position, 4.0 * Data.TILE, f):
			if u.is_worker() and caso.randf() < 0.45:
				ammala(u)
				break
		if caso.randf() < 0.22:
			for c in _case(f):
				if c != b and c.infetta <= 0.0 and c.sana_fino < g.game_time and c.position.distance_to(b.position) < 5.0 * Data.TILE:
					_infetta(c)
					break
	if infette(f).is_empty() and malati(f).is_empty():
		s["peste"] = false
		s["pausa_peste"] = Data.PESTE_PAUSA
		s["paura"] = maxf(0.0, s["paura"] - 10.0)
		_scheda(f, "peste_finita", {"morti": s["morti"]})


func scoppia_peste(f: int) -> void:
	var case := _case(f)
	if case.is_empty():
		return
	var s: Dictionary = stato[f]
	s["peste"] = true
	s["morti"] = 0
	s["paura"] += 15.0
	var c: Building = case[caso.randi() % case.size()]
	_infetta(c)
	for u in g.units_near(c.position, 7.0 * Data.TILE, f).slice(0, 2):
		ammala(u)
	_scheda(f, "peste", {"dove": c.position})


func _infetta(b: Building) -> void:
	b.infetta = Data.CASA_INFETTA
	b.chiusa = false
	b.queue_redraw()


func ammala(u: Unit) -> void:
	if u.d.has("gratis") or u.malato > 0.0 or u.is_siege() or u.immune_fino > g.game_time or u.type_id == "vescovo" or u.faction >= Data.NEUTRALI:
		return
	u.malato = Data.MALATTIA
	u.grave = caso.randf() < Data.MORTALITA
	var s: Dictionary = stato[u.faction]
	if not s["peste"]:  # portata da chi viene da fuori
		s["peste"] = true
		s["morti"] = 0
		_scheda(u.faction, "contagio", {"dove": u.position})


## Tutti i malati: perdono la salute, contagiano chi hanno accanto, cercano il lazzaretto.
func _contagio() -> void:
	for u in g.units.duplicate():
		if u.dead or u.malato <= 0.0:
			continue
		var f: int = u.faction
		var al_sicuro: bool = Game.alive(u.inside) and u.inside.d.get("lazzaretto", false)
		u.malato = maxf(0.0, u.malato - (3.0 if al_sicuro else 1.0))
		if al_sicuro:
			u.grave = false
			u.hp = minf(u.max_hp, u.hp + 0.5)
		else:
			# chi è grave muore alla fine della malattia, gli altri restano deboli ma vivi
			var danno: float = u.max_hp / Data.MALATTIA * (1.05 if u.grave else 0.6)
			if u.grave or u.hp > u.max_hp * 0.25:
				u.hp -= danno
			if u.hp <= 0.0:
				_muore(u)
				continue
			if u.malato > 0.0 and int(u.malato) % 12 == 0:
				for v in g.units_near(u.position, 1.6 * Data.TILE):
					if v != u and caso.randf() < 0.12:
						ammala(v)
						break
			if u.is_worker() and u.inside == null and u.state != Unit.S.ENTER and int(u.malato) % 5 == 0:
				_al_lazzaretto(u)
		if u.malato <= 0.0:
			u.grave = false
			u.immune_fino = g.game_time + 600.0
			if al_sicuro:
				u.inside.garrison.erase(u)
				u.leave_building()


func _al_lazzaretto(u: Unit) -> void:
	var best = null
	var bd := 40.0 * Data.TILE
	for b in g.buildings:
		if b.faction == u.faction and b.d.get("lazzaretto", false) and b.garrison_room() > 0:
			var dd: float = b.position.distance_to(u.position)
			if dd < bd:
				bd = dd
				best = b
	if best != null:
		u.cmd_enter(best)


func _muore(u: Unit) -> void:
	var s: Dictionary = stato[u.faction]
	s["morti"] += 1
	s["paura"] += 5.0
	if Game.alive(u.inside):
		u.inside.garrison.erase(u)
	if s["morti"] % 3 == 1:
		g.effects.add_tumulo(u.position)
	u.die()


## Chiude o riapre una casa infetta. Chiusa non contagia più, ma non ospita nessuno.
func quarantena(b: Building) -> void:
	if b.infetta <= 0.0:
		return
	b.chiusa = not b.chiusa
	b.queue_redraw()


func chiudi_tutte(f: int) -> void:
	var n := 0
	for b in infette(f):
		if not b.chiusa:
			b.chiusa = true
			b.queue_redraw()
			n += 1
	g.say(f, "Case chiuse: %d. Finché dura la quarantena non danno popolazione." % n if n > 0 else "Nessuna casa infetta da chiudere.")


## Processione con le reliquie: placa la paura e dà sollievo ai malati.
func processione(f: int) -> void:
	var s: Dictionary = stato[f]
	if s["processione"] > 0.0:
		g.say(f, "La prossima processione fra %d secondi." % int(s["processione"]))
		return
	if not g.can_afford(f, Data.PROCESSIONE):
		g.say(f, g.missing_text(f, Data.PROCESSIONE))
		return
	g.pay(f, Data.PROCESSIONE)
	s["processione"] = 120.0
	s["paura"] = maxf(0.0, s["paura"] - 25.0)
	s["malcontento"] = maxf(0.0, s["malcontento"] - 10.0)
	for u in malati(f):
		u.grave = false
		u.malato = maxf(1.0, u.malato * 0.5)
	if f == g.me:
		g.hud.sfx.play("campana")
	g.say(f, "La processione attraversa il paese: i malati trovano sollievo e la paura cala.")


# ================================================================ rivolta

func ribelli(f: int) -> Array:
	return g.units.filter(func(u): return u.contro == f and not u.dead)


func _rivolta(f: int) -> void:
	var s: Dictionary = stato[f]
	s["tregua"] = maxf(0.0, s["tregua"] - 1.0)
	if s["rivolta"]:
		var rr := ribelli(f)
		if rr.is_empty():
			s["rivolta"] = false
			s["paura"] += 10.0
			s["tregua"] = 180.0
			_scheda(f, "rivolta_sedata")
			return
		if not rr.any(func(u): return u.type_id == "ribelle_capo"):
			# senza capo si disperdono: chi è lontano dai soldati torna al lavoro
			for u in rr:
				_torna_villico(u)
			return
		for u in rr:
			if u.state == Unit.S.IDLE or (u.state == Unit.S.ATTACK and not Game.alive(u.target)):
				var b = _da_bruciare(u, f)
				if b != null:
					u.cmd_attack(b)
		return
	if s["malcontento"] >= Data.RIVOLTA and s["tregua"] <= 0.0:
		s["colmo"] += 1.0
		if s["colmo"] >= 20.0:
			ribellati(f)
	else:
		s["colmo"] = 0.0


func ribellati(f: int) -> void:
	var vv: Array = g.units.filter(func(u): return u.faction == f and u.type_id == "villico" and u.inside == null and u.malato <= 0.0)
	if vv.size() < 8:
		return
	var s: Dictionary = stato[f]
	s["rivolta"] = true
	s["colmo"] = 0.0
	s["malcontento"] = 55.0
	var quanti := clampi(vv.size() / 3, 4, 12)
	# si sollevano quelli vicini fra loro, attorno al primo estratto
	var primo: Unit = vv[caso.randi() % vv.size()]
	var qui := primo.position
	vv.sort_custom(func(a, b): return a.position.distance_squared_to(qui) < b.position.distance_squared_to(qui) if a.position.distance_squared_to(qui) != b.position.distance_squared_to(qui) else a.sid < b.sid)
	for i in quanti:
		var p: Vector2 = vv[i].position
		vv[i].sparisce = true
		vv[i].die()
		var u := g.spawn_unit("ribelle_capo" if i == 0 else "ribelle", Data.NEUTRALI, p)
		u.contro = f
	_arredo(f, ["municipio"], "barricata", 90.0)
	_scheda(f, "rivolta", {"dove": qui, "quanti": quanti})


func _torna_villico(u: Unit) -> void:
	var p := u.position
	var f: int = u.contro
	u.sparisce = true
	u.die()
	g.spawn_unit("villico", f, p)


## I ribelli se la prendono con ciò che pagano: granai, dogane, municipio; le case dei vicini per ultime.
func _da_bruciare(u: Unit, f: int):
	var best = null
	var bd := INF
	for b in g.buildings:
		if b.faction != f or b.dead or b.is_wall() or b.is_farm() or not b.built:
			continue
		var dd: float = b.edge_distance(u.position) * (2.5 if b.type_id == "casa" or b.d.has("atk") else 1.0)
		if dd < bd:
			bd = dd
			best = b
	return best


## Per i ribelli: il soldato più vicino di chi li governa. Non toccano gli altri villici.
func nemico_dei_ribelli(u: Unit, r: float):
	var best = null
	var bd := INF
	for v in g.units_near(u.position, r, u.contro):
		if v.is_worker() or v.is_healer():
			continue
		var dd: float = v.position.distance_squared_to(u.position)
		if dd < bd:
			bd = dd
			best = v
	return best


# ================================================================ processi alle streghe

func _streghe(f: int) -> void:
	var s: Dictionary = stato[f]
	s["pausa_streghe"] = maxf(0.0, s["pausa_streghe"] - 1.0)
	if s["scelta"] > 0.0:
		s["scelta"] -= 1.0
		if s["scelta"] <= 0.0:
			scegli(f, "taci")
		return
	var fame_vicina: bool = g.game_time - s["fame_da"] < 240.0
	if s["paura"] >= Data.PAURA_STREGHE and (fame_vicina or s["peste"]) and s["pausa_streghe"] <= 0.0 and g.age(f) >= 2:
		accusa(f)


func accusa(f: int) -> void:
	stato[f]["scelta"] = Data.TEMPO_SCELTA
	stato[f]["pausa_streghe"] = 480.0
	_arredo(f, ["chiesa", "municipio"], "processo", Data.TEMPO_SCELTA + 25.0)
	_scheda(f, "streghe")


## "processo": si istruisce il processo; "grazia": si proteggono le accusate; "taci": nessuna risposta.
func scegli(f: int, cosa: String) -> void:
	var s: Dictionary = stato[f]
	if cosa != "taci" and s["scelta"] <= 0.0:
		return
	var res: Dictionary = g.factions[f]["res"]
	match cosa:
		"processo":
			s["scelta"] = 0.0
			s["processi"] += 1
			var persi := _portate_via(f, 2)
			res["fede"] += 150.0
			s["malcontento"] = maxf(0.0, s["malcontento"] - 30.0)
			s["paura"] = maxf(0.0, s["paura"] - 10.0)
			s["sospetto"] = minf(45.0, s["sospetto"] + 15.0)  # la paura non scenderà più sotto questa soglia
			_scheda(f, "processo", {"persi": persi})
		"grazia":
			if res["fede"] < Data.GRAZIA_FEDE:
				g.say(f, "Servono %d di fede per farti ascoltare." % int(Data.GRAZIA_FEDE))
				return
			s["scelta"] = 0.0
			res["fede"] -= Data.GRAZIA_FEDE
			s["malcontento"] = minf(100.0, s["malcontento"] + 15.0)
			s["paura"] = maxf(0.0, s["paura"] - 20.0)
			s["sospetto"] = maxf(0.0, s["sospetto"] - 15.0)
			_scheda(f, "grazia")
		"taci":
			s["scelta"] = 0.0
			_portate_via(f, 1)
			s["paura"] = minf(100.0, s["paura"] + 10.0)
			g.say(f, "Nessuno ha deciso, e il paese ha fatto da sé: una donna è fuggita nei boschi. La paura cresce.")


func _portate_via(f: int, n: int) -> int:
	var vv: Array = g.units.filter(func(u): return u.faction == f and u.type_id == "villico" and u.inside == null)
	var persi := 0
	while persi < n and vv.size() > 5:
		var u: Unit = vv.pop_at(caso.randi() % vv.size())
		u.sparisce = true
		u.die()
		persi += 1
	return persi


# ================================================================

func _scheda(f: int, id: String, dati := {}) -> void:
	if g.autotest:
		print("  EVENTO ", id, " fazione ", f, " al minuto ", snappedf(g.game_time / 60.0, 0.1), " ", dati)
	if f == g.me and not g.headless:
		g.hud.schede.mostra(id, dati)


## Un oggetto di scena davanti a un edificio di questo tipo. Solo da vedere.
func _arredo(f: int, tipi: Array, nome: String, secondi: float) -> void:
	for t in tipi:
		for b in g.buildings:
			if b.faction == f and b.type_id == t and b.built:
				var c: Vector2i = b.cell + Vector2i(b.size + 1, b.size / 2)
				for q in g.cells_around(c, 3):
					if g.libera(q):
						Arredo.metti(nome, Data.cell_center(q), secondi)
						return


## Per confrontare due computer.
func impronta() -> Array:
	var out: Array = [caso.state]
	for s in stato:
		out.append(s.values())
	return out
