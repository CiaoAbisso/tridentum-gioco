class_name Menu
extends CanvasLayer
## Menu iniziale: un altare a portelle intagliato. Scegliendo il popolo cambiano legno, smalti, stemmi e schede.
## Le misure qui sotto sono sul disegno di partenza (1920 x 1080): _qui() le porta sullo schermo,
## così le scritte restano nitide a ogni grandezza della finestra.

const SCHEDE := preload("res://scripts/schede_popoli.gd")
const PALCO := Vector2(1920, 1080)
const INCHIOSTRO := Color("2b1910")
const INCHIOSTRO_2 := Color("4c2f1b")
const ROSSO := Color("8d2416")
const CREMA := Color("f3e0b4")
const ORO := [Color("e9b54c"), Color("e9b54c"), Color("e9b54c"), Color("dfe3e4")]
const SMALTO := [Color("5b2f86"), Color("a3241b"), Color("23713a"), Color("2a68a8")]
const NICCHIE := [Vector2(230, 113), Vector2(490, 113), Vector2(1430, 113), Vector2(1690, 113)]

var _k := 1.0  # quanto è ingrandito il disegno
var _da := Vector2.ZERO  # dove comincia sullo schermo
var _p := 0  # popolo scelto
var _titoli: Font
var _testi: Font
var _grassetto: Font
var _muro: TextureRect
var _sfondo: TextureRect
var _sopra: Control  # tutto quello che si ridisegna a ogni scelta
var _online := false  # la stanza delle partite online è aperta
var _altre := false  # il foglio "Altre scelte" è aperto
var _mappe: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://mappe/scelte.json"))


func _ready() -> void:
	layer = 20
	_titoli = load("res://arte/menu/Almendra-Bold.ttf")
	_testi = load("res://arte/plancia/caratteri/Caladea-Regular.ttf")
	_grassetto = load("res://arte/plancia/caratteri/Caladea-Bold.ttf")
	var buio := ColorRect.new()
	buio.color = Color("0f0a07")
	buio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(buio)
	_muro = TextureRect.new()  # se lo schermo non è 16:9, attorno all'altare continua il muro
	_muro.texture = load("res://arte/menu/muro.jpg")
	_muro.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_muro.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_muro.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_muro.modulate = Color(0.42, 0.42, 0.42)
	_muro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_muro)
	_sopra = Control.new()
	add_child(_sopra)
	get_viewport().size_changed.connect(_disegna)
	_disegna()


func apri_online(si: bool) -> void:
	_online = si
	if not si and Rete.inst != null:
		Rete.inst.lascia()
	_disegna()


func _input(ev: InputEvent) -> void:
	if _online and ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		apri_online(false)
		return
	if _altre and ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		for c in Game.inst.get_children():  # prima si chiude quello che sta sopra
			if c is KeysPanel:
				return
		if get_children().any(func(c): return c is PartiteSalvate):
			return
		get_viewport().set_input_as_handled()
		_apri_altre(false)


# ---------------------------------------------------------------- disegno

func _disegna() -> void:
	var schermo := get_viewport().get_visible_rect().size
	_k = minf(schermo.x / PALCO.x, schermo.y / PALCO.y)
	_da = ((schermo - PALCO * _k) / 2.0).round()
	_p = Game.cfg["faction"]
	_cambia_sfondo()
	for c in _sopra.get_children():
		_sopra.remove_child(c)
		c.queue_free()
	_sfuma()
	_candela(Rect2(-120, 680, 340, 340))
	_candela(Rect2(1700, 680, 340, 340))
	_stemmi()
	var s: Dictionary = SCHEDE.POPOLI[_p]
	_immagine("res://arte/menu/figura_%d.png" % _p, Rect2(640, 307, 400, 400), null, true)
	_immagine("res://arte/menu/edificio_%d.png" % _p, Rect2(1000, 478, 230, 230), null, true)
	_scheda(s, Rect2(124, 308, 472, 414))
	_cruscotto(s, Rect2(1324, 310, 472, 412))
	_scelte()
	_angolo()
	if _altre:
		_foglio()
	if _online:
		Stanza.disegna(self)


