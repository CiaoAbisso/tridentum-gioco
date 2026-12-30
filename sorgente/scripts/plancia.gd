class_name Plancia
extends Control
## La plancia in basso: selezione a sinistra, ritratto al centro, poi comandi, stagioni, scorciatoie e minimappa a destra.
## Si disegna da sola; `zone` ricorda dove si può cliccare.
## La cornice cambia con il popolo (cornice_N.png e barra_N.png, fatte da grafica/officina/plancia.py).

const ALTA := 220
const LATO := 60.0  # lato di una casella dei comandi
const PASSO := 64.0
const COLONNE := 8
const RIGHE := 3
const MARGINE := 808.0  # inizio della griglia dei comandi, su uno schermo largo 1600
const SOPRA := 18.0
const SPORGE := 44.0  # quanto la cornice sale sopra il bordo della plancia
const TAGLIO := Vector2(120, 228.6)  # tratto della cornice che si ripete sugli schermi più larghi di 1600
const FINESTRA := Rect2(644, -26, 132, 232)
const QUADRANTE := 31.0  # raggio
const TARGA := 34.0  # altezza delle linguette dei gruppi, sopra la plancia

const ORO := Color(0.79, 0.62, 0.32)
const ORO_CHIARO := Color(0.95, 0.83, 0.55)
const BUIO := Color(0.07, 0.05, 0.035)
const INCHIOSTRO := Color(0.17, 0.11, 0.06)
const INCHIOSTRO_2 := Color(0.36, 0.25, 0.14)
const ROSSO := Color(0.66, 0.13, 0.08)
const VERDE := Color(0.2, 0.42, 0.12)

## Ogni comando ha sempre la stessa casella (riga per riga, da 0 a 23): la mano impara dove si trova.
const POSTI := {
	"build:casa": 0, "build:magazzino": 1, "build:mulino": 2, "build:granaio": 3, "build:campo": 4,
	"build:vigneto": 5, "build:salina": 5, "build:segheria": 5, "build:malga": 5, "build:mercato": 6, "build:municipio": 7,
	"build:caserma": 8, "build:arcieria": 9, "build:stalla": 10, "build:officina": 11, "build:fucina": 12,
	"build:chiesa": 13, "build:zecca": 14, "build:dogana": 14, "build:regola": 14, "build:maso": 14,
	"build:palizzata": 16, "build:mura": 17, "build:porta": 18, "build:lazzaretto": 21, "tasse": 18, "concedi": 19, "processione": 17, "quarantena": 0, "build:torre": 19, "build:castello": 20, "build:duomo": 15,
	"age": 7, "pagina": 21, "bell": 16, "eject": 17, "alms": 16, "delete": 22, "cancel": 23,
	"sell:cibo": 0, "sell:legno": 1, "sell:pietra": 2, "sellspecial": 3, "buy:cibo": 8, "buy:legno": 9, "buy:pietra": 10,
}
const POSTI_ESERCITO := {"attackmove": 0, "patrol": 1, "explore": 2, "stop": 3}
const POSTI_MISTI := {"attackmove": 22, "patrol": 21, "explore": 21, "stop": 23}
const ECO := ["casa", "magazzino", "mulino", "granaio", "campo", "vigneto", "salina", "mercato", "municipio", "zecca", "dogana", "regola", "maso", "segheria", "malga"]
const DIFESA := ["palizzata", "mura", "porta", "torre", "castello", "duomo"]
const ROMANI := ["", "I", "II", "III", "IV"]
const CARTA := [Color(1, 1, 1), Color(1, 0.96, 0.92), Color(0.97, 1, 0.93), Color(0.94, 0.98, 1)]

## Chi batte chi, come dicono le descrizioni in Data.UNITS.
const FORTE := {"milizia": ["lanciere"], "lanciere": ["cavaliere", "esploratore"], "arciere": ["milizia", "lanciere"],
	"cavaliere": ["arciere"], "ariete": ["porta", "mura"], "bombarda": ["mura", "castello"], "canopo": ["mura", "porta"], "boscaiolo": ["lanciere", "milizia"], "cacciatore": ["milizia", "lanciere"],
	"giostra": ["arciere", "milizia"], "lanzichenecco": ["milizia", "cavaliere"], "bal_cavallo": ["milizia"],
	"bal_galea": ["cavaliere", "milizia"], "pavesaro": ["arciere"], "stradiotto": ["villico", "arciere"], "bombardiere": ["milizia", "lanciere", "porta"], "capitano": ["milizia"], "montanaro": ["arciere", "cavaliere"]}
const DEBOLE := {"milizia": ["arciere"], "lanciere": ["milizia", "arciere"], "arciere": ["cavaliere", "esploratore"],
	"cavaliere": ["lanciere"], "esploratore": ["lanciere"], "bombarda": ["milizia", "cavaliere"],
	"giostra": ["lanciere"], "lanzichenecco": ["arciere"], "bal_cavallo": ["lanciere"], "bal_galea": ["cavaliere"],
	"pavesaro": ["milizia"], "stradiotto": ["lanciere"], "bombardiere": ["cavaliere", "arciere"], "capitano": ["arciere"], "montanaro": ["milizia"], "boscaiolo": ["arciere"], "cacciatore": ["cavaliere"]}
const MESTIERI := {"cibo": "Raccolgono cibo", "legno": "Tagliano legna", "pietra": "Cavano pietra", "argento": "Scavano argento",
	"vino": "Curano la vigna", "sale": "Lavorano in salina", "legname": "Lavorano in segheria", "formaggio": "Lavorano in malga", "build": "Costruiscono", "": "Senza lavoro"}

static var _tex := {}
static var tema_prova := -1  # solo per le immagini di prova

var minimap: Minimap
var normale: Font
var grasso: Font
var zone: Array = []  # {"r": Rect2, "id": String, ...}
var sopra_id := ""
var premuto := ""
var lavoro := {}  # mestiere -> villici, aggiornato cinque volte al secondo
var _t := 0.0  # secondi al prossimo disegno
var _t_lavoro := 0.0
var _ora := 0.0
var _vita_vista := {}  # sid -> vita mostrata, che scende dolcemente
var _vita_vera := {}
var _colpi := {}  # sid -> quando è stato colpito
var _lampi := {}  # comando -> quando è stato dato
var _negati := {}  # comando -> quando è stato rifiutato
var _decori := {"neve": 0.0, "foglie": 0.0, "fiori": 0.0}
var _eta_vista := 0
var _splendore := 0.0


static func icona(nome: String) -> Texture2D:
	if not _tex.has(nome):
		var p := "res://arte/plancia/%s.png" % nome
		_tex[nome] = load(p) if ResourceLoader.exists(p) else null
	return _tex[nome]


## Quale cornice usare: una per popolo.
static func tema() -> int:
	if tema_prova >= 0:
		return tema_prova
	return Data.popoli[Game.inst.me]


## Icona con i colori della fazione, se esiste; altrimenti quella unica.
static func icona_di(nome: String, f: int) -> Texture2D:
	var t := icona("i_%s_%d" % [nome, Data.popoli[f]])
	return t if t != null else icona("i_" + nome)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	normale = load("res://arte/plancia/caratteri/Caladea-Regular.ttf")
	grasso = load("res://arte/plancia/caratteri/Caladea-Bold.ttf")
	minimap = Minimap.new()
	add_child(minimap)
	resized.connect(_disponi)
	mouse_exited.connect(func():
		sopra_id = ""
		queue_redraw())
	_disponi()


func _disponi() -> void:
	minimap.size = Vector2(188, 188)
	minimap.position = Vector2(size.x - 201, 17)
	queue_redraw()


