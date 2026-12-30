class_name Luce
extends Node2D
## La cura del Vescovo: un cerchio di luce calda che si allarga sull'esercito, raggi e scintille che salgono.
## Va nello stesso nodo degli effetti (coordinate dello schermo). Uso:  add_child(Luce.crea(posizione, raggio_in_pixel_di_gioco))
## Si toglie da sola dopo DURATA secondi. Non tocca la simulazione.

const DURATA := 2.6
const ORO := Color(1.0, 0.82, 0.42)

var raggio := 256.0
var t := 0.0
var scintille: Array = []


static func crea(p: Vector2, r: float) -> Luce:
	var l := Luce.new()
	l.position = Arte.iso(p)
	l.raggio = r
	var caso := RandomNumberGenerator.new()  # casualità propria: non entra nella partita
	for i in 46:
		var q := caso.randf() * TAU
		var d := sqrt(caso.randf()) * r
		l.scintille.append([Arte.iso(Vector2(cos(q), sin(q)) * d), caso.randf() * 0.9, 26.0 + caso.randf() * 34.0])
	return l


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m


func _process(delta: float) -> void:
	if Game.inst != null and Game.inst.paused:
		return
	t += delta
	if t >= DURATA:
		queue_free()
	queue_redraw()


func _anello(r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 49:
		var q := TAU * i / 48.0
		p.append(Arte.iso(Vector2(cos(q), sin(q)) * r))
	return p


func _draw() -> void:
	var a := smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(DURATA * 0.55, DURATA, t))
	var largo := raggio * (1.0 - pow(1.0 - clampf(t / 0.9, 0.0, 1.0), 3.0))
	for k in 5:
		if largo > 4.0:
			draw_colored_polygon(_anello(largo * (1.0 - k * 0.19)), Color(ORO, 0.055 * a))
	if largo > 4.0:
		draw_polyline(_anello(largo), Color(1.0, 0.92, 0.65, 0.75 * a), 2.0)
		draw_polyline(_anello(largo * 0.93), Color(ORO, 0.3 * a), 1.0)
	for i in 7:  # raggi dall'alto sopra il Vescovo
		var x := (i - 3) * 13.0
		var w := 4.0 + 2.0 * sin(t * 3.0 + i * 2.0)
		var c := Color(ORO, 0.16 * a)
		var z := Color(ORO, 0.0)
		draw_polygon(PackedVector2Array([Vector2(x * 0.5 - w * 0.4, -170), Vector2(x * 0.5 + w * 0.4, -170), Vector2(x + w, 4), Vector2(x - w, 4)]), PackedColorArray([z, z, c, c]))
	for s in scintille:
		var u: float = (t - s[1]) / 1.5
		if u > 0.0 and u < 1.0:
			var p: Vector2 = (s[0] + Vector2(sin(u * 5.0 + s[2]) * 3.0, -s[2] * u)).round()
			var f := sin(u * PI)
			draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), Color(ORO, 0.55 * f))
			draw_rect(Rect2(p, Vector2(1, 1)), Color(1, 1, 0.9, f))
