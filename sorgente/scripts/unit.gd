class_name Unit
extends Entity
## Unità: villici, soldati, frati. Una piccola macchina a stati.

enum S { IDLE, MOVE, ATTACK, GATHER, RETURN, BUILD, INSIDE, ENTER }

const REACH := 19.0  # distanza dal bordo per lavorare su risorse ed edifici

var d: Dictionary = {}
var state := S.IDLE
var radius := 8.0
var speed := 64.0
var path := PackedVector2Array()
var path_i := 0
var move_goal := Vector2.ZERO
var guard_pos := Vector2.ZERO
var target = null
var explicit := false
var aggressive := false
var resume_goal = null
var gather_target = null
var gather_cell := Vector2i(-1, -1)
var gather_type := ""
var bad_nodes: Array = []
var drop_target = null
var carry_type := ""
var carry := 0.0
var build_queue: Array = []
var ripara := false  # il primo della coda è un edificio da riparare, non un cantiere
var last_built = null
var cd := 0.0
var scan_t := 0.0
var repath_t := 0.0
var fail_count := 0
var heal_t := 0.0
var anim := 0.0
var work_anim := 0.0
var swing := 0.0
var facing := 1.0
var guarda := Vector2(1, 1)  # verso cui è girata, per scegliere il disegno
var hit_flash := 0.0
var moving := false
var order_queue: Array = []  # ordini in fila (Maiusc): {"k", "p", "t"}
var patrol: Array = []  # i due punti della pattuglia
var patrol_i := 0
var exploring := false  # esplora da solo finché non riceve un altro ordine
var explore_tried: Array = []
var prudente := false  # l'esploratore guidato dal computer: guarda, non combatte e scappa se colpito
var fuga_t := -10.0  # quando ha cominciato l'ultima fuga
var inside = null  # edificio in cui l'unità è al riparo
var enter_target = null
var job: Dictionary = {}  # lavoro da riprendere quando esce dal riparo
var after_wall = null  # bersaglio vero, mentre abbatte il muro che lo protegge
var partial := false  # il percorso si ferma prima della meta (muri)
var winter_t := 0.0
var benedizione := 0.0  # secondi che mancano alla prossima, per il Vescovo
var corsa := 0.0  # strada fatta di slancio, per chi carica
var malato := 0.0  # secondi di peste che restano
var grave := false
var immune_fino := -1.0
var contro := -1  # per i ribelli: la fazione da cui si sono sollevati
var sparisce := false  # se ne va senza cadere
var colpi := 0  # quanti ne ha dati, per chi alterna le armi
var alzata := 0.0  # quanto è salito su un monte o su un tetto: solo per il disegno
var colpito := -100.0  # quando ha ricevuto l'ultimo colpo


func setup(t: String, f: int, p: Vector2) -> void:
	type_id = t
	faction = f
	d = Data.UNITS[t]
	max_hp = float(d["hp"])
	hp = max_hp
	radius = d["radius"]
	speed = d["speed"]
	position = p
	guard_pos = p
	scan_t = float(sid % 40) * 0.01
	benedizione = float(d["army_heal"]["every"]) if d.has("army_heal") else 0.0
	material = Unit.chiaro()


func display_name() -> String:
	return d["name"]


func is_worker() -> bool:
	return d.get("worker", false)


## Raccoglie ma non costruisce.
func sa_riparare() -> bool:
	return builds() or d.has("forge")


func builds() -> bool:
	return is_worker() and not d.has("only_gather")


func can_gather(rt: String) -> bool:
	return is_worker() and rt in d.get("only_gather", [rt])


func is_healer() -> bool:
	return d.get("healer", false)


func is_military() -> bool:
	return not is_worker() and not is_healer()


## I difensori del luogo storico lasciano passare esploratori e villici, ma non chi viene a scavare o a combattere.
func disturba() -> bool:
	return type_id != "esploratore" and (not is_worker() or state == S.GATHER)


func is_siege() -> bool:
	return d.get("siege", false)


func armor() -> int:
	var a: int = d["armor"]
	if is_military() and not is_siege():
		a += int(Game.inst.fx(faction, "armor"))
	return a


func attack_value() -> float:
	var a := float(d["atk"])
	if is_military() and not is_siege():
		a += Game.inst.fx(faction, "pierce" if d.get("pierce", false) else "melee")
		a *= _guida()
	return a


## Lo stendardo del capitano: vale per chi gli sta vicino, non per lui, e non si somma.
func _guida() -> float:
	if not d.has("command_aura"):
		for u in Game.inst.units_near(position, 5.0 * Data.TILE, faction):
			if u.d.has("command_aura") and not u.dead and u.inside == null \
					and u.position.distance_to(position) <= float(u.d["command_aura"]["range"]) * Data.TILE:
				return float(u.d["command_aura"]["mult"])
	return 1.0


func is_idle() -> bool:
	return state == S.IDLE and build_queue.is_empty() and order_queue.is_empty() and patrol.is_empty() and not exploring