func _qui(r: Rect2) -> Rect2:
	return Rect2(_da + r.position * _k, r.size * _k)


func _metti(c: Control, r: Rect2, dove: Control = null) -> Control:
	var q := _qui(r)
	(dove if dove else _sopra).add_child(c)
	c.position = q.position
	c.size = q.size
	return c


## Il legno nuovo appare sopra quello vecchio, in dissolvenza.
func _cambia_sfondo() -> void:
	var t: Texture2D = load("res://arte/menu/altare_%d.jpg" % _p)
	var q := _qui(Rect2(Vector2.ZERO, PALCO))
	if _sfondo and _sfondo.texture == t:
		_sfondo.position = q.position
		_sfondo.size = q.size
		return
	var vecchio := _sfondo
	_sfondo = _immagine("", Rect2(Vector2.ZERO, PALCO), self)
	_sfondo.texture = t
	_sfondo.stretch_mode = TextureRect.STRETCH_SCALE
	move_child(_sfondo, _sopra.get_index())
	if vecchio:
		_sfondo.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_sfondo, "modulate:a", 1.0, 0.35)
		tw.tween_callback(vecchio.queue_free)


## Dove finisce il disegno e comincia il muro, un'ombra nasconde la giunta.
func _sfuma() -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0, 0, 0, 0.6), Color(0, 0, 0, 0)])
	var lati: Array = []
	if _da.y > 2:
		lati = [[Rect2(0, 0, PALCO.x, 70), Vector2(0, 0), Vector2(0, 1)], [Rect2(0, PALCO.y - 70, PALCO.x, 70), Vector2(0, 1), Vector2(0, 0)]]
	elif _da.x > 2:
		lati = [[Rect2(0, 0, 70, PALCO.y), Vector2(0, 0), Vector2(1, 0)], [Rect2(PALCO.x - 70, 0, 70, PALCO.y), Vector2(1, 0), Vector2(0, 0)]]
	for l in lati:
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill_from = l[1]
		t.fill_to = l[2]
		var i := _immagine("", l[0])
		i.texture = t
		i.stretch_mode = TextureRect.STRETCH_SCALE


func _immagine(file: String, r: Rect2, dove: Node = null, puntini := false) -> TextureRect:
	var i := TextureRect.new()
	if file != "":
		i.texture = load(file)
	i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	i.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if puntini else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var q := _qui(r)
	(dove if dove else _sopra).add_child(i)
	i.position = q.position
	i.size = q.size
	return i