func _process(delta: float) -> void:
	var g := Game.inst
	if g == null or g.hud == null:
		return
	_ora += delta
	_splendore = maxf(0.0, _splendore - delta)
	_t_lavoro -= delta
	if _t_lavoro <= 0.0:
		_t_lavoro = 0.2
		_conta_lavoro()
		var e := g.age(g.me)
		if _eta_vista > 0 and e > _eta_vista:
			_splendore = 2.0
		_eta_vista = e
		if _vita_vera.size() > 400:
			_vita_vera.clear()
			_vita_vista.clear()
			_colpi.clear()
	var ora_e: String = ["fiori", "", "foglie", "neve"][g.season()]
	for d in _decori:
		_decori[d] = move_toward(_decori[d], 1.0 if d == ora_e else 0.0, delta / 4.0)
	for sid in _vita_vista:
		_vita_vista[sid] = lerpf(_vita_vista[sid], _vita_vera[sid], minf(1.0, delta * 7.0))
	_t -= delta
	if _t <= 0.0:
		_t = 1.0 / 30.0
		queue_redraw()


func _conta_lavoro() -> void:
	var g := Game.inst
	lavoro.clear()
	for u in g.units:
		if u.faction == g.me and u.is_worker() and u.inside == null:
			var m: String = "" if u.is_idle() else u.work_type()
			if m == "" and not u.is_idle():
				m = "altro"
			if not lavoro.has(m):
				lavoro[m] = []
			lavoro[m].append(u)


## Un comando è partito, da tastiera o con il mouse: la sua casella si accende, o trema se non si può fare.
func lampo(id: String) -> void:
	for c in Game.inst.hud.current_commands:
		if c["id"] == id:
			var no: bool = c.get("locked", false) or not Game.inst.can_afford(Game.inst.me, c["cost"])
			(_negati if no else _lampi)[id] = _ora


## Le linguette dei gruppi sporgono sopra la plancia ma restano cliccabili.
func _has_point(p: Vector2) -> bool:
	if Rect2(Vector2.ZERO, size).has_point(p):
		return true
	return p.y < 0.0 and zone.any(func(z): return z["r"].position.y < 0.0 and z["r"].has_point(p))


func posto(id: String, misti: bool) -> int:
	if POSTI.has(id):
		return POSTI[id]
	return (POSTI_MISTI if misti else POSTI_ESERCITO).get(id, -1)


## Assegna una casella a ogni comando: quelle fisse prima, poi addestramento (riga 1) e ricerche (riga 2).
func assegna(cmds: Array) -> Dictionary:
	var out := {}
	var misti := cmds.any(func(c): return c["id"].begins_with("build:"))
	var resto: Array = []
	for c in cmds:
		var p := posto(c["id"], misti)
		if p >= 0 and not out.has(p):
			out[p] = c
		else:
			resto.append(c)
	for c in resto:
		var p := 8 if c["id"].begins_with("tech:") else 0
		while out.has(p):
			p += 1
		if p < COLONNE * RIGHE:
			out[p] = c
	return out


func rett_casella(i: int) -> Rect2:
	return Rect2(MARGINE + _in_piu() + (i % COLONNE) * PASSO, SOPRA + (i / COLONNE) * PASSO, LATO, LATO)


# ================================================================ mouse

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		var z := _zona(ev.position)
		var id: String = z.get("id", "")
		if id != sopra_id:
			sopra_id = id
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if id != "" and not id.begins_with("info:") else Control.CURSOR_ARROW
			queue_redraw()
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		var z := _zona(ev.position)
		if ev.pressed:
			premuto = z.get("id", "")
		else:
			if premuto != "" and z.get("id", "") == premuto:
				Game.inst.hud.sfx.play("clic")
				_attiva(z, ev.shift_pressed)
			premuto = ""
		queue_redraw()
		accept_event()


func _zona(p: Vector2) -> Dictionary:
	for i in range(zone.size() - 1, -1, -1):
		if zone[i]["r"].has_point(p):
			return zone[i]
	return {}


func _attiva(z: Dictionary, shift: bool) -> void:
	var g := Game.inst
	var id: String = z["id"]
	if id.begins_with("cmd:"):
		g.execute_command(id.substr(4), shift)
	elif id.begins_with("uno:"):  # un'unità o un gruppo: clic = solo loro, Maiusc = toglili dalla selezione
		var chi: Array = z["chi"].filter(func(e): return Game.alive(e))
		g.select_entities(g.selected.filter(func(e): return not e in chi) if shift and not g.selected.is_empty() else chi)
	elif id.begins_with("gruppo:"):
		g._group_key(int(id.substr(7)), false, false)
	elif id.begins_with("coda:"):  # toglie proprio quella voce e restituisce le risorse
		if z["edificio"].faction == g.me:
			g.issue({"k": "cancel", "ids": [z["edificio"].sid], "i": z["i"], "v": z["voce"]})
	else:
		match id:
			"scegli:feriti":
				g.select_entities(g.sel_own_units().filter(func(u): return u.hp < u.max_hp * 0.5))
			"scegli:meta":
				g.select_entities(_meta(g.sel_own_units()))
			"tasto:inattivo":
				g.select_next_idle_worker()
			"tasto:esercito":
				g.select_all_military()
			"tasto:municipio":
				g.select_town_center()
			"tasto:aiuto":
				g.hud.toggle_help()


## Metà di ogni tipo: serve per dividere l'esercito in due senza contare.
func _meta(us: Array) -> Array:
	var visti := {}
	var out: Array = []
	for u in us:
		visti[u.type_id] = visti.get(u.type_id, 0) + 1
		if visti[u.type_id] % 2 == 1:
			out.append(u)
	return out


# ================================================================ disegno

func _draw() -> void:
	var g := Game.inst
	if g == null or g.hud == null:
		return
	zone.clear()
	var sel: Array = g.selected.filter(func(e): return Game.alive(e))
	var capo = _capo(sel)
	var carta := Rect2(14, 16, size.x - 992.0, 190)
	_immagine(icona("fondo_%d" % tema()), Rect2(FINESTRA.position + Vector2(_in_piu(), 0), FINESTRA.size))
	_ritratto_grande(capo)
	draw_texture_rect(icona("pergamena"), carta, false, CARTA[tema()])
	_striscia("cornice", SPORGE + ALTA, 1.0)
	_sotto_ritratto(capo, sel)
	_comandi()
	_centro(carta, sel)
	_stagioni(Vector2(size.x - 240, 16))
	_scorciatoie(size.x - 260)
	_gruppi(20.0)
	for d in _decori:
		if _decori[d] > 0.01:
			_striscia(d, 75.0, _decori[d])
	if _splendore > 0.0:
		_bagliore(1.0 - _splendore / 2.0)
	_scheda()


## Quanto lo schermo è più largo di 1600: si allunga la pergamena, il resto scivola a destra.
func _in_piu() -> float:
	return size.x - 1600.0


## Disegna un'immagine lunga quanto la plancia. Sugli schermi più larghi di 1600 il tratto TAGLIO si ripete, senza deformarsi.
func _striscia(nome: String, h: float, alfa: float) -> void:
	var t := icona("%s_%d" % [nome, tema()])
	var pezzi: Array = [[0.0, TAGLIO.x]]
	var in_piu := _in_piu()
	while in_piu > 0.0:
		var w := minf(in_piu, TAGLIO.y - TAGLIO.x)
		pezzi.append([TAGLIO.x, TAGLIO.x + w])
		in_piu -= w
	pezzi.append([TAGLIO.x, 1600.0])
	var x := 0.0
	for p in pezzi:
		var w: float = p[1] - p[0]
		draw_texture_rect_region(t, Rect2(x, -SPORGE, w, h), Rect2(p[0] * 2.0, 0, w * 2.0, h * 2.0), Color(1, 1, 1, alfa))
		x += w


## Una lama di luce attraversa la plancia quando si entra in una nuova era.
func _bagliore(q: float) -> void:
	var x := lerpf(-300.0, size.x + 100.0, q)
	for i in 5:
		var m := 30.0 * i
		draw_colored_polygon(PackedVector2Array([Vector2(x + m + 80, 0), Vector2(x + 380 - m, 0), Vector2(x + 300 - m, size.y), Vector2(x + m, size.y)]),
			Color(1.0, 0.86, 0.5, 0.07))


