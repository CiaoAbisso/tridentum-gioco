class_name AI
extends Node
## Avversario del computer. Usa solo ciò che la sua fazione vede: esplora, ricorda gli edifici scoperti,
## raccoglie, fa ricerche, attacca a ondate, si ritira se è in inferiorità e chiude con l'assedio.
## Non bara: stesse risorse e stessi costi del giocatore. La difficoltà è in Data.DIFFICULTY.

const DESIRED_BY_AGE := {
	1: {"cibo": 0.5, "legno": 0.36, "argento": 0.1, "pietra": 0.04},
	2: {"cibo": 0.45, "legno": 0.34, "argento": 0.14, "pietra": 0.07},
	3: {"cibo": 0.38, "legno": 0.22, "argento": 0.25, "pietra": 0.09, "special": 0.06},
	4: {"cibo": 0.38, "legno": 0.2, "argento": 0.28, "pietra": 0.06, "special": 0.08},
}
## Villici necessari prima di avanzare all'era indicata.
const AGE_VILLS := {2: 15, 3: 23, 4: 30}
const TECH_ORDER := ["scure", "aratro", "gerla", "piccone", "lame1", "corazze1", "frecce1", "sci", "lame2", "corazze2",
	"frecce2", "muratura"]
const ARMY_BUILDINGS := ["caserma", "arcieria", "stalla", "castello", "officina"]

var f := 1
var lv: Dictionary = {}
var t := 0.0
var think_t := 0.0
var wave := 0
var wave_size := 5
var next_attack := 420.0
var attackers: Array = []
var house_cd := 0.0
var build_cd := 0.0
var special := "sale"
var saving := false
var vills: Array = []
var army: Array = []
var counts := {}
var scout_i := 0
var pericoli: Array = []  # dove l'esploratore è stato colpito: [punto, ora]
var trained := 0
var rung := false
var bell_t := -1000.0
var safe_t := 0.0
var stuck_t := {}
var squadra: Array = []  # pochi soldati mandati a prendere un borgo
var meta = null
var prossima_squadra := 240.0
var fino_a := 0.0  # dopo quest'ora la squadra rinuncia: forse il borgo non si raggiunge
var rinunce: Array = []
var luogo_meta: Luogo = null  # quale luogo storico, se in partita ce n'è più d'uno
var al_luogo := false  # l'ondata in corso va a prendere il luogo storico


func setup(faction: int, difficulty: String) -> void:
	f = faction
	lv = Data.DIFFICULTY[difficulty]
	special = Data.fazione(f)["special"]
	next_attack = lv["attack"]
	wave_size = lv["wave"]
	think_t = 0.5 + 0.3 * f


func _physics_process(delta: float) -> void:
	var g := Game.inst
	if g.paused or g.game_over or g.factions[f]["fuori"]:
		return
	t += delta
	house_cd -= delta
	build_cd -= delta
	think_t -= delta
	if think_t > 0.0:
		return
	think_t = lv["think"]
	_survey()
	var tc = _town_center()
	_economy(tc)
	_construction(tc)
	_research()
	_trade()
	_eventi(tc)
	_scout()
	_military(tc)
	_maybe_resign(tc)


# ---------------------------------------------------------------- aiuti

func _survey() -> void:
	vills.clear()
	army.clear()
	counts.clear()
	for u in Game.inst.units:
		if u.faction != f or u.dead:
			continue
		counts[u.type_id] = counts.get(u.type_id, 0) + 1
		if u.is_worker():
			if u.inside == null:
				vills.append(u)
		elif u.is_military() and u.type_id != "esploratore":
			army.append(u)


## Un'altra fazione di giocatori: tutti contro tutti.
func _nemico(q: int) -> bool:
	return q != Data.NEUTRALI and Data.nemici(q, f)


func _nemici_vicini(p: Vector2, r: float) -> Array:
	return Game.inst.units_near(p, r).filter(func(u): return _nemico(u.faction))


func _blds(type: String) -> Array:
	return Game.inst.buildings.filter(func(b): return b.faction == f and b.type_id == type and not b.dead)


func _built(type: String) -> bool:
	return _blds(type).any(func(b): return b.built)


func _town_center():
	for b in _blds("municipio"):
		if b.built:
			return b
	return null