func work_type() -> String:
	if state == S.BUILD:
		return "build"
	if state == S.GATHER or state == S.RETURN:
		if Game.alive(gather_target):
			return gather_target.res_type
		return gather_type
	return ""


func on_skis() -> bool:
	var g := Game.inst
	return d.get("ski", false) and g.is_winter() and g.fx(faction, "ski") > 0.0 \
		and g.terrain_at(Data.cell_of(position)) != Data.T.FORD


func edge_distance(p: Vector2) -> float:
	return maxf(0.0, p.distance_to(position) - radius)


func state_text() -> String:
	return ("Malato di peste. " if malato > 0.0 else "") + _cosa_fa()


func _cosa_fa() -> String:
	match state:
		S.IDLE:
			return "In attesa"
		S.MOVE:
			if exploring:
				return "Esplora liberamente"
			if not patrol.is_empty():
				return "Di pattuglia"
			return "In marcia (attacco)" if aggressive else "In marcia"
		S.INSIDE:
			return "Al riparo"
		S.ENTER:
			return "Va al riparo"
		S.ATTACK:
			return "Combatte"
		S.GATHER:
			if Game.inst.is_winter() and Game.alive(gather_target) and not gather_target.winter_ok():
				return "Aspetta la primavera: sotto la neve non c'è cibo"
			return "Raccoglie %s" % Data.RES_LABEL.get(gather_type, "")
		S.RETURN:
			return "Porta %s al deposito" % Data.RES_LABEL.get(carry_type, "")
		S.BUILD:
			var n := build_queue.size()
			return ("Ripara" if ripara else "Costruisce") + ((" (%d in coda)" % (n - 1)) if n > 1 else "")
	return ""


# ---------------------------------------------------------------- comandi

func _reset() -> void:
	target = null
	explicit = false
	aggressive = false
	resume_goal = null
	drop_target = null
	enter_target = null
	after_wall = null
	path = PackedVector2Array()
	path_i = 0
	fail_count = 0
	repath_t = 0.0
	ripara = false
	_release_farm()


func _release_farm() -> void:
	if Game.alive(gather_target) and gather_target is Building and gather_target.farmer == self:
		gather_target.farmer = null


func cmd_move(p: Vector2, attack_move := false) -> void:
	_reset()
	build_queue.clear()
	gather_target = null
	gather_type = ""
	aggressive = attack_move
	move_goal = p
	guard_pos = p
	state = S.MOVE
	_path_to(p)


func cmd_stop() -> void:
	_reset()
	build_queue.clear()
	gather_target = null
	gather_type = ""
	guard_pos = position
	state = S.IDLE


func cmd_attack(e) -> void:
	if not Game.alive(e) or e == self or (e is Luogo and (not Data.nemici(e.faction, faction) or e.porta_aperta())):
		return
	if is_healer() or (type_id == "ariete" and e is Unit):
		cmd_move(e.position)
		return
	_reset()
	build_queue.clear()
	gather_target = null
	target = e
	explicit = true
	guard_pos = position
	state = S.ATTACK


func cmd_gather(n) -> void:
	if not Game.alive(n) or not can_gather(n.res_type):
		return
	_reset()
	build_queue.clear()
	gather_target = n
	gather_type = n.res_type
	gather_cell = n.cell
	bad_nodes.clear()
	if carry > 0.0 and carry_type != gather_type:
		carry = 0.0
		carry_type = ""
	state = S.GATHER


func cmd_build(b, append := false) -> void:
	if not sa_riparare() or not Game.alive(b) or (not builds() and not b.built):
		return
	if append and state == S.BUILD:
		if not b in build_queue:
			build_queue.append(b)
		return
	_reset()
	gather_target = null
	build_queue = [b]
	last_built = null
	state = S.BUILD


func cmd_ripara(b) -> void:
	if not sa_riparare() or not Game.alive(b) or not b.da_riparare():
		return
	cmd_build(b)
	ripara = true


func cmd_return_to(b) -> void:
	if carry <= 0.0:
		return
	var keep = gather_target
	_reset()
	gather_target = keep
	drop_target = b
	state = S.RETURN


## Entra in un municipio, in una torre o in un castello. Ricorda il lavoro da riprendere.
func cmd_enter(b) -> void:
	if not Game.alive(b) or is_siege() or d.has("gratis"):
		return
	job = {}
	if state in [S.GATHER, S.RETURN] and Game.alive(gather_target):
		job = {"k": "gather", "t": gather_target}
	elif state == S.BUILD and not build_queue.is_empty():
		job = {"k": "build", "q": build_queue.duplicate(), "r": ripara}
	_reset()
	build_queue.clear()
	gather_target = null
	enter_target = b
	state = S.ENTER


