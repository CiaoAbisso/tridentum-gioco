class_name Terra
extends Node2D
## Il terreno dipinto (officina/mappe-13/pittore.py), tagliato in riquadri. In memoria stanno solo i riquadri vicini alla visuale:
## gli altri si leggono in un filo a parte quando servono. Sotto c'è sempre il dipinto intero in piccolo, così non si vede mai il vuoto.

const LATO := 1024
const ALTO := 192
const INTONACO := Color(0.847, 0.78, 0.627)
const MARGINE := 320.0  # pixel attorno alla visuale già pronti
const LASCIA := 1100.0  # oltre questa distanza un riquadro si butta
const INSIEME := 8.0  # il dipinto intero è otto volte più piccolo

var acqua := ShaderMaterial.new()
var bianco := ShaderMaterial.new()
var cartella := ""
var origine := Vector2.ZERO  # angolo del primo riquadro
var conta := Vector2i.ZERO
var riquadri := {}  # Vector2i -> {"e": Sprite2D, "n": Sprite2D}: estate e neve
var attese := {}  # "x_y" o "x_y_n" -> true
var pronte: Array = []
var chiave := Mutex.new()
var intero: Sprite2D
var intero_n: Sprite2D
var corti: Array[Sprite2D] = []
var autunno := false
var neve := 0.0
var subito := false  # per le fotografie di prova: legge tutto senza aspettare


func _init() -> void:
	z_index = -20
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var d := Mappa.dati()
	cartella = "res://arte/terra/%s/" % d["id"]
	var largo: int = d["largo_intero"]
	var alto: int = d["alto_intero"]
	var ox := alto * 32 + 96
	conta = Vector2i(ceili((ox + largo * 32 + 60) / float(LATO)), ceili(((largo + alto) * 16 + ALTO + 64) / float(LATO)))
	origine = Vector2(-ox, -ALTO) - Arte.iso(Vector2(d["ritaglio"].position) * Data.TILE)
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	acqua.shader = load("res://arte/terra/acqua.gdshader")
	bianco.shader = load("res://arte/terra/neve.gdshader")
	for m in [acqua, bianco]:
		m.set_shader_parameter("rumore", Arte.tex("t_rumore"))
	intero = _foglio(acqua, leggi("insieme"), INSIEME, -2)
	intero_n = _foglio(bianco, leggi("insieme_n"), INSIEME, -1)
	intero_n.visible = false
	var bordo := Cornice.new()
	bordo.z_index = 5
	add_child(bordo)