func _home_pos(tc) -> Vector2:
	return tc.position if tc != null else Data.cell_center(Game.inst.base_cells[f])


func _res() -> Dictionary:
	return Game.inst.factions[f]["res"]


func _desired() -> Dictionary:
	var g := Game.inst
	var d: Dictionary = DESIRED_BY_AGE[g.age(f)].duplicate()
	if d.has("special"):
		d[special] = d["special"]
		d.erase("special")
	if g.is_winter():
		# il cibo si compra o si caccia: più argento e legno da scambiare
		d["cibo"] = 0.25
		d["argento"] += 0.12
	var res := _res()
	for k in ["cibo", "legno", "pietra", "argento"]:
		# in autunno il cibo si accumula per l'inverno
		if res[k] > (1300.0 if k == "cibo" and g.season() == 2 else 600.0):
			d[k] *= 0.4
	return d


# ---------------------------------------------------------------- economia

func _economy(tc) -> void:
	var g := Game.inst
	var n: int = counts.get("villico", 0)
	var aging: bool = g.factions[f]["aging"]
	saving = false
	if tc != null and not aging and g.age(f) < 4:
		var nxt := g.age(f) + 1
		if n >= mini(AGE_VILLS[nxt], lv["vills"] - 2):
			if g.age_up_problem(f) == "":
				if tc.queue.is_empty():
					g.start_age_up(tc)
					aging = true
				else:
					saving = true
			else:
				saving = _age_buildings_ready(nxt) and not (g.is_winter() and _res()["cibo"] < 300.0)
	# vicino all'ora dell'attacco i soldati vengono prima dei nuovi villici
	var muster: bool = attackers.is_empty() and n >= 14 and t > next_attack - 100.0 and army.size() < wave_size and lv["idle"] == 0.0
	if not aging and not saving and not muster and n < lv["vills"] and g.pop_room(f) > 0:
		for c in _blds("municipio"):
			if c.built and c.queue.size() < 2:
				g.train(c, "villico")
	var desired := _desired()
	var work := {}
	for k in desired:
		work[k] = 0
	for v in vills:
		var w: String = v.work_type()
		if work.has(w):
			work[w] += 1
	var tot := float(maxi(1, vills.size()))
	var winter := g.is_winter()
	var moved := 0
	for v in vills:
		if not v.builds():  # il maestro argentiere sa fare solo il suo mestiere
			if v.is_idle() and not v.d["only_gather"].is_empty():
				_assign(v, "argento", tc)
			continue
		var useless: bool = winter and v.state == Unit.S.GATHER and Game.alive(v.gather_target) and not v.gather_target.winter_ok()
		if not v.is_idle() and not useless:
			# ribilancia pochi villici alla volta quando una risorsa abbonda e un'altra manca
			var w: String = v.work_type()
			if moved >= 1 or not work.has(w) or v.carry > 0.0 or work[w] / tot < desired[w] + 0.12:
				continue
		var order: Array = desired.keys()
		order.sort_custom(func(a, b): return desired[a] - work[a] / tot > desired[b] - work[b] / tot)
		for rt in order:
			if rt == v.work_type() and not useless:
				break
			if _assign(v, rt, tc):
				work[rt] += 1
				moved += 1
				break


func _age_buildings_ready(nxt: int) -> bool:
	var found := 0
	for b in Data.AGE_UP[nxt]["needs"]:
		if _built(b):
			found += 1
	return found >= 2


func _assign(v, rt: String, tc) -> bool:
	var g := Game.inst
	var home := _home_pos(tc)
	if rt == special:
		var farm = g.find_free_farm(f, home, 30.0 * Data.TILE, [], rt)
		if farm != null:
			v.cmd_gather(farm)
			return true
		return false
	if rt == "cibo":
		if not g.is_winter():
			var farm = g.find_free_farm(f, home, 16.0 * Data.TILE, [])
			if farm != null:
				v.cmd_gather(farm)
				return true
		var n = g.find_resource_near("cibo", home, 15.0 * Data.TILE, [])
		if n != null:
			v.cmd_gather(n)
			return true
		if g.is_winter():
			return false
		var cost: Dictionary = Data.BUILDINGS["campo"]["cost"]
		if _blds("campo").filter(func(b): return not b.built).size() < 3 and g.can_afford(f, cost):
			var c := g.find_build_spot("campo", Data.cell_of(home), 3, 12)
			if c.x >= 0:
				g.pay(f, cost)
				v.cmd_build(g.place_building("campo", c, f, false))
				return true
		return false
	var node = g.find_resource_near(rt, home, 34.0 * Data.TILE, [])
	if node != null:
		v.cmd_gather(node)
		return true
	return false