func _testo(p: Vector2, t: String, dim: int, col: Color, f: Font = null, larga := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT, bordo := 0) -> void:
	var fo := f if f != null else normale
	if bordo > 0:
		draw_string_outline(fo, p, t, al, larga, dim, bordo, BUIO)
	draw_string(fo, p, t, al, larga, dim, col)


func _largo(t: String, dim: int, f: Font = null) -> float:
	return (f if f != null else normale).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, dim).x


func _immagine(t: Texture2D, r: Rect2, col := Color.WHITE) -> void:
	if t != null:
		draw_texture_rect(t, r, false, col)
	else:  # unità o edificio ancora senza disegno
		_testo(Vector2(r.position.x, r.get_center().y + r.size.y * 0.25), "?", int(r.size.y * 0.7), ORO_CHIARO, grasso, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)


## Bordo sottile di schede e riquadri.
func _cornice(r: Rect2) -> void:
	draw_rect(r.grow(5), BUIO, false, 2.0)
	draw_rect(r.grow(3), ORO, false, 2.0)
	draw_rect(r.grow(1.5), ORO.darkened(0.55), false, 1.0)


## Sigillo tondo con un numero.
func _bollo(c: Vector2, t: String, col: Color) -> void:
	draw_circle(c, 10.5, BUIO)
	draw_circle(c, 9.5, ORO)
	draw_circle(c, 8.3, col)
	_testo(c + Vector2(-11, 4), t, 12, Color(1, 0.95, 0.85), grasso, 22, HORIZONTAL_ALIGNMENT_CENTER)


func _vita(r: Rect2, q: float, prima := -1.0) -> void:
	draw_rect(r.grow(1), BUIO)
	draw_rect(r, Color(0.2, 0.07, 0.05))
	if prima > q:  # la parte appena persa resta chiara per un attimo
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(prima, 0.0, 1.0), r.size.y)), Color(0.95, 0.75, 0.5))
	var c := Color(0.36, 0.68, 0.24) if q > 0.6 else (Color(0.86, 0.66, 0.2) if q > 0.3 else Color(0.8, 0.24, 0.14))
	var w := r.size.x * clampf(q, 0.0, 1.0)
	draw_rect(Rect2(r.position, Vector2(w, r.size.y)), c)
	draw_rect(Rect2(r.position, Vector2(w, maxf(1.0, r.size.y * 0.35))), Color(1, 1, 1, 0.22))


## Tiene d'occhio la vita di chi è mostrato. Restituisce quanto è forte il lampo rosso del colpo (0..1).
func _osserva(e) -> float:
	var v: float = e.hp
	if not _vita_vista.has(e.sid):
		_vita_vista[e.sid] = v
	if v < _vita_vera.get(e.sid, v) - 0.01:
		_colpi[e.sid] = _ora
	_vita_vera[e.sid] = v
	return clampf(1.0 - (_ora - _colpi.get(e.sid, -9.0)) / 0.45, 0.0, 1.0)


# ---------------------------------------------------------------- comandi

func _comandi() -> void:
	var posti := assegna(Game.inst.hud.current_commands)
	for i in posti:
		_comando(rett_casella(i), posti[i])
	if posti.has(0) and posti[0]["id"] == "sell:cibo":  # al mercato le due righe hanno un'insegna
		_testo(rett_casella(4).position + Vector2(6, 37), "Vendi", 20, ORO_CHIARO, grasso, -1, HORIZONTAL_ALIGNMENT_LEFT, 4)
		_testo(rett_casella(12).position + Vector2(6, 37), "Compra", 20, ORO_CHIARO, grasso, -1, HORIZONTAL_ALIGNMENT_LEFT, 4)


## Colore del pulsante: verde economia, rosso esercito, blu difesa e ricerche, bruno il resto.
func _tinta(id: String) -> String:
	var a := id.get_slice(":", 1)
	match id.get_slice(":", 0):
		"build":
			return "eco" if a in ECO else ("dif" if a in DIFESA else "mil")
		"train":
			return "eco" if a == "villico" else "mil"
		"attackmove", "patrol", "explore", "stop":
			return "mil"
		"tech":
			return "dif"
		"sell", "buy", "sellspecial", "alms", "tasse":
			return "eco"
		"concedi", "processione", "quarantena":
			return "dif"
	return "altro"


func _icona_comando(id: String) -> Texture2D:
	var me := Game.inst.me
	var a := id.get_slice(":", 1)
	match id.get_slice(":", 0):
		"build", "train", "sell", "buy", "tech":
			return icona_di(a, me)
		"age":
			return icona_di(["castello", "corona", "bombarda"][clampi(Game.inst.age(me) - 1, 0, 2)], me)
		"sellspecial":
			return icona_di(Data.fazione(me)["special"], me)
	return icona_di({"concedi": "malcontento", "delete": "demolisci", "pagina": "milizia"}.get(id, id), me)


func _acceso(id: String) -> bool:
	var g := Game.inst
	return (g.placing != "" and id == "build:" + g.placing) or (id == "attackmove" and g.attack_armed) \
		or (id == "patrol" and g.patrol_armed) or (id == "delete" and g.conferma_attiva())


## Avanzamento di un comando negli edifici scelti: [quota fatta della voce in corso, quante in coda].
func _in_corso(id: String) -> Array:
	var voce := id.get_slice(":", 1)
	if id == "age":
		voce = "@eta"
	elif not id.begins_with("train:"):
		return [0.0, 0]
	var fatto := 0.0
	var n := 0
	for b in Game.inst.active_buildings():
		n += b.queue.count(voce)
		if not b.queue.is_empty() and b.queue[0] == voce:
			fatto = maxf(fatto, clampf(b.train_t / maxf(0.01, b.item_time(voce)), 0.0, 1.0))
	return [fatto, n]


## Velo scuro che si ritira in senso orario, come su un orologio.
func _orologio(r: Rect2, q: float) -> void:
	if q <= 0.0 or q >= 0.995:
		return
	var c := r.get_center()
	var a := TAU * q
	var angoli: Array = [a]
	for k in 4:
		var ang := TAU * (0.125 + 0.25 * k)
		if ang > a:
			angoli.append(ang)
	angoli.append(TAU)
	var pts := PackedVector2Array([c])
	for ang in angoli:
		var d := Vector2(sin(ang), -cos(ang))
		pts.append(c + d * (r.size.x * 0.5 / maxf(absf(d.x), absf(d.y))))
	draw_colored_polygon(pts, Color(0.02, 0.01, 0.0, 0.55))
	draw_line(c, pts[1], Color(1, 0.88, 0.55, 0.9), 1.5, true)