func leave_building(resume := true) -> void:
	var b = inside
	inside = null
	enter_target = null
	state = S.IDLE
	guard_pos = position
	if is_instance_valid(b):
		position = Game.inst.approach_point(b, b.position + Vector2(float(sid % 7) - 3.0, 4.0) * 40.0, faction)
	reset_physics_interpolation()
	guard_pos = position
	visible = faction == Game.inst.me or Game.inst.fog.is_visible_pos(position)
	if not resume:
		return
	if job.get("k", "") == "gather" and Game.alive(job["t"]):
		cmd_gather(job["t"])
	elif job.get("k", "") == "build":
		var primo = job["q"][0]
		var q: Array = job["q"].filter(func(e): return Game.alive(e) and not e.built)
		if job.get("r", false) and Game.alive(primo) and primo.da_riparare():
			cmd_ripara(primo)
			build_queue.append_array(q)
		elif not q.is_empty():
			cmd_build(q[0])
			build_queue = q
	job = {}


func _do_enter(delta: float) -> void:
	if not Game.alive(enter_target) or enter_target.garrison_room() <= 0:
		leave_building()
		return
	var at := _approach(enter_target, REACH, delta)
	if at == 1:
		enter_target.garrison.append(self)
		inside = enter_target
		position = enter_target.position
		visible = false
		state = S.INSIDE
		Game.inst.deselect(self)
	elif at == -1:
		leave_building()


## Esegue un ordine della fila (Maiusc) o un ordine singolo.
func do_order(o: Dictionary) -> void:
	match o["k"]:
		"move":
			cmd_move(o["p"])
		"amove":
			cmd_move(o["p"], true)
		"attack":
			cmd_attack(o["t"])
		"gather":
			cmd_gather(o["t"])
		"build":
			cmd_build(o["t"])
		"repair":
			cmd_ripara(o["t"])
		"return":
			cmd_return_to(o["t"])
		"enter":
			cmd_enter(o["t"])


func clear_orders() -> void:
	order_queue.clear()
	patrol.clear()
	exploring = false
	explore_tried.clear()


# ---------------------------------------------------------------- ciclo

var comodo := false  # fermo e senza nessuno addosso


func _physics_process(delta: float) -> void:
	var g := Game.inst
	if dead or g.paused or g.game_over or inside != null:
		return
	cd = maxf(0.0, cd - delta)
	swing = maxf(0.0, swing - delta)
	hit_flash = maxf(0.0, hit_flash - delta)
	moving = false
	if type_id == "villico" and faction == 0 and g.trucchi.attivo("ballo"):
		if visible and g.riquadro.has_point(Arte.ISO * position):
			queue_redraw()
		return
	if not order_queue.is_empty() and state in [S.IDLE, S.GATHER, S.RETURN]:
		do_order(order_queue.pop_front())
	elif not patrol.is_empty() and state == S.IDLE:
		patrol_i = 1 - patrol_i
		cmd_move(patrol[patrol_i], true)
	elif exploring and state == S.IDLE:
		cmd_move(Game.inst.explore_point(self))
	if state == S.IDLE:
		corsa = 0.0
	match state:
		S.IDLE:
			_do_idle(delta)
		S.MOVE:
			_do_move(delta)
		S.ATTACK:
			_do_attack(delta)
		S.GATHER:
			_do_gather(delta)
		S.RETURN:
			_do_return(delta)
		S.BUILD:
			_do_build(delta)
		S.ENTER:
			_do_enter(delta)
	if is_healer():
		_do_heal(delta)
	if d.has("forge"):
		_do_fucina(delta)
	if benedizione > 0.0:
		benedizione -= delta
		if benedizione <= 0.0:
			benedizione = d["army_heal"]["every"]
			_benedici()
	# chi è fermo e ha spazio si guarda attorno più di rado
	if (g.tick + sid) % 3 == 0 and (not comodo or moving or (g.tick + sid) % 12 == 0):
		_separate(delta * 3.0)
	if visible and g.riquadro.has_point(Arte.ISO * position):
		queue_redraw()


func _path_to(p: Vector2) -> bool:
	path = Game.inst.find_path(position, p, faction)
	partial = Game.inst.path_partial
	path_i = 0
	return not path.is_empty()


func _follow(delta: float) -> bool:
	if path_i >= path.size():
		return true
	moving = true
	var da := position
	var step := speed * Game.inst.speed_mult(position, d.get("alpine", false)) * delta
	if on_skis():
		step *= Data.SKI_SPEED / Data.SNOW_SPEED
	elif Game.inst.is_winter() and not d.get("alpine", false) and Data.fazione(faction).get("neve", false) and Game.inst.terrain_at(Data.cell_of(position)) != Data.T.FORD:
		step /= Data.SNOW_SPEED  # gente di montagna: la neve non la rallenta
	if malato > 0.0:
		step *= 0.75
	if is_worker():
		step *= 1.0 + Game.inst.fx(faction, "vill_speed")
	while step > 0.0 and path_i < path.size():
		var to := path[path_i] - position
		var dist := to.length()
		if absf(to.x) > 0.5:
			facing = signf(to.x)
		if dist > 0.5:
			guarda = to
		if dist <= step:
			position = path[path_i]
			path_i += 1
			step -= dist
		else:
			position += to / dist * step
			step = 0.0
	anim += delta * 10.0
	corsa += da.distance_to(position)
	return path_i >= path.size()