func _trade() -> void:
	var g := Game.inst
	var res := _res()
	if _built("chiesa") and res["fede"] >= 200.0 and res["cibo"] < 250.0:
		g.give_alms(f)
	if not _built("mercato"):
		return
	if res[special] >= 20.0:
		g.market_sell_special(f)
	var low := 250.0 if g.is_winter() else 100.0
	if res["cibo"] < low and res["argento"] > 200.0:
		g.market_buy(f, "cibo")
	for rt in ["cibo", "legno", "pietra"]:
		var keep: float = {"cibo": 1800.0 if g.season() >= 2 else 1000.0, "legno": 600.0, "pietra": 900.0}[rt]
		if res[rt] > keep and res["argento"] < 600.0:
			g.market_sell(f, rt)


## Tasse, peste, rivolte e accuse: il computer usa gli stessi comandi del giocatore.
func _eventi(tc) -> void:
	var g := Game.inst
	var ev := g.eventi
	if not ev.acceso:
		return
	var s: Dictionary = ev.stato[f]
	if tc != null:
		var vuole := 1 if g.age(f) >= 2 and s["malcontento"] < 35.0 and not s["peste"] and not g.is_hungry(f) else 0
		if s["malcontento"] < 35.0 and s["malcontento"] > 28.0:
			vuole = mini(vuole, int(s["tasse"]))  # non cambia idea di continuo
		while int(s["tasse"]) != vuole:
			ev.cambia_tasse(f)
		if s["malcontento"] >= Data.SCIOPERO and ev.problema_concedi(f) == "" or (s["rivolta"] and army.size() < 4 and ev.problema_concedi(f) == ""):
			ev.concedi(f)
	if s["peste"]:
		if ev.infette(f).any(func(b): return not b.chiusa):
			ev.chiudi_tutte(f)
		if _built("chiesa") and s["processione"] <= 0.0 and ev.malati(f).size() >= 3 and g.can_afford(f, Data.PROCESSIONE):
			ev.processione(f)
	if s["scelta"] > 0.0 and s["scelta"] < Data.TEMPO_SCELTA - 8.0:
		ev.scegli(f, "grazia" if _res()["fede"] >= Data.GRAZIA_FEDE and s["malcontento"] < 45.0 else "processo")


func _research() -> void:
	if not lv["techs"] or saving or vills.size() < 13:
		return
	var g := Game.inst
	for id in TECH_ORDER:
		if g.factions[f]["techs"].has(id) or g.tech_problem(f, id) != "":
			continue
		# gli sci si preparano quando l'inverno è vicino
		if id == "sci" and g.season() != 2 and not g.is_winter():
			continue
		for b in _blds(Data.TECHS[id]["at"]):
			if b.built and b.queue.is_empty() and g.start_tech(b, id):
				return


# ---------------------------------------------------------------- costruzioni