func _comando(r: Rect2, c: Dictionary) -> void:
	var g := Game.inst
	var id: String = c["id"]
	var zid := "cmd:" + id
	var chiuso: bool = c.get("locked", false)
	var posso: bool = g.can_afford(g.me, c["cost"])
	zone.append({"r": r, "id": zid, "cmd": c})
	var su := sopra_id == zid
	var no: float = _ora - _negati.get(id, -9.0)
	if no < 0.35:  # non si può: la casella trema
		r.position.x += sin(no * 60.0) * 3.0 * (1.0 - no / 0.35)
	var lp: float = clampf(1.0 - (_ora - _lampi.get(id, -9.0)) / 0.35, 0.0, 1.0)
	var giu := (su and premuto == zid) or lp > 0.6
	var luce := 0.8 if giu else (1.22 if su else 1.0)
	_immagine(icona("tasto_" + ("chiuso" if chiuso else _tinta(id))), r, Color(luce, luce, luce))
	if _acceso(id):
		draw_rect(r.grow(1), Color(ORO_CHIARO, 0.65 + 0.35 * sin(_ora * 6.0)), false, 3.0)
	var costo: Array = Data.RES_ORDER.filter(func(k): return c["cost"].has(k))
	var riga := not costo.is_empty() or c.has("gain")
	var q := (47.0 if riga else 50.0) + (4.0 if su and not giu and not chiuso else 0.0)
	var ir := Rect2(r.position + Vector2((LATO - q) * 0.5, 1.0 if riga else (LATO - q) * 0.5) + (Vector2(1, 1) if giu else Vector2.ZERO), Vector2(q, q))
	var col := Color.WHITE
	if chiuso:
		col = Color(0.5, 0.5, 0.5, 0.55)
	elif not posso:
		col = Color(0.72, 0.62, 0.58)
	_immagine(_icona_comando(id), ir, col)
	if id.begins_with("sell") or id.begins_with("buy"):
		_immagine(icona("i_argento"), Rect2(r.end - Vector2(26, 39), Vector2(21, 21)))
	var corso := _in_corso(id)
	_orologio(r.grow(-4), corso[0])
	if lp > 0.0:
		draw_rect(r.grow(-3), Color(1, 0.9, 0.6, 0.45 * lp))
	if no < 0.35:
		draw_rect(r.grow(-3), Color(0.9, 0.1, 0.05, 0.4 * (1.0 - no / 0.35)))
	# tasto
	var k: String = c["key"]
	var kw := maxf(16.0, _largo(k, 13, grasso) + 7.0)
	if k != "":
		draw_rect(Rect2(r.position + Vector2(3, 3), Vector2(kw, 15)), Color(0.05, 0.03, 0.02, 0.8))
	_testo(r.position + Vector2(3, 15), k, 13, ORO_CHIARO if not chiuso else Color(0.6, 0.55, 0.45), grasso, kw, HORIZONTAL_ALIGNMENT_CENTER)
	# costo, o cosa si guadagna
	if riga:
		draw_rect(Rect2(r.position.x + 4, r.end.y - 18, LATO - 8, 14), Color(0.05, 0.03, 0.02, 0.78))
		var pezzi: Array = []
		if c.has("gain"):
			pezzi.append([c["gain"], Color(0.75, 0.95, 0.6)])
		else:
			for s in costo:
				var manca: bool = g.factions[g.me]["res"][s] < c["cost"][s]
				pezzi.append([str(int(c["cost"][s])), Color(1.0, 0.42, 0.32) if manca else Data.RES_COLOR[s].lightened(0.45)])
		var tot := (pezzi.size() - 1) * 6.0
		for p in pezzi:
			tot += _largo(p[0], 13, grasso)
		var x := r.position.x + (LATO - tot) * 0.5
		for p in pezzi:
			_testo(Vector2(x, r.end.y - 6), p[0], 13, p[1] if not chiuso else Color(p[1], 0.55), grasso)
			x += _largo(p[0], 13, grasso) + 6.0
	if corso[1] > 0:
		_bollo(r.end - Vector2(12, 28), str(corso[1]), Color(0.2, 0.36, 0.16))
	var era := _era_richiesta(id)
	if era > g.age(g.me):
		_bollo(Vector2(r.end.x - 13, r.position.y + 13), ROMANI[era], ROSSO.darkened(0.15))


func _era_richiesta(id: String) -> int:
	var a := id.get_slice(":", 1)
	match id.get_slice(":", 0):
		"build":
			return int(Data.BUILDINGS[a].get("age", 1))
		"train":
			if Game.inst.sel_own_buildings().any(func(b): return b.milano):  # il Duomo di Milano non aspetta le ere
				return 0
			return int(Data.UNITS[a]["age"])
		"tech":
			return int(Data.TECHS[a]["age"])
	return 0


# ---------------------------------------------------------------- ritratto nella finestra

## Chi compare nella finestra: l'unico scelto, oppure il tipo più numeroso.
func _capo(sel: Array):
	if sel.is_empty():
		return null
	var conta := {}
	for e in sel:
		conta[e.type_id] = conta.get(e.type_id, 0) + 1
	var meglio = sel[0]
	for e in sel:
		if conta[e.type_id] > conta[meglio.type_id]:
			meglio = e
	return meglio


func _nome_icona(e) -> String:
	if e is ResourceNode:
		if e.kind != "":
			return "cibo"
		return {"legno": "albero", "cibo": "cespuglio", "pietra": "masso", "argento": "vena"}.get(e.res_type, "cibo")
	if e is Luogo:
		return e.modello()
	if e is Unit:
		return e.aspetto()
	return "milano" if e.milano else e.type_id


func _ritratto_grande(e) -> void:
	if e == null:
		_immagine(icona("stemma_%d" % tema()), Rect2(654 + _in_piu(), 62, 112, 123))
		return
	var colpo := 0.0 if e is ResourceNode else _osserva(e)
	var r := Rect2(628 + _in_piu(), 26, 164, 164) if e is Unit else Rect2(645 + _in_piu(), 50, 130, 130)
	r.position += Vector2(sin(_ora * 70.0), cos(_ora * 57.0)) * 2.5 * colpo
	var f: int = 0 if e is ResourceNode else e.faction
	var grande := icona("g_%s_%d" % [_nome_icona(e), Data.popoli[f]])
	if grande == null:
		grande = icona("g_" + _nome_icona(e))
	_immagine(grande if grande != null else icona_di(_nome_icona(e), f), r, Color.WHITE.lerp(Color(1.6, 0.45, 0.35), colpo))


## Targhetta sotto il ritratto: la vita di chi è scelto e, se sono molti, quanti sono.
func _sotto_ritratto(e, sel: Array) -> void:
	if e == null:
		return
	var b := Rect2(651 + _in_piu(), 186, 118, 15)
	var ora := 0.0
	var massima := 0.0
	var vista := 0.0
	if e is ResourceNode:
		ora = e.amount
		massima = e.start_amount
	else:
		for q in sel:
			_osserva(q)
			ora += q.hp
			massima += q.max_hp
			vista += _vita_vista[q.sid]
	_vita(b, ora / maxf(1.0, massima), vista / maxf(1.0, massima))
	_testo(Vector2(b.position.x, b.end.y - 3), "%d / %d" % [ceili(ora), int(massima)], 14, Color.WHITE, grasso, b.size.x, HORIZONTAL_ALIGNMENT_CENTER, 4)
	if sel.size() > 1:
		_testo(Vector2(648 + _in_piu(), 178), "×%d" % sel.size(), 26, Color.WHITE, grasso, 122, HORIZONTAL_ALIGNMENT_RIGHT, 7)


# ---------------------------------------------------------------- pergamena

func _centro(r: Rect2, sel: Array) -> void:
	if sel.is_empty():
		_regno(r)
	elif sel.size() == 1:
		_singolo(r, sel[0])
	else:
		_molti(r, sel)


