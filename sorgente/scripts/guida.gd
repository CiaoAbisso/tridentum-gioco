class_name Guida
extends PanelContainer
## Primi passi: una cosa alla volta, nella partita vera. Ogni passo si spunta da solo quando lo fai.
## Guarda la partita e non la tocca mai.

const LARGA := 400.0

var passo := 0
var _fatto := 0.0  # secondi di spunta prima del passo dopo
var _inizio := Vector2.ZERO
var _conta := 0
var numero: Label
var titolo: Label
var testo: Label
var avanti: Button


func _ready() -> void:
	name = "Guida"
	var sb := StyleBoxTexture.new()
	sb.texture = Plancia.icona("pergamena")
	sb.modulate_color = Plancia.CARTA[Plancia.tema()]
	sb.set_content_margin_all(16)
	add_theme_stylebox_override("panel", sb)
	position = Vector2(10, 54)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	add_child(vb)
	numero = _scritta(vb, 14, Plancia.INCHIOSTRO_2, "Caladea-Regular")
	titolo = _scritta(vb, 22, Plancia.INCHIOSTRO, "Caladea-Bold")
	testo = _scritta(vb, 17, Plancia.INCHIOSTRO_2, "Caladea-Regular")
	var fila := HBoxContainer.new()
	vb.add_child(fila)
	avanti = _bottone(fila, "Salta questo passo", func(): _vai(passo + 1))
	_bottone(fila, "Chiudi la guida", chiudi)
	_vai(0)


func _scritta(vb: Container, dim: int, col: Color, font: String) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", load("res://arte/plancia/caratteri/%s.ttf" % font))
	l.add_theme_font_size_override("font_size", dim)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(LARGA, 0)
	vb.add_child(l)
	return l


func _bottone(fila: Container, scritta: String, fn: Callable) -> Button:
	var b := Button.new()
	b.text = scritta
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(fn)
	fila.add_child(b)
	return b


## Titolo, spiegazione e quando è fatto. I tasti sono quelli scelti da chi gioca.
func passi() -> Array:
	var g := Game.inst
	var miei: Array = g.units.filter(func(u): return u.faction == g.me)
	var villici: Array = miei.filter(func(u): return u.type_id == "villico")
	return [
		["Muovi la mappa", "Scorri con due dita sul trackpad, oppure porta il puntatore al bordo dello schermo. Con il pizzico o la rotella ti avvicini.",
			func(): return g.visuale.posto.distance_to(_inizio) > 160.0],
		["Scegli un villico", "Clicca su uno dei tuoi villici, quelli con il cappello di paglia. Se trascini un rettangolo ne prendi più di uno. %s ti riporta al municipio." % Keys.label("municipio"),
			func(): return not g.sel_own_workers().is_empty()],
		["Mandalo a lavorare", "Con il villico scelto, fai clic destro su un cespuglio di bacche o su un albero. Sul Mac il clic destro è un tocco con due dita. Porterà da solo quello che raccoglie al municipio.",
			func(): return villici.any(func(u): return u.state in [Unit.S.GATHER, Unit.S.RETURN])],
		["Addestra un villico", "Premi %s per scegliere il municipio, poi %s. Più villici hai, più in fretta cresce il paese. Tieni sempre d'occhio il cibo." % [Keys.label("municipio"), Data.TRAIN_KEYS[0]],
			func(): return g.buildings.any(func(b): return b.faction == g.me and b.type_id == "municipio" and "villico" in b.queue) or villici.size() > _conta],
		["Costruisci una casa", "Scegli un villico, premi %s e clicca su un prato libero. Ogni casa dà posto a %d persone: senza case il paese non cresce." % [Keys.label("build:casa"), int(Data.BUILDINGS["casa"]["pop"])],
			func(): return g.buildings.any(func(b): return b.faction == g.me and b.type_id == "casa")],
		["Magazzino e mulino", "Costruisci un magazzino (%s) vicino agli alberi e un mulino (%s) vicino alle bacche: i villici faranno meno strada." % [Keys.label("build:magazzino"), Keys.label("build:mulino")],
			func(): return ["magazzino", "mulino"].all(func(t): return g.buildings.any(func(b): return b.faction == g.me and b.type_id == t))],
		["Prepara la difesa", "Costruisci una caserma (%s) e addestra un soldato. I primi nemici arrivano di solito dopo il nono minuto." % Keys.label("build:caserma"),
			func(): return miei.any(func(u): return u.is_military() and u.type_id != "esploratore")],
		["Avanza d'era", "Con %d di cibo, magazzino, mulino e caserma, scegli il municipio e premi %s. L'Età dei Castelli apre chiesa, arcieri, cavalleria e mura." % [int(Data.AGE_UP[2]["cost"]["cibo"]), Keys.label("age")],
			func(): return g.age(g.me) >= 2 or g.factions[g.me]["aging"]],
		["Adesso tocca a te", "Prima dell'inverno fai scorte: i campi si fermano sotto la neve. Sulla minimappa è segnato il luogo storico, difeso ma conquistabile.\n%s mostra tutti i comandi, %s salva la partita, %s la mette in pausa." % [Keys.label("aiuto"), Keys.label("salva"), Keys.label("pausa")],
			func(): return false],
	]


func _vai(n: int) -> void:
	var g := Game.inst
	var p := passi()
	if n >= p.size():
		chiudi()
		return
	passo = n
	_fatto = 0.0
	_inizio = g.visuale.posto
	_conta = g.units.filter(func(u): return u.faction == g.me and u.type_id == "villico").size()
	numero.text = "Guida, passo %d di %d" % [n + 1, p.size()]
	titolo.text = p[n][0]
	titolo.add_theme_color_override("font_color", Plancia.INCHIOSTRO)
	testo.text = p[n][1]
	avanti.visible = n < p.size() - 1
	reset_size()


func chiudi() -> void:
	Keys.guida_vista = true
	Keys._save()
	queue_free()


func _process(delta: float) -> void:
	var g := Game.inst
	visible = not g.hud.schede.visible and not g.hud.help.visible and not g.game_over  # le notizie hanno la precedenza
	if g.paused:
		return
	if _fatto > 0.0:
		_fatto -= delta
		if _fatto <= 0.0:
			_vai(passo + 1)
	elif passi()[passo][2].call():
		_fatto = 1.2
		titolo.text = "✓ " + titolo.text
		titolo.add_theme_color_override("font_color", Color(0.16, 0.42, 0.16))