func _construction(tc) -> void:
	var g := Game.inst
	if vills.is_empty():
		return
	for b in g.buildings:
		if b.faction != f or b.built or b.dead:
			continue
		if not vills.any(func(v): return b in v.build_queue or (v.state == Unit.S.GATHER and v.gather_target == b)):
			var v = _nearest(vills.filter(func(x): return x.builds()), b.position)
			if v != null:
				v.cmd_build(b)
	_ripara()
	if tc == null:
		if _blds("municipio").is_empty() and g.can_afford(f, Data.BUILDINGS["municipio"]["cost"]):
			_build("municipio", Data.cell_of(_home_pos(null)), 0, 12)
		return
	_add_farm_if_needed(tc)
	if build_cd > 0.0:
		return
	var home := Data.cell_of(tc.position)
	var fs: Dictionary = g.factions[f]
	var room := 5 if g.age(f) < 3 else 9
	if fs["cap"] < mini(Data.POP_LIMIT, lv["pop"] + 5) and fs["cap"] - fs["pop"] <= room and house_cd <= 0.0 \
			and _blds("casa").filter(func(b): return not b.built).size() < (1 if g.age(f) < 3 else 2):
		if _build("casa", home, 4, 18):
			house_cd = 4.0
			return
	var n := vills.size()
	var age: int = g.age(f)
	if _blds("magazzino").is_empty() and n >= 6:
		var tree = g.find_resource_near("legno", tc.position, 30.0 * Data.TILE, [])
		if tree != null and _build("magazzino", tree.cell, 2, 5):
			return
	if _blds("mulino").is_empty() and n >= 9:
		var food = g.find_resource_near("cibo", tc.position, 14.0 * Data.TILE, [])
		if _build("mulino", food.cell if food != null else home, 2, 9):
			return
	if _blds("caserma").is_empty() and n >= (9 if lv["early"] > 2 else 11) and _build("caserma", home, 5, 16):
		return
	if _blds("caserma").is_empty() and n >= 11:
		return
	if _blds("magazzino").size() < 2 and n >= 14:
		var rock = g.find_resource_near("argento", tc.position, 30.0 * Data.TILE, [])
		if rock != null and _build("magazzino", rock.cell, 2, 5):
			return
	if saving:
		return
	if age >= 2:
		for type in ["arcieria", "stalla", "mercato", "fucina", "chiesa"]:
			if type == "fucina" and not lv["techs"]:
				continue
			if _blds(type).is_empty() and _build(type, home, 5, 18):
				return
	if g.eventi.stato[f]["peste"] and g.can_build(f, "lazzaretto") and _blds("lazzaretto").is_empty() and _build("lazzaretto", home, 5, 20):
		return
	# granai prima dell'inverno
	if (g.season() == 2 or g.is_winter()) and _blds("granaio").size() < 3 and _build("granaio", home, 4, 16):
		return
	if age >= 3:
		var unique: String = Data.fazione(f)["unique"]
		var crop: String = Data.fazione(f)["crop"]
		if _blds(crop).size() < 2 and _build(crop, home, 4, 18):
			return
		if _blds("officina").is_empty() and _build("officina", home, 5, 22):
			return
		if _blds(unique).is_empty() and _build(unique, home, 4, 18):
			return
		if _blds("castello").is_empty() and _build("castello", home, 4, 26):
			return
	# con le casse piene, il Duomo: obbliga l'altro a venire a fermarlo
	if age >= 4 and n >= 30 and _blds("duomo").is_empty() and _built("castello") and _build("duomo", home, 6, 40):
		return
	if age >= 2 and n >= 22:
		var res := _res()
		for type in ["caserma", "arcieria", "stalla"]:
			if _blds(type).size() < (2 if age < 4 else 3) and res["legno"] > 350.0 and _build(type, home, 6, 24):
				return


## Finite le bacche, sposta un villico su un nuovo campo.
func _add_farm_if_needed(tc) -> void:
	var g := Game.inst
	if g.is_winter() or (g.season() == 2 and g.season_time_left() < 60.0):
		return
	# il legno serve prima alla caserma
	if vills.size() >= 11 and _blds("caserma").is_empty():
		return
	if _blds("campo").size() >= int(_desired()["cibo"] * vills.size()):
		return
	if g.find_resource_near("cibo", tc.position, 12.0 * Data.TILE, []) != null and vills.size() < 12:
		return
	var cost: Dictionary = Data.BUILDINGS["campo"]["cost"]
	if not g.can_afford(f, cost):
		return
	var c := g.find_build_spot("campo", Data.cell_of(tc.position), 3, 14)
	if c.x < 0:
		return
	var v = _nearest(vills.filter(func(x): return x.builds() and (x.work_type() in ["legno", "pietra", "argento"] or x.is_idle())), Data.cell_center(c))
	if v == null:
		return
	g.pay(f, cost)
	v.cmd_build(g.place_building("campo", c, f, false))


