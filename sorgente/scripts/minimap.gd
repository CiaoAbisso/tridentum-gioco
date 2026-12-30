class_name Minimap
extends Control
## Minimappa: clic sinistro sposta la visuale, clic destro manda le unità.

var tex: ImageTexture
var redraw_t := 0.0
var carta: TextureRect
var nebbia: TextureRect


func _ready() -> void:
	custom_minimum_size = Vector2(188, 188)
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fondo := ColorRect.new()
	fondo.color = Color(0.79, 0.71, 0.54)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	carta = TextureRect.new()
	nebbia = TextureRect.new()
	nebbia.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for c in [fondo, carta, nebbia]:
		c.show_behind_parent = true
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	for c in [carta, nebbia]:
		c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE


func refresh_texture() -> void:
	tex = ImageTexture.create_from_image(Game.inst.minimap_image)
	carta.texture = tex


func _process(delta: float) -> void:
	redraw_t -= delta
	if redraw_t <= 0.0:
		redraw_t = 0.1
		queue_redraw()


## La mappa è più larga che alta: sta al centro del riquadro, senza deformarsi.
func _area() -> Rect2:
	var m := Vector2(Data.MAP_W, Data.MAP_H)
	var s := m * minf(size.x / m.x, size.y / m.y)
	return Rect2(((size - s) * 0.5).floor(), s)


func _world_scale() -> Vector2:
	return _area().size / (Vector2(Data.MAP_W, Data.MAP_H) * Data.TILE)


## Da un punto del riquadro a uno del mondo e viceversa.
func mondo(p: Vector2) -> Vector2:
	var m := Vector2(Data.MAP_W, Data.MAP_H) * Data.TILE
	return ((p - _area().position) / _world_scale()).clamp(Vector2.ZERO, m - Vector2.ONE)


func punto(w: Vector2) -> Vector2:
	return _area().position + w * _world_scale()


func _draw() -> void:
	var g := Game.inst
	if g == null:
		return
	if tex == null:
		refresh_texture()
	for c in [carta, nebbia]:
		c.position = _area().position
		c.size = _area().size
	if nebbia.texture != g.fog.tex:
		nebbia.texture = g.fog.tex
		nebbia.material = g.fog.material
	nebbia.visible = not g.fog.disabled
	draw_set_transform(_area().position)
	var k := _world_scale()
	for b in g.borghi:  # i borghi sono noti a tutti, come i luoghi storici
		var p: Vector2 = b.position * k
		draw_rect(Rect2(p - Vector2(3.5, 3.5), Vector2(7, 7)), Color.BLACK)
		draw_rect(Rect2(p - Vector2(2.5, 2.5), Vector2(5, 5)), Data.fazione(b.faction)["color"].lightened(0.2))
	for b in g.buildings:
		if b.faction != g.me and not b.visible:
			continue
		var r: Rect2 = b.rect()
		draw_rect(Rect2(r.position * k, r.size * k).grow(0.5), Data.fazione(b.faction)["color"].lightened(0.15))
	for l in g.luoghi:  # il luogo storico è noto a tutti: si vede sempre di chi è
		var p: Vector2 = l.position * k
		var forma := PackedVector2Array([p + Vector2(-5, 4), p + Vector2(-5, -5), p + Vector2(-2, -5), p + Vector2(-2, -2),
			p + Vector2(2, -2), p + Vector2(2, -5), p + Vector2(5, -5), p + Vector2(5, 4)])
		draw_colored_polygon(forma, Data.fazione(l.faction)["color"].lightened(0.2))
		forma.append(forma[0])
		draw_polyline(forma, Color.BLACK, 1.0)
	for u in g.units:
		if not u.visible:
			continue
		draw_rect(Rect2(u.position * k - Vector2(1.5, 1.5), Vector2(3, 3)), Data.fazione(u.faction)["color"].lightened(0.35))
	var since: float = g.game_time - g.alert_t
	if since < 6.0:
		draw_arc(g.alert_pos * k, 6.0 + fmod(since, 1.0) * 10.0, 0.0, TAU, 20, Color(1.0, 0.3, 0.2, 1.0 - fmod(since, 1.0)), 2.0)
	var vr: Rect2 = g.view_rect()
	var giro := PackedVector2Array()
	for q in [vr.position, Vector2(vr.end.x, vr.position.y), vr.end, Vector2(vr.position.x, vr.end.y), vr.position]:
		giro.append((Arte.INV * q) * k)
	draw_polyline(giro, Color(1, 1, 1, 0.9), 1.0)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.6, 0.5, 0.3), false, 2.0)


func _gui_input(ev: InputEvent) -> void:
	var g := Game.inst
	if ev is InputEventMouseButton and ev.pressed:
		var w: Vector2 = mondo(ev.position)
		if ev.button_index == MOUSE_BUTTON_LEFT or ev.button_index == MOUSE_BUTTON_RIGHT:
			# sul Mac il clic destro è anche Ctrl+clic
			g.minimap_command(w, ev.button_index == MOUSE_BUTTON_RIGHT or ev.ctrl_pressed, ev.shift_pressed)
		accept_event()
	elif ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) and not ev.ctrl_pressed and not g.attack_armed:
		g.visuale.scivola(g.centro(mondo(ev.position)))
		accept_event()
