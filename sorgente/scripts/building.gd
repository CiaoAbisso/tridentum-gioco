class_name Building
extends Entity
## Edificio: fondamenta, costruzione, addestramento, deposito, difesa, campo.

var cell := Vector2i.ZERO  # angolo in alto a sinistra
var size := 2
var lati := Vector2i(2, 2)
var built := false
var progress := 0.0
var queue: Array = []
var train_t := 0.0
var rally = null  # Vector2 oppure Entity
var atk_cd := 0.0
var res_type := ""  # "cibo" per i campi
var food_left := 0.0
var farmer = null
var d: Dictionary = {}
var income_mult := 1.0
var garrison: Array = []  # unità al riparo
var infetta := 0.0  # secondi di peste che restano in questa casa
var chiusa := false  # in quarantena
var sana_fino := 0.0
var milano := false  # il municipio che un codice ha trasformato nel Duomo di Milano
var incendio := 0.0  # secondi di fiamme, dopo un colpo dei ribelli


func setup(t: String, c: Vector2i, f: int, start_built: bool) -> void:
	type_id = t
	cell = c
	faction = f
	d = Data.BUILDINGS[t]
	size = d["size"]
	max_hp = vita_piena()
	lati = Data.lati(t)
	position = Vector2(c) * Data.TILE + Vector2(lati) * Data.TILE * 0.5
	if grande() and not Game.inst.headless:
		Arte.fette(self, t, lati, func(): return [sprite_name(), progress])
	if start_built:
		built = true
		progress = 1.0
		hp = max_hp
	else:
		hp = maxf(1.0, max_hp * 0.05)
	if d.has("farm"):
		res_type = d["farm"]
		food_left = float(d["food"]) + (Game.inst.fx(f, "field") if res_type == "cibo" else 0.0)
	atk_cd = float(sid % 20) * 0.05


## Resistenza piena nell'era del popolo: cresce a ogni era dopo quella in cui l'edificio si può costruire.
func vita_piena() -> float:
	return roundf(float(d["hp"]) * (1.0 + Data.TEMPRA_ERA * maxi(0, Game.inst.age(faction) - int(d.get("age", 1)))))


## Il codice BonaMILANESE: resta un municipio, ma con un altro aspetto, più vita e tutte le unità.
func diventa_milano() -> void:
	d = Data.MILANO
	max_hp = vita_piena()
	queue_redraw()


## Il popolo cambia era: l'edificio prende l'aspetto nuovo e si rinforza. Le ferite restano in proporzione.
func rinnova() -> void:
	var piena := vita_piena()
	if not is_equal_approx(piena, max_hp):
		hp *= piena / max_hp
		max_hp = piena
	queue_redraw()


func display_name() -> String:
	return d["name"]


## Opere lunghe, disegnate a fette.
func grande() -> bool:
	return d.has("lati")


func is_farm() -> bool:
	return res_type != ""


func is_wall() -> bool:
	return d.get("wall", false)


func is_gate() -> bool:
	return d.get("gate", false)


## Falso per i campi: sotto la neve non danno cibo.
func winter_ok() -> bool:
	return res_type != "cibo"


func garrison_room() -> int:
	return int(d.get("garrison", 0)) - garrison.size() if built and not dead else 0


func eject_all(resume := true) -> void:
	var out := garrison.duplicate()
	garrison.clear()
	for u in out:
		if Game.alive(u):
			u.leave_building(resume)


func die() -> void:
	if not dead:
		eject_all(false)
		_lavori_persi()
	super()


## Se l'edificio cade, l'avanzamento d'era o la ricerca che stava facendo vanno persi, ma si possono ricominciare altrove.
func _lavori_persi() -> void:
	var g := Game.inst
	for voce in queue:
		if voce == "@eta":
			g.factions[faction]["aging"] = false
			g.say(faction, "Caduto l'edificio, l'avanzamento d'era è perduto: puoi ricominciarlo.")
		elif voce.begins_with("#"):
			g.factions[faction]["techs"].erase(voce.substr(1))
			g.say(faction, "Ricerca perduta: %s. Puoi ricominciarla." % Data.TECHS[voce.substr(1)]["name"])
	queue.clear()


func item_time(item: String) -> float:
	if item.begins_with("#"):
		return Data.TECHS[item.substr(1)]["time"]
	if item == "@eta":
		return Data.AGE_UP[Game.inst.age(faction) + 1]["time"]
	return float(Data.UNITS[item]["time"]) / (float(Data.fazione(faction).get("leva", 1.0)) if type_id in ["caserma", "arcieria"] else 1.0)