## Finito l'assalto, due villici riparano l'edificio più malridotto.
func _ripara() -> void:
	var g := Game.inst
	if vills.size() < 6 or vills.any(func(v): return v.ripara):
		return
	var peggio = null
	for b in g.buildings:
		if b.faction == f and not b.is_wall() and b.da_riparare() and b.hp < b.max_hp * 0.7 \
				and (peggio == null or b.hp / b.max_hp < peggio.hp / peggio.max_hp):
			peggio = b
	if peggio == null or not _nemici_vicini(peggio.position, 9.0 * Data.TILE).is_empty():
		return
	var costo := {}
	for r in peggio.d["cost"]:
		costo[r] = float(peggio.d["cost"][r]) * Data.RIPARA_COSTO * (1.0 - peggio.hp / peggio.max_hp)
	if not g.can_afford(f, costo):
		return
	var liberi := vills.filter(func(v): return v.builds() and v.state != Unit.S.BUILD)
	for i in 2:
		var v = _nearest(liberi, peggio.position)
		if v != null:
			liberi.erase(v)
			v.cmd_ripara(peggio)


func _build(type: String, near: Vector2i, rmin: int, rmax: int) -> bool:
	var g := Game.inst
	var cost: Dictionary = Data.BUILDINGS[type]["cost"]
	if not g.can_build(f, type) or not g.can_afford(f, cost):
		return false
	var c := g.find_build_spot(type, near, rmin, rmax)
	if c.x < 0:  # valle stretta: si costruisce un po' più in là
		c = g.find_build_spot(type, near, rmax + 1, rmax + 9)
	if c.x < 0:
		return false
	var free := vills.filter(func(v): return v.work_type() != "build" and v.builds())
	var v = _nearest(free, Data.cell_center(c))
	if v == null:
		return false
	g.pay(f, cost)
	var b := g.place_building(type, c, f, false)
	v.cmd_build(b)
	# i cantieri grandi si fanno in tre
	if float(Data.BUILDINGS[type]["time"]) >= 35.0:
		for k in 2:
			free.erase(v)
			v = _nearest(free, Data.cell_center(c))
			if v != null:
				v.cmd_build(b)
	build_cd = 2.0
	return true


func _nearest(list: Array, p: Vector2):
	var best = null
	var bd := INF
	for e in list:
		var dd: float = e.position.distance_squared_to(p)
		if dd < bd:
			bd = dd
			best = e
	return best


# ---------------------------------------------------------------- esplorazione

func _scout() -> void:
	var g := Game.inst
	var mandato := false
	for u in g.units:
		if u.faction != f or u.type_id != "esploratore" or u.dead:
			continue
		if not u.prudente:
			u.prudente = true
			if u.state == Unit.S.ATTACK:
				u.cmd_stop()
		if g.game_time - u.colpito < 2.0:
			if pericoli.is_empty() or pericoli[-1][0].distance_to(u.position) > 4.0 * Data.TILE:
				pericoli.append([u.position, g.game_time])
			else:
				pericoli[-1][1] = g.game_time
		if mandato or not u.is_idle():
			continue
		mandato = true
		var casa := Data.cell_center(g.base_cells[f])
		# ferito: torna a casa, se ha già scoperto dove sta un avversario
		var p := Vector2.INF if u.hp < u.max_hp * 0.4 and _known_target(casa) != null else _next_unseen(true)
		if p != Vector2.INF:
			u.cmd_move(p)
		elif u.position.distance_to(casa) > 12.0 * Data.TILE:
			var c := g.nearest_walkable(g.base_cells[f], 5, f)
			if c.x >= 0:
				u.cmd_move(Data.cell_center(c))


## Posti da cui l'esploratore sta alla larga: edifici nemici già visti che tirano, e dove l'hanno appena colpito.
func _rischioso(p: Vector2) -> bool:
	var g := Game.inst
	for q in pericoli:
		if g.game_time - q[1] < 120.0 and p.distance_to(q[0]) < 8.0 * Data.TILE:
			return true
	for b in g.buildings:
		if _nemico(b.faction) and not b.dead and b.d.has("range") and g.fog.knows(f, Data.cell_of(b.position)) \
				and b.edge_distance(p) < (float(b.d["range"]) + 1.0) * Data.TILE:
			return true
	return false