func _candela(r: Rect2) -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.4, 0.68])
	g.colors = PackedColorArray([Color(1, 0.7, 0.29, 0.4), Color(1, 0.54, 0.16, 0.13), Color(1, 0.5, 0.1, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	var i := _immagine("", r)
	i.texture = t
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	i.material = m
	var tw := i.create_tween().set_loops()
	for a in [0.75, 1.0, 0.82, 0.96]:
		tw.tween_property(i, "modulate:a", a, randf_range(0.5, 0.9)).set_trans(Tween.TRANS_SINE)


# ---------------------------------------------------------------- scritte

func _scritta(testo: String, r: Rect2, corpo: float, colore: Color, font: Font, al := HORIZONTAL_ALIGNMENT_CENTER, ombra := true, dove: Control = null) -> Label:
	var l := Label.new()
	l.horizontal_alignment = al
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", maxi(1, roundi(corpo * _k)))
	l.add_theme_color_override("font_color", colore)
	l.add_theme_constant_override("line_spacing", 0)
	if ombra:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", maxi(1, roundi(2 * _k)))
	_metti(l, r, dove)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # dopo la misura: a larghezza zero andrebbe a capo a ogni lettera
	l.text = testo
	return l


func _alta(testo: String, larga: float, corpo: float, font: Font) -> float:
	return font.get_multiline_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, larga * _k, maxi(1, roundi(corpo * _k))).y / _k


## Scrive i pezzi uno sotto l'altro, rimpicciolendo il testo finché stanno nel riquadro.
## Un pezzo è [testo, grandezza, colore, font, allineamento, spazio sopra].
func _colonna(pezzi: Array, r: Rect2) -> void:
	var m := 1.0
	while m > 0.7:
		var h := 0.0
		for q in pezzi:
			h += _alta(q[0], r.size.x, q[1] * m, q[3]) + q[5] * m
		if h <= r.size.y:
			break
		m -= 0.02
	var y := r.position.y
	for q in pezzi:
		var alta := _alta(q[0], r.size.x, q[1] * m, q[3])
		y += q[5] * m
		_scritta(q[0], Rect2(r.position.x, y, r.size.x, alta), q[1] * m, q[2], q[3], q[4], false)
		y += alta


func _scheda(s: Dictionary, r: Rect2) -> void:
	var c := HORIZONTAL_ALIGNMENT_CENTER
	var sx := HORIZONTAL_ALIGNMENT_LEFT
	var nome: String = Data.FACTIONS[_p]["name"]
	var titolo := minf(37, 100 * (r.size.x - 24) / _titoli.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x)  # su una riga sola
	_colonna([
		[nome, titolo, ROSSO, _titoli, c, 0],
		[s["storia"], 23, INCHIOSTRO_2, _testi, c, 2],
		["Come si gioca", 27, ROSSO, _titoli, sx, 6],
		[s["come"], 23, INCHIOSTRO, _testi, sx, 0],
		["Primi minuti", 27, ROSSO, _titoli, sx, 6],
		[s["inizio"], 23, INCHIOSTRO, _testi, sx, 0],
	], r)


func _cruscotto(s: Dictionary, r: Rect2) -> void:
	var y := r.position.y
	var sx := HORIZONTAL_ALIGNMENT_LEFT
	for i in SCHEDE.VOCI.size():
		var q: Array = s["punti"][i]
		_scritta(SCHEDE.VOCI[i], Rect2(r.position.x, y, 116, 38), 23, INCHIOSTRO, _grassetto, sx, false)
		var g := Gemme.new()
		g.quante = q[0]
		g.colore = SMALTO[_p]
		_metti(g, Rect2(r.position.x + 116, y + 10, 110, 18))
		if q[1] != "":
			_scritta(q[1], Rect2(r.position.x + 234, y, r.size.x - 230, 38), 20, INCHIOSTRO_2, _testi, sx, false)
		y += 41
	for i in 3:
		var x := r.position.x + 10 + i * 156.0
		var cornice := Panel.new()
		var st := StyleBoxFlat.new()
		st.bg_color = SMALTO[_p].darkened(0.15)
		st.border_color = ORO[_p]
		st.set_border_width_all(maxi(1, roundi(3 * _k)))
		st.shadow_color = Color(0.2, 0.1, 0.03, 0.8)
		st.shadow_size = maxi(1, roundi(3 * _k))
		cornice.add_theme_stylebox_override("panel", st)
		cornice.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_metti(cornice, Rect2(x + 33, y + 6, 74, 74))
		_immagine("res://arte/plancia/i_%s_%d.png" % [s["unici"][i][0], _p], Rect2(x + 36, y + 9, 68, 68))
		_scritta(s["unici"][i][1], Rect2(x, y + 82, 140, 26), 21, INCHIOSTRO, _testi, HORIZONTAL_ALIGNMENT_CENTER, false)
	y += 110
	_colonna([
		["Punto debole", 26, ROSSO, _titoli, sx, 0],
		[s["debole"], 21.5, INCHIOSTRO, _testi, sx, 0],
	], Rect2(r.position.x, y, r.size.x, r.end.y - y))


# ---------------------------------------------------------------- scelte

func _stemmi() -> void:
	for i in NICCHIE.size():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = Data.FACTIONS[i]["name"]
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var scelto := i == _p
		for stato in ["normal", "hover", "pressed"]:
			var st := StyleBoxFlat.new()
			st.set_corner_radius_all(roundi(6 * _k))
			st.corner_radius_top_left = roundi(70 * _k)
			st.corner_radius_top_right = roundi(70 * _k)
			if scelto:
				st.draw_center = false
				st.border_color = ORO[_p]
				st.set_border_width_all(maxi(2, roundi(4 * _k)))
				st.shadow_color = Color(1, 0.78, 0.35, 0.5)
				st.shadow_size = roundi(20 * _k)
			else:
				st.bg_color = Color(0.04, 0.02, 0.01, 0.5 if stato == "normal" else 0.15)
			b.add_theme_stylebox_override(stato, st)
		b.pressed.connect(_scegli.bind("faction", i))
		_metti(b, Rect2(NICCHIE[i] - Vector2(73, 67), Vector2(146, 134)))
		_scritta(Data.FACTIONS[i]["short"], Rect2(NICCHIE[i].x - 100, NICCHIE[i].y + 70, 200, 30), 23, ORO[_p] if scelto else CREMA, _titoli)


## Nei due angoli in alto, fuori dall'altare: uscita e finestra, sempre in vista.
func _angolo() -> void:
	var da := -_da / _k
	var fino := (get_viewport().get_visible_rect().size.x - _da.x) / _k
	_tasto("Esci", Rect2(da.x + 10, da.y + 10, 116, 56), func(): Game.inst.esci(), false, 20)
	_tasto("Riduci a\nfinestra" if Game.a_schermo_intero() else "Schermo\nintero", Rect2(fino - 126, da.y + 10, 116, 56),
		Game.cambia_schermo, false, 19).tooltip_text = "Tasto: %s" % Keys.label("schermo")


func _scelte() -> void:
	var qui := Mappa.richiesta(Game.cfg)
	_scelta_mappa(qui)
	# misura
	_scritta("Misura", Rect2(684, 824, 240, 32), 28, ORO[_p], _titoli)
	if qui[0] == "trentino":
		_scritta("Il Trentino intero ha una misura sola: la più grande.", Rect2(684, 862, 240, 164), 23, CREMA, _testi)
	else:
		_pila(Rect2(684, 862, 240, 164), "misura", Mappa.MISURE.keys().map(func(k): return [Mappa.MISURE[k], k]))
	# avversari
	_scritta("Avversari", Rect2(988, 824, 240, 32), 28, ORO[_p], _titoli)
	_fila(Rect2(988, 862, 240, 50), "avversari", [["1", 1], ["2", 2], ["3", 3]])
	_scritta("guidati dal computer" if int(Game.cfg["avversari"]) == 1 else "tutti contro tutti", Rect2(978, 914, 260, 30), 20.5, CREMA, _testi)
	_tasto("Altre scelte", Rect2(988, 974, 240, 48), _apri_altre.bind(true))
	# difficoltà
	_scritta("Difficoltà", Rect2(1278, 824, 192, 32), 28, ORO[_p], _titoli)
	_pila(Rect2(1288, 862, 172, 164), "diff", Data.DIFFICULTY.keys().map(func(d): return [Data.DIFFICULTY[d]["name"], d]))
	# si comincia
	_link("Gioca", Rect2(1520, 820, 220, 84), 56, _titoli, Color("ffeec0"), _gioca)
	_link("Online con amici", Rect2(1510, 908, 240, 46), 28, _titoli, Color("ffeec0"), apri_online.bind(true))
	var salvate := Salvataggio.elenco()
	if salvate.is_empty():
		_link("Con la guida", Rect2(1530, 962, 200, 44), 23, _testi, CREMA, _con_guida)
	else:
		_link("Riprendi l’ultima", Rect2(1530, 962, 200, 44), 23, _testi, CREMA,
			func(): PartiteSalvate.riprendi(salvate[0]["nome"])).tooltip_text = PartiteSalvate.descrizione(salvate[0])


func _scelta_mappa(qui: Array) -> void:
	var ids: Array = Mappa.ELENCO.keys()
	var m := ids.find(qui[0])
	_tasto("‹", Rect2(172, 826, 54, 46), _scegli.bind("mappa", ids[posmod(m - 1, ids.size())]), false, 30).tooltip_text = "Mappa precedente"
	_tasto("›", Rect2(574, 826, 54, 46), _scegli.bind("mappa", ids[posmod(m + 1, ids.size())]), false, 30).tooltip_text = "Mappa seguente"
	_scritta(Mappa.ELENCO[qui[0]]["nome"], Rect2(230, 826, 340, 46), 32, ORO[_p], _titoli)
	var cornice := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color("d8c79f")
	st.border_color = ORO[_p]
	st.set_border_width_all(maxi(1, roundi(2 * _k)))
	cornice.add_theme_stylebox_override("panel", st)
	_metti(cornice, Rect2(172, 880, 268, 144))
	var foto := _immagine("res://arte/menu/mappa_%s.png" % qui[0], Rect2(175, 883, 262, 138))  # le disegna officina/anteprime.py
	foto.draw.connect(_segna_ritaglio.bind(foto, qui))
	_colonna([[Mappa.ELENCO[qui[0]]["desc"], 21, CREMA, _testi, HORIZONTAL_ALIGNMENT_LEFT, 0]], Rect2(452, 878, 178, 148))


## Sul dipinto della valle intera, il rombo della misura scelta.
func _segna_ritaglio(foto: TextureRect, qui: Array) -> void:
	if qui[0] == "trentino":
		return
	var s: Dictionary = _mappe[qui[0]]
	var o := Vector2(int(s["alto"]) * 32 + 96, Terra.ALTO)
	var t := Vector2(1792, 896)  # quanto è grande il dipinto intero delle valli
	var k := minf(foto.size.x / t.x, foto.size.y / t.y)
	var da := (foto.size - t * k) * 0.5
	var m: Array = s["misure"][qui[1]]["r"]
	var p := PackedVector2Array()
	for c in [Vector2(m[0], m[1]), Vector2(m[0] + m[2], m[1]), Vector2(m[0] + m[2], m[1] + m[3]), Vector2(m[0], m[1] + m[3]), Vector2(m[0], m[1])]:
		p.append(da + (Arte.iso(c * Data.TILE) + o) / Terra.INSIEME * k)
	foto.draw_polyline(p, Color(0.1, 0.05, 0.03), maxf(3.0, 5 * _k), true)
	foto.draw_polyline(p, Color(1, 0.86, 0.42), maxf(1.5, 2.6 * _k), true)


func _pila(r: Rect2, chiave: String, voci: Array) -> void:
	var alto := (r.size.y - 8 * (voci.size() - 1)) / voci.size()
	for i in voci.size():
		_tasto(voci[i][0], Rect2(r.position.x, r.position.y + i * (alto + 8), r.size.x, alto), _scegli.bind(chiave, voci[i][1]), Game.cfg.get(chiave) == voci[i][1])


func _fila(r: Rect2, chiave: String, voci: Array, dove: Control = null) -> void:
	var largo := (r.size.x - 8 * (voci.size() - 1)) / voci.size()
	for i in voci.size():
		_tasto(voci[i][0], Rect2(r.position.x + i * (largo + 8), r.position.y, largo, r.size.y), _scegli.bind(chiave, voci[i][1]), Game.cfg.get(chiave) == voci[i][1], 24, dove)


func _tasto(testo: String, r: Rect2, fn: Callable, scelto := false, corpo := 24.0, dove: Control = null) -> Button:
	var b := Button.new()
	b.text = testo
	b.focus_mode = Control.FOCUS_NONE
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_vesti(b, scelto)
	b.add_theme_font_override("font", _grassetto if scelto else _testi)
	b.add_theme_font_size_override("font_size", roundi(corpo * _k))
	b.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	b.pressed.connect(fn)
	_metti(b, r, dove)
	return b


## Legno, oppure smalto col colore del popolo se la voce è scelta.
func _vesti(b: Button, scelto: bool) -> void:
	var t: Texture2D = load("res://arte/menu/%s.png" % ("scelto_%d" % _p if scelto else ("tasto_3" if _p == 3 else "tasto")))
	for stato in ["normal", "hover", "pressed"]:
		var st := StyleBoxTexture.new()
		st.texture = t
		st.set_texture_margin_all(8)
		st.modulate_color = {"normal": Color.WHITE, "hover": Color(1.2, 1.2, 1.2), "pressed": Color(0.8, 0.8, 0.8)}[stato]
		b.add_theme_stylebox_override(stato, st)
		if stato == "normal":
			b.add_theme_stylebox_override("disabled", st)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(c, CREMA)


func _link(testo: String, r: Rect2, corpo: float, font: Font, colore: Color, fn: Callable) -> Button:
	var b := Button.new()
	b.text = testo
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for stato in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(stato, StyleBoxEmpty.new())
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", roundi(corpo * _k))
	b.add_theme_color_override("font_color", colore)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", ORO[_p])
	b.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("shadow_offset_x", 0)
	b.add_theme_constant_override("shadow_offset_y", maxi(1, roundi(3 * _k)))
	b.pressed.connect(fn)
	_metti(b, r)
	return b


func _scegli(chiave: String, valore: Variant) -> void:
	Game.cfg[chiave] = valore
	var qui := Mappa.richiesta(Game.cfg)
	if not Game.cfg["luogo"] in _mappe[qui[0]]["misure"][qui[1]]["luoghi"]:
		Game.cfg["luogo"] = "caso"  # cambiando mappa, il luogo scelto può non esserci più
	_disegna()


# ---------------------------------------------------------------- altre scelte

func _apri_altre(si: bool) -> void:
	_altre = si
	_disegna()


## Un foglio di pergamena con le scelte meno usate.
func _foglio() -> void:
	var velo := ColorRect.new()
	velo.color = Color(0, 0, 0, 0.6)
	velo.size = get_viewport().get_visible_rect().size
	velo.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			_apri_altre(false))
	_sopra.add_child(velo)
	var cornice := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color("4b2b14")
	st.border_color = ORO[_p]
	st.set_border_width_all(maxi(1, roundi(4 * _k)))
	st.shadow_color = Color(0, 0, 0, 0.7)
	st.shadow_size = roundi(40 * _k)
	cornice.add_theme_stylebox_override("panel", st)
	_metti(cornice, Rect2(396, 112, 1128, 798))
	_immagine("res://arte/menu/pergamena.jpg", Rect2(410, 126, 1100, 770)).stretch_mode = TextureRect.STRETCH_SCALE
	_scritta("Altre scelte", Rect2(470, 142, 980, 60), 42, ROSSO, _titoli, HORIZONTAL_ALIGNMENT_CENTER, false)
	var y := 222.0
	var popoli: Array = [["A caso", -1]]
	for p in SCHEDE.POPOLI.size():
		popoli.append([Data.FACTIONS[p]["short"], p])
	y = _voce(y, "Contro" if int(Game.cfg["avversari"]) == 1 else "Primo rivale", "rivale", popoli)
	if int(Game.cfg["rivale"]) == _p:
		_scritta("È lo stesso popolo scelto da te: sarà uno a caso.", Rect2(700, y - 10, 750, 28), 20, ROSSO, _testi, HORIZONTAL_ALIGNMENT_LEFT, false)
		y += 22
	y = _voce(y, "Si parte in", "season", [["Primavera", 0], ["Estate", 1], ["Autunno", 2]])
	y = _voce(y, "Vittoria", "win", Data.VITTORIE.keys().map(func(v): return [Data.VITTORIE[v], v]))
	_tendina(y)
	y += 68
	y = _voce(y, "Eventi oscuri", "eventi", [["Peste, rivolte e processi", true], ["Spenti", false]])
	_scritta("Ogni stagione dura 10 minuti: l’inverno arriva al minuto 30 partendo in primavera, al 20 in estate, al 10 in autunno. Gli alberi abbattuti non ricrescono; i borghi conquistati pagano cibo o argento. Si vince conquistando gli avversari e, se vuoi, anche in altri modi: tenere il luogo storico per %d minuti, o costruire il Duomo e difenderlo per %d." % [
		int(Data.TENUTA_LUOGO / 60.0), int(Data.TENUTA_DUOMO / 60.0)], Rect2(470, y, 980, 104), 20.5, INCHIOSTRO_2, _testi, HORIZONTAL_ALIGNMENT_LEFT, false)
	y += 108
	var altro: Array = [["Partite salvate", func(): add_child(PartiteSalvate.new())], ["Gioca con la guida", _con_guida]]
	if FileAccess.file_exists(Game.REPLAY_FILE):
		altro.append(["Rivedi l’ultima partita", func():
			if Game.load_replay():
				get_tree().reload_current_scene()])
	altro.append(["Opzioni e tasti", func(): Game.inst.hud.open_keys()])
	var largo := (980.0 - 10 * (altro.size() - 1)) / altro.size()
	for i in altro.size():
		_tasto(altro[i][0], Rect2(470 + i * (largo + 10), y, largo, 54), altro[i][1], false, 22)
	_tasto("Torna al menu", Rect2(800, y + 76, 320, 58), _apri_altre.bind(false), true)


func _voce(y: float, titolo: String, chiave: String, voci: Array) -> float:
	_scritta(titolo, Rect2(470, y, 220, 54), 26, INCHIOSTRO, _grassetto, HORIZONTAL_ALIGNMENT_LEFT, false)
	_fila(Rect2(700, y, 750, 54), chiave, voci)
	return y + 68


## Quale luogo storico: di norma a caso, oppure scelto.
func _tendina(y: float) -> void:
	_scritta("Luogo storico", Rect2(470, y, 220, 54), 26, INCHIOSTRO, _grassetto, HORIZONTAL_ALIGNMENT_LEFT, false)
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_vesti(o, false)
	o.add_theme_font_override("font", _testi)
	o.add_theme_font_size_override("font_size", roundi(24 * _k))
	o.alignment = HORIZONTAL_ALIGNMENT_CENTER
	# solo i luoghi che stanno davvero sulla mappa e nella misura scelte
	var qui := Mappa.richiesta(Game.cfg)
	var s: Dictionary = _mappe[qui[0]]
	var ids: Array = ["caso"] + s["misure"][qui[1]]["luoghi"]
	for id in ids:
		o.add_item("A caso, diverso ogni partita" if id == "caso" else s["alias"].get(id, Data.LUOGHI[id]["name"]))
	o.selected = ids.find(Game.cfg.get("luogo", "caso"))
	o.get_popup().add_theme_font_override("font", _testi)
	o.get_popup().add_theme_font_size_override("font_size", roundi(24 * _k))
	o.item_selected.connect(func(i: int): Game.cfg["luogo"] = ids[i])
	_metti(o, Rect2(700, y, 750, 54))


# ---------------------------------------------------------------- si comincia

func _gioca() -> void:
	Game.replay = {}
	Game.cfg["started"] = true
	Game.cfg["partita"] = randi() % 1000000
	get_tree().reload_current_scene()


func _con_guida() -> void:
	Game.vuole_guida = true
	Game.cfg["diff"] = "facile"
	_gioca()


## Cinque losanghe di smalto: quelle piene sono i punti.
class Gemme extends Control:
	var quante := 3
	var colore := Color.WHITE

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var passo := size.x / 5.0
		var h := size.y / 2.0
		for i in 5:
			var c := Vector2((i + 0.5) * passo, h)
			var a := [c + Vector2(0, -h), c + Vector2(passo * 0.46, 0), c + Vector2(0, h), c + Vector2(-passo * 0.46, 0)]
			if i < quante:
				draw_colored_polygon(PackedVector2Array(a), colore)
				draw_colored_polygon(PackedVector2Array([a[0], a[1], a[3]]), Color(1, 1, 1, 0.22))
			draw_polyline(PackedVector2Array(a + [a[0]]), Color("4a2a14"), maxf(1.0, size.y * 0.09), true)
