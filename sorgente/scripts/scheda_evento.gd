class_name SchedaEvento
extends PanelContainer
## La scheda che racconta un evento, in alto a sinistra: illustrazione, testo e scelte. La partita non si ferma.

const LARGA := 400.0
## titolo, testo, illustrazione, suono, pulsanti [scritta, comando]
const TESTI := {
	"peste": ["La peste", "Una casa del paese è stata colpita dal morbo. Chi abita stretto si ammala per primo. Chiudi le case, costruisci un lazzaretto, fai uscire una processione.",
		"peste", [["Chiudi le case infette", "chiudi_case"], ["Guarda", "vai"]]],
	"contagio": ["Il morbo arriva da fuori", "Qualcuno è tornato malato dalla strada. Il contagio passa da uomo a uomo: tieni lontani i malati e apri un lazzaretto.",
		"peste", [["Guarda", "vai"]]],
	"peste_finita": ["Il morbo è passato", "Le porte si riaprono e le campane tornano a suonare a festa. Morti: %d.", "peste_finita", []],
	"carestia": ["Carestia", "I granai sono vuoti e la neve è alta. I villici si indeboliscono, il malcontento e la paura crescono.", "carestia", []],
	"rivolta": ["Rivolta contadina", "«Omnia sunt communia!» In %d hanno lasciato i campi con forche e falci, e marciano sui tuoi granai. Puoi mandare i soldati, o ascoltarli. Senza il capo con la bandiera si disperdono.",
		"rivolta", [["Ascolta le richieste", "concedi"], ["Guarda", "vai"]]],
	"rivolta_sedata": ["La rivolta è finita", "I ribelli sono dispersi. Nei masi se ne parlerà a lungo, sottovoce.", "rivolta_sedata", []],
	"accordo": ["L'accordo", "Hai accolto gli articoli delle comunità. Le tasse sono tolte e gli uomini tornano ai campi.", "rivolta_sedata", []],
	"streghe": ["Voci di stregoneria", "Il raccolto è perduto, i bambini si ammalano, e il paese cerca un colpevole. Accusano due vicine di casa. Vogliono un processo: tocca a te decidere.",
		"streghe", [["Istruisci il processo", "processo"], ["Difendi le accusate", "grazia"]]],
	"processo": ["Il processo", "Le accusate confessano ciò che viene loro chiesto. Persone perdute: %d. Il paese è quieto e la chiesa è piena, ma ormai ognuno guarda il vicino con sospetto.\nIn Fiemme, fra il 1501 e il 1505, quattordici persone furono condannate a morte.", "processo", []],
	"grazia": ["La grazia", "Il frate parla in piazza e le accusate tornano a casa. Molti non te lo perdonano, ma la paura si scioglie.", "grazia", []],
}

var id := ""
var dati := {}
var resta := 0.0
var figura: TextureRect
var titolo: Label
var testo: Label
var fila: HBoxContainer
var conto: Label


func _ready() -> void:
	var sb := StyleBoxTexture.new()
	sb.texture = Plancia.icona("pergamena")
	sb.modulate_color = Plancia.CARTA[Plancia.tema()]
	sb.set_content_margin_all(14)
	add_theme_stylebox_override("panel", sb)
	position = Vector2(10, 54)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.custom_minimum_size = Vector2(LARGA, 0)
	add_child(vb)
	figura = TextureRect.new()
	figura.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	figura.stretch_mode = TextureRect.STRETCH_SCALE
	figura.custom_minimum_size = Vector2(LARGA, LARGA * 360.0 / 640.0)
	figura.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	vb.add_child(figura)
	titolo = _scritta(vb, 22, Plancia.INCHIOSTRO, "Caladea-Bold")
	testo = _scritta(vb, 16, Plancia.INCHIOSTRO_2, "Caladea-Regular")
	conto = _scritta(vb, 15, Plancia.ROSSO, "Caladea-Bold")
	fila = HBoxContainer.new()
	vb.add_child(fila)
	visible = false


func _scritta(vb: Container, dim: int, col: Color, font: String) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", load("res://arte/plancia/caratteri/%s.ttf" % font))
	l.add_theme_font_size_override("font_size", dim)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(LARGA, 0)
	vb.add_child(l)
	return l


func mostra(quale: String, d: Dictionary) -> void:
	# una scelta aperta non si copre con una notizia: quella arriva come messaggio
	if visible and id == "streghe" and Game.inst.eventi.stato[Game.inst.me]["scelta"] > 0.0 and quale != "processo" and quale != "grazia":
		Game.inst.hud.annuncia(TESTI[quale][0] + ".")
		return
	id = quale
	dati = d
	var t: Array = TESTI[id]
	figura.texture = Plancia.icona("ev_" + t[2])
	figura.visible = figura.texture != null
	titolo.text = t[0]
	testo.text = t[1]
	if "%d" in t[1]:
		testo.text = t[1] % int(d.values().filter(func(x): return x is int)[0])
	for b in fila.get_children():
		fila.remove_child(b)
		b.queue_free()
	for p in t[3]:
		_pulsante(p[0], p[1])
	if id != "streghe":
		_pulsante("Chiudi", "chiudi")
	resta = 22.0 if t[3].is_empty() else 40.0
	visible = true
	reset_size()
	Game.inst.hud.sfx.play({"peste": "ev_peste", "contagio": "ev_peste", "carestia": "ev_peste", "rivolta": "ev_rivolta", "streghe": "ev_streghe"}.get(id, "campana"))


func _pulsante(scritta: String, comando: String) -> void:
	var b := Button.new()
	b.text = scritta
	b.name = comando
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(_scelto.bind(comando))
	if comando == "processo":
		b.tooltip_text = "+150 fede e malcontento -30, ma perdi 2 villici e la paura mette radici."
	elif comando == "grazia":
		b.tooltip_text = "Costa %d fede e il malcontento sale di 15, ma la paura cala." % int(Data.GRAZIA_FEDE)
	elif comando == "concedi":
		b.tooltip_text = "Costa %d argento e toglie le tasse." % int(Data.CONCESSIONE["argento"])
	fila.add_child(b)


func _scelto(comando: String) -> void:
	var g := Game.inst
	match comando:
		"vai":
			g.center_on(dati["dove"])
			return
		"chiudi_case":
			g.issue({"k": "chiudi_case"})
		"concedi":
			g.issue({"k": "concedi"})
			if g.eventi.problema_concedi(g.me) != "":
				return
		"processo", "grazia":
			if comando == "grazia" and g.factions[g.me]["res"]["fede"] < Data.GRAZIA_FEDE:
				g.hud.show_message("Servono %d di fede per farti ascoltare." % int(Data.GRAZIA_FEDE))
				return
			g.issue({"k": "streghe", "c": comando})
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	var g := Game.inst
	if g.paused:
		return
	if id == "streghe":
		var s: float = g.eventi.stato[g.me]["scelta"]
		conto.text = "Il paese aspetta: %d secondi" % int(s)
		conto.visible = true
		if s <= 0.0:
			visible = false
		return
	conto.visible = false
	if not get_global_rect().has_point(get_global_mouse_position()):
		resta -= delta
	if resta <= 0.0:
		visible = false
