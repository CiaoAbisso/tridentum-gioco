class_name Effects
extends Node2D
## Frecce, segnali di comando, cadute e macerie.

const FIAMMATA := 0.9  # quanto brucia una pignatta rotta, in secondi
const ALTO := Vector2(0, -20)  # altezza delle mani sopra i piedi

var arrows: Array = []
var markers: Array = []
var puffs: Array = []
var heals: Array = []
var rubble: Array = []
var balls: Array = []
var shots: Array = []
var smoke: Array = []
var fuochi: Array = []  # pignatte di fuoco: prima volano, poi si rompono e bruciano
var avalanche: Array = []
var warnings: Array = []
var tumuli: Array = []
var crolli: Array = []  # nuvole di polvere degli edifici che cadono
var palle: Array = []  # le palle di Martin
var laser: Array = []
var fulmini: Array = []
var _fumo := 0.0
var terra: Node2D


func add_cannon(a: Vector2, b: Vector2) -> void:
	balls.append({"a": Arte.iso(a) + ALTO, "b": Arte.iso(b), "t": 0.0, "dur": maxf(0.25, a.distance_to(b) / 420.0)})
	smoke.append({"p": Arte.iso(a) + ALTO, "t": 0.0})


func add_shot(a: Vector2, b: Vector2) -> void:
	shots.append({"a": Arte.iso(a) + ALTO, "b": Arte.iso(b) + ALTO, "t": 0.0})
	smoke.append({"p": Arte.iso(a) + ALTO, "t": 0.0})


## Palla di fuoco dalla mano di Martin; se è innocua, un mazzo di fiori gialli e azzurri.
func add_palla(a: Vector2, b: Vector2, fiori := false) -> void:
	var volo := maxf(0.25, a.distance_to(b) / 620.0)
	palle.append({"a": Arte.iso(a) + Vector2(0, -232), "b": Arte.iso(b) + Vector2(0, -10), "t": 0.0, "volo": volo, "fiori": fiori})


## Due raggi che partono dagli occhi, a quest'altezza sopra i piedi.
func add_laser(a: Vector2, b: Vector2, alto: float, fiori := false) -> void:
	laser.append({"a": Arte.iso(a) + Vector2(0, -alto), "b": Arte.iso(b) + Vector2(0, -8), "t": 0.0, "g": 2.4 if alto > 100.0 else 1.0, "fiori": fiori})


func add_fulmine(p: Vector2, grande := 1.0) -> void:
	fulmini.append({"p": Arte.iso(p), "t": 0.0, "g": grande, "s": fulmini.size() * 31 + int(p.x)})


func add_fuoco(a: Vector2, b: Vector2) -> void:
	fuochi.append({"a": Arte.iso(a) + ALTO, "b": Arte.iso(b), "t": 0.0, "dur": maxf(0.2, a.distance_to(b) / 300.0)})


func add_avalanche_warning(p: Vector2) -> void:
	warnings.append({"p": Arte.iso(p), "t": 0.0})


func add_avalanche(p: Vector2) -> void:
	avalanche.append({"p": Arte.iso(p), "t": 0.0})


func add_arrow(a: Vector2, b: Vector2) -> void:
	arrows.append({"a": Arte.iso(a) + ALTO, "b": Arte.iso(b) + ALTO, "t": 0.0, "dur": maxf(0.12, a.distance_to(b) / 650.0)})


func add_marker(p: Vector2, col: Color) -> void:
	markers.append({"p": Arte.iso(p), "t": 0.0, "col": col})
	Game.inst.hud.sfx.play("ordine")


func add_death(p: Vector2, col: Color) -> void:
	puffs.append({"p": Arte.iso(p), "t": 0.0, "col": col})


func add_heal(p: Vector2) -> void:
	heals.append({"p": Arte.iso(p), "t": 0.0})


func add_tumulo(p: Vector2) -> void:
	if tumuli.size() < 24:
		tumuli.append(Arte.iso(p))


func add_rubble(r: Rect2) -> void:
	rubble.append({"r": r, "t": 0.0})
	crolli.append({"p": Arte.iso(r.get_center()), "g": maxf(0.6, r.size.x / Data.TILE / 3.0), "t": 0.0})


## Macerie e tumuli stanno a terra, sotto i piedi di chi passa.
func _ready() -> void:
	terra = Node2D.new()
	terra.z_as_relative = false
	terra.z_index = -4
	terra.draw.connect(_disegna_terra)
	add_child(terra)