## Il prossimo punto mai visto: prima le città dove l'altro popolo può vivere, poi il resto delle valli.
func _next_unseen(prudente := false) -> Vector2:
	var g := Game.inst
	var home: Vector2i = g.base_cells[f]
	var pts: Array = Mappa.partenze().map(func(c): return c[1])
	var paesi := pts.size()
	pts.sort_custom(func(a, b): return (a - home).length_squared() < (b - home).length_squared())
	for y in range(5, Data.MAP_H, 9):
		for x in range(5, Data.MAP_W, 9):
			if g.raggiunte.has(Vector2i(x, y)):
				pts.append(Vector2i(x, y))
	for k in pts.size():
		var c: Vector2i = pts[(scout_i + k) % pts.size()]
		if g.in_bounds(c) and not g.fog.knows(f, c):
			# un paese si guarda da lontano: dal municipio tirano frecce
			var da_dove := c + Vector2i((Vector2(home - c).normalized() * 9.0).round()) if (scout_i + k) % pts.size() < paesi else c
			var w := g.nearest_walkable(da_dove, 5, f)
			if w.x >= 0 and not (prudente and _rischioso(Data.cell_center(w))):
				scout_i = (scout_i + k + 1) % pts.size()
				return Data.cell_center(w)
	return Vector2.INF


# ---------------------------------------------------------------- esercito

func _power(list: Array) -> float:
	var s := 0.0
	for u in list:
		if not u.is_siege():
			s += u.hp * (u.attack_value() + 2.0)
	return s


func _train_army() -> void:
	var g := Game.inst
	var res := _res()
	var n: int = counts.get("villico", 0)
	var threat: bool = safe_t > t
	if n < 14 and not threat:
		return
	if saving and not threat and (g.age(f) < 3 or army.size() >= wave_size) and army.size() >= int(lv["early"]):
		return
	if g.age(f) == 1 and not threat and army.size() >= int(lv["early"]):
		return
	if fmod(t, 60.0) < 60.0 * float(lv["idle"]):
		return
	if g.factions[f]["pop"] >= lv["pop"]:
		return
	# prima i villici, poi l'esercito, finché l'economia non è avviata
	if not threat and n < 22 and army.size() >= wave_size + 2:
		return
	# risponde a ciò che vede: lancieri contro la cavalleria, arcieri contro la fanteria
	var cav := 0
	var foot := 0
	for u in g.units:
		if _nemico(u.faction) and u.is_military() and g.fog.sees(f, Data.cell_of(u.position)):
			if u.d.get("cavalry", false):
				cav += 1
			else:
				foot += 1
	var mix := {"milizia": 3.0, "lanciere": 1.0 + cav, "arciere": 3.0 + foot * 0.3, "cavaliere": 3.0, "canopo": 1.0,
		"schutze": 3.0, "boscaiolo": 3.0, "cacciatore": 3.0}
	for b in g.luoghi + g.buildings:
		if b.faction != f or not b.built or b.dead or not b.queue.is_empty() or not (b is Luogo or b.type_id in ARMY_BUILDINGS):
			continue
		var best := ""
		var bs := -INF
		for ut in b.d["trains"]:
			if ut == "esploratore" or not g.can_train(f, ut) or not g.can_afford(f, Data.UNITS[ut]["cost"]) or g.al_limite(f, ut):
				continue
			var score := 0.0
			if ut == "ariete" or ut == "bombarda":
				if counts.get("ariete", 0) + counts.get("bombarda", 0) >= 5:
					continue
				score = 5.0 if ut == "bombarda" else 4.0
			elif Data.UNITS[ut].has("worker"):
				if counts.get(ut, 0) >= 4 or threat:
					continue
				score = 1.0
			else:
				score = mix.get(ut, 4.0 if Data.UNITS[ut].has("site") else 1.0) / (1.0 + counts.get(ut, 0))
			if score > bs:
				bs = score
				best = ut
		if best != "" and (threat or res["cibo"] > 60.0 or best == "arciere"):
			g.train(b, best)
			counts[best] = counts.get(best, 0) + 1


## Finita la campana, i villici escono e riprendono il lavoro.
func _fuori() -> void:
	rung = false
	for b in Game.inst.buildings.duplicate():
		if b.faction == f and not b.garrison.is_empty():
			b.eject_all()