## Avvicina l'unità a un'entità. 1 = arrivata, 0 = in cammino, -1 = impossibile.
func _approach(ent, reach: float, delta: float) -> int:
	if ent.edge_distance(position) - radius <= reach:
		path = PackedVector2Array()
		path_i = 0
		return 1
	if path_i >= path.size():
		if fail_count >= 4:
			return -1
		fail_count += 1
		var goal: Vector2 = Game.inst.approach_point(ent, position, faction)
		if not _path_to(goal):
			return 0
	_follow(delta)
	return 0


func _scan_enemy(delta: float, every: float):
	scan_t -= delta
	if scan_t > 0.0:
		return null
	scan_t = every
	if contro >= 0:
		return Game.inst.eventi.nemico_dei_ribelli(self, float(d["sight"]) * Data.TILE)
	return Game.inst.nearest_enemy(faction, position, float(d["sight"]) * Data.TILE, type_id == "ariete")


func _do_idle(delta: float) -> void:
	if not is_military() or prudente:
		return
	var e = _scan_enemy(delta, 0.8 if faction == Data.NEUTRALI else 0.4)
	if e != null and not (type_id == "esploratore" and e.faction == Data.NEUTRALI):
		target = e
		explicit = false
		guard_pos = position
		fail_count = 0
		state = S.ATTACK


func _do_move(delta: float) -> void:
	if aggressive:
		var e = _scan_enemy(delta, 0.35)
		if e != null:
			resume_goal = move_goal
			target = e
			explicit = false
			guard_pos = position
			fail_count = 0
			path = PackedVector2Array()
			path_i = 0
			state = S.ATTACK
			return
	if _follow(delta):
		state = S.IDLE
		guard_pos = position
		if aggressive and partial:
			var w = Game.inst.nearest_wall(faction, position, 5.0 * Data.TILE)
			if w != null:
				resume_goal = move_goal
				target = w
				fail_count = 0
				state = S.ATTACK


func _do_attack(delta: float) -> void:
	if not Game.alive(target) or (not Data.nemici(target.faction, faction) and not Game.inst.trucchi.in_lite(self, target)) or (target is Luogo and target.porta_aperta()) \
			or (target is Unit and target.inside != null):  # chi è entrato al riparo non si colpisce più
		_target_lost()
		return
	var dist: float = target.edge_distance(position) - radius
	var rng: float = float(d["range"]) * Data.TILE
	if not explicit and target is Unit and position.distance_to(guard_pos) > (float(d["sight"]) * 2.0 if faction != Data.NEUTRALI else Data.DIFENSORI_GUINZAGLIO) * Data.TILE:
		target = null
		if resume_goal == null:
			cmd_move(guard_pos)
		else:
			_target_lost()
		return
	if dist <= rng:
		path = PackedVector2Array()
		path_i = 0
		fail_count = 0
		guarda = target.position - position
		if absf(target.position.x - position.x) > 0.5:
			facing = signf(target.position.x - position.x)
		if cd <= 0.0:
			_strike(target)
			cd = d["cd"]
		return
	repath_t -= delta
	if repath_t <= 0.0 or path_i >= path.size():
		repath_t = 0.6
		var goal: Vector2 = Game.inst.approach_point(target, position, faction)
		var ok := _path_to(goal)
		if partial and after_wall == null and not (target is Building and target.is_wall()):
			var w = Game.inst.nearest_wall(faction, path[path.size() - 1] if ok else position, 5.0 * Data.TILE)
			if w != null:
				after_wall = target
				target = w
				repath_t = 0.0
				path = PackedVector2Array()
				return
		if not ok:
			fail_count += 1
			if fail_count > 3:
				_target_lost()
				return
	_follow(delta)


func _target_lost() -> void:
	target = null
	if after_wall != null:
		var real = after_wall
		after_wall = null
		if Game.alive(real) and Data.nemici(real.faction, faction):
			target = real
			fail_count = 0
			repath_t = 0.0
			return
	if is_military():
		var e = Game.inst.nearest_enemy(faction, position, float(d["sight"]) * Data.TILE, type_id == "ariete")
		if e != null:
			target = e
			explicit = false
			fail_count = 0
			return
	explicit = false
	if resume_goal != null:
		var goal: Vector2 = resume_goal
		cmd_move(goal, true)
		return
	state = S.IDLE
	guard_pos = position