func item_name(item: String) -> String:
	if item.begins_with("#"):
		return Data.TECHS[item.substr(1)]["name"]
	if item == "@eta":
		return "Verso l'" + Data.AGES[mini(3, Game.inst.age(faction))]
	return Data.UNITS[item]["name"]


func rect() -> Rect2:
	return Rect2(Vector2(cell) * Data.TILE, Vector2(lati) * Data.TILE)


func cells() -> Array:
	var out: Array = []
	for y in lati.y:
		for x in lati.x:
			out.append(cell + Vector2i(x, y))
	return out


func edge_distance(p: Vector2) -> float:
	return Data.dist_point_rect(p, rect())


func accepts(rt: String) -> bool:
	return built and rt in d.get("dropoff", [])


func add_build_progress(dt: float) -> void:
	if built or dead:
		return
	var step: float = dt / float(d["time"])
	progress = minf(1.0, progress + step)
	hp = minf(max_hp, hp + max_hp * step * 0.95)
	if progress >= 1.0:
		built = true
		hp = maxf(hp, max_hp * 0.98)
		Game.inst.on_building_complete(self)
	queue_redraw()


## Campi, luoghi storici e borghi non si riparano.
func da_riparare() -> bool:
	return built and not dead and not is_farm() and d.has("cost") and hp < max_hp - 0.5


## Un villico al lavoro. Falso se mancano i materiali.
func ripara(dt: float) -> bool:
	var g := Game.inst
	var vita := minf(max_hp - hp, Data.RIPARA_VITA * dt)
	var costo := {}
	for r in d["cost"]:
		costo[r] = float(d["cost"][r]) * Data.RIPARA_COSTO * vita / max_hp
	if not g.can_afford(faction, costo):
		return false
	g.pay(faction, costo)
	hp = max_hp if max_hp - hp - vita <= 0.5 else hp + vita
	queue_redraw()
	return true


func harvest(want: float) -> float:
	if not built or dead:
		return 0.0
	if not winter_ok() and Game.inst.is_winter():
		return 0.0
	var got := minf(want, food_left)
	food_left -= got
	if food_left <= 0.001:
		die()
	return got


func take_damage(amount: float, attacker) -> void:
	if is_wall() or type_id == "torre" or type_id == "castello":
		amount /= 1.0 + Game.inst.fx(faction, "wall_hp")
	super(amount, attacker)
	if attacker is Unit and attacker.contro >= 0:
		incendio = 6.0
	if faction == Game.inst.me and Game.alive(attacker) and attacker.faction != faction:
		Game.inst.alert(position)
	queue_redraw()


func _physics_process(delta: float) -> void:
	var g := Game.inst
	if dead or g.paused or g.game_over or not built:
		return
	if incendio > 0.0:
		incendio -= delta
		queue_redraw()
	# fede e rendite
	if d.has("faith"):
		g.factions[faction]["res"]["fede"] += float(d["faith"]) * float(Data.fazione(faction)["faith_mult"]) * delta
	if d.has("income"):
		for rt in d["income"]:
			g.factions[faction]["res"][rt] += float(d["income"][rt]) * income_mult * delta
	# addestramento e avanzamento d'era
	if not queue.is_empty():
		var ut: String = queue[0]
		var need := item_time(ut)
		if train_t < need:
			train_t = minf(need, train_t + delta)
		if train_t >= need:
			if ut == "@eta":
				queue.pop_front()
				train_t = 0.0
				g.complete_age_up(self)
			elif ut.begins_with("#"):
				queue.pop_front()
				train_t = 0.0
				g.complete_tech(self, ut.substr(1))
			elif g.pop_room(faction) > 0:
				g.spawn_from_building(self, ut)
				queue.pop_front()
				train_t = 0.0
	# frecce
	if d.has("atk"):
		atk_cd -= delta
		if atk_cd <= 0.0:
			atk_cd = 0.5
			var rng: float = float(d["range"]) * Data.TILE
			var e = g.nearest_enemy_unit(faction, position, rng + float(size) * Data.TILE * 0.5)
			if e != null and not (type_id == "municipio" and e.contro == faction):  # in municipio nessuno tira ai compaesani
				var dmg: float = g.danno_tiro(e, float(d["atk"]) + g.fx(faction, "pierce"))
				g.effects.add_arrow(position, e.position)
				g.hud.sfx.qui("freccia", position)
				e.take_damage(dmg, self)
				# chi è al riparo tira dalle feritoie: una freccia in più ogni tre unità
				for k in mini(Data.GARRISON_ARROWS, garrison.size() / 3):
					if Game.alive(e):
						e.take_damage(dmg, self)
						g.effects.add_arrow(position + Vector2(k * 8 - 16, 0), e.position)
				atk_cd = float(d["cd"])


