class_name KeysPanel
extends CanvasLayer
## Elenco dei tasti: clic su un tasto, poi premi quello nuovo.

var waiting := ""
var note: Label
var btns := {}


static var aperto := false


func _exit_tree() -> void:
	aperto = false


func _ready() -> void:
	aperto = true
	layer = 30
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.6)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Game.inst.hud._panel_style(1.0))
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	_cursore(vb, "Trackpad e Magic Mouse", Keys.pan, func(v): Keys.pan = v)
	_cursore(vb, "Bordi dello schermo e frecce", Keys.vel_bordi, func(v): Keys.vel_bordi = v)
	_cursore(vb, "Zoom", Keys.zoom, func(v): Keys.zoom = v)
	for c in Sfx.CANALI:
		_cursore(vb, "Volume: " + c.to_lower(), Keys.volumi[c], func(v):
			Keys.volumi[c] = v
			Sfx.prepara_canali(), 0.0, 1.0)
	var cb := CheckBox.new()
	# il sì o no è scritto: da spenta, sul fondo scuro, la casella non si vede
	var testo := "La mappa scorre quando il puntatore tocca il bordo dello schermo: %s"
	cb.text = testo % ("sì" if Keys.bordi else "no")
	cb.button_pressed = Keys.bordi
	cb.focus_mode = Control.FOCUS_NONE
	cb.toggled.connect(func(si: bool):
		Keys.bordi = si
		cb.text = testo % ("sì" if si else "no")
		Keys._save())
	vb.add_child(cb)
	note = Label.new()
	note.text = "Clicca un tasto, poi premi quello nuovo. Esc annulla."
	vb.add_child(note)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 10)
	vb.add_child(grid)
	for a in Keys.defaults():
		var l := Label.new()
		l.text = Keys.title(a)
		l.add_theme_font_size_override("font_size", 13)
		grid.add_child(l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(90, 28)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_wait_for.bind(a))
		grid.add_child(b)
		btns[a] = b
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	for o in [["Ripristina", func(): Keys.reset(); _refresh()], ["Schermo intero / finestra", Game.cambia_schermo], ["Chiudi", queue_free]]:
		var b := Button.new()
		b.text = o[0]
		b.custom_minimum_size = Vector2(140, 34)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(o[1])
		hb.add_child(b)
	_refresh()


func _cursore(vb: Control, nome: String, valore: float, imposta: Callable, minimo := 0.2, massimo := 3.0) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = nome
	l.custom_minimum_size = Vector2(320, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = minimo
	s.max_value = massimo
	s.step = 0.1 if massimo > 1.0 else 0.05
	s.value = valore
	s.custom_minimum_size = Vector2(260, 24)
	s.focus_mode = Control.FOCUS_NONE
	var val := Label.new()
	val.text = "%d%%" % roundi(s.value * 100)
	s.value_changed.connect(func(v: float):
		imposta.call(v)
		val.text = "%d%%" % roundi(v * 100)
		Keys._save())
	row.add_child(s)
	row.add_child(val)
	vb.add_child(row)


func _refresh() -> void:
	for a in btns:
		btns[a].text = "…" if a == waiting else Keys.label(a)


func _wait_for(a: String) -> void:
	waiting = a
	note.text = "Premi il nuovo tasto per: %s" % Keys.title(a)
	_refresh()


func _input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	get_viewport().set_input_as_handled()
	if waiting == "":
		if ev.keycode == KEY_ESCAPE:
			queue_free()
		return
	if ev.keycode != KEY_ESCAPE:
		var bad := Keys.conflict(waiting, ev.keycode)
		if bad != "":
			note.text = "%s è già in uso: %s. Prova un altro tasto." % [Keys.key_name(ev.keycode), bad]
			return
		Keys.assign(waiting, ev.keycode)
	waiting = ""
	note.text = "Clicca un tasto, poi premi quello nuovo. Esc annulla."
	_refresh()
	Game.inst.hud.on_selection_changed()
