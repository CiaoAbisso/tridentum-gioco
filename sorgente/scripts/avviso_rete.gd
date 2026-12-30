extends CanvasLayer
## Partite online: dice chi stiamo aspettando e permette di andare avanti senza chi è caduto.

var riquadro: PanelContainer
var testo: Label
var avanti: Button
var esci: Button


func _ready() -> void:
	layer = 12
	riquadro = PanelContainer.new()
	riquadro.add_theme_stylebox_override("panel", Game.inst.hud._panel_style(0.95))
	riquadro.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	riquadro.offset_top = 110
	riquadro.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(riquadro)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	riquadro.add_child(vb)
	testo = Label.new()
	testo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	testo.add_theme_font_size_override("font_size", 20)
	vb.add_child(testo)
	avanti = Button.new()
	avanti.text = "Continua senza: al suo posto gioca il computer"
	avanti.focus_mode = Control.FOCUS_NONE
	avanti.pressed.connect(func(): Rete.inst.togli(Rete.inst.si_puo_togliere()))
	vb.add_child(avanti)
	esci = Button.new()
	esci.text = "Torna al menu"
	esci.focus_mode = Control.FOCUS_NONE
	esci.pressed.connect(func(): Game.inst.hud.back_to_menu())
	vb.add_child(esci)
	riquadro.visible = false


func _process(_delta: float) -> void:
	if not Rete.in_gioco() or Game.inst.game_over:
		riquadro.visible = false
		return
	var r := Rete.inst
	var q := r.attesa()
	avanti.visible = false
	esci.visible = false
	if r.tolto:
		testo.text = "Il tuo collegamento è caduto troppo a lungo: gli altri sono andati avanti senza di te."
		esci.visible = true
	elif r.riallinea:
		testo.text = "Le due partite non combaciano: riallineo la tua. Bastano pochi secondi."
	elif q.is_empty() or q[0].is_empty():
		riquadro.visible = false
		return
	elif not r.collegata():
		testo.text = "Il collegamento a internet è caduto. Riprovo…"
		esci.visible = true
	else:
		testo.text = "Aspetto %s… (%d s)" % [" e ".join(q[0].map(func(s): return r.nomi[s])), int(q[1])]
		avanti.visible = not r.si_puo_togliere().is_empty() and r.capo() == r.posto
		esci.visible = q[1] > 12.0
	riquadro.visible = true
	riquadro.reset_size()