## Il disegno del popolo nell'era in cui si trova, se c'è; altrimenti quello di sempre.
func modello() -> String:
	if milano:
		return "milano_%d" % Data.popoli[faction]
	var m := "%s_%d_e%d" % [type_id, Data.popoli[faction], Game.inst.age(faction)]
	return m if Arte.esiste(m) else type_id


func sprite_name() -> String:
	var m := modello()
	if m != type_id:
		return m + ("_n" if Game.inst.neve else "")
	return m + ("" if m == "campo" else "_%d" % Data.popoli[faction]) + ("_n" if Game.inst.neve else "")


## Il contorno di chi è selezionato segue il disegno e sta alla sua profondità: chi passa davanti lo copre.
var _bordo: Node2D
func _aggiorna_bordo() -> void:
	if _bordo == null:
		if not selected:
			return
		_bordo = Node2D.new()
		_bordo.material = Arte.contorno()
		_bordo.draw.connect(func():
			var a := Arte.punti(modello() if built else "fondamenta")
			var k := 1.0 if built else size / 2.0
			var t := Arte.tex(sprite_name() if built else "fondamenta" + ("_n" if Game.inst.neve else ""))
			_bordo.draw_set_transform_matrix(Arte.INV * Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO))
			_bordo.draw_texture(t, Vector2(-a[0], -a[1]).round() + Arte.scarto(position)))
		add_child(_bordo)
	_bordo.visible = selected
	_bordo.queue_redraw()


func _draw() -> void:
	var s := float(size * Data.TILE)
	var r := Rect2(Vector2(lati) * Data.TILE * -0.5, Vector2(lati) * Data.TILE)
	z_index = -5 if is_farm() else 0  # i campi stanno sotto ai piedi
	if grande():
		if not built:
			draw_rect(r, Color(0.46, 0.38, 0.26))
			draw_rect(r, Color(0.3, 0.24, 0.16), false, 3.0)
		for f in get_children():
			f.queue_redraw()
		return
	_aggiorna_bordo()
	draw_set_transform_matrix(Arte.INV)
	var alto: float = -Arte.punti(modello())[1] + 14.0
	if not built:
		var k := size / 2.0
		draw_set_transform_matrix(Arte.INV * Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO))
		Arte.disegna(self, "fondamenta" + ("_n" if Game.inst.neve else ""), "fondamenta")
		draw_set_transform_matrix(Arte.INV)
		alto = -size * 24.0
		draw_rect(Rect2(-26, alto - 8, 52, 5), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-25, alto - 7, 50 * progress, 3), Color(0.95, 0.8, 0.3))
		# l'edificio appare dal basso man mano che lo si costruisce
		var t := Arte.tex(sprite_name())
		var a := Arte.punti(modello())
		var h: float = t.get_height() * progress
		var y0: float = t.get_height() - h
		draw_texture_rect_region(t, Rect2(Vector2(-a[0], -a[1] + y0).round(), Vector2(t.get_width(), h)), Rect2(0, y0, t.get_width(), h))
	else:
		Arte.disegna(self, sprite_name(), modello(), Color(1.3, 1.28, 1.2) if selected else Color.WHITE)  # quello scelto si illumina
	if infetta > 0.0:
		if chiusa:
			Arte.disegna(self, "quarantena" + ("_n" if Game.inst.neve else ""), "quarantena", Color.WHITE, Vector2(0, 16))
		else:
			Arte.segno(self, "segno_malato", Vector2(0, alto - 14))
	if not garrison.is_empty() and d.get("lazzaretto", false):
		Arte.disegna(self, "braciere" + ("_n" if Game.inst.neve else ""), "braciere", Color.WHITE, Vector2(58, 38))
	if incendio > 0.0:
		Arte.fiamme(self, size)
	if selected or hp < max_hp - 1.0:
		draw_hp_bar(alto, minf(s - 8, 70))
	if not garrison.is_empty() and faction == Game.inst.me:
		draw_string(ThemeDB.fallback_font, Vector2(-40, alto - 6), "⌂%d" % garrison.size(),
			HORIZONTAL_ALIGNMENT_CENTER, 80, 14, Color(1, 0.95, 0.7))
	if built and not queue.is_empty():
		var w := minf(s - 8, 70)
		draw_rect(Rect2(-w * 0.5 - 1, alto + 5, w + 2, 5), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(-w * 0.5, alto + 6, w * train_t / item_time(queue[0]), 3), Color(0.4, 0.7, 1.0))
