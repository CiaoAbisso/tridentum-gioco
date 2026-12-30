class_name Stanza
extends RefCounted
## Il foglio "Online con amici" del menu: si crea una stanza, si passa il codice agli amici, si comincia.

const S := HORIZONTAL_ALIGNMENT_LEFT
const C := HORIZONTAL_ALIGNMENT_CENTER
const FILE := "user://online.cfg"

static var nome := ""
static var _scritto := ""  # il codice che si sta scrivendo


static func disegna(m: Menu) -> void:
	if nome == "":
		var f := ConfigFile.new()
		if f.load(FILE) == OK:
			nome = f.get_value("online", "nome", "")
	var velo := ColorRect.new()
	velo.color = Color(0, 0, 0, 0.6)
	velo.size = m.get_viewport().get_visible_rect().size
	m._sopra.add_child(velo)
	var cornice := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color("4b2b14")
	st.border_color = Menu.ORO[m._p]
	st.set_border_width_all(maxi(1, roundi(4 * m._k)))
	st.shadow_color = Color(0, 0, 0, 0.7)
	st.shadow_size = roundi(40 * m._k)
	cornice.add_theme_stylebox_override("panel", st)
	m._metti(cornice, Rect2(396, 72, 1128, 936))
	m._immagine("res://arte/menu/pergamena.jpg", Rect2(410, 86, 1100, 908)).stretch_mode = TextureRect.STRETCH_SCALE
	m._scritta("Online con amici", Rect2(470, 100, 980, 60), 42, Menu.ROSSO, m._titoli, C, false)
	if Rete.inst == null or Rete.inst.fase != Rete.F.STANZA:
		_ingresso(m)
	else:
		if not Rete.inst.cambiata.is_connected(m._disegna):
			Rete.inst.cambiata.connect(m._disegna)
		_dentro(m)


static func _casella(m: Menu, r: Rect2, testo: String, vuoto: String, corpo: float, lungo: int, fn: Callable) -> LineEdit:
	var e := LineEdit.new()
	e.text = testo
	e.placeholder_text = vuoto
	e.max_length = lungo
	e.alignment = C
	e.add_theme_font_override("font", m._grassetto)
	e.add_theme_font_size_override("font_size", roundi(corpo * m._k))
	var st := StyleBoxFlat.new()
	st.bg_color = Color("fff4d6")
	st.border_color = Menu.INCHIOSTRO_2
	st.set_border_width_all(maxi(1, roundi(2 * m._k)))
	for k in ["normal", "focus"]:
		e.add_theme_stylebox_override(k, st)
	e.add_theme_color_override("font_color", Menu.INCHIOSTRO)
	e.add_theme_color_override("font_placeholder_color", Color(Menu.INCHIOSTRO_2, 0.5))
	e.add_theme_color_override("caret_color", Menu.ROSSO)
	e.text_changed.connect(fn)
	m._metti(e, r)
	return e


static func _ingresso(m: Menu) -> void:
	m._scritta("Il tuo nome", Rect2(560, 186, 800, 40), 28, Menu.INCHIOSTRO, m._grassetto, C, false)
	_casella(m, Rect2(760, 232, 400, 58), nome, "Scrivi il tuo nome", 28, 14, func(t): nome = t)
	m._scritta("Inviti tu?", Rect2(470, 340, 460, 50), 34, Menu.ROSSO, m._titoli, C, false)
	m._scritta("Crea la partita: compare un codice di sei lettere e cifre. Mandalo agli amici e aspettali nella stanza.", Rect2(500, 396, 400, 150), 24, Menu.INCHIOSTRO, m._testi, C, false)
	m._tasto("Crea partita", Rect2(540, 652, 320, 76), func():
		_ricorda()
		Rete.crea(nome, m._p)
		m._disegna(), true, 30)
	m._scritta("Hai ricevuto un codice?", Rect2(990, 340, 460, 50), 34, Menu.ROSSO, m._titoli, C, false)
	m._scritta("Scrivilo qui sotto ed entra. Maiuscole e spazi non contano.", Rect2(1020, 396, 400, 110), 24, Menu.INCHIOSTRO, m._testi, C, false)
	var avviso := m._scritta("", Rect2(1000, 734, 440, 34), 21, Menu.ROSSO, m._grassetto, C, false)
	var entra := func():
		if Rete.codice_pulito(_scritto).length() == Rete.LUNGO:
			_ricorda()
			Rete.entra(nome, m._p, _scritto)
			m._disegna()
		else:
			avviso.text = "Il codice ha sei lettere e cifre: controlla di averlo scritto tutto."
	_casella(m, Rect2(1060, 548, 320, 72), _scritto, "Codice", 40, 9, func(t): _scritto = t).text_submitted.connect(func(_t): entra.call())
	m._tasto("Entra", Rect2(1060, 652, 320, 76), entra, true, 30)
	m._scritta("Serve internet su ogni computer, e tutti devono avere la stessa versione del gioco (%s). Si gioca da 2 a 4 persone; i posti liberi li può prendere il computer." % Rete.VERSIONE,
		Rect2(520, 780, 880, 80), 22, Menu.INCHIOSTRO_2, m._testi, C, false)
	m._tasto("Torna al menu", Rect2(800, 906, 320, 58), m.apri_online.bind(false))