## Niente di selezionato: il quadro del regno. Ogni voce si può cliccare.
func _regno(r: Rect2) -> void:
	var g := Game.inst
	const PRIMA := 92.0
	var x0 := r.position.x + 18.0
	var y := r.position.y + 30.0
	_testo(Vector2(x0, y), Data.fazione(g.me)["name"] if g.replay.is_empty() else "Registrazione dell'ultima partita", 23, INCHIOSTRO, grasso)
	draw_rect(Rect2(x0, y + 8, r.size.x - 36, 1), Color(INCHIOSTRO_2, 0.5))
	y = r.position.y + 47.0
	_testo(Vector2(x0, y + 23), "Lavoro", 17, INCHIOSTRO_2, grasso)
	var x := x0 + PRIMA
	for m in ["cibo", "legno", "pietra", "argento", Data.fazione(g.me)["special"], "build", ""]:
		var chi: Array = lavoro.get(m, []).filter(func(u): return Game.alive(u))
		if chi.is_empty() and (m in ["build", ""] or Data.SPECIAL_PRICE.has(m)):
			continue
		_voce(Rect2(x, y, 62, 34), "uno:lavoro" + m, chi, MESTIERI[m], "Villici: %d. Clic: selezionali." % chi.size(), m == "")
		_immagine(icona_di({"build": "muratura", "": "villico"}.get(m, m), g.me), Rect2(x + 3, y + 2, 30, 30), Color(1, 1, 1, 0.4 if chi.is_empty() else 1.0))
		_testo(Vector2(x + 34, y + 23), str(chi.size()), 17, ROSSO if m == "" else INCHIOSTRO, grasso, 26, HORIZONTAL_ALIGNMENT_CENTER)
		x += 67.0
	y += 46.0
	_testo(Vector2(x0, y + 23), "Esercito", 17, INCHIOSTRO_2, grasso)
	x = x0 + PRIMA
	var tipi := {}
	for u in g.units:
		if u.faction == g.me and not u.is_worker() and u.inside == null:
			if not tipi.has(u.type_id):
				tipi[u.type_id] = []
			tipi[u.type_id].append(u)
	if tipi.is_empty():
		_testo(Vector2(x, y + 23), "Ancora nessun soldato", 16, INCHIOSTRO_2)
	for t in tipi:
		if x > r.end.x - 70:
			break
		_voce(Rect2(x, y, 62, 34), "uno:esercito" + t, tipi[t], Data.UNITS[t]["name"], "Clic: selezionali tutti.")
		_immagine(icona_di(t, g.me), Rect2(x + 2, y + 1, 32, 32))
		_testo(Vector2(x + 34, y + 23), str(tipi[t].size()), 17, INCHIOSTRO, grasso, 26, HORIZONTAL_ALIGNMENT_CENTER)
		x += 67.0
	y += 46.0
	_testo(Vector2(x0, y + 23), "In corso", 17, INCHIOSTRO_2, grasso)
	x = x0 + PRIMA
	var fermo := true
	for b in g.buildings:
		if b.faction != g.me or not Game.alive(b) or (b.built and b.queue.is_empty()):
			continue
		fermo = false
		if x > r.end.x - 50:
			break
		var q: float = b.train_t / maxf(0.01, b.item_time(b.queue[0])) if b.built else b.progress
		_voce(Rect2(x, y, 38, 38), "uno:corso%d" % b.sid, [b], b.item_name(b.queue[0]) if b.built else b.d["name"] + " in costruzione",
			"%d%%. Clic: seleziona l'edificio." % int(clampf(q, 0.0, 1.0) * 100.0))
		_immagine(_icona_coda(b.queue[0]) if b.built else icona_di(b.type_id, g.me), Rect2(x + 4, y + 1, 30, 30))
		draw_rect(Rect2(x + 3, y + 32, 32, 4), BUIO)
		draw_rect(Rect2(x + 3, y + 32, 32 * clampf(q, 0.0, 1.0), 4), Color(0.86, 0.6, 0.18))
		x += 43.0
	if fermo:
		_testo(Vector2(x, y + 23), "Nessun addestramento, ricerca o cantiere", 16, INCHIOSTRO_2)


## Riquadro cliccabile sulla pergamena.
func _voce(r: Rect2, id: String, chi: Array, titolo: String, testo: String, risalta := false) -> void:
	var su := sopra_id == id and not chi.is_empty()
	draw_rect(r, Color(1, 0.96, 0.84, 0.75) if su else Color(0.35, 0.22, 0.1, 0.1))
	draw_rect(r, ROSSO if risalta else Color(INCHIOSTRO_2, 0.9 if su else 0.45), false, 2.0 if risalta or su else 1.0)
	if not chi.is_empty():
		zone.append({"r": r, "id": id, "chi": chi, "titolo": titolo, "testo": testo})


func _ritratto(r: Rect2, e) -> void:
	var f: int = 0 if e is ResourceNode else e.faction
	var col := Color(0.36, 0.42, 0.3) if e is ResourceNode else Color(Data.fazione(e.faction)["color"]).lerp(Color(0.5, 0.45, 0.36), 0.62)
	var c2 := col.darkened(0.6)
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([col, col, c2, c2]))
	var colpo := 0.0 if e is ResourceNode else _osserva(e)
	_immagine(icona_di(_nome_icona(e), f), r if e is Unit else r.grow(-r.size.x * 0.05), Color.WHITE.lerp(Color(1.7, 0.4, 0.3), colpo))
	if colpo > 0.0:
		draw_rect(r, Color(0.9, 0.1, 0.05, 0.35 * colpo))
	draw_rect(r, BUIO, false, 1.0)


## Un dato con la sua icona; "in_piu" è il miglioramento dato dalle ricerche. Restituisce la x dove finisce.
func _dato(p: Vector2, ic: String, valore: int, in_piu: int, nome: String, spiega: String) -> float:
	_immagine(icona_di(ic, Game.inst.me), Rect2(p, Vector2(26, 26)))
	var w := 31.0
	_testo(p + Vector2(w, 20), str(valore), 19, INCHIOSTRO, grasso)
	w += _largo(str(valore), 19, grasso)
	if in_piu > 0:
		_testo(p + Vector2(w + 3, 19), "+%d" % in_piu, 16, VERDE, grasso)
		w += 5.0 + _largo("+%d" % in_piu, 16, grasso)
	zone.append({"r": Rect2(p, Vector2(w, 26)), "id": "info:" + ic, "titolo": nome, "testo": spiega})
	return p.x + w + 22.0


## Piccola fila di figure dopo un'etichetta, per esempio "Forte contro". Restituisce la x dove finisce.
func _contro(p: Vector2, etichetta: String, tipi: Array, col: Color, nemico: int) -> float:
	if tipi.is_empty():
		return p.x
	_testo(p + Vector2(0, 21), etichetta, 15, col, grasso)
	var x := p.x + _largo(etichetta, 15, grasso) + 7.0
	for t in tipi:
		var r := Rect2(x, p.y, 30, 30)
		draw_rect(r, Color(col, 0.22))
		draw_rect(r, Color(col, 0.8), false, 1.0)
		_immagine(icona_di(t, nemico), r.grow(-1))
		x += 34.0
	return x + 14.0


func _singolo(r: Rect2, e) -> void:
	var g := Game.inst
	var x := r.position.x + 18.0
	var w := r.size.x - 36.0
	var y := r.position.y + 31.0
	_testo(Vector2(x, y), e.display_name(), 25, INCHIOSTRO, grasso)
	draw_rect(Rect2(x, y + 8, w, 1), Color(INCHIOSTRO_2, 0.5))
	if e is ResourceNode:
		_testo(Vector2(x, y + 34), "%s rimasto: %d" % [Data.RES_LABEL[e.res_type], int(e.amount)], 17, INCHIOSTRO_2)
		var addetti := g.units.filter(func(u): return u.faction == g.me and is_same(u.gather_target, e)).size()
		if addetti > 0:
			_testo(Vector2(x, y + 58), "Al lavoro: %d" % addetti, 17, INCHIOSTRO_2)
		if e.res_type == "cibo" and not e.winter_ok():
			_testo(Vector2(x, y + 82), "D'inverno non rende.", 17, ROSSO)
		return
	var corto: String = Data.fazione(e.faction)["short"]
	var fx := r.end.x - 18.0 - _largo(corto, 16) - 28.0
	if e.faction != Data.NEUTRALI:
		_immagine(icona("stemma_%d" % (tema() if e.faction == g.me else Data.popoli[e.faction])), Rect2(fx, y - 19, 22, 24))
	_testo(Vector2(fx + 28, y - 2), corto, 16, INCHIOSTRO_2)
	if e is Borgo:
		_borgo(e, x, y, w)
		return
	if e is Luogo:
		_luogo(e, x, y, w, r)
		return
	if e is Unit:
		_unita(e, x, y, w)
	else:
		_edificio(e, x, y, w, r)


func _borgo(e: Borgo, x: float, y: float, w: float) -> void:
	var g := Game.inst
	_testo(Vector2(x, y + 30), "Rendita: %.1f %s al secondo" % [e.d["income"][e.rendita], Data.RES_LABEL[e.rendita].to_lower()], 18, INCHIOSTRO, grasso)
	var cosa := "È tuo: lascia qualche soldato, gli altri possono togliertelo."
	if e.faction != g.me:
		var n := e.difensori_vivi()
		cosa = "Per prenderlo: %sresta accanto con %d soldati per %d secondi." % ["sconfiggi i difensori (%d), poi " % n if e.faction == Data.NEUTRALI and n > 0 else "",
			Data.BORGO_SOLDATI, int(Data.BORGO_TEMPO)]
	draw_multiline_string(normale, Vector2(x, y + 58), e.d["desc"] + "\n" + cosa, HORIZONTAL_ALIGNMENT_LEFT, w, 16, 5, INCHIOSTRO_2)


