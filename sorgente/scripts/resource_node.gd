class_name ResourceNode
extends Entity
## Albero, cespuglio di bacche, cava di pietra o vena d'argento.

const NAMES := {"legno": "Albero", "cibo": "Bacche", "pietra": "Cava di pietra", "argento": "Vena d'argento",
	"cervi": "Cervi", "pesce": "Banco di pesce"}
## Resa rispetto alla raccolta normale. Caccia e pesca funzionano anche d'inverno.
const YIELD := {"cervi": 1.1, "pesce": 0.85}

var res_type := "legno"
var amount := 100.0
var start_amount := 100.0
var cell := Vector2i.ZERO
var variant := 0
var kind := ""  # "cervi" o "pesce": danno cibo, anche d'inverno


func setup(t: String, c: Vector2i, amt: float, v: int) -> void:
	res_type = t
	type_id = t
	cell = c
	amount = amt
	start_amount = amt
	variant = v
	position = Data.cell_center(c)
	if t == "legno":  # i boschi non devono sembrare file di soldatini
		position += Vector2((v * 5) % 13 - 6, (v * 7) % 11 - 5)


func display_name() -> String:
	return NAMES.get(type_id, res_type)


func winter_ok() -> bool:
	return res_type != "cibo" or kind != ""


func edge_distance(p: Vector2) -> float:
	return Data.dist_point_rect(p, Rect2(Vector2(cell) * Data.TILE, Vector2(Data.TILE, Data.TILE)))


func harvest(want: float) -> float:
	if dead:
		return 0.0
	if Game.inst.is_winter() and not winter_ok():
		return 0.0
	var got := minf(want * float(YIELD.get(kind, 1.0)), amount)
	amount -= got
	if amount <= 0.001:
		deplete()
	elif res_type != "legno":
		queue_redraw()
	return got


func deplete() -> void:
	if dead:
		return
	dead = true
	Game.inst.on_resource_depleted(self)
	queue_free()


func _draw_fish() -> void:
	draw_polyline(PackedVector2Array(range(25).map(func(i): return Vector2(cos(i * TAU / 24.0) * 19.0, sin(i * TAU / 24.0) * 9.0))),
		Color(0.8, 0.92, 1.0, 0.45), 1.0)
	for i in 3:
		var o := Vector2(-5 + (i * 7) % 12, -6 + i * 6)
		draw_colored_polygon(PackedVector2Array([o + Vector2(-5, 0), o + Vector2(0, -2.5), o + Vector2(5, 0),
			o + Vector2(0, 2.5)]), Color(0.82, 0.88, 0.92))
		draw_line(o + Vector2(-5, 0), o + Vector2(-8, -2), Color(0.82, 0.88, 0.92), 1.5)


func modello() -> String:
	if kind == "cervi":
		return "cervi"
	match res_type:
		"legno":
			return ["abete0", "abete1", "faggio", "abete2", "larice"][variant % 5]
		"cibo":
			return "cespuglio"
	return res_type


## Vero se il punto (relativo al centro, in pixel di schermo) cade sul disegno.
func tocca(p: Vector2) -> bool:
	if kind == "pesce":
		return Vector2(p.x / 22.0, p.y / 12.0).length() <= 1.0
	return Arte.tocca(modello(), modello(), p)


## Quanto sale il disegno sopra la base, in pixel.
func altezza() -> float:
	return float(Arte.punti(modello())[1]) - Arte.immagine(modello()).get_used_rect().position.y


func sprite_name() -> String:
	var m := modello()
	if Game.inst.neve:
		return m + "_n"
	return m + ("_a" if Game.inst.season() == 2 and m in ["faggio", "larice"] else "")


func _draw() -> void:
	draw_set_transform_matrix(Arte.INV)
	if kind == "pesce":
		_draw_fish()
	else:
		Arte.disegna(self, sprite_name(), modello(), Color(1.7, 1.65, 1.45) if selected else Color.WHITE)  # quella scelta si illumina