static func _ricorda() -> void:
	nome = Rete.pulito(nome)
	var f := ConfigFile.new()
	f.set_value("online", "nome", nome)
	f.save(FILE)


static func _dentro(m: Menu) -> void:
	var r := Rete.inst
	m._tasto("Lascia la stanza", Rect2(470, 912, 300, 56), m.apri_online.bind(false))
	# il codice
	m._scritta("Codice", Rect2(470, 168, 150, 64), 28, Menu.INCHIOSTRO, m._grassetto, S, false)
	m._scritta(r.codice.left(3) + " " + r.codice.substr(3), Rect2(610, 164, 340, 72), 58, Menu.ROSSO, m._grassetto, C, false)
	m._tasto("Copia", Rect2(966, 172, 130, 56), func(): DisplayServer.clipboard_set(r.codice))
	var stato := m._scritta("", Rect2(1116, 164, 340, 72), 21, Menu.INCHIOSTRO_2, m._testi, S, false)
	var orologio := Timer.new()
	orologio.wait_time = 0.3
	orologio.autostart = true
	var nati := Time.get_ticks_msec()
	var scrivi := func():
		if not is_instance_valid(r) or r.fase != Rete.F.STANZA:
			return
		var t := Time.get_ticks_msec() - nati
		if r.errore != "":
			stato.text = r.errore
		elif not r.collegata():
			stato.text = "Mi collego a internet…" if t < 15000 else "Non riesco a collegarmi. Controlla internet; alcune reti di scuole e uffici bloccano i giochi."
		elif r.ospite and r.persone.is_empty():
			stato.text = "Cerco la stanza…" if t < 12000 else "Non trovo la stanza. Il codice è giusto? Chi l'ha creata è ancora dentro?"
		elif r.ospite:
			stato.text = "Sei nella stanza."
		else:
			stato.text = "Manda il codice agli amici."
	orologio.timeout.connect(scrivi)
	stato.add_child(orologio)
	scrivi.call()
	if r.persone.is_empty():
		return
	# chi c'è
	var sc: Dictionary = r.scelte
	for i in 4:
		var y := 258.0 + i * 62.0
		var fondo := ColorRect.new()
		fondo.color = Color(0.35, 0.22, 0.1, 0.12)
		m._metti(fondo, Rect2(470, y, 980, 54))
		var sq := ""
		if sc["modo"] == "squadre":
			sq = "Squadra %d" % (i / 2 + 1)
		if i < r.persone.size():
			var p: Dictionary = r.persone[i]
			m._immagine("res://arte/plancia/stemma_%d.png" % p["popolo"], Rect2(484, y + 5, 44, 44))
			m._scritta(p["nome"] + (" (tu)" if p["id"] == r.io else ""), Rect2(548, y, 380, 54), 27, Menu.INCHIOSTRO, m._grassetto, S, false)
			m._scritta(Data.FACTIONS[p["popolo"]]["short"], Rect2(930, y, 240, 54), 25, Menu.SMALTO[p["popolo"]], m._grassetto, S, false)
		elif i < r.persone.size() + int(sc["computer"]):
			m._scritta("Computer (%s)" % Data.DIFFICULTY[sc["diff"]]["name"].to_lower(), Rect2(548, y, 380, 54), 25, Menu.INCHIOSTRO_2, m._testi, S, false)
			m._scritta("Popolo a caso", Rect2(930, y, 240, 54), 23, Menu.INCHIOSTRO_2, m._testi, S, false)
		else:
			m._scritta("Posto libero", Rect2(548, y, 380, 54), 25, Color(Menu.INCHIOSTRO_2, 0.55), m._testi, S, false)
			sq = ""
		m._scritta(sq, Rect2(1200, y, 240, 54), 24, Menu.INCHIOSTRO, m._testi, S, false)
	# il mio popolo
	var mio: int = r.persone.filter(func(p): return p["id"] == r.io).map(func(p): return p["popolo"]).front() if r.persone.any(func(p): return p["id"] == r.io) else -1
	_riga(m, 516, "Il tuo popolo", range(4).map(func(q): return [Data.FACTIONS[q]["short"], q, r.persone.any(func(p): return p["popolo"] == q and p["id"] != r.io)]), mio,
		r.scegli_popolo, true)
	# le regole: le sceglie chi ha creato la stanza
	var mia := not r.ospite
	var n := r.persone.size()
	_riga(m, 580, "Si gioca", Rete.MODI.keys().map(func(k): return [Rete.MODI[k], k, k == "insieme" and n == 4]), sc["modo"], r.scegli.bind("modo"), mia, 20)
	_riga(m, 644, "Computer", range(5 - n).map(func(q): return [str(q), q, (sc["modo"] == "insieme" and q == 0) or (sc["modo"] == "squadre" and q != 4 - n)]), sc["computer"], r.scegli.bind("computer"), mia)
	if int(sc["computer"]) > 0:
		_riga(m, 708, "Difficoltà", Data.DIFFICULTY.keys().map(func(k): return [Data.DIFFICULTY[k]["name"], k, false]), sc["diff"], r.scegli.bind("diff"), mia)
	_riga(m, 772, "Mappa", Mappa.ELENCO.keys().map(func(k): return [Mappa.ELENCO[k]["nome"], k, false]), sc["mappa"], r.scegli.bind("mappa"), mia, 20)
	if sc["mappa"] != "trentino":
		_riga(m, 836, "Misura", Mappa.MISURE.keys().map(func(k): return [Mappa.MISURE[k], k, false]), sc["misura"], r.scegli.bind("misura"), mia)
	if r.ospite:
		m._scritta("La partita la fa cominciare %s." % r.persone[0]["nome"], Rect2(800, 912, 650, 56), 24, Menu.INCHIOSTRO, m._testi, C, false)
	else:
		m._tasto("Eventi oscuri: %s" % ("sì" if sc["eventi"] else "no"), Rect2(790, 912, 290, 56), func(): r.scegli("eventi", not sc["eventi"]))
		var no := r.problema()
		var b := m._tasto("Si comincia", Rect2(1100, 908, 350, 64), r.parti, no == "", 30)
		b.disabled = no != ""
		b.tooltip_text = no
		if no != "":
			b.modulate = Color(1, 1, 1, 0.45)


## Una fila di scelte: [scritta, valore, vietata]. Chi non può scegliere vede solo quella attuale.
static func _riga(m: Menu, y: float, titolo: String, voci: Array, ora: Variant, fn: Callable, posso: bool, corpo := 23.0) -> void:
	m._scritta(titolo, Rect2(470, y, 200, 54), 25, Menu.INCHIOSTRO, m._grassetto, S, false)
	if not posso:
		for v in voci:
			if v[1] == ora:
				m._scritta(v[0], Rect2(680, y, 770, 54), 25, Menu.INCHIOSTRO, m._testi, S, false)
		return
	var largo := (770.0 - 8 * (voci.size() - 1)) / voci.size()
	for i in voci.size():
		var v: Array = voci[i]
		var b := m._tasto(v[0], Rect2(680 + i * (largo + 8), y, largo, 52), func(): fn.call(v[1]), v[1] == ora, corpo)
		if v[2]:
			b.disabled = true
			b.modulate = Color(1, 1, 1, 0.4)