func _luogo(e: Luogo, x: float, y: float, w: float, r: Rect2) -> void:
	var g := Game.inst
	if e.faction == g.me and not e.queue.is_empty():
		_coda(e, Vector2(x, minf(y + 24, r.end.y - 114)), w)
		return
	var n := e.difensori_vivi()
	var fare: Array = []
	if e.faction == g.me:
		fare = ["È tuo: addestra qui le sue unità speciali e difendilo."]
	else:
		if not e.porta_aperta():
			fare.append("sfonda la porta")
		if e.faction == Data.NEUTRALI and n > 0:
			fare.append("sconfiggi i difensori (%d)" % n)
		fare.append("resta accanto con %d soldati per %d secondi" % [Data.PRESA_SOLDATI, int(Data.PRESA_TEMPO)])
		fare = ["Per prenderlo: " + ", ".join(fare) + "."]
	draw_multiline_string(normale, Vector2(x, y + 28), e.d["desc"] + "\n" + fare[0], HORIZONTAL_ALIGNMENT_LEFT, w, 16, 4, INCHIOSTRO_2)
	var ut: String = e.d["trains"][0]
	var q := Rect2(x, r.end.y - 58, 50, 50)
	_immagine(icona("tasto_mil"), q)
	_immagine(icona_di(ut, 0 if e.faction == Data.NEUTRALI else e.faction), q.grow(-4))
	_testo(Vector2(x + 60, r.end.y - 36), Data.UNITS[ut]["name"], 18, INCHIOSTRO, grasso, w - 60)
	_testo(Vector2(x + 60, r.end.y - 15), "Difficoltà %d su 5: servono circa %d soldati" % [e.d["stars"], Data.LUOGHI[e.type_id]["soldiers"]], 15, INCHIOSTRO_2, null, w - 60)
	zone.append({"r": q, "id": "info:luogo", "titolo": Data.UNITS[ut]["name"], "testo": Data.UNITS[ut]["desc"]})


func _unita(e: Unit, x: float, y: float, w: float) -> void:
	var stato: String = e.state_text()
	if e.carry > 0.0:
		stato += "  (porta %d %s)" % [int(e.carry), Data.RES_LABEL[e.carry_type].to_lower()]
	_testo(Vector2(x, y + 28), stato, 17, INCHIOSTRO_2, null, w)
	var p := Vector2(x, y + 38)
	if e.d["atk"] > 0:
		p.x = _dato(p, "spada", int(e.d["atk"]), int(e.attack_value()) - int(e.d["atk"]), "Attacco", "Danno di ogni colpo, prima dell'armatura. In verde il miglioramento delle ricerche.")
	p.x = _dato(p, "scudo", int(e.d["armor"]), int(e.armor()) - int(e.d["armor"]), "Armatura", "Danno tolto a ogni colpo ricevuto. In verde il miglioramento delle ricerche.")
	if e.d["range"] > 1.0:
		p.x = _dato(p, "arco", int(e.d["range"]), 0, "Gittata", "Distanza in caselle.")
	p.x = _dato(p, "stivale", int(e.d["speed"]), 0, "Velocità", "Velocità di base. Neve, guadi e passi rallentano.")
	if e.benedizione > 0.0:
		p.x = _dato(p, "fede", ceili(e.benedizione), 0, "Benedizione", "Secondi che mancano: poi tutto l'esercito che è con lui riprende tutta la vita.")
	draw_multiline_string(normale, Vector2(x, y + 86), e.d["desc"], HORIZONTAL_ALIGNMENT_LEFT, w, 16, 2, INCHIOSTRO_2)
	var q := Vector2(x, y + 122)
	var altri: int = 1 if e.faction == 0 else 0
	q.x = _contro(q, "Forte contro", FORTE.get(e.type_id, []), VERDE, altri)
	_contro(q, "Teme", DEBOLE.get(e.type_id, []), ROSSO, altri)


func _edificio(e: Building, x: float, y: float, w: float, r: Rect2) -> void:
	var g := Game.inst
	if not e.built:
		_testo(Vector2(x, y + 30), "In costruzione", 17, INCHIOSTRO_2)
		_progresso(Rect2(x, y + 40, minf(w, 360), 20), e.progress)
		draw_multiline_string(normale, Vector2(x, y + 88), e.d["desc"], HORIZONTAL_ALIGNMENT_LEFT, w, 16, 3, INCHIOSTRO_2)
		return
	var righe: Array = []
	if e.is_farm():
		var chi := "" if Game.alive(e.farmer) else ", nessuno ci lavora"
		if e.res_type == "cibo":
			righe.append("Cibo rimasto: %d%s%s" % [int(e.food_left), chi, ". D'inverno non rende" if g.is_winter() else ""])
		else:
			righe.append("Produce %s%s" % [Data.RES_LABEL[e.res_type].to_lower(), chi])
	if e.d.has("income"):
		var cosa: String = e.d["income"].keys()[0]
		righe.append("Rendita: %.1f %s al secondo%s" % [float(e.d["income"][cosa]) * e.income_mult, Data.RES_LABEL[cosa].to_lower(),
			" (pedaggi doppi)" if e.income_mult > 1.0 else ""])
	if int(e.d.get("garrison", 0)) > 0 and e.faction == g.me:
		righe.append("Al riparo: %d su %d" % [e.garrison.size(), int(e.d["garrison"])])
	if e.faction == g.me and e.da_riparare():
		righe.append("Danneggiato: clic destro con un villico per ripararlo")
	for t in righe:
		_testo(Vector2(x, y + 29), t, 17, INCHIOSTRO_2, null, w)
		y += 22.0
	if not e.garrison.is_empty() and e.faction == g.me:  # chi è al riparo, accanto alla scritta
		var gx := x + 160.0
		for u in e.garrison.slice(0, int((w - 160.0) / 27.0)):
			if Game.alive(u):
				_ritratto(Rect2(gx, y - 10, 25, 25), u)
				gx += 27.0
	if e.queue.is_empty() or e.faction != g.me:
		draw_multiline_string(normale, Vector2(x, y + 31), e.d["desc"], HORIZONTAL_ALIGNMENT_LEFT, w, 16, 5, INCHIOSTRO_2)
	else:
		_coda(e, Vector2(x, minf(y + 24, r.end.y - 114)), w)


func _progresso(b: Rect2, q: float) -> void:
	draw_rect(b.grow(1), BUIO)
	draw_rect(b, Color(0.24, 0.17, 0.1))
	var w := b.size.x * clampf(q, 0.0, 1.0)
	draw_rect(Rect2(b.position, Vector2(w, b.size.y)), Color(0.8, 0.6, 0.22))
	draw_rect(Rect2(b.position, Vector2(w, b.size.y * 0.35)), Color(1, 1, 1, 0.22))
	_testo(Vector2(b.position.x, b.end.y - 4), "%d%%" % int(clampf(q, 0.0, 1.0) * 100.0), 14, Color.WHITE, grasso, b.size.x, HORIZONTAL_ALIGNMENT_CENTER, 4)


func _icona_coda(v: String) -> Texture2D:
	if v == "@eta":
		return _icona_comando("age")
	return icona_di(v.trim_prefix("#"), Game.inst.me)