func _strike(t) -> void:
	if type_id == "martin":
		swing = 0.2
		corsa = 0.0
		Game.inst.trucchi.colpo_martin(self, t)
		return
	var dmg := attack_value()
	var pierce: bool = d.get("pierce", false)
	if t is Unit:
		if d.has("bonus_cav") and t.d.get("cavalry", false):
			dmg += float(d["bonus_cav"])
		if t.is_worker():
			dmg += float(d.get("bonus_worker", 0.0))
		if d.has("charge") and corsa >= float(d["charge"]["run"]) * Data.TILE:
			dmg += float(d["charge"]["bonus"])
		if pierce:
			dmg = Game.inst.danno_tiro(t, dmg, d.get("ignore_armor", false))
		else:
			dmg = maxf(1.0, dmg - float(t.armor()))
	elif t is Building:
		if d.has("bonus_bld"):
			dmg += float(d["bonus_bld"])
		elif pierce:
			dmg = maxf(1.0, dmg * 0.25)
	var fx := Game.inst.effects
	if d.get("cannon", false):
		fx.add_cannon(position, t.position)
	elif d.get("gun", false):
		fx.add_shot(position, t.position)
	elif d.get("fire", false):
		fx.add_fuoco(position, t.position)
	elif pierce:
		fx.add_arrow(position, t.position)
	swing = 0.2
	Game.inst.hud.sfx.colpo(self, t)
	corsa = 0.0
	var villico: bool = t is Unit and t.is_worker()
	if d.has("area") and t is Unit:
		_attorno(t)
	t.take_damage(dmg, self)
	if villico and t.dead and d.has("loot"):
		for r in d["loot"]:
			Game.inst.factions[faction]["res"][r] += float(d["loot"][r])


## Le fiamme prendono anche i nemici attorno al bersaglio, mai i propri.
func _attorno(t: Unit) -> void:
	for u in Game.inst.units_near(t.position, float(d["area"]["range"]) * Data.TILE, -1, faction):
		if u == t or not Game.alive(u) or (faction == Data.NEUTRALI and not u.disturba()):
			continue
		u.take_damage(maxf(1.0, attack_value() * float(d["area"]["mult"]) - float(u.armor())), self)


func take_damage(amount: float, attacker) -> void:
	super(amount, attacker)
	colpito = Game.inst.game_time
	if faction == Game.inst.me and Game.alive(attacker) and attacker.faction != faction:
		Game.inst.alert(position)
	hit_flash = 0.12
	if dead:
		return
	if prudente:
		if Game.alive(attacker) and attacker.faction != faction:
			_scappa(attacker.position)
		return
	if is_military() and type_id != "ariete" and Game.alive(attacker) and attacker.faction != faction:
		if state == S.IDLE or (state == S.MOVE and aggressive):
			if state == S.MOVE:
				resume_goal = move_goal
			target = attacker
			explicit = false
			guard_pos = position
			fail_count = 0
			state = S.ATTACK


## Via da chi colpisce, senza rispondere. Se da quella parte non si passa, verso casa.
func _scappa(da: Vector2) -> void:
	var g := Game.inst
	if g.game_time - fuga_t < 1.0:  # sta già scappando
		return
	fuga_t = g.game_time
	var via := (position - da).normalized()
	var c := g.nearest_walkable(Data.cell_of(position + via * 12.0 * Data.TILE), 4, faction)
	cmd_move(Data.cell_center(c if c.x >= 0 else g.nearest_walkable(g.base_cells[faction], 5, faction)))


## Il maestro argentiere rende il doppio e fa lavorare meglio chi gli sta vicino.
func _mestiere() -> float:
	var m := float(d.get("gather_mult", 1.0))
	if not d.has("work_aura"):
		for u in Game.inst.units_near(position, 5.0 * Data.TILE, faction):
			if u.d.has("work_aura") and carry_type in u.d["work_aura"]["res"] \
					and u.position.distance_to(position) <= float(u.d["work_aura"]["range"]) * Data.TILE:
				return m * float(u.d["work_aura"]["mult"])
	return m


func _do_gather(delta: float) -> void:
	if not Game.alive(gather_target):
		_find_next_gather()
		return
	var n = gather_target
	if n is Building:
		if not n.built:
			cmd_build(n)
			return
		if Game.alive(n.farmer) and n.farmer != self:
			bad_nodes.append(n)
			_find_next_gather()
			return
	if not n.winter_ok() and Game.inst.is_winter():
		winter_t -= delta
		if winter_t <= 0.0:
			winter_t = 6.0
			var alt = Game.inst.find_resource_near("cibo", position, 14.0 * Data.TILE, bad_nodes)
			if alt != null:
				cmd_gather(alt)
				return
	var r := _approach(n, REACH if not (n is Building) else 4.0, delta)
	if r == -1:
		bad_nodes.append(n)
		fail_count = 0
		_find_next_gather()
		return
	if r == 0:
		return
	fail_count = 0
	if n is Building:
		n.farmer = self
	if carry_type != n.res_type:
		carry = 0.0
		carry_type = n.res_type
	guarda = n.position - position
	if absf(n.position.x - position.x) > 0.5:
		facing = signf(n.position.x - position.x)
	work_anim += delta
	Game.inst.hud.sfx.lavoro(self, work_anim - delta)
	carry += n.harvest(float(Data.GATHER_RATE[carry_type]) * Game.inst.gather_mult(faction, carry_type) * _mestiere() * (0.5 if malato > 0.0 else 1.0) * delta)
	if carry >= Data.CARRY_CAP + Game.inst.fx(faction, "carry"):
		state = S.RETURN
		drop_target = null


