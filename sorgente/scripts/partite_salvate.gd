class_name PartiteSalvate
extends CanvasLayer
## Elenco delle partite salvate: si riprendono o si eliminano.

var _righe: VBoxContainer


func _ready() -> void:
	layer = 31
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
	vb.add_theme_constant_override("separation", 10)
	vb.custom_minimum_size = Vector2(760, 0)
	panel.add_child(vb)
	var t := Label.new()
	t.text = "Partite salvate"
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", Color(0.95, 0.85, 0.6))
	vb.add_child(t)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(760, 460)
	vb.add_child(sc)
	_righe = VBoxContainer.new()
	_righe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_righe.add_theme_constant_override("separation", 6)
	sc.add_child(_righe)
	vb.add_child(_bottone("Chiudi", queue_free))
	_riempi()


func _riempi() -> void:
	for r in _righe.get_children():
		_righe.remove_child(r)
		r.queue_free()
	var l := Salvataggio.elenco()
	if l.is_empty():
		var v := Label.new()
		v.text = "Nessuna partita salvata. In partita premi %s, oppure usa il pulsante nella schermata di aiuto (%s)." % [Keys.label("salva"), Keys.label("aiuto")]
		_righe.add_child(v)
	for e in l:
		var hb := HBoxContainer.new()
		var d := Label.new()
		d.text = descrizione(e)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(d)
		hb.add_child(_bottone("Riprendi", riprendi.bind(e["nome"])))
		hb.add_child(_bottone("Elimina", func():
			Salvataggio.elimina(e["nome"])
			_riempi()))
		_righe.add_child(hb)


static func descrizione(e: Dictionary) -> String:
	var q: String = e["quando"]  # AAAA-MM-GGThh:mm:ss
	return "%s, minuto %d, %s · %s/%s alle %s%s" % [e["titolo"], e["minuto"], e["stagione"].to_lower(), q.substr(8, 2), q.substr(5, 2), q.substr(11, 5),
		" (automatico)" if e["nome"] == Salvataggio.AUTO else ""]


static func riprendi(nome: String) -> void:
	if Salvataggio.carica(nome):
		Game.inst.get_tree().reload_current_scene()
	else:
		Game.inst.hud.show_message("Questa partita non si apre: il file è rovinato o di una versione vecchia.")


func _bottone(testo: String, fn: Callable) -> Button:
	var b := Button.new()
	b.text = testo
	b.custom_minimum_size = Vector2(110, 34)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(fn)
	return b


func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		queue_free()