## Coda di produzione: la prima voce grande con l'avanzamento, le altre in fila. Un clic su una voce la annulla.
func _coda(e: Building, p: Vector2, w: float) -> void:
	var g := Game.inst
	var q := e.queue
	var fatto: float = clampf(e.train_t / maxf(0.01, e.item_time(q[0])), 0.0, 1.0)
	_voce_coda(Rect2(p, Vector2(60, 60)), e, 0)
	_testo(p + Vector2(74, 18), e.item_name(q[0]), 19, INCHIOSTRO, grasso, w - 76)
	var piena: bool = not q[0][0] in ["@", "#"] and g.pop_room(g.me) <= 0 and fatto >= 1.0
	var lb := minf(w - 150, 360)
	if piena:
		_testo(p + Vector2(74, 46), "Popolazione piena: servono case", 16, ROSSO, grasso)
	else:
		_progresso(Rect2(p.x + 74, p.y + 31, lb, 20), fatto)
		_testo(p + Vector2(84 + lb, 47), "%d s" % ceili((1.0 - fatto) * e.item_time(q[0])), 16, INCHIOSTRO_2, grasso)
	var x := p.x
	var n := mini(q.size() - 1, int(w / 42.0) - 1)
	for i in n:
		_voce_coda(Rect2(x, p.y + 68, 38, 38), e, i + 1)
		x += 42.0
	if n > 0:
		_testo(Vector2(x + 6, p.y + 92), "%d in attesa" % (q.size() - 1), 15, INCHIOSTRO_2)


func _voce_coda(r: Rect2, e: Building, i: int) -> void:
	var id := "coda:%d" % i
	_immagine(icona("tasto_altro"), r)
	_immagine(_icona_coda(e.queue[i]), r.grow(-r.size.x * 0.08))
	if sopra_id == id:  # sotto il mouse: una croce dice che il clic la toglie
		draw_rect(r.grow(-2), Color(0.5, 0.05, 0.02, 0.45))
		draw_line(r.position + r.size * 0.25, r.end - r.size * 0.25, Color(1, 0.9, 0.8), 3.0, true)
		draw_line(r.position + r.size * Vector2(0.75, 0.25), r.position + r.size * Vector2(0.25, 0.75), Color(1, 0.9, 0.8), 3.0, true)
	zone.append({"r": r, "id": id, "edificio": e, "i": i, "voce": e.queue[i], "titolo": e.item_name(e.queue[i]),
		"testo": "Clic: annulla e restituisce le risorse."})


## Molte unità: una scheda ciascuna finché ci stanno, poi una per tipo.
func _molti(r: Rect2, sel: Array) -> void:
	var g := Game.inst
	var tipi := {}
	for e in sel:
		if not tipi.has(e.type_id):
			tipi[e.type_id] = []
		tipi[e.type_id].append(e)
	var act: Array = g.active_buildings()
	var titolo := "%d %s" % [sel.size(), "edifici" if sel[0] is Building else "unità"]
	_testo(r.position + Vector2(16, 28), titolo, 22, INCHIOSTRO, grasso)
	var x := r.position.x + 16.0 + _largo(titolo, 22, grasso) + 14.0
	var fine := r.end.x - 14.0
	if sel[0] is Unit and sel[0].faction == g.me:
		var feriti := sel.filter(func(u): return u.hp < u.max_hp * 0.5).size()
		for v in [["meta", "Metà", "Dividi a metà", "Clic: resta selezionata metà di ogni tipo. Poi Ctrl+numero ne fa un gruppo."],
				["feriti", "Feriti %d" % feriti, "Solo i feriti", "Clic: seleziona chi ha meno di metà vita, per ritirarlo."]]:
			if v[0] == "feriti" and feriti == 0:
				continue
			var lw := _largo(v[1], 15, grasso) + 18.0
			fine -= lw
			_voce(Rect2(fine, r.position.y + 10, lw, 24), "scegli:" + v[0], sel, v[2], v[3])
			_testo(Vector2(fine + 9, r.position.y + 27), v[1], 15, ROSSO if v[0] == "feriti" else INCHIOSTRO, grasso)
			fine -= 6.0
	var parti: Array = []
	if tipi.size() > 1:
		for t in tipi:
			parti.append("%s %d" % [tipi[t][0].display_name(), tipi[t].size()])
	else:
		parti.append(sel[0].display_name())
	var nota := "  ·  ".join(parti)
	if act.size() != sel.size() and not act.is_empty():
		nota += "   (comandi: %s, %s cambia)" % [act[0].d["name"], Keys.label("tipo_successivo")]
	_testo(Vector2(x, r.position.y + 27), nota, 15, INCHIOSTRO_2, null, fine - x)
	var coda := 0
	for b in act:
		coda += b.queue.size()
	var area := Rect2(r.position + Vector2(14, 42), Vector2(r.size.x - 28, r.size.y - 46))
	var schede: Array = []
	var lato := 0.0
	var per_riga := 1
	for l in [63.0, 48.0, 34.0]:  # la misura più grande con cui ci stanno tutte
		lato = l
		per_riga = int((area.size.x + 4) / (lato + 4))
		if sel.size() <= per_riga * (2 if coda == 0 else 1):
			break
	var righe := int((area.size.y + 4) / (lato + 11))
	if sel.size() <= per_riga * righe:
		for t in tipi:
			for e in tipi[t]:
				schede.append([e])
	else:
		lato = 68.0
		per_riga = int((area.size.x + 4) / (lato + 4))
		for t in tipi:
			schede.append(tipi[t])
	for i in schede.size():
		var chi: Array = schede[i]
		var p := area.position + Vector2((i % per_riga) * (lato + 4), (i / per_riga) * (lato + 11))
		var rr := Rect2(p, Vector2(lato, lato))
		var id := "uno:%d" % (chi[0].sid if chi.size() == 1 else -1 - i)
		_ritratto(rr, chi[0])
		var hp := 0.0
		var mx := 0.0
		var vista := 0.0
		for e in chi:
			_osserva(e)
			hp += e.hp
			mx += e.max_hp
			vista += _vita_vista[e.sid]
		_vita(Rect2(p.x, p.y + lato + 2, lato, 4), hp / maxf(1.0, mx), vista / maxf(1.0, mx))
		if chi.size() > 1:
			_testo(Vector2(p.x, p.y + lato - 6), "×%d" % chi.size(), 19, Color.WHITE, grasso, lato - 4, HORIZONTAL_ALIGNMENT_RIGHT, 6)
		if sopra_id == id:
			draw_rect(rr.grow(1), ORO_CHIARO, false, 2.0)
		zone.append({"r": rr, "id": id, "chi": chi, "titolo": chi[0].display_name() + (" ×%d" % chi.size() if chi.size() > 1 else ""),
			"testo": "Vita %d su %d.\nClic: seleziona solo %s. Maiusc+clic: togli dalla selezione." % [ceili(hp), int(mx), "questo tipo" if chi.size() > 1 else "questa scheda"]})
	if coda > 0:
		for b in act:
			if not b.queue.is_empty():
				var y := r.end.y - 62.0
				_immagine(icona("tasto_altro"), Rect2(r.position.x + 14, y, 46, 46))
				_immagine(_icona_coda(b.queue[0]), Rect2(r.position.x + 17, y + 3, 40, 40))
				_testo(Vector2(r.position.x + 72, y + 16), "In coda: %d" % coda, 16, INCHIOSTRO, grasso)
				_progresso(Rect2(r.position.x + 72, y + 24, 280, 18), b.train_t / maxf(0.01, b.item_time(b.queue[0])))
				break


# ---------------------------------------------------------------- stagioni, scorciatoie e gruppi

## Quadrante delle stagioni: la lancetta fa un giro all'anno, lo spicchio della stagione in corso resta acceso.
func _stagioni(c: Vector2) -> void:
	var g := Game.inst
	var s := g.season()
	for i in 4:
		if i != s:
			var pts := PackedVector2Array([c])
			for k in 9:
				var a := (i + k / 8.0) * TAU / 4.0
				pts.append(c + Vector2(sin(a), -cos(a)) * (QUADRANTE - 1.5))
			draw_colored_polygon(pts, Color(0.03, 0.02, 0.02, 0.52))
	var manca := g.season_time_left()
	var ang := (s + 1.0 - manca / Data.SEASON_LEN) * TAU / 4.0
	var d := Vector2(sin(ang), -cos(ang))
	var n := Vector2(-d.y, d.x)
	for q in [[1.5, Color(0, 0, 0, 0.45)], [0.0, Color(0.98, 0.9, 0.68)]]:
		var o: Vector2 = c + Vector2(q[0], q[0])
		draw_colored_polygon(PackedVector2Array([o - d * 7.0 + n * 2.6, o + d * 26.0, o - d * 7.0 - n * 2.6]), q[1])
	draw_circle(c, 4.0, BUIO)
	draw_circle(c, 3.0, ORO_CHIARO)
	var consigli := ["I passi alti sono aperti.", "Tempo buono: riempi le scorte prima del freddo.",
		"L'inverno si avvicina: servono cibo e granai.", "Campi e bacche non rendono, la neve rallenta e i passi alti sono chiusi."]
	zone.append({"r": Rect2(c - Vector2(30, 30), Vector2(60, 60)), "id": "info:stagione", "titolo": "%s, anno %d" % [Data.SEASONS[s], g.year()],
		"testo": "%s fra %d:%02d.\n%s" % [Data.SEASONS[(s + 1) % 4], int(manca) / 60, int(manca) % 60, consigli[s]]})