func _disegna_terra() -> void:
	for p in tumuli:
		var a := Arte.punti("tumuli")
		terra.draw_texture(Arte.tex("tumuli_n" if Game.inst.neve else "tumuli"), (p - Vector2(a[0], a[1])).round())
	for e in rubble:
		var r: Rect2 = e["r"]
		var a := clampf(1.0 - e["t"] / 20.0, 0.0, 1.0) * 0.7
		var q := r.grow(-3)
		terra.draw_colored_polygon(PackedVector2Array([Arte.iso(q.position), Arte.iso(Vector2(q.end.x, q.position.y)),
			Arte.iso(q.end), Arte.iso(Vector2(q.position.x, q.end.y))]), Color(0.25, 0.2, 0.15, a))
		for i in 6:
			var p := r.position + Vector2(fmod(i * 37.0, r.size.x - 8) + 4, fmod(i * 23.0, r.size.y - 8) + 4)
			terra.draw_circle(Arte.iso(p), 3.0, Color(0.45, 0.42, 0.38, a))


func _process(delta: float) -> void:
	if Game.inst != null and Game.inst.paused:
		return
	for list in [arrows, markers, puffs, heals, rubble, balls, shots, smoke, avalanche, warnings, crolli, fuochi, palle, laser, fulmini]:
		for e in list:
			e["t"] += delta
	arrows = arrows.filter(func(e): return e["t"] < e["dur"])
	markers = markers.filter(func(e): return e["t"] < 0.5)
	puffs = puffs.filter(func(e): return e["t"] < 0.8)
	heals = heals.filter(func(e): return e["t"] < 0.8)
	rubble = rubble.filter(func(e): return e["t"] < 20.0)
	balls = balls.filter(func(e): return e["t"] < e["dur"])
	shots = shots.filter(func(e): return e["t"] < 0.12)
	fuochi = fuochi.filter(func(e): return e["t"] < e["dur"] + FIAMMATA)
	smoke = smoke.filter(func(e): return e["t"] < 1.2)
	avalanche = avalanche.filter(func(e): return e["t"] < 2.0)
	warnings = warnings.filter(func(e): return e["t"] < 2.5)
	crolli = crolli.filter(func(e): return e["t"] < 1.0)
	palle = palle.filter(func(e): return e["t"] < e["volo"] + 0.45)
	laser = laser.filter(func(e): return e["t"] < 0.28)
	fulmini = fulmini.filter(func(e): return e["t"] < 0.35)
	_fumo += delta
	queue_redraw()
	terra.queue_redraw()


