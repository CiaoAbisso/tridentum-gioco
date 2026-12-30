class_name CasellaCodici
extends CanvasLayer
## La casella dove si scrivono i codici segreti. Finché è aperta i tasti del gioco non rispondono.

static var aperta := false

var riga: LineEdit
var esito: Label
var elenco: ScrollContainer
var _nata := 0


static func apri() -> void:
	var g := Game.inst
	if aperta or g.game_over or not g.cfg["started"]:
		return
	if Game.cfg.has("umani"):
		g.hud.show_message("Nelle partite online i codici non valgono.")
		return
	if not Game.replay.is_empty():
		g.hud.show_message("I codici non si possono usare mentre rivedi una partita.")
		return
	g.add_child(CasellaCodici.new())


func _exit_tree() -> void:
	aperta = false


func _ready() -> void:
	aperta = true
	layer = 30
	_nata = Time.get_ticks_msec()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.45)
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
	panel.add_child(vb)
	var t := Label.new()
	t.text = "Scrivi un codice e premi Invio"
	t.add_theme_font_size_override("font_size", 20)
	vb.add_child(t)
	riga = LineEdit.new()
	riga.placeholder_text = "Il tuo codice"
	riga.max_length = 40
	riga.custom_minimum_size = Vector2(560, 42)
	riga.add_theme_font_size_override("font_size", 20)
	riga.keep_editing_on_text_submit = true
	riga.text_submitted.connect(func(_t): conferma())
	riga.text_changed.connect(func(_t): esito.text = " ")
	vb.add_child(riga)
	esito = Label.new()
	esito.text = " "
	esito.add_theme_color_override("font_color", Color("ff9a6a"))
	vb.add_child(esito)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	vb.add_child(hb)
	for o in [["Conferma", conferma], ["Elenco dei codici", _mostra_elenco], ["Chiudi", queue_free]]:
		var b := Button.new()
		b.text = o[0]
		b.custom_minimum_size = Vector2(170, 36)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(o[1])
		hb.add_child(b)
	elenco = ScrollContainer.new()
	elenco.custom_minimum_size = Vector2(760, 380)
	elenco.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	elenco.visible = false
	vb.add_child(elenco)
	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	elenco.add_child(lista)
	for c in Trucchi.CODICI:
		var r := HBoxContainer.new()
		var b := Button.new()
		b.text = c
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(230, 30)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			riga.text = c
			riga.caret_column = c.length()
			riga.grab_focus())
		r.add_child(b)
		var l := Label.new()
		l.text = Trucchi.CODICI[c][1]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_font_size_override("font_size", 14)
		r.add_child(l)
		lista.add_child(r)
	riga.grab_focus.call_deferred()  # dopo: il tasto che ha aperto la casella non ci deve finire dentro


func _mostra_elenco() -> void:
	elenco.visible = not elenco.visible


func conferma() -> void:
	if riga.text.strip_edges() == "":
		return
	var c := Trucchi.riconosci(riga.text)
	if c == "":
		esito.text = "Questo codice non esiste. Controlla come l'hai scritto."
		riga.grab_focus()
		return
	Game.inst.issue({"k": "trucco", "c": c})
	if Game.inst.paused:
		Game.inst.hud.show_message("Codice accettato: parte appena togli la pausa con %s." % Keys.label("pausa"))
	queue_free()


func _input(ev: InputEvent) -> void:
	if not (ev is InputEventKey):
		return
	if ev.pressed and ev.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		queue_free()
	elif ev.echo and ev.unicode == 48 and Time.get_ticks_msec() - _nata < 900:
		get_viewport().set_input_as_handled()  # lo zero tenuto premuto un attimo di troppo


## Quello che la casella non ha usato si ferma qui: niente ordini di gioco mentre si scrive.
func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey:
		get_viewport().set_input_as_handled()