func _military(tc) -> void:
	var g := Game.inst
	var home := _home_pos(tc)
	var threat = _threat(home)
	if threat != null:
		safe_t = t + 15.0
	_train_army()
	if _blds("stalla").size() > 0 and counts.get("esploratore", 0) == 0 and _known_target(home) == null:
		for b in _blds("stalla"):
			if b.built and b.queue.is_empty():
				g.train(b, "esploratore")
				break
	attackers = attackers.filter(func(u): return Game.alive(u))
	_borghi(home, threat)
	var home_army := army.filter(func(u): return not u in attackers and not u in squadra)
	if threat != null:
		var foes := _nemici_vicini(threat.position, 9.0 * Data.TILE)
		for u in home_army:
			if u.state != Unit.S.ATTACK and not u.is_siege():
				u.cmd_attack(threat)
		# villici al riparo se i difensori non bastano
		if rung and t > bell_t + 40.0:  # un assedio lungo non si vince al chiuso: si torna al lavoro
			_fuori()
		elif not rung and t > bell_t + 120.0 and _power(foes) > _power(home_army) * 1.4 and foes.size() >= 3 and tc != null:
			rung = true
			bell_t = t
			g.ring_bell(f)
	elif rung and t > safe_t:
		_fuori()
	if attackers.is_empty():
		if threat == null and ((t >= next_attack and home_army.size() >= wave_size) or (_urgenza() != null and home_army.size() >= 8)):
			_launch(home_army)
	else:
		_lead_attack(home, home_army)


## I borghi: una squadra piccola prende quello conosciuto più vicino, poi torna a casa. Con nemici alle porte rientra subito.
func _borghi(home: Vector2, threat) -> void:
	var g := Game.inst
	squadra = squadra.filter(func(u): return Game.alive(u))
	if squadra.is_empty():
		if threat != null or t < prossima_squadra or not attackers.is_empty() or float(lv["luogo"]) <= 0.0:
			return
		var liberi := army.filter(func(u): return not u.is_siege() and u.is_idle())
		if liberi.size() < 5:
			return
		meta = null
		var bd := 60.0 * Data.TILE
		for b in g.borghi:
			var dd: float = b.position.distance_to(home)
			if Data.nemici(b.faction, f) and not b in rinunce and dd < bd and g.fog.knows(f, Data.cell_of(b.position)):
				bd = dd
				meta = b
		if meta == null:
			prossima_squadra = t + 30.0
			return
		squadra = liberi.slice(0, 7)
		fino_a = t + 200.0
		g.group_move(squadra, g.approach_point(meta, home, f), true)
		return
	if t > fino_a and meta != null and Data.nemici(meta.faction, f):
		rinunce.append(meta)
		meta = null
	if threat != null or meta == null or not Data.nemici(meta.faction, f) or squadra.size() < Data.BORGO_SOLDATI:
		g.group_move(squadra, home + Vector2(0, 6) * Data.TILE, false)
		squadra.clear()
		prossima_squadra = t + 60.0
		return
	for u in squadra:
		if u.is_idle() and meta.edge_distance(u.position) > 2.0 * Data.TILE:
			u.cmd_move(g.approach_point(meta, u.position, f), true)


## Il luogo storico, se conviene andarci: non è già nostro e i difensori sono alla portata.
func _meta_luogo(list: Array):
	var g := Game.inst
	for l in g.luoghi:
		if not Data.nemici(l.faction, f) or float(lv["luogo"]) <= 0.0:
			continue
		var contro := _power(l.difensori.filter(func(u): return Game.alive(u))) if l.faction == Data.NEUTRALI else 0.0
		contro += _power(_nemici_vicini(l.position, 10.0 * Data.TILE).filter(func(u): return u.is_military() and g.fog.sees(f, Data.cell_of(u.position))))
		contro += int(Data.LUOGHI[l.type_id]["arrows"]) * 150.0
		if _power(list) > contro * float(lv["luogo"]):
			return l
	return null


## L'altro sta per vincere col luogo storico o col Duomo? Allora si attacca lì, anche in pochi.
func _urgenza():
	var g := Game.inst
	for o in Data.NEUTRALI:
		if Data.nemici(o, f) and g.gloria[o] > 0.0:
			return g.duomo_di(o)
	for o in Data.NEUTRALI:
		if Data.nemici(o, f) and g.tenuta[o] > 0.0:
			return g.luogo_di(o)
	return null


func _launch(list: Array) -> void:
	var tgt = _urgenza()
	if tgt == null:
		tgt = _meta_luogo(list)
	al_luogo = tgt is Luogo
	luogo_meta = tgt if al_luogo else null
	if tgt == null:
		tgt = _known_target(_home_pos(null))
	var p := Vector2.INF
	if al_luogo:
		p = Game.inst.approach_point(tgt, _home_pos(null), f)
	elif tgt != null:
		p = tgt.position
	else:
		p = _next_unseen()
	if p == Vector2.INF:
		return
	Game.inst.group_move(list, p, true)
	attackers = list.duplicate()
	wave += 1
	wave_size = mini(wave_size + int(lv["grow"]), 40)