func _foglio(m: ShaderMaterial, t: Texture2D, scala: float, z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.position = origine
	s.scale = Vector2(scala, scala)
	s.texture = t
	s.material = m
	s.z_index = z
	add_child(s)
	return s


## Legge un riquadro dal file così com'è: questi file Godot non li importa (sarebbero centinaia).
func immagine(nome: String) -> Image:
	var f := cartella + nome + ".webp"
	if not FileAccess.file_exists(f):
		return null
	var im := Image.new()
	if im.load_webp_from_buffer(FileAccess.get_file_as_bytes(f)) != OK:
		return null
	im.generate_mipmaps()
	return im


func leggi(nome: String) -> Texture2D:
	var im := immagine(nome)
	return ImageTexture.create_from_image(im) if im != null else null


## La corte battuta attorno al municipio di partenza.
func corte(c: Vector2i) -> void:
	var s := Sprite2D.new()
	s.texture = Arte.tex("aia")
	s.position = Arte.iso(Data.cell_center(c)).round()
	s.z_index = 2
	add_child(s)
	corti.append(s)


func imposta(a: bool, q: float) -> void:
	autunno = a
	neve = q
	bianco.set_shader_parameter("quanta_neve", q)
	acqua.set_shader_parameter("quanta_neve", q)
	acqua.set_shader_parameter("autunno", 1.0 if a else 0.0)
	for s in corti:  # sotto la neve la terra battuta si intravede appena
		s.modulate.a = 1.0 - 0.75 * q
	if intero_n != null:
		intero_n.visible = q > 0.0


func _process(_delta: float) -> void:
	var g := Game.inst
	if g == null or g.cam == null:
		return
	chiave.lock()
	var nuova: Array = pronte.pop_front() if not pronte.is_empty() else []
	chiave.unlock()
	if not nuova.is_empty():
		_appendi(nuova[0], nuova[1])
	var vista := Rect2(g.view_rect().position - origine, g.view_rect().size)
	var serve := vista.grow(MARGINE)
	var a := Vector2i((serve.position / LATO).floor()).clamp(Vector2i.ZERO, conta - Vector2i.ONE)
	var b := Vector2i((serve.end / LATO).floor()).clamp(Vector2i.ZERO, conta - Vector2i.ONE)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var q: Dictionary = riquadri.get(Vector2i(x, y), {})
			if neve < 1.0 and not q.has("e"):
				_chiedi(x, y, "e")
			if neve > 0.0 and not q.has("n"):
				_chiedi(x, y, "n")
	for k in riquadri.keys():
		var lontano := not vista.grow(LASCIA).intersects(Rect2(Vector2(k) * LATO, Vector2(LATO, LATO)))
		for s in riquadri[k].keys():
			if lontano or (s == "e" and neve >= 1.0) or (s == "n" and neve <= 0.0):
				if riquadri[k][s] != null:
					riquadri[k][s].queue_free()
				riquadri[k].erase(s)
		if riquadri[k].is_empty():
			riquadri.erase(k)


func _chiedi(x: int, y: int, quale: String) -> void:
	var nome := "%d_%d%s" % [x, y, "_n" if quale == "n" else ""]
	if attese.has(nome) or (attese.size() >= 6 and not subito):
		return
	attese[nome] = true
	if subito:
		_appendi([x, y, quale, nome], immagine(nome))
	else:
		WorkerThreadPool.add_task(_in_disparte.bind([x, y, quale, nome]))


func _in_disparte(chi: Array) -> void:
	var im := immagine(chi[3])
	chiave.lock()
	pronte.append([chi, im])
	chiave.unlock()


func _appendi(chi: Array, im: Image) -> void:
	attese.erase(chi[3])
	var k := Vector2i(chi[0], chi[1])
	if not riquadri.has(k):
		riquadri[k] = {}
	if im == null:  # fuori dal dipinto: basta quello intero
		riquadri[k][chi[2]] = null
		return
	var s := _foglio(acqua if chi[2] == "e" else bianco, ImageTexture.create_from_image(im), 1.0, 0 if chi[2] == "e" else 1)
	s.position = origine + Vector2(k) * LATO
	riquadri[k][chi[2]] = s


## I fili a parte leggono ancora da questo nodo: prima di chiudere si aspettano.
func _exit_tree() -> void:
	while not attese.is_empty():
		chiave.lock()
		for p in pronte:
			attese.erase(p[0][3])
		pronte.clear()
		chiave.unlock()
		OS.delay_msec(1)


## L'intonaco nudo attorno alla mappa scelta, con un orlo d'inchiostro: una valle è un ritaglio di un dipinto più grande.
class Cornice extends Node2D:
	func _draw() -> void:
		var m := Vector2(Data.MAP_W, Data.MAP_H) * Data.TILE
		var p: Array = [Vector2.ZERO, Vector2(m.x, 0), m, Vector2(0, m.y)].map(func(v): return Arte.iso(v))
		var c := Arte.iso(m * 0.5)
		for i in 4:
			var q: Vector2 = p[(i + 1) % 4]
			draw_colored_polygon(PackedVector2Array([p[i], q, q + (q - c) * 3.0, p[i] + (p[i] - c) * 3.0]), Terra.INTONACO)
		var giro := PackedVector2Array(p + [p[0]])
		draw_polyline(giro, Color(0.23, 0.15, 0.12, 0.35), 14.0)
		draw_polyline(giro, Color(0.23, 0.15, 0.12, 0.9), 4.0)