func _find_next_gather() -> void:
	_release_farm()
	var g := Game.inst
	var from := Data.cell_center(gather_cell) if gather_cell.x >= 0 else position
	var n = null
	if gather_type == "cibo" or Data.SPECIAL_PRICE.has(gather_type):
		n = g.find_free_farm(faction, position, 8.0 * Data.TILE, bad_nodes, gather_type)
	if n == null and gather_type != "":
		n = g.find_resource_near(gather_type, from, 9.0 * Data.TILE, bad_nodes)
	path = PackedVector2Array()
	path_i = 0
	fail_count = 0
	if n != null:
		gather_target = n
		gather_cell = n.cell
		state = S.GATHER
		return
	gather_target = null
	if carry > 0.0:
		state = S.RETURN
		drop_target = null
	else:
		state = S.IDLE
		gather_type = ""


func _do_return(delta: float) -> void:
	if carry <= 0.0:
		_after_drop()
		return
	if not Game.alive(drop_target) or not drop_target.accepts(carry_type):
		drop_target = Game.inst.nearest_dropoff(faction, carry_type, position)
		path = PackedVector2Array()
		path_i = 0
		fail_count = 0
		if drop_target == null:
			state = S.IDLE
			return
	var r := _approach(drop_target, REACH, delta)
	if r == 1:
		Game.inst.factions[faction]["res"][carry_type] += carry
		carry = 0.0
		drop_target = null
		_after_drop()
	elif r == -1:
		state = S.IDLE


func _after_drop() -> void:
	path = PackedVector2Array()
	path_i = 0
	fail_count = 0
	if Game.alive(gather_target):
		state = S.GATHER
	elif gather_type != "":
		state = S.GATHER
		_find_next_gather()
	else:
		state = S.IDLE


func _do_build(delta: float) -> void:
	while not build_queue.is_empty() and (not Game.alive(build_queue[0]) or (not build_queue[0].da_riparare() if ripara else build_queue[0].built)):
		var done = build_queue.pop_front()
		if Game.alive(done) and done.built and not ripara:
			last_built = done
		ripara = false
		path = PackedVector2Array()
		path_i = 0
		fail_count = 0
	if build_queue.is_empty():
		_after_build()
		return
	var b = build_queue[0]
	var r := _approach(b, REACH if not b.is_farm() else 4.0, delta)
	if r == 1:
		fail_count = 0
		work_anim += delta
		Game.inst.hud.sfx.lavoro(self, work_anim - delta)
		guarda = b.position - position
		if absf(b.position.x - position.x) > 0.5:
			facing = signf(b.position.x - position.x)
		if not ripara:
			b.add_build_progress(delta)
		elif not b.ripara(delta * (float(d["forge"]["mult"]) if d.has("forge") else 1.0)):
			Game.inst.say(faction, "Mancano i materiali per riparare.")
			build_queue.pop_front()
			ripara = false
	elif r == -1:
		build_queue.pop_front()
		ripara = false
		fail_count = 0


func _after_build() -> void:
	var b = last_built
	last_built = null
	state = S.IDLE
	if not Game.alive(b) or not order_queue.is_empty():
		return
	var g := Game.inst
	if b.is_farm():
		if not Game.alive(b.farmer):
			cmd_gather(b)
		else:
			var f = g.find_free_farm(faction, position, 6.0 * Data.TILE, [], b.res_type)
			if f != null:
				cmd_gather(f)
		return
	match b.type_id:
		"mulino", "granaio":
			var n = g.find_resource_near("cibo", b.position, 8.0 * Data.TILE, [])
			if n != null:
				cmd_gather(n)
		"magazzino":
			var best = null
			for rt in ["legno", "argento", "pietra"]:
				var n = g.find_resource_near(rt, b.position, 7.0 * Data.TILE, [])
				if n != null and (best == null or n.position.distance_to(b.position) < best.position.distance_to(b.position)):
					best = n
			if best != null:
				cmd_gather(best)


func _do_heal(delta: float) -> void:
	heal_t -= delta
	if heal_t > 0.0:
		return
	heal_t = 1.0
	var best = null
	var worst := 1.0
	for u in Game.inst.units_near(position, float(d["range"]) * Data.TILE):
		if u.faction != faction or u == self or u.dead:
			continue
		var f: float = u.hp / u.max_hp
		if f < worst:
			worst = f
			best = u
	if best != null:
		best.hp = minf(best.max_hp, best.hp + 3.0 + Game.inst.fx(faction, "heal"))
		Game.inst.effects.add_heal(best.position)