func _lead_attack(home: Vector2, home_army: Array) -> void:
	var g := Game.inst
	var c := Vector2.ZERO
	for u in attackers:
		c += u.position
	c /= attackers.size()
	var front := attackers.filter(func(u): return u.position.distance_to(c) < 14.0 * Data.TILE)
	var foes := _nemici_vicini(c, 11.0 * Data.TILE).filter(func(u): return u.is_military())
	var enemy := _power(foes)
	for b in g.buildings:
		if _nemico(b.faction) and b.built and b.d.has("atk") and b.position.distance_to(c) < 9.0 * Data.TILE:
			enemy += 500.0
	# ritirata quando lo scontro è perso, per non regalare soldati uno alla volta
	if enemy > _power(front) * 1.9 and home.distance_to(c) > 18.0 * Data.TILE:
		g.group_move(attackers, home + (c - home).normalized() * 6.0 * Data.TILE, false)
		attackers.clear()
		next_attack = t + 70.0
		return
	# i rinforzi partono in gruppo, non uno per volta
	if home_army.size() >= maxi(6, wave_size / 3) and t > safe_t:
		g.group_move(home_army, c, true)
		attackers.append_array(home_army)
	if al_luogo:
		var l: Luogo = luogo_meta if luogo_meta != null else g.luoghi[0]
		if not Data.nemici(l.faction, f):
			al_luogo = false  # preso: l'ondata prosegue verso il nemico
			if attackers.size() < wave_size * 0.7:
				g.group_move(attackers, home + (l.position - home) * 0.5, false)
				attackers.clear()
				next_attack = t + 60.0
				return
		else:
			for u in attackers:
				if not u.is_idle():
					continue
				if not l.porta_aperta():
					u.cmd_attack(l)
				elif l.edge_distance(u.position) > 2.0 * Data.TILE:
					u.cmd_move(g.approach_point(l, u.position, f), true)
			return
	for u in attackers:
		if not u.is_idle():
			continue
		var tgt = _known_target(u.position)
		if tgt != null:
			if u.is_siege():
				u.cmd_attack(tgt)
			else:
				u.cmd_move(tgt.position, true)
		else:
			var p := _next_unseen()
			if p != Vector2.INF:
				u.cmd_move(p, true)
			else:
				# tutto esplorato: gira la valle a caccia degli ultimi
				scout_i += 1
				var mete: Array = Mappa.partenze()
				var m: Vector2i = g.nearest_walkable(mete[scout_i % mete.size()][1], 6, f)
				if m.x >= 0:
					u.cmd_move(Data.cell_center(m), true)


func _threat(home: Vector2):
	var g := Game.inst
	var best = null
	var bd := 18.0 * Data.TILE
	for u in _nemici_vicini(home, bd) + g.eventi.ribelli(f).filter(func(q): return q.position.distance_to(home) < bd):
		if u.type_id == "esploratore" or u.is_worker() or not g.fog.sees(f, Data.cell_of(u.position)):
			continue
		var dd: float = u.position.distance_to(home)
		if dd < bd:
			bd = dd
			best = u
	return best


## Edificio nemico scoperto più vicino. Non considera ciò che la fazione non ha mai visto.
func _known_target(from: Vector2):
	var g := Game.inst
	var best = null
	var bd := INF
	for b in g.buildings:
		if not Data.nemici(b.faction, f) or b.dead or b.is_wall() or not g.fog.knows(f, Data.cell_of(b.position)):
			continue
		var dd: float = b.position.distance_to(from)
		if b.type_id == "municipio":
			dd *= 0.7
		elif b.is_farm():
			dd *= 1.6
		if dd < bd:
			bd = dd
			best = b
	return best


## Si arrende quando non può più riprendersi, così la partita non si trascina.
func _maybe_resign(tc) -> void:
	if t < 300.0 or tc != null or not _blds("municipio").is_empty():
		return
	if counts.get("villico", 0) <= 4 and army.size() < 6:
		Game.inst.factions[f]["resigned"] = true