func _draw() -> void:
	_disegna_camini()
	for e in crolli:
		var g: float = e["g"]
		draw_texture_rect_region(Arte.tex("crollo"), Rect2((e["p"] - Vector2(80, 100) * g).round(), Vector2(160, 120) * g), Rect2(160 * mini(int(e["t"] * 8.0), 7), 0, 160, 120))
	for e in arrows:
		var k: float = e["t"] / e["dur"]
		var a: Vector2 = e["a"]
		var b: Vector2 = e["b"]
		var p := a.lerp(b, k) + Vector2(0, -sin(k * PI) * 18.0)
		var dir := (b - a).normalized()
		draw_line(p - dir * 7.0, p, Color(0.25, 0.18, 0.1), 1.5)
		draw_circle(p, 1.2, Color(0.85, 0.85, 0.9))
	for e in markers:
		var k: float = e["t"] / 0.5
		var c: Color = e["col"]
		c.a = 1.0 - k
		draw_set_transform(e["p"], 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 14.0 * (1.0 - k) + 3.0, 0.0, TAU, 20, c, 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for e in puffs:
		var k: float = e["t"] / 0.8
		var c: Color = e["col"].darkened(0.4)
		c.a = 0.6 * (1.0 - k)
		draw_circle(e["p"], 6.0 + k * 10.0, c)
		draw_line(e["p"] + Vector2(-5, -5), e["p"] + Vector2(5, 5), Color(0.6, 0.1, 0.1, 1.0 - k), 2.0)
		draw_line(e["p"] + Vector2(5, -5), e["p"] + Vector2(-5, 5), Color(0.6, 0.1, 0.1, 1.0 - k), 2.0)
	for e in balls:
		var k: float = e["t"] / e["dur"]
		var p: Vector2 = e["a"].lerp(e["b"], k) + Vector2(0, -sin(k * PI) * 30.0)
		draw_circle(p, 3.5, Color(0.12, 0.12, 0.12))
	for e in fuochi:
		_disegna_fuoco(e)
	for e in shots:
		draw_line(e["a"], e["b"], Color(1.0, 0.9, 0.5, 1.0 - e["t"] / 0.12), 1.2)
	for e in smoke:
		var k: float = e["t"] / 1.2
		draw_circle(e["p"] + Vector2(0, -k * 14.0), 5.0 + k * 8.0, Color(0.85, 0.85, 0.85, 0.5 * (1.0 - k)))
	for e in warnings:
		var k: float = e["t"] / 2.5
		var pulse := 0.5 + 0.5 * sin(e["t"] * 12.0)
		draw_arc(e["p"], 2.6 * Data.TILE, 0.0, TAU, 40, Color(1.0, 0.3, 0.2, 0.4 + 0.4 * pulse), 2.0)
		draw_string(ThemeDB.fallback_font, e["p"] + Vector2(-40, -2.6 * Data.TILE - 6), "VALANGA",
			HORIZONTAL_ALIGNMENT_CENTER, 80, 14, Color(1, 0.4, 0.3, 1.0 - k * 0.3))
	for e in avalanche:
		var k: float = e["t"] / 2.0
		for i in 14:
			var a := float(i) * 0.9
			var p: Vector2 = e["p"] + Vector2(cos(a), sin(a)) * (10.0 + float(i % 4) * 18.0) * (0.6 + k)
			draw_circle(p, 12.0 - float(i % 3) * 3.0, Color(0.96, 0.97, 1.0, 0.85 * (1.0 - k)))
	for e in heals:
		var k: float = e["t"] / 0.8
		var p: Vector2 = e["p"] + Vector2(0, -14.0 - k * 14.0)
		var c := Color(0.5, 1.0, 0.5, 1.0 - k)
		draw_line(p + Vector2(-3, 0), p + Vector2(3, 0), c, 2.0)
		draw_line(p + Vector2(0, -3), p + Vector2(0, 3), c, 2.0)


	for e in palle:
		_disegna_palla(e)
	for e in laser:
		var k: float = 1.0 - e["t"] / 0.28
		var q: float = e["g"]
		for s in [-1.0, 1.0]:
			var da: Vector2 = e["a"] + Vector2(s * 3.4 * q, 0)
			var col := Color(1.0, 0.12, 0.08) if not e["fiori"] else (Color(0.35, 0.65, 1.0) if s < 0.0 else Color(1.0, 0.85, 0.25))
			draw_line(da, e["b"] + Vector2(s * 2.0, 0), Color(col, 0.28 * k), 6.0 * q)
			draw_line(da, e["b"] + Vector2(s * 2.0, 0), Color(col, 0.9 * k), 2.2 * q)
			draw_line(da, e["b"] + Vector2(s * 2.0, 0), Color(1.0, 0.95, 0.85, k), 0.8 * q)
		if not e["fiori"]:
			draw_circle(e["b"], 7.0 * q * k + 2.0, Color(1.0, 0.7, 0.3, 0.7 * k))
	for e in fulmini:
		_disegna_fulmine(e)


const FIORI := [Color(0.35, 0.65, 1.0), Color(1.0, 0.85, 0.25)]

func _disegna_palla(e: Dictionary) -> void:
	var k: float = minf(1.0, e["t"] / e["volo"])
	if e["t"] < e["volo"]:
		for i in 7:  # la scia
			var q := maxf(0.0, k - i * 0.045)
			var p: Vector2 = e["a"].lerp(e["b"], q) + Vector2(0, -sin(q * PI) * 26.0)
			var r := 13.0 - i * 1.6
			if e["fiori"]:
				_fiore(p + Vector2(sin(i * 2.4 + e["t"] * 9.0), cos(i * 1.7)) * 7.0, 4.0, FIORI[i % 2])
			else:
				draw_circle(p, r, Color(1.0, 0.36 - i * 0.03, 0.05, 0.75 - i * 0.09))
				if i < 3:
					draw_circle(p, r * 0.55, Color(1.0, 0.88, 0.45, 0.95 - i * 0.25))
		return
	var s: float = (e["t"] - e["volo"]) / 0.45
	for i in 12:
		var v := Vector2.from_angle(i * TAU / 12.0 + (0.3 if i % 2 == 0 else 0.0)) * Vector2(1.0, 0.6)
		var p: Vector2 = e["b"] + v * (10.0 + (46.0 if i % 2 == 0 else 30.0) * sqrt(s)) + Vector2(0, -20.0 * s)
		if e["fiori"]:
			_fiore(p, 4.5 * (1.0 - s * 0.6), Color(FIORI[i % 2], 1.0 - s))
		else:
			draw_circle(p, 12.0 * (1.0 - s) + 3.0, Color(1.0, 0.45 - 0.25 * s, 0.08, 0.8 * (1.0 - s)))
	if not e["fiori"]:
		draw_circle(e["b"], 26.0 * (1.0 - s), Color(1.0, 0.9, 0.55, 0.9 * (1.0 - s)))


func _fiore(p: Vector2, r: float, col: Color) -> void:
	for i in 5:
		draw_circle(p + Vector2.from_angle(i * TAU / 5.0) * r * 0.75, r * 0.55, col)
	draw_circle(p, r * 0.4, Color(1, 1, 0.9, col.a))


func _disegna_fulmine(e: Dictionary) -> void:
	var k: float = 1.0 - e["t"] / 0.35
	var g: float = e["g"]
	var pts := PackedVector2Array()
	var n := 9
	for i in n + 1:
		var y := -520.0 * g * (1.0 - float(i) / n)
		pts.append(e["p"] + Vector2(sin(float(e["s"]) + i * 2.7 + int(e["t"] * 20.0)) * 24.0 * g * (1.0 - float(i) / n), y))
	draw_polyline(pts, Color(0.55, 0.7, 1.0, 0.35 * k), 11.0 * g)
	draw_polyline(pts, Color(0.92, 0.96, 1.0, k), 3.6 * g)
	draw_set_transform(e["p"], 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 46.0 * g * (1.3 - k * 0.5), Color(0.75, 0.85, 1.0, 0.45 * k))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _disegna_fuoco(e: Dictionary) -> void:
	var k: float = e["t"] / e["dur"]
	if k < 1.0:
		var p: Vector2 = (e["a"].lerp(e["b"], k) + Vector2(0, -sin(k * PI) * 34.0)).round()
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color(0.42, 0.24, 0.14))
		draw_rect(Rect2(p + Vector2(-2, -7), Vector2(4, 4)), Color(1.0, 0.72, 0.25))
		draw_rect(Rect2(p + Vector2(-1, -10), Vector2(2, 3)), Color(0.95, 0.45, 0.15))
		return
	# a terra: lingue di fuoco a puntini, che si abbassano fino a spegnersi
	var q: float = (e["t"] - e["dur"]) / FIAMMATA
	for i in 13:
		var a := float(i) * 2.4
		var r := (5.0 + float(i % 5) * 6.5) * minf(1.0, 0.45 + q * 2.5)
		var p: Vector2 = (e["b"] + Vector2(cos(a) * r, sin(a) * r * 0.5)).round()
		var h := roundf((16.0 - float(i % 4) * 3.0) * (1.0 - q) * (0.75 + 0.25 * sin(e["t"] * 22.0 + a)))
		draw_rect(Rect2(p + Vector2(-3, -h), Vector2(6, h)), Color(0.86, 0.32, 0.12, 0.9 - q * 0.5))
		draw_rect(Rect2(p + Vector2(-1, -h * 0.65), Vector2(3, h * 0.65)), Color(1.0, 0.8, 0.35, 0.95 - q * 0.5))
	draw_circle(e["b"] + Vector2(0, -14.0 - q * 18.0), 6.0 + q * 9.0, Color(0.25, 0.22, 0.2, 0.35 * (1.0 - q)))


## D'inverno i camini delle case fumano.
func _disegna_camini() -> void:
	var g := Game.inst
	if not g.neve or g.headless:
		return
	var vista := g.view_rect().grow(80.0)
	for b in g.buildings:
		if b.type_id == "casa" and b.built and b.visible and not b.chiusa and vista.has_point(Arte.iso(b.position)):
			var a := Arte.punti(b.modello())  # la cima del camino, diversa per popolo ed era
			var su := Vector2(a[2] - 12, a[3] - 46) if a.size() > 3 else Vector2(-11, -113)
			draw_texture_rect_region(Arte.tex("fumo_camino"), Rect2(Arte.iso(b.position).round() + su, Vector2(24, 48)),
				Rect2(24 * ((int(_fumo * 7.0) + b.sid) % 8), 0, 24, 48))