## Il fabbro d'armi rimette in sesto la macchina più malridotta che ha vicino.
func _do_fucina(delta: float) -> void:
	heal_t -= delta
	if heal_t > 0.0 or inside != null:
		return
	heal_t = 1.0
	var best = null
	for u in Game.inst.units_near(position, float(d["forge"]["range"]) * Data.TILE, faction):
		if u.is_siege() and not u.dead and u.hp < u.max_hp and (best == null or u.hp / u.max_hp < best.hp / best.max_hp):
			best = u
	if best != null:
		best.hp = minf(best.max_hp, best.hp + float(d["forge"]["hp"]))
		Game.inst.effects.add_heal(best.position)


## Il Vescovo: tutta la vita a tutto l'esercito che è con lui.
func _benedici() -> void:
	var g := Game.inst
	for u in g.units_near(position, float(d["army_heal"]["range"]) * Data.TILE, faction):
		if u != self and not u.is_siege():
			if u.hp < u.max_hp:
				g.effects.add_heal(u.position)
			u.hp = u.max_hp
	if visible and not g.headless:
		g.effects.add_child(Luce.crea(position, float(d["army_heal"]["range"]) * Data.TILE))
	if faction == g.me:
		g.hud.sfx.play("campana")


## Le unità ferme si fanno spazio. I soldati in marcia si scansano a vicenda senza fermarsi;
## i villici passano liberi, così non si formano ingorghi attorno ai depositi.
func _separate(delta: float) -> void:
	if moving and (not is_military() or path_i >= path.size()):
		return
	var g := Game.inst
	# chi è fermo tiene la distanza della schiera, chi combatte o marcia un passo; ai lavori si sta più stretti
	var margine := -3.0
	if state == S.IDLE:
		margine = 5.0
	elif state == S.ATTACK or state == S.MOVE:
		margine = 3.0
	var push := g.spinta(self, moving, margine)
	comodo = not moving and push == Vector2.ZERO
	if push == Vector2.ZERO:
		return
	var working := (state == S.GATHER or state == S.BUILD) and path_i >= path.size()
	var mv := push * (0.12 if working else 0.45)
	# in marcia la spinta resta sotto la velocità: l'unità devia ma avanza sempre
	var maxm := (speed * 0.55 if moving else 70.0) * delta
	if mv.length() > maxm:
		mv = mv.normalized() * maxm
	var np := position + mv
	if g.walkable(Data.cell_of(np), faction) or not g.walkable(Data.cell_of(position), faction):
		if not moving or g.line_clear(np, path[path_i], faction):
			position = np


# ---------------------------------------------------------------- disegno

func _fotogramma() -> int:
	if moving:
		return 1 + int(anim * speed / 64.0 / 10.0 * 11.0) % 8
	if (state == S.GATHER or state == S.BUILD) and work_anim > 0.0:
		return 9 + int(work_anim * 7.0) % 6
	if state == S.ATTACK and Game.alive(target):
		var ricarica: float = d["cd"]
		if ricarica - cd < 0.3:  # il colpo è appena partito
			return 12 + int((ricarica - cd) * 10.0)
		if cd < 0.45:  # carica il prossimo
			return 9 + clampi(int((0.45 - cd) / 0.15), 0, 2)
		return 9
	if is_healer() and heal_t > 0.0 and state == S.IDLE:
		return 0
	return 0


## I ribelli hanno tutti un attrezzo diverso, ma sono la stessa unità.
func aspetto() -> String:
	return ["ribelle_forca", "ribelle_falce", "ribelle_correggiato"][sid % 3] if type_id == "ribelle" else type_id


## Il foglio del gesto che il villico sta facendo, o del carico che porta; "" = quello generico.
func _gesto() -> String:
	var n := ""
	if type_id == "villico" and faction == 0 and Game.inst.trucchi.attivo("ballo"):
		return _foglio("balla")
	if carry > 0.5 and carry_type != "" and (moving or state != S.GATHER) and state != S.BUILD and state != S.ATTACK:
		n = _foglio("porta_argentiere_" + carry_type) if type_id == "argentiere" else _foglio("porta_" + carry_type)
		if n == "" and type_id == "villico":
			n = _foglio("porta")
		return n
	if type_id != "villico" or moving or work_anim <= 0.0:  # il ballo dei codici è già stato deciso prima
		return ""
	if state == S.BUILD:
		return _foglio("costruisce")
	if state == S.GATHER and Game.alive(gather_target):
		if gather_target is Building:
			return _foglio({"vino": "vino", "sale": "sale", "legname": "legname", "formaggio": "formaggio"}.get(gather_target.res_type, "campo"))
		if gather_target.kind != "":
			return _foglio("pesca" if gather_target.kind == "pesce" else "caccia")
		return _foglio({"legno": "legno", "pietra": "scavo", "argento": "scavo"}.get(carry_type, "raccolta"))
	return ""


func _foglio(n: String) -> String:
	return "lavoro_" + n if Arte.esiste("lavoro_%s_%d" % [n, Data.popoli[faction]]) else ""