func _scorciatoie(x: float) -> void:
	var g := Game.inst
	var fermi: int = lavoro.get("", []).size()
	var voci := [["inattivo", "villico", "Villico inattivo", "villico_inattivo", "Senza lavoro: %d. Clic: vai al prossimo." % fermi],
		["esercito", "attackmove", "Tutto l'esercito", "esercito", "Seleziona tutti i soldati."],
		["municipio", "municipio", "Municipio", "municipio", "Seleziona il municipio e ci porta la visuale."],
		["aiuto", "", "Comandi e opzioni", "aiuto", "Elenco dei comandi, opzioni e tasti."]]
	for i in voci.size():
		var v: Array = voci[i]
		var r := Rect2(x, 57 + i * 38.0, 40, 35)
		var id: String = "tasto:" + v[0]
		var su := sopra_id == id
		var luce := 0.8 if su and premuto == id else (1.25 if su else 1.0)
		_immagine(icona("tasto_altro"), r, Color(luce, luce, luce))
		if v[1] == "":
			_testo(Vector2(r.position.x, r.end.y - 9), "?", 25, ORO_CHIARO, grasso, 40, HORIZONTAL_ALIGNMENT_CENTER, 4)
		else:
			_immagine(icona_di(v[1], g.me), Rect2(r.get_center() - Vector2(16, 16), Vector2(32, 32)), Color(0.5, 0.5, 0.5) if i == 0 and fermi == 0 else Color.WHITE)
		if i == 0 and fermi > 0:
			_bollo(r.end - Vector2(7, 8), str(fermi), ROSSO.lightened(0.12 * (1.0 + sin(_ora * 5.0))))
		zone.append({"r": r, "id": id, "titolo": v[2], "testo": v[4], "key": Keys.label(v[3])})


func _gruppi(x: float) -> void:
	var g := Game.inst
	for n in range(1, 10):
		var vivi: Array = g.groups.get(n, []).filter(func(e): return Game.alive(e))
		if vivi.is_empty():
			continue
		var conta := {}
		for e in vivi:
			conta[e.type_id] = conta.get(e.type_id, 0) + 1
		var capo: String = conta.keys()[0]
		for t in conta:
			if conta[t] > conta[capo]:
				capo = t
		var r := Rect2(x, -TARGA + 2.0, 68, TARGA)
		var id := "gruppo:%d" % n
		draw_rect(r.grow(1), BUIO)
		draw_rect(r, Color(0.4, 0.32, 0.23) if sopra_id == id else Color(0.25, 0.2, 0.14))
		draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), ORO)
		_testo(r.position + Vector2(5, 23), str(n), 15, ORO_CHIARO, grasso)
		_immagine(icona_di(capo, g.me), Rect2(r.position + Vector2(16, 4), Vector2(28, 28)))
		_testo(r.position + Vector2(44, 23), str(vivi.size()), 14, Color.WHITE, grasso)
		zone.append({"r": r, "id": id, "titolo": "Gruppo %d" % n, "testo": "Clic: seleziona. Come premere %d." % n, "key": str(n)})
		x += 72.0


# ---------------------------------------------------------------- scheda di aiuto

func _scheda() -> void:
	if sopra_id == "":
		return
	var z := {}
	for q in zone:
		if q["id"] == sopra_id:
			z = q
	if z.is_empty():
		return
	var g := Game.inst
	var titolo: String = z.get("titolo", "")
	var testo: String = z.get("testo", "")
	var tasto: String = z.get("key", "")
	var costo := {}
	if z.has("cmd"):
		var c: Dictionary = z["cmd"]
		var id: String = c["id"]
		titolo = c["label"]
		if id.begins_with("build:"):
			titolo = Data.BUILDINGS[id.substr(6)]["name"]
		elif id == "attackmove":
			titolo = "Attacco in marcia"
		testo = c["tip"]
		tasto = c["key"]
		if not c.has("gain"):
			costo = c["cost"]
	const L := 330.0
	var tipo := ""
	if z.has("cmd") and z["cmd"]["id"].begins_with("train:"):
		tipo = z["cmd"]["id"].substr(6)
	var contro := tipo != "" and (FORTE.has(tipo) or DEBOLE.has(tipo))
	var corpo := normale.get_multiline_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, L - 28, 16)
	var h := 40.0 + corpo.y + 8.0 + (32.0 if not costo.is_empty() else 0.0) + (32.0 if tipo != "" else 0.0) + (36.0 if contro else 0.0)
	var r := Rect2(clampf(z["r"].position.x, 8.0, size.x - L - 8.0), -h - 14.0, L, h)
	if z["id"].begins_with("gruppo:"):
		r.position.y -= TARGA
	draw_rect(Rect2(r.position + Vector2(4, 4), r.size), Color(0, 0, 0, 0.35))
	draw_texture_rect(icona("pergamena"), r, false)
	_cornice(r.grow(-3))
	_testo(r.position + Vector2(14, 27), titolo, 20, INCHIOSTRO, grasso, L - 90)
	if tasto != "":
		var kw := maxf(24.0, _largo(tasto, 13, grasso) + 12.0)
		var kr := Rect2(r.end.x - 14 - kw, r.position.y + 12, kw, 21)
		draw_rect(kr, INCHIOSTRO)
		_testo(Vector2(kr.position.x, kr.end.y - 6), tasto, 13, ORO_CHIARO, grasso, kw, HORIZONTAL_ALIGNMENT_CENTER)
	var y := r.position.y + 40.0
	if not costo.is_empty():
		var x := r.position.x + 12.0
		for s in Data.RES_ORDER:
			if costo.has(s):
				var manca: bool = g.factions[g.me]["res"][s] < costo[s]
				_immagine(icona_di(s, g.me), Rect2(x, y, 24, 24))
				var t := str(int(costo[s]))
				_testo(Vector2(x + 28, y + 18), t, 16, ROSSO if manca else INCHIOSTRO, grasso)
				x += 28.0 + _largo(t, 16, grasso) + 16.0
		y += 32.0
	if tipo != "":  # le doti di chi si sta per addestrare
		var u: Dictionary = Data.UNITS[tipo]
		var x := r.position.x + 12.0
		for v in [["cuore", int(u["hp"])], ["spada", int(u["atk"])], ["scudo", int(u["armor"])], ["stivale", int(u["speed"])]]:
			_immagine(icona_di(v[0], g.me), Rect2(x, y, 22, 22))
			_testo(Vector2(x + 26, y + 17), str(v[1]), 16, INCHIOSTRO, grasso)
			x += 40.0 + _largo(str(v[1]), 16, grasso)
		_testo(Vector2(x, y + 17), "%d s" % int(u["time"]), 16, INCHIOSTRO_2, grasso)
		y += 32.0
	if contro:
		var fx := _contro(Vector2(r.position.x + 14, y - 2), "Forte", FORTE.get(tipo, []), VERDE, 1 if g.me == 0 else 0)
		_contro(Vector2(fx, y - 2), "Teme", DEBOLE.get(tipo, []), ROSSO, 1 if g.me == 0 else 0)
		y += 36.0
	draw_multiline_string(normale, Vector2(r.position.x + 14, y + 14), testo, HORIZONTAL_ALIGNMENT_LEFT, L - 28, 16, -1, INCHIOSTRO_2)
