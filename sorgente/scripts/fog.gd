class_name Fog
extends Sprite2D
## Nebbia di guerra, una per fazione. La calcola la simulazione, quindi vale anche per il computer.
## A schermo si vede quella del giocatore: nero dove non sei mai stato, penombra dove non vedi più.

const UNSEEN := 0
const EXPLORED := 1
const VISIBLE := 2
const PENOMBRA := Color(0.5, 0.5, 0.55)

## Per ogni fazione: 0 mai visto, 1 già visto, 2 visibile adesso.
var maps: Array = []
var img: Image
var tex: ImageTexture
var disabled := false
var spans := {}
var chiari: Array = []  # per ogni fazione, i tratti di riga visti all'ultimo giro: coppie inizio, fine
var scena := {}  # casella: nodi da mostrare
var visto := PackedByteArray()


func _ready() -> void:
	for f in Data.NEUTRALI:
		var m := PackedByteArray()
		m.resize(Data.MAP_W * Data.MAP_H)
		maps.append(m)
		chiari.append(PackedInt32Array())
	visto.resize(Data.MAP_W * Data.MAP_H)
	img = Image.create_empty(Data.MAP_W, Data.MAP_H, false, Image.FORMAT_L8)
	material = ShaderMaterial.new()
	material.shader = load("res://arte/nebbia.gdshader")
	tex = ImageTexture.create_from_image(img)
	texture = tex
	centered = false
	transform = Arte.ISO * Transform2D(0.0, Vector2(Data.TILE, Data.TILE), 0.0, Vector2.ZERO)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	disabled = "--nofog" in OS.get_cmdline_user_args()
	visible = not disabled


## Solo per la vista: con --nofog mostra tutto. La simulazione usa sees() e knows().
func is_visible_cell(c: Vector2i) -> bool:
	return disabled or sees(Game.inst.me, c)


func is_visible_pos(p: Vector2) -> bool:
	return is_visible_cell(Data.cell_of(p))


func is_explored(c: Vector2i) -> bool:
	return disabled or knows(Game.inst.me, c)


func sees(f: int, c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= Data.MAP_W or c.y >= Data.MAP_H:
		return false
	return maps[f][c.y * Data.MAP_W + c.x] == VISIBLE


func knows(f: int, c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= Data.MAP_W or c.y >= Data.MAP_H:
		return false
	return maps[f][c.y * Data.MAP_W + c.x] != UNSEEN


func _span(r: int) -> PackedInt32Array:
	if not spans.has(r):
		var a := PackedInt32Array()
		var r2 := r * r + r
		for dy in range(-r, r + 1):
			var w := 0
			while (w + 1) * (w + 1) + dy * dy <= r2:
				w += 1
			a.append(w)
		spans[r] = a
	return spans[r]


## Aggiorna la vista di una fazione. Chiamata dalla simulazione a intervalli fissi.
func update_faction(f: int) -> void:
	var g := Game.inst
	var m: PackedByteArray = maps[f]
	var tratti: PackedInt32Array = chiari[f]
	for k in range(0, tratti.size(), 2):
		for i in range(tratti[k], tratti[k + 1]):
			m[i] = EXPLORED
	tratti.clear()
	var done := {}
	for u in g.units:  # anche gli alleati fanno luce
		if (u.faction == f or not Data.nemici(u.faction, f)) and not u.dead:
			_reveal(m, tratti, done, Data.cell_of(u.position), int(u.d["sight"]))
	for b in g.buildings:
		if (b.faction == f or not Data.nemici(b.faction, f)) and not b.dead:
			_reveal(m, tratti, done, Data.cell_of(b.position), int(b.d.get("sight", b.size + 3)))
	for l in g.luoghi + g.borghi:
		if not Data.nemici(l.faction, f):
			_reveal(m, tratti, done, Data.cell_of(l.position), Data.LUOGO_VISTA)
	maps[f] = m
	chiari[f] = tratti
	if f == g.me:
		_show()


func _reveal(m: PackedByteArray, tratti: PackedInt32Array, done: Dictionary, c: Vector2i, r: int) -> void:
	var key := (c.y * Data.MAP_W + c.x) * 32 + r
	if done.has(key):
		return
	done[key] = true
	var sp := _span(r)
	for dy in range(maxi(-r, -c.y), mini(r, Data.MAP_H - 1 - c.y) + 1):
		var w := sp[dy + r]
		var row := (c.y + dy) * Data.MAP_W
		var da := row + maxi(0, c.x - w)
		var a := row + mini(Data.MAP_W - 1, c.x + w) + 1
		tratti.append(da)
		tratti.append(a)
		for i in range(da, a):
			m[i] = VISIBLE


func _show() -> void:
	var g := Game.inst
	if g.headless:
		return
	var m: PackedByteArray = maps[g.me]
	img.set_data(Data.MAP_W, Data.MAP_H, false, Image.FORMAT_L8, m)
	tex.update(img)
	refresh_entities()
	_aggiorna_scena(m)


func refresh_entities() -> void:
	var g := Game.inst
	for u in g.units:
		u.visible = u.inside == null and (u.faction == g.me or is_visible_pos(u.position))
	for b in g.buildings:
		if b.faction != g.me:
			b.visible = is_explored(Data.cell_of(b.position)) or is_explored(b.cell)
			b.modulate = Color.WHITE if is_visible_cell(Data.cell_of(b.position)) else PENOMBRA


## Segna come già vista una zona per una fazione, senza tenerla sotto controllo.
func esplora(f: int, c: Vector2i, r: int) -> void:
	var m: PackedByteArray = maps[f]
	for y in range(maxi(0, c.y - r), mini(Data.MAP_H, c.y + r + 1)):
		for x in range(maxi(0, c.x - r), mini(Data.MAP_W, c.x + r + 1)):
			var i := y * Data.MAP_W + x
			if m[i] == UNSEEN and Vector2(x - c.x, y - c.y).length() <= r + 0.5:
				m[i] = EXPLORED
	maps[f] = m


## Alberi, rupi e luoghi: si aggiornano solo le caselle la cui vista è cambiata.
func aggiungi_scena(n: Node2D, c: Vector2i) -> void:
	var i := c.y * Data.MAP_W + c.x
	if not scena.has(i):
		scena[i] = []
	scena[i].append(n)
	if not disabled:
		n.visible = false


func _aggiorna_scena(m: PackedByteArray) -> void:
	if disabled:
		return
	for i in scena:
		if visto[i] == m[i]:
			continue
		var vivi: Array = scena[i].filter(func(n): return is_instance_valid(n))
		scena[i] = vivi
		for n in vivi:
			n.visible = m[i] != UNSEEN
			n.modulate = Color.WHITE if m[i] == VISIBLE else PENOMBRA
	visto = m.duplicate()


## Dopo una ripresa: ricava dalla mappa salvata i tratti visibili adesso.
func ricalcola() -> void:
	for f in maps.size():
		var m: PackedByteArray = maps[f]
		var tratti := PackedInt32Array()
		for i in m.size():
			if m[i] == VISIBLE:
				tratti.append(i)
				tratti.append(i + 1)
		chiari[f] = tratti