## Il disegno di adesso: [foglio, colonna, prefisso del file].
func _figura(gesto: String) -> Array:
	if gesto == "lavoro_balla":  # una posa a ogni battuta della musica
		return [gesto, int(_ballo() * 2.0) % 8, ""]
	if gesto != "":
		return [gesto, (_fotogramma() - 1 if moving else 0) if "porta" in gesto else int(work_anim * 7.0) % 6, ""]
	return ["sci_" + type_id if on_skis() else aspetto(), _fotogramma(), "u_"]


func _ballo() -> float:
	return 32.0 - Game.inst.trucchi.manca("ballo")


## Verso dove è girato il disegno. Chi balla fa un quarto di giro ogni otto battute.
func _verso(gesto: String) -> int:
	return (1 + 2 * int(_ballo() / 4.0)) % 8 if gesto == "lavoro_balla" else Arte.direzione(guarda)


## Vero se il punto (relativo ai piedi, in pixel di schermo) cade sulla figura.
func tocca(p: Vector2) -> bool:
	var gesto := _gesto()
	var fig := _figura(gesto)
	return Arte.tocca_fotogramma(fig[0], _aspetto_popolo(), fig[1], _verso(gesto), fig[2], p + Vector2(0, alzata))


## I gatti non hanno il colore del popolo, ma quattro mantelli.
func _aspetto_popolo() -> int:
	return sid % 4 if type_id == "gatto" else Data.popoli[faction]


## Con il codice che toglie gli ostacoli si cammina sopra tetti, chiome e monti.
func _sali() -> void:
	var g := Game.inst
	var su := 0.0
	if g.trucchi.attivo("scala"):
		var c := Data.cell_of(position)
		var o = g.occ[c.y * Game.W + c.x] if g.in_bounds(c) else null
		if o is Borgo:
			su = 40.0
		elif o is Building and not o.is_farm():
			su = minf(Arte.punti(o.modello())[1] * 0.5, 130.0) * (o.progress if not o is Luogo else 1.0)
		elif o is ResourceNode and o.res_type == "legno":
			su = 34.0
		elif g.terrain_at(c) == Data.T.ROCK:
			su = 40.0
	alzata = lerpf(alzata, su, 0.12)
	if alzata < 0.5:
		alzata = 0.0
	z_index = 1 if alzata > 4.0 else 0


func _draw() -> void:
	var r := radius
	if alzata > 0.0 or Game.inst.trucchi.attivo("scala"):
		_sali()
	if selected and alzata == 0.0:
		draw_arc(Vector2.ZERO, r + 1.0, 0.0, TAU, 28, Color(1, 1, 1, 0.95), 1.5)
	draw_set_transform_matrix(Arte.INV * Transform2D(0.0, Vector2(0, -alzata)))
	var tinta := Color(1.7, 1.5, 1.4) if hit_flash > 0.0 else Color.WHITE
	if type_id in ["canopo", "argentiere"]:  # la lanterna rischiara la terra attorno
		draw_texture_rect(_lume(), Rect2(-44, -26, 88, 48), false, Color(1.0, 0.66, 0.30, 0.20))
	var gesto := _gesto()
	var fig := _figura(gesto)
	Arte.fotogramma(self, fig[0], _aspetto_popolo(), fig[1], _verso(gesto), tinta, fig[2])
	if is_worker() and carry > 0.5 and carry_type != "" and not "porta" in gesto:
		draw_rect(Rect2(-10, -19, 6, 6), Color(0.08, 0.07, 0.05))
		draw_rect(Rect2(-9, -18, 4, 4), Data.RES_COLOR[carry_type])
	if malato > 0.0:
		Arte.segno(self, "segno_malato", Vector2(0, -44))
	elif type_id == "villico" and faction < Data.NEUTRALI and Game.inst.eventi.stato[faction]["sciopero"]:
		Arte.segno(self, "segno_rivolta", Vector2(0, -44))
	if selected or hp < max_hp:
		draw_hp_bar(float(d["barra"]) if d.has("barra") else -66.0 if type_id == "vescovo" else (-60.0 if d.get("cavalry", false) or type_id == "ariete" else -42.0), maxf(16.0, r * 2.2) if type_id != "martin" else 120.0)


static var _chiaro: CanvasItemMaterial
## Le figure non si scuriscono con la notte: i colori dei popoli devono restare vivi.
static func chiaro() -> CanvasItemMaterial:
	if _chiaro == null:
		_chiaro = CanvasItemMaterial.new()
		_chiaro.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _chiaro


static var _alone: GradientTexture2D
static func _lume() -> Texture2D:
	if _alone == null:
		_alone = GradientTexture2D.new()
		_alone.gradient = Gradient.new()
		_alone.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)])
		_alone.gradient.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
		_alone.fill = GradientTexture2D.FILL_RADIAL
		_alone.fill_from = Vector2(0.5, 0.5)
		_alone.fill_to = Vector2(1.0, 0.5)
		_alone.width = 64
		_alone.height = 64
	return _alone
