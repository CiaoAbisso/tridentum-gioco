class_name Game
extends Node2D
## Il cuore del gioco: mappa, entità, comandi del giocatore, regole.

static var inst: Game

## Impostazioni della partita, scelte nel menu. Restano fra una partita e l'altra.
static var cfg := {"started": false, "faction": 0, "rivale": -1, "diff": "normale", "season": 0, "seed": 1027, "win": "conquista", "luogo": "caso", "partita": 1, "eventi": true, "mappa": "adige", "misura": "media", "avversari": 1}
static var next_sid := 0
## Partita da rivedere: {"cfg", "cmds"}. Vuoto quando si gioca.
static var replay := {}
static var SEED := 1027
## Partita salvata da riprendere: vedi Salvataggio. Vuoto quando se ne comincia una nuova.
static var ripresa := {}
static var vuole_guida := false
static var _caricata := false
static var _aperto := false  # la finestra si prepara solo all'avvio, non a ogni partita

const REPLAY_FILE := "user://ultima_partita.dat"
const VERSIONE_MAPPE := 20  # le registrazioni fatte su mappe vecchie non si aprono
const BUCKET := 96.0
const ZOLLA := 16  # lato, in caselle, dei gruppi di alberi che si accendono e si spengono insieme
const CERCA := 8  # lato, in caselle, dei gruppi per cercare la risorsa più vicina
## Quanto pesa ogni terreno lento quando si cerca la strada.
const PESO := {Data.T.FORD: 2.5, Data.T.PASS: 2.0, Data.T.SCREE: 1.0 / Data.SCREE_SPEED}
static var W := 168
static var H := 168

var terrain := PackedByteArray()
var occ: Array = []
## Una griglia dei percorsi per fazione: le porte sono aperte solo per chi le possiede.
var grids: Array = []
var path_partial := false
## Fazione guidata da chi sta giocando a questo computer.
var me := 0
var sostituiti: Array = []  # online: fazioni di chi è caduto, passate al computer
var vincitore := -1
var headless := false
var tick := 0
var by_id := {}
var pending: Array = []  # ordini in attesa: [passo, ordine]
var cmd_log: Array = []
var replay_i := 0
var units: Array = []
var buildings: Array = []
var resources: Array = []
var factions: Array = []
var buckets: Array = []
var per_zona := {}  # [tipo di risorsa, zona] -> risorse vive: vedi find_resource_near
var riquadro := Rect2()  # quel che si vede, con un margine: fuori non si ridisegna
var zolle := {}  # Vector2i -> Node2D con alberi e massi di quel pezzo di mappa

var entities: Node2D
var effects: Effects
var overlay: Overlay
var hud: Hud
var cam: Camera2D
var visuale: Visuale
var ais: Array = []
var minimap_image: Image

## Dove nascono i villaggi: paesi veri, scelti a ogni partita. Vedi _scegli_citta.
var base_cells: Array = []
var base_nomi: Array = []
var monti := PackedByteArray()  # sulle rocce: 1 dolomia, 2 vetta, 3 ghiacciaio
var dentro := PackedByteArray()  # 0 fuori dal territorio
var strada_d := PackedByteArray()  # distanza dalla strada più vicina, in caselle, fino a 9
var borgo := PackedByteArray()  # 1 dove sta un borgo: lì non si costruisce e non crescono boschi
var borghi: Array = []  # i borghi da conquistare
var case: Array = []
var vantaggio: Array = []  # scorte in più per chi parte più lontano dal luogo storico
var luogo_id := ""
var mappe_v := VERSIONE_MAPPE  # più bassa solo se si riprende una partita salvata su mappe vecchie
var raggiunte := {}
var pass_cells: Array = []
var pass_centers: Array = []
var suolo: Terra
var neve_a := 0.0  # 0 = niente neve, 1 = tutto bianco
var neve := false
var rupi: Array = []
var luoghi: Array = []  # il luogo storico della partita (uno solo)
var paesaggi: Array = []
var fog: Fog
var rng := RandomNumberGenerator.new()
var season_offset := 0.0
var cur_season := -1
var aval_t := 10.0
var avalanches: Array = []
var market_t := 0.0

var selected: Array = []
var groups := {}
var last_group_key := -1
var last_group_time := 0.0
var placing := ""
var wall_from := Vector2i(-1, -1)
var patrol_armed := false
var active_type := 0
var alert_t := -100.0
var alert_pos := Vector2.ZERO
var attack_armed := false
var mouse_down := false
var box_active := false
var drag_start := Vector2.ZERO
var drag_start_screen := Vector2.ZERO
var click_double := false
var barra := false  # barra spaziatrice tenuta premuta: il clic sinistro trascina la mappa
var barra_usata := false
var tenuta: Array = []  # da quanti secondi ogni fazione tiene abbastanza castelli
var gloria: Array = []  # da quanti secondi è finito il suo Duomo
var paused := false
var eventi: Eventi
var trucchi: Trucchi
var game_over := false
var game_time := 0.0
var autotest := false
var stat_t := 0.0
var idle_index := 0
var end_t := 0.0
var shot_at := -1.0
var mouse_screen := Vector2.ZERO


# ================================================================ avvio

func _ready() -> void:
	inst = self
	Keys.code("aiuto")  # carica tasti e sensibilità salvati
	if not _aperto:
		_aperto = true
		if not Keys.intero and a_schermo_intero():
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	# solo le unità sono interpolate: visuale, mappa e interfaccia seguono lo schermo
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	next_sid = 0
	headless = DisplayServer.get_name() == "headless"
	RenderingServer.set_default_clear_color(Terra.INTONACO)
	var args := OS.get_cmdline_user_args()
	autotest = "--autotest" in args
	if "--shot" in args:
		shot_at = float(args[args.find("--shot") + 1])
		RenderingServer.render_loop_enabled = false  # solo per le prove: richiede --fixed-fps
	if "--speed" in args:
		var sp := float(args[args.find("--speed") + 1])
		Engine.max_physics_steps_per_frame = int(sp) + 1
		Engine.time_scale = sp
	if "--season" in args:
		cfg["season"] = float(args[args.find("--season") + 1])
	if "--seed" in args:
		cfg["seed"] = int(args[args.find("--seed") + 1])
	if "--diff" in args:
		cfg["diff"] = args[args.find("--diff") + 1]
	if "--luogo" in args:
		cfg["luogo"] = args[args.find("--luogo") + 1]
	if "--partita" in args:
		cfg["partita"] = int(args[args.find("--partita") + 1])
	if "--win" in args:
		cfg["win"] = args[args.find("--win") + 1]
	if "--faction" in args:
		cfg["faction"] = int(args[args.find("--faction") + 1])
	if "--rivale" in args:
		cfg["rivale"] = int(args[args.find("--rivale") + 1])
	for k in ["mappa", "misura"]:
		if "--" + k in args:
			cfg[k] = args[args.find("--" + k) + 1]
	if "--avversari" in args:
		cfg["avversari"] = int(args[args.find("--avversari") + 1])
	if "--senza-eventi" in args:
		cfg["eventi"] = false
	if "--replay" in args:
		load_replay()
	for a in ["--autotest", "--inputtest", "--shot", "--replay", "--play", "--mousetest"]:
		if a in args:
			cfg["started"] = true
	if not replay.is_empty():
		var keep: Dictionary = replay["cfg"]
		cfg = keep.duplicate()
	if "--carica" in args and ripresa.is_empty() and not _caricata:
		_caricata = true
		Salvataggio.carica(args[args.find("--carica") + 1])
	if not ripresa.is_empty():
		cfg = ripresa["cfg"].duplicate()
	SEED = cfg["seed"]
	if not ripresa.is_empty():
		mappe_v = ripresa.get("mappe", 18)
	Mappa.scegli(cfg, mappe_v)
	Data.popoli = _popoli()
	Data.NEUTRALI = Data.popoli.size() - 1
	Data.squadre = cfg["squadre"] + [-1] if cfg.has("squadre") else []
	Data.nomi = cfg.get("nomi", [])
	me = Rete.inst.posto if Rete.in_gioco() else int(replay.get("me", 0))
	season_offset = float(cfg["season"]) * Data.SEASON_LEN
	rng.seed = SEED
	for i in Data.NEUTRALI + 1:  # l'ultima è dei difensori
		buckets.append({})
		tenuta.append(0.0)
		gloria.append(0.0)
		vantaggio.append(0.0)
		factions.append({"res": Data.START_RES.duplicate(), "pop": 0, "cap": 0, "age": 1, "aging": false, "techs": {},
			"fx": {}, "gather": {}, "hungry": 0.0, "resigned": false, "fuori": false, "lavoro": 0.0, "market": Data.MARKET_START.duplicate()})
	eventi = Eventi.new(self)
	trucchi = Trucchi.new(self)
	_gen_terrain()
	_init_astar()
	borgo.resize(W * H)
	_scegli_citta()
	_place_luogo()
	_place_borghi()
	_build_map_view()
	entities = Node2D.new()
	entities.y_sort_enabled = true
	entities.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	entities.transform = Arte.ISO
	var notte := CanvasModulate.new()  # grado "Cupo": scurisce terra ed edifici, non le figure
	notte.color = Color(0.60, 0.62, 0.76)
	add_child(notte)
	var ordine := Node2D.new()  # ordina per profondità sullo schermo, non sulla griglia
	ordine.y_sort_enabled = true
	add_child(ordine)
	ordine.add_child(entities)
	if not headless:
		_place_cliffs()
	for l in luoghi + borghi + paesaggi + case:
		entities.add_child(l)
	fog = Fog.new()
	fog.z_index = -10
	add_child(fog)
	if not headless:
		for l in luoghi + borghi + paesaggi:
			fog.aggiungi_scena(l, Data.cell_of(l.position))
		for q in rupi:
			fog.aggiungi_scena(q, q.cell)
		for e in case:
			fog.aggiungi_scena(e, Data.cell_of(e.position))
	effects = Effects.new()
	effects.z_index = 50
	add_child(effects)
	overlay = Overlay.new()
	overlay.z_index = 60
	overlay.material = Unit.chiaro()  # scritte e contorni non si scuriscono con la terra
	add_child(overlay)
	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()
	visuale = Visuale.new()
	visuale.cam = cam
	add_child(visuale)
	visuale.vai(Arte.iso(Data.cell_center(base_cells[me])))
	_raggiungi()
	_place_resources()
	for i in Data.NEUTRALI:
		for r in ["cibo", "legno", "pietra", "argento"]:
			factions[i]["res"][r] = roundf(factions[i]["res"][r] * (1.0 + 2.0 * vantaggio[i]))
	for f in Data.NEUTRALI:
		_spawn_start(f)
	for l in luoghi + borghi:
		l.schiera()
	_build_minimap_image()
	hud = Hud.new()
	add_child(hud)
	if hud._con_guida() and not "--inputtest" in args and not "--mousetest" in args:
		hud.apri_guida()
	vuole_guida = false
	for f in Data.NEUTRALI:
		if (f >= int(cfg["umani"])) if cfg.has("umani") else (f != me or autotest):
			_al_computer(f)
	for f in cfg.get("sostituiti", []):
		sostituiti.append(f)
		_al_computer(f)
	for f in Data.NEUTRALI:
		if Data.fazione(f).get("neve", false):  # i Ladini conoscono i passi
			for p in pass_centers:
				fog.esplora(f, Data.cell_of(p[1]), 5)
		fog.update_faction(f)
	if not ripresa.is_empty():
		Salvataggio.applica(self, ripresa)
		ripresa = {}
		hud.help.visible = false
		paused = not autotest and not "--inputtest" in args
	if Rete.in_gioco():
		add_child(load("res://scripts/avviso_rete.gd").new())
	if not cfg["started"]:
		paused = true
		add_child(load("res://scripts/menu.gd").new())
	if "--mousetest" in args:
		add_child(load("res://scripts/prova_mouse.gd").new())
	if "--inputtest" in args:
		var tester: Node = load("res://scripts/test_input.gd").new()
		add_child(tester)
	if "--rete-prova" in args:
		add_child(load("res://scripts/prova_rete.gd").new())
	if autotest:
		print("AUTOTEST avviato. Raggiungibile: ", _bases_connected())
		for b in base_cells:
			if "--pianta" in args:
				for y in range(b.y - 15, b.y + 16):
					var riga := ""
					for x in range(b.x - 15, b.x + 16):
						var q := Vector2i(x, y)
						riga += " " if not in_bounds(q) else ("T" if occ[y * W + x] is ResourceNode and occ[y * W + x].res_type == "legno" else ("o" if occ[y * W + x] != null else ".~#=^:"[terrain[y * W + x]]))
					print(riga)
			var vicine := cells_around(b, 14)
			print("SPAZIO ", b, " prato ", vicine.filter(func(c): return in_bounds(c) and terrain[c.y * W + c.x] == Data.T.GRASS).size(),
				" libere ", vicine.filter(func(c): return libera(c) and raggiunte.has(c)).size(),
				" posti 3x3 ", vicine.filter(func(c): return can_place("caserma", c) and raggiunte.has(c) and _margin_free(c, Vector2i(3, 3))).size(),
				" castello ", find_build_spot("castello", b, 4, 26), " duomo ", find_build_spot("duomo", b, 6, 30))


func _al_computer(f: int) -> void:
	var ai := AI.new()
	ai.setup(f, cfg["diff"])
	add_child(ai)
	ais.append(ai)


## Che popolo guida ogni fazione: chi gioca, gli avversari (il primo si può scegliere, gli altri sono a caso, mai due uguali) e i difensori.
func _popoli() -> Array:
	if cfg.has("popoli"):  # online: già decisi nella stanza
		return cfg["popoli"] + [Data.FACTIONS.size() - 1]
	var io := int(cfg["faction"])
	var altri: Array = range(Data.FACTIONS.size() - 1).filter(func(p): return p != io)
	var caso := RandomNumberGenerator.new()
	caso.seed = hash([int(cfg.get("partita", 1)), SEED, "rivale"])
	_mescola(altri, caso)
	var primo := int(cfg.get("rivale", -1))
	if primo in altri:
		altri.erase(primo)
		altri.push_front(primo)
	return [io] + altri.slice(0, clampi(int(cfg.get("avversari", 1)), 1, 3)) + [Data.FACTIONS.size() - 1]


func _mescola(a: Array, caso: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := caso.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


func _gen_terrain() -> void:
	terrain = Mappa.griglia("terreno")
	monti = Mappa.griglia("monti")
	dentro = Mappa.griglia("dentro")
	occ.resize(W * H)
	occ.fill(null)
	strada_d = Mappa.griglia("strada_d")
	for y in H:
		for x in W:
			if terrain[y * W + x] == Data.T.PASS:
				pass_cells.append(Vector2i(x, y))
	for p in Mappa.dati()["passi"]:
		pass_centers.append([p[0], Data.cell_center(Vector2i(int(p[1]), int(p[2])))])


## Sceglie il luogo storico e un paese di partenza per ogni giocatore, tutti a una marcia simile dal luogo.
## Le marce sono già misurate nel file della mappa, senza contare i passi alti: è equo anche d'inverno. Dipende solo da cfg.
func _scegli_citta() -> void:
	var caso := RandomNumberGenerator.new()
	caso.seed = hash([int(cfg.get("partita", 1)), SEED, "citta"])
	var d := Mappa.dati()
	var tipi: Array = d["luoghi"].keys()
	_mescola(tipi, caso)
	if cfg.get("luogo", "caso") in tipi:
		tipi = [cfg["luogo"]]
	var paesi := Mappa.partenze()
	var liste: Array = []
	for f in Data.NEUTRALI:  # sul Trentino intero ogni popolo parte da un paese suo, se ce n'è uno
		var miei := range(paesi.size()).filter(func(i): return paesi[i][2] in [-1, Data.popoli[f]])
		liste.append(miei if not miei.is_empty() else range(paesi.size()))
	var scelta: Array = []
	var migliore := INF
	for id in tipi:
		var gruppi: Array = [[]]
		for f in Data.NEUTRALI:
			var nuovi: Array = []
			for gr in gruppi:
				for i in liste[f]:
					if not i in gr and float(d["marce"][i][id]) >= 14.0:
						nuovi.append(gr + [i])
			gruppi = nuovi
		var buoni: Array = []
		for gr in gruppi:
			var marce: Array = gr.map(func(i): return float(d["marce"][i][id]))
			var q: float = (marce.max() - marce.min()) / (marce.max() + marce.min())
			var tra := INF
			for a in gr:
				for b in gr:
					if a != b:
						tra = minf(tra, float(d["tra"][a][b]))
			if tra < 0.0:  # un paese che non si raggiunge
				continue
			q += maxf(0.0, 60.0 - tra) * 0.004  # meglio non troppo vicini
			if q < migliore:
				migliore = q
				scelta = [id, gr, marce]
			if q <= 0.12:
				buoni.append([id, gr, marce])
		if not buoni.is_empty():
			scelta = buoni[caso.randi() % buoni.size()]
			break
	luogo_id = scelta[0]
	var vicino: float = scelta[2].min()
	for f in Data.NEUTRALI:
		base_cells.append(paesi[scelta[1][f]][1])
		base_nomi.append(paesi[scelta[1][f]][0])
		var in_piu: float = (scelta[2][f] - vicino) / (scelta[2][f] + vicino)
		vantaggio[f] = in_piu if in_piu > 0.09 else 0.0
	if autotest:
		print("MAPPA ", d["id"], " ", d["misura"], " ", W, "x", H, " popoli ", Data.popoli, " PAESI ", base_nomi, " luogo ", luogo_id, " marce ", scelta[2], " scorte in più ", vantaggio)


func _init_astar() -> void:
	for f in Data.NEUTRALI + 1:
		var g := AStarGrid2D.new()
		g.region = Rect2i(0, 0, W, H)
		g.cell_size = Vector2(Data.TILE, Data.TILE)
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.update()
		grids.append(g)
	for y in H:
		for x in W:
			var c := Vector2i(x, y)
			var t := terrain[y * W + x]
			if t == Data.T.WATER or t == Data.T.ROCK:
				set_solid(c, true)
			elif t in PESO:
				for g in grids:
					g.set_point_weight_scale(c, PESO[t])


## open_for: fazione che può comunque passare (porte), -1 nessuna.
func set_solid(c: Vector2i, solid: bool, open_for := -1) -> void:
	for f in Data.NEUTRALI + 1:
		grids[f].set_point_solid(c, solid and (open_for < 0 or Data.nemici(f, open_for)))


func _tile_color(x: int, y: int) -> Color:
	var t := terrain[y * W + x]
	match t:
		Data.T.WATER:
			return Color(0.27, 0.43, 0.54)
		Data.T.FORD:
			return Color(0.50, 0.63, 0.65)
		Data.T.ROCK:
			if dentro[y * W + x] == 0:
				return Color(0.80, 0.73, 0.58)
			if monti[y * W + x] == 1:
				return Color(0.84, 0.70, 0.60)
			if monti[y * W + x] == 3:
				return Color(0.95, 0.94, 0.90)
			return Color(0.62, 0.55, 0.45)
		Data.T.PASS:
			return Color(0.70, 0.63, 0.45)
		Data.T.SCREE:
			return Color(0.72, 0.68, 0.53)
	if _near_terrain(Vector2i(x, y), Data.T.WATER, 1):
		return Color(0.58, 0.56, 0.38)
	return Color(0.47, 0.49, 0.29)


func _build_map_view() -> void:
	minimap_image = Image.create_empty(W, H, false, Image.FORMAT_RGB8)
	for y in H:
		for x in W:
			minimap_image.set_pixel(x, y, Color(0.62, 0.36, 0.26) if occ[y * W + x] is Borgo else _tile_color(x, y))
	suolo = Terra.new()
	suolo.subito = "--shot" in OS.get_cmdline_user_args()
	add_child(suolo)
	for b in base_cells:
		suolo.corte(b)


func _road_dist(c: Vector2i) -> float:
	return float(strada_d[c.y * W + c.x]) if in_bounds(c) else 99.0


## Il luogo storico di questa partita, dove sta davvero, e i paesaggi naturali della mappa.
func _place_luogo() -> void:
	_nuovo_luogo(luogo_id)
	for id in Mappa.dati()["paesaggi"]:
		var p := Paesaggio.new()
		p.setup(id, Mappa.posto(id))
		paesaggi.append(p)
		if p.solido():
			for y in p.lati.y:
				for x in p.lati.x:
					occ[(p.angolo.y + y) * W + p.angolo.x + x] = p
					set_solid(p.angolo + Vector2i(x, y), true)


func _nuovo_luogo(id: String) -> Luogo:
	var l := Luogo.new()
	l.setup_luogo(id, Mappa.posto(id))
	luoghi.append(l)
	by_id[l.sid] = l
	for c in l.cells():
		occ[c.y * W + c.x] = l
		set_solid(c, true)
	return l


## Fa comparire un luogo storico a partita iniziata, al suo posto vero, coi suoi difensori.
## Con "f" lo dà subito a quella fazione: porta chiusa e difensori spariti. Se c'è già, usa quello.
## Torna null se la mappa non contiene quel posto o se lì qualcuno ha costruito.
func evoca_luogo(id: String, f := -1) -> Luogo:
	var l: Luogo = null
	for x in luoghi:
		if x.type_id == id:
			l = x
	if l == null:
		if not Mappa.ha_luogo(id):
			return null
		var r := Rect2i(Mappa.posto(id), Data.LUOGHI[id]["lati"])
		var celle: Array = range(r.size.x * r.size.y).map(func(i): return r.position + Vector2i(i % r.size.x, i / r.size.x))
		if celle.any(func(c): return occ[c.y * W + c.x] is Building):
			return null
		for c in celle:
			if occ[c.y * W + c.x] is ResourceNode:
				occ[c.y * W + c.x].deplete()
		l = _nuovo_luogo(id)
		_in_scena(l)
		_nudge_units_out(l)
		if f < 0:
			l.schiera()
		fog.update_faction(me)
	if f >= 0:
		for u in l.difensori:
			if alive(u):
				u.sparisce = true
				u.die()
		l.difensori.clear()
		l.hp = l.max_hp
		l.presa = 0.0
		if l.faction != f:
			on_luogo_preso(l, f)
	return l


## Un luogo arrivato dopo: agisce e si disegna subito dopo gli altri, anche a partita ripresa.
func _in_scena(l: Luogo) -> void:
	entities.add_child(l)
	entities.move_child(l, luoghi[luoghi.size() - 2].get_index() + 1)
	if not headless:
		fog.aggiungi_scena(l, Data.cell_of(l.position))
		fog.visto[Data.cell_of(l.position).y * W + Data.cell_of(l.position).x] = 255


## Il luogo storico tenuto da una fazione; se non ne tiene, il primo della partita.
func luogo_di(f: int) -> Luogo:
	for l in luoghi:
		if l.faction == f:
			return l
	return luoghi[0]


func _place_borghi() -> void:
	var n := 0
	for v in Mappa.dati()["borghi"]:
		var a := Vector2i(int(v[1]), int(v[2]))
		n += 1
		if v[0] in base_nomi or _dist_to_bases(a + Vector2i(3, 3)) < 16.0:
			continue
		var b := Borgo.new()
		b.setup_borgo(v[0], a, v[3], n, Mappa.dati()["id"] in ["fassa", "fiemme"])
		borghi.append(b)
		by_id[b.sid] = b


## Lunghezza della strada, in caselle, contando il terreno lento.
func _strada(da: Vector2i, a: Vector2i) -> float:
	var ids: Array = grids[0].get_id_path(da, a)
	var tot := 0.0
	for i in range(1, ids.size()):
		var c: Vector2i = ids[i]
		tot += Vector2(c - ids[i - 1]).length() * float(PESO.get(terrain[c.y * W + c.x], 1.0))
	return tot


## I monti sono già nel dipinto. Qui vanno solo i massi delle marocche.
func _place_cliffs() -> void:
	for y in H:
		for x in W:
			if terrain[y * W + x] == Data.T.SCREE:
				_add_boulders(Vector2i(x, y))


func _add_boulders(c: Vector2i) -> void:
	var k := absi((c.x * 73856093) ^ (c.y * 19349663)) >> 3
	if k % 7 == 0:  # qualche casella resta quasi sgombra
		return
	var r := Rupe.new()
	r.cell = c
	r.modello = "sasso%d" % (k % 6)
	r.position = Data.cell_center(c) + Vector2(k % 11 - 5, (k / 11) % 11 - 5)
	zolla(c).add_child(r)
	rupi.append(r)


## Il pezzo di bosco che contiene una casella: alberi e massi lontani dalla visuale si spengono tutti insieme.
func zolla(c: Vector2i) -> Node2D:
	var k := c / ZOLLA
	if not zolle.has(k):
		var n := Node2D.new()
		n.y_sort_enabled = true
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		entities.add_child(n)
		zolle[k] = n
	return zolle[k]


func _accendi_zolle() -> void:
	var v := view_rect().grow(140.0)
	riquadro = v
	for k in zolle:
		var r := Rect2(Vector2(k) * ZOLLA * Data.TILE, Vector2(ZOLLA, ZOLLA) * Data.TILE)
		var q := Rect2(Arte.iso(r.position), Vector2.ZERO)
		for p in [Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			q = q.expand(Arte.iso(p))
		zolle[k].visible = v.intersects(q)


func _build_minimap_image() -> void:
	for r in resources:
		var c: Color = Color(0.24, 0.33, 0.21)
		if r.res_type != "legno":
			c = Data.RES_COLOR[r.res_type].darkened(0.1)
		minimap_image.set_pixel(r.cell.x, r.cell.y, c)


func _place_resources() -> void:
	# risorse vicino a ogni villaggio: stesse quantità per tutti
	for i in Data.NEUTRALI:
		var b: Vector2i = base_cells[i]
		var s := 1 if b.x < W / 2 else -1
		_scorta(i, "cibo", b + Vector2i(5, 4) * s, 8, 125.0)
		_scorta(i, "argento", b + Vector2i(8, -6) * s, 7, 400.0)
		_scorta(i, "pietra", b + Vector2i(-7, 7) * s, 6, 300.0)
		_scorta(i, "cibo", b + Vector2i(-8, -9) * s, 5, 220.0, "cervi")
		_scorta(i, "legno", b + Vector2i(-1, -13) * s, 26, 100.0)
		_scorta(i, "legno", b + Vector2i(0, 14) * s, 18, 100.0)
	# la vena ricchissima accanto alle miniere dei Canopi
	for l in luoghi:
		if Data.LUOGHI[l.type_id].has("vein"):
			var n := 0
			for c in cells_around(l.angolo + Vector2i(1, 1), 5):
				if n < 8 and l.edge_distance(Data.cell_center(c)) > Data.TILE and libera(c):
					add_resource("argento", c, Data.LUOGHI[l.type_id]["vein"] / 8.0, "vena")
					n += 1
	# miniere, cave e selvaggina nelle valli, dove c'erano davvero
	var quanto := {"argento": 400.0, "pietra": 350.0, "cibo": 125.0}
	for r in Mappa.dati()["risorse"]:
		var c := Vector2i(int(r[2]), int(r[3]))
		if _dist_to_bases(c) > 14.0:
			_cluster(r[0], c, 5 if r[0] == "cibo" else 6, 220.0 if r[1] == "cervi" else quanto[r[0]], r[1])
	# pesci nei fiumi e nei laghi: cibo anche d'inverno
	var passo := 0
	for y in H:
		for x in W:
			if terrain[y * W + x] == Data.T.WATER and _near_terrain(Vector2i(x, y), Data.T.GRASS, 1):
				passo += 1
				if passo % 12 == 0:
					add_resource("cibo", Vector2i(x, y), 500.0, "pesce")
	# boschi: ogni albero della mappa è vero e si può abbattere. Dove crescono lo dice il file della mappa
	var bosco := Mappa.griglia("bosco")
	for i in bosco.size():
		if bosco[i] == 1:
			var c := Vector2i(i % W, i / W)
			if libera(c) and _dist_to_bases(c) >= 9.0:
				add_resource("legno", c, 100.0)


func libera(c: Vector2i) -> bool:
	return in_bounds(c) and terrain[c.y * W + c.x] == Data.T.GRASS and occ[c.y * W + c.x] == null and borgo[c.y * W + c.x] == 0


## Mette esattamente count risorse nelle caselle libere e raggiungibili più vicine al punto indicato.
func _scorta(f: int, t: String, centro_s: Vector2i, count: int, amt: float, kind := "") -> void:
	var b: Vector2i = base_cells[f]
	var n := 0
	for c in cells_around(centro_s, 16):
		if n >= count:
			return
		var d := Vector2(c).distance_to(Vector2(b))
		if libera(c) and raggiunte.has(c) and d >= (8.0 if t == "legno" else 5.0) and d <= 19.0 and _road_dist(c) >= 1.0:
			add_resource(t, c, amt, kind)
			n += 1


## Le caselle collegate ai villaggi quando i passi alti sono chiusi.
func _raggiungi() -> void:
	var coda: Array = base_cells.map(func(b): return b + Vector2i(0, 3))
	for c in coda:
		raggiunte[c] = true
	while not coda.is_empty():
		var c: Vector2i = coda.pop_back()
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + o
			if not raggiunte.has(n) and walkable(n) and terrain[n.y * W + n.x] != Data.T.PASS:
				raggiunte[n] = true
				coda.append(n)


func _dist_to_bases(c: Vector2i) -> float:
	var best := INF
	for b in base_cells:
		best = minf(best, Vector2(c).distance_to(Vector2(b)))
	return best


func _near_terrain(c: Vector2i, t: int, r: int) -> bool:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var n := c + Vector2i(dx, dy)
			if in_bounds(n) and terrain[n.y * W + n.x] == t:
				return true
	return false


func _cluster(t: String, center: Vector2i, count: int, amt: float, kind := "") -> void:
	var placed := 0
	for c in cells_around(center, 4):
		if placed >= count:
			break
		if libera(c):
			add_resource(t, c, amt, kind)
			placed += 1


func cells_around(center: Vector2i, rad: int) -> Array:
	var out: Array = []
	for dy in range(-rad, rad + 1):
		for dx in range(-rad, rad + 1):
			out.append(center + Vector2i(dx, dy))
	out.sort_custom(_cmp_cells.bind(center))
	return out


func _cmp_cells(a: Vector2i, b: Vector2i, center: Vector2i) -> bool:
	var da := (a - center).length_squared()
	var db := (b - center).length_squared()
	if da != db:
		return da < db
	if a.y != b.y:
		return a.y < b.y
	return a.x < b.x


func _spawn_start(f: int) -> void:
	var b: Vector2i = base_cells[f]
	var tc := place_building("municipio", b - Vector2i(1, 1), f, true)
	var s := 1 if b.x < W / 2 else -1
	for o in [Vector2i(-1, 3), Vector2i(1, 3), Vector2i(3, 1)]:
		spawn_unit("villico", f, Data.cell_center(b + o * s))
	spawn_unit("esploratore", f, Data.cell_center(b + Vector2i(3, -1) * s))
	tc.rally = null


func _bases_connected() -> bool:
	return range(1, Data.NEUTRALI).all(func(f): return not grids[0].get_id_path(base_cells[0] + Vector2i(0, 3), base_cells[f] + Vector2i(0, 3)).is_empty())


# ================================================================ griglia

func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < W and c.y < H


func walkable(c: Vector2i, f := 0) -> bool:
	if trucchi.attivo("scala"):  # niente è un ostacolo, dentro la mappa
		return in_bounds(c) and dentro[c.y * W + c.x] != 0
	return in_bounds(c) and not grids[f].is_point_solid(c)


func terrain_at(c: Vector2i) -> int:
	if not in_bounds(c):
		return Data.T.ROCK
	return terrain[c.y * W + c.x]


func speed_mult(p: Vector2, alpino := false) -> float:
	var t := terrain_at(Data.cell_of(p))
	var m := 1.0
	if t == Data.T.FORD:
		m = 0.55
	elif t == Data.T.PASS and not alpino:
		m = 0.6
	elif t == Data.T.SCREE and not alpino:
		m = Data.SCREE_SPEED
	if is_winter() and not alpino:
		m *= Data.SNOW_SPEED
	return m


func nearest_walkable(c: Vector2i, maxr: int, f := 0) -> Vector2i:
	if walkable(c, f):
		return c
	for r in range(1, maxr + 1):
		var best := Vector2i(-1, -1)
		var bd := 1 << 30
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var n := c + Vector2i(dx, dy)
				if walkable(n, f):
					var dd := dx * dx + dy * dy
					if dd < bd:
						bd = dd
						best = n
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


## Percorso per una fazione. Se la meta è chiusa (mura) arriva il più vicino possibile e path_partial è vero.
const PISTA_VICINI := 12.0 * Data.TILE  # chi parte e arriva entro questa distanza segue la stessa strada
const PISTA_LUNGA := 40.0 * Data.TILE

var _pista := {}  # l'ultima strada lunga trovata in questo passo di gioco: una schiera la condivide


## La strada da un punto all'altro. Nelle marce lunghe la cerca il primo della schiera: gli altri
## lo raggiungono, fanno con lui il tratto di mezzo e alla fine vanno ciascuno al proprio posto.
func find_path(from: Vector2, to: Vector2, f: int) -> PackedVector2Array:
	if trucchi.attivo("scala"):
		path_partial = false
		if walkable(Data.cell_of(to), f):
			return PackedVector2Array([to])
		var vicina := nearest_walkable(Data.cell_of(to), 30, f)
		return PackedVector2Array([Data.cell_center(vicina)]) if vicina.x >= 0 else PackedVector2Array()
	if from.distance_to(to) < PISTA_LUNGA:
		return _cerca_strada(from, to, f)
	if _pista.get("tick", -1) == tick and _pista["f"] == f and from.distance_to(_pista["da"]) < PISTA_VICINI and to.distance_to(_pista["a"]) < PISTA_VICINI:
		var mezzo: PackedVector2Array = _pista["mezzo"]
		var testa := _cerca_strada(from, mezzo[0], f)
		if not testa.is_empty() and not path_partial:
			var coda := _cerca_strada(mezzo[mezzo.size() - 1], to, f)
			if not coda.is_empty() and not path_partial:
				testa.append_array(mezzo.slice(1))
				testa.append_array(coda)
				return testa
	var out := _cerca_strada(from, to, f)
	if out.is_empty() or path_partial:
		return out
	var i := 0
	while i < out.size() and out[i].distance_to(from) < PISTA_VICINI:
		i += 1
	var j := out.size() - 1
	while j >= 0 and out[j].distance_to(to) < PISTA_VICINI:
		j -= 1
	if j > i:
		_pista = {"tick": tick, "f": f, "da": from, "a": to, "mezzo": out.slice(i, j + 1)}
	return out


func _cerca_strada(from: Vector2, to: Vector2, f: int) -> PackedVector2Array:
	path_partial = false
	var out := PackedVector2Array()
	var a := nearest_walkable(Data.cell_of(from), 4, f)
	var tc := Data.cell_of(to)
	var open := walkable(tc, f)
	if open and from.distance_to(to) < 192.0 and terrain_at(tc) == Data.T.GRASS and line_clear(from, to, f) and not _taglia_massi(from, to):
		out.append(to)
		return out
	var b := tc if open else nearest_walkable(tc, 8, f)
	if a.x < 0 or b.x < 0:
		return out
	if a == b:
		out.append(to if open else Data.cell_center(b))
		return out
	var ids: Array[Vector2i] = grids[f].get_id_path(a, b, true)
	if ids.is_empty():
		return out
	path_partial = ids[ids.size() - 1] != b
	var pts := PackedVector2Array()
	for i in range(1, ids.size()):
		pts.append(Data.cell_center(ids[i]))
	if pts.is_empty():
		pts.append(Data.cell_center(a))
	if tc == b and open and not path_partial:
		pts[pts.size() - 1] = to
	return _smooth(from, pts, f)


func _smooth(from: Vector2, pts: PackedVector2Array, f: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cur := from
	var i := 0
	while i < pts.size():
		var j := mini(pts.size() - 1, i + 8)
		while j > i and (not line_clear(cur, pts[j], f) or _taglia_massi(cur, pts[j])):
			j -= 1
		out.append(pts[j])
		cur = pts[j]
		i = j + 1
	return out


## Una scorciatoia da prato a prato non deve finire in mezzo alle marocche: la strada giusta le aggira.
func _taglia_massi(a: Vector2, b: Vector2) -> bool:
	if terrain_at(Data.cell_of(a)) == Data.T.SCREE or terrain_at(Data.cell_of(b)) == Data.T.SCREE:
		return false
	var passi := int(a.distance_to(b) / 16.0)
	for k in range(1, passi):
		if terrain_at(Data.cell_of(a.lerp(b, float(k) / passi))) == Data.T.SCREE:
			return true
	return false


func line_clear(a: Vector2, b: Vector2, f: int) -> bool:
	var dist := a.distance_to(b)
	var steps := int(dist / 8.0) + 1
	for k in steps + 1:
		var p := a.lerp(b, float(k) / float(steps))
		for o in [Vector2(-5, -5), Vector2(5, -5), Vector2(-5, 5), Vector2(5, 5)]:
			if not walkable(Data.cell_of(p + o), f):
				return false
	return true


func approach_point(target, from: Vector2, f := 0) -> Vector2:
	if target is Unit:
		return target.position
	if target is Building and target.is_farm():
		return target.position
	var rc: Rect2i
	if target is Building:
		rc = Rect2i(target.cell, target.lati)
	else:
		rc = Rect2i(target.cell, Vector2i(1, 1))
	var best := Vector2.ZERO
	var found := false
	var bd := INF
	for y in range(rc.position.y - 1, rc.end.y + 1):
		for x in range(rc.position.x - 1, rc.end.x + 1):
			var inside_x := x >= rc.position.x and x < rc.end.x
			var inside_y := y >= rc.position.y and y < rc.end.y
			if inside_x == inside_y:
				continue  # dentro, oppure un angolo
			var c := Vector2i(x, y)
			if not walkable(c, f):
				continue
			var p := Data.cell_center(c)
			var dd := p.distance_squared_to(from)
			# accanto a un muro conta il lato giusto: quello opposto può richiedere un giro lunghissimo
			if target is Building and target.is_wall() and dd < 250000.0 and not line_clear(from, p, f):
				dd += 1000000.0
			if dd < bd:
				bd = dd
				best = p
				found = true
	if not found:
		return target.position
	return best


func has_free_side(c: Vector2i) -> bool:
	for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if walkable(c + o):
			return true
	return false


# ================================================================ entità

func add_resource(t: String, c: Vector2i, amt: float, kind := "") -> void:
	if kind != "pesce" and (not walkable(c) or terrain_at(c) != Data.T.GRASS):
		return
	for l in luoghi + paesaggi:  # niente alberi accanto ai luoghi: si devono vedere e poter assediare
		if kind != "vena" and Rect2i(l.angolo, l.lati).grow(4 if l is Luogo else 2).has_point(c):
			return
	var r := ResourceNode.new()
	r.setup(t, c, amt, (c.x * 7 + c.y * 13) % 17)
	if kind != "" and kind != "vena":
		r.kind = kind
		r.type_id = kind
	zolla(c).add_child(r)
	resources.append(r)
	_in_zona(r)
	if not headless:
		fog.aggiungi_scena(r, c)
	by_id[r.sid] = r
	occ[c.y * W + c.x] = r
	set_solid(c, true)


func _in_zona(r: ResourceNode) -> void:
	var k := [r.res_type, r.cell / CERCA]
	if not per_zona.has(k):
		per_zona[k] = []
	per_zona[k].append(r)


func can_place(t: String, c: Vector2i, f := -1) -> bool:
	var s := Data.lati(t)
	# una porta si può aprire in un proprio tratto di muro
	if f >= 0 and Data.BUILDINGS[t].get("gate", false) and in_bounds(c):
		var o = occ[c.y * W + c.x]
		if o is Building and o.faction == f and o.is_wall() and not o.is_gate():
			return true
	for y in s.y:
		for x in s.x:
			var n := c + Vector2i(x, y)
			if not in_bounds(n) or terrain[n.y * W + n.x] != Data.T.GRASS or occ[n.y * W + n.x] != null or borgo[n.y * W + n.x] != 0:
				return false
	return true


func place_building(t: String, c: Vector2i, f: int, built: bool) -> Building:
	var b := Building.new()
	b.setup(t, c, f, built)
	entities.add_child(b)
	buildings.append(b)
	by_id[b.sid] = b
	if f != me:
		b.visible = fog.is_explored(c)
	for n in b.cells():
		occ[n.y * W + n.x] = b
		if not b.is_farm():
			set_solid(n, true, f if b.is_gate() else -1)
	if not b.is_farm():
		_nudge_units_out(b)
	return b


func _nudge_units_out(b: Building) -> void:
	var r := b.rect().grow(2)
	for u in units:
		if r.has_point(u.position):
			var c := nearest_walkable(Data.cell_of(u.position), 4, u.faction)
			if c.x >= 0 and u.inside == null and not walkable(Data.cell_of(u.position), u.faction):
				u.position = Data.cell_center(c)
				u.reset_physics_interpolation()


func spawn_unit(t: String, f: int, p: Vector2) -> Unit:
	var u := Unit.new()
	u.setup(t, f, p)
	entities.add_child(u)
	units.append(u)
	by_id[u.sid] = u
	u.reset_physics_interpolation()
	if f != me:
		u.visible = fog.is_visible_pos(p)
	return u


func spawn_from_building(b: Building, ut: String) -> void:
	var toward := b.position + Vector2(0, 200)
	if typeof(b.rally) == TYPE_VECTOR2:
		toward = b.rally
	elif alive(b.rally):
		toward = b.rally.position
	var spot := approach_point(b, toward, b.faction)
	var u := spawn_unit(ut, b.faction, spot)
	factions[b.faction]["pop"] += 1  # si conta subito: più edifici nello stesso istante non superano il limite
	if typeof(b.rally) == TYPE_VECTOR2:
		u.cmd_move(b.rally)
	elif alive(b.rally):
		var r = b.rally
		if u.is_worker() and (r is ResourceNode or (r is Building and r.is_farm() and r.built)):
			u.cmd_gather(r)
		elif u.is_worker() and r is Building and not r.built:
			u.cmd_build(r)
		else:
			u.cmd_move(r.position)


static func alive(e) -> bool:
	return is_instance_valid(e) and not e.dead


func on_entity_died(e) -> void:
	_forget(e)
	by_id.erase(e.sid)
	if e is Unit:
		units.erase(e)
		if alive(e.inside):  # chi muore al riparo libera il posto
			e.inside.garrison.erase(e)
		elif not e.sparisce:
			if not Caduto.metti(e):
				effects.add_death(e.position, Data.fazione(e.faction)["color"])
			hud.sfx.qui("cade", e.position)
	elif e is Building:
		buildings.erase(e)
		for n in e.cells():
			if occ[n.y * W + n.x] == e:
				occ[n.y * W + n.x] = null
			set_solid(n, false)
		if not e.is_farm():
			effects.add_rubble(e.rect())
			hud.sfx.qui("crollo", e.position)
			if autotest:
				print("  distrutto ", e.type_id, " della fazione ", e.faction, " al minuto ", snappedf(game_time / 60.0, 0.1))


func on_resource_depleted(r: ResourceNode) -> void:
	_forget(r)
	by_id.erase(r.sid)
	resources.erase(r)
	per_zona[[r.res_type, r.cell / CERCA]].erase(r)
	occ[r.cell.y * W + r.cell.x] = null
	set_solid(r.cell, terrain_at(r.cell) == Data.T.WATER)
	minimap_image.set_pixel(r.cell.x, r.cell.y, _tile_color(r.cell.x, r.cell.y))
	hud.minimap_dirty = true


func deselect(e) -> void:
	if e in selected:
		selected.erase(e)
		e.selected = false
		hud.on_selection_changed()


func _forget(e) -> void:
	if e in selected:
		selected.erase(e)
		hud.on_selection_changed()
	for k in groups:
		groups[k].erase(e)


func on_building_complete(b: Building) -> void:
	if b.d.get("toll", false):
		var c := Data.cell_of(b.position)
		if _near_terrain(c, Data.T.PASS, 8) or _near_terrain(c, Data.T.FORD, 8):
			b.income_mult = 2.0
			if b.faction == me:
				hud.show_message("Dogana vicina a un passo: pedaggi doppi.")
	if b.type_id == "duomo":
		for f in Data.NEUTRALI:  # le campane si sentono in tutta la valle
			fog.esplora(f, Data.cell_of(b.position), 5)
		hud.annuncia("%s ha finito il Duomo di San Vigilio. Se resiste %d minuti, vince." % [
			Data.chi(b.faction), int(Data.TENUTA_DUOMO / 60.0)])
		hud.sfx.play("campana")
	elif b.faction == me and not b.is_wall():
		hud.show_message("%s: costruzione finita." % b.d["name"])
		hud.sfx.play("costruito")
	if b.selected:
		hud.on_selection_changed()


# ================================================================ economia

## Messaggio per chi guida la fazione f, se sta giocando qui.
func say(f: int, t: String) -> void:
	if f == me:
		hud.show_message(t)


func can_afford(f: int, cost: Dictionary) -> bool:
	var res: Dictionary = factions[f]["res"]
	for k in cost:
		if res[k] < float(cost[k]) - 0.001:
			return false
	return true


func missing_text(f: int, cost: Dictionary) -> String:
	var res: Dictionary = factions[f]["res"]
	var parts: Array = []
	for k in Data.RES_ORDER:
		if cost.has(k) and res[k] < float(cost[k]):
			parts.append("%d %s" % [ceili(float(cost[k]) - res[k]), Data.RES_LABEL[k].to_lower()])
	return "Servono ancora " + ", ".join(parts) + "."


func pay(f: int, cost: Dictionary) -> void:
	for k in cost:
		factions[f]["res"][k] -= float(cost[k])


func refund(f: int, cost: Dictionary) -> void:
	for k in cost:
		factions[f]["res"][k] += float(cost[k])


func pop_room(f: int) -> int:
	return mini(factions[f]["cap"], Data.POP_LIMIT) - factions[f]["pop"]


## Addestra dividendo le unità fra gli edifici indicati: ogni volta sceglie la coda più corta.
func train_many(bs: Array, ut: String, count: int) -> int:
	if bs.is_empty():
		return 0
	var f: int = bs[0].faction
	if not can_train(f, ut) and not bs.all(func(b): return b.milano):
		say(f, "%s: serve l'%s." % [Data.UNITS[ut]["name"], Data.AGES[int(Data.UNITS[ut]["age"]) - 1]])
		return 0
	var cost: Dictionary = Data.UNITS[ut]["cost"]
	var n := 0
	for i in count:
		var best = null
		for b in bs:
			if b.built and ut in b.d.get("trains", []) and b.queue.size() < 10 \
					and (best == null or b.queue.size() < best.queue.size()):
				best = b
		if best == null:
			break
		if al_limite(f, ut):
			if n == 0:
				say(f, "%s: ne hai già il massimo (%d)." % [Data.UNITS[ut]["name"], int(Data.UNITS[ut]["limit"])])
			break
		if not can_afford(f, cost):
			if n == 0:
				say(f, missing_text(f, cost))
			break
		pay(f, cost)
		best.queue.append(ut)
		n += 1
	if n > 0 and pop_room(f) <= 0:
		say(f, "Popolazione al massimo: costruisci altre case.")
	return n


func train(b: Building, ut: String, count := 1) -> int:
	return train_many([b], ut, count)


## Annulla una voce della coda: l'ultima, oppure la numero i se è ancora "voce".
func cancel_train(b: Building, i := -1, voce := "") -> void:
	if b.queue.is_empty() or i >= b.queue.size() or (i >= 0 and b.queue[i] != voce):
		return
	var ut: String = b.queue.pop_at(i)
	if i == 0:
		b.train_t = 0.0
	if ut == "@eta":
		factions[b.faction]["aging"] = false
		refund(b.faction, Data.AGE_UP[age(b.faction) + 1]["cost"])
	elif ut.begins_with("#"):
		factions[b.faction]["techs"].erase(ut.substr(1))
		refund(b.faction, Data.TECHS[ut.substr(1)]["cost"])
	else:
		refund(b.faction, Data.UNITS[ut]["cost"])
	if b.queue.is_empty():
		b.train_t = 0.0


# ================================================================ ere

func age(f: int) -> int:
	return factions[f]["age"]


func can_build(f: int, t: String) -> bool:
	if t == "duomo" and not duomo_costruibile():
		return false
	var d: Dictionary = Data.BUILDINGS[t]
	return Data.allowed_for(d, f) and int(d.get("age", 1)) <= age(f)


## Le unità speciali hanno un massimo per giocatore, contando anche quelle in addestramento.
func al_limite(f: int, ut: String) -> bool:
	if not Data.UNITS[ut].has("limit"):
		return false
	var n := units.filter(func(u): return u.faction == f and u.type_id == ut).size()
	for l in luoghi + buildings.filter(func(b): return b.milano):
		if l.faction == f:
			n += l.queue.count(ut)
	return n >= int(Data.UNITS[ut]["limit"])


func can_train(f: int, ut: String) -> bool:
	var d: Dictionary = Data.UNITS[ut]
	return Data.allowed_for(d, f) and int(d.get("age", 1)) <= age(f)


## Restituisce "" se la fazione può avanzare d'era, altrimenti il motivo.
func age_up_problem(f: int) -> String:
	var next := age(f) + 1
	if next > 4:
		return "Hai raggiunto l'ultima era."
	if factions[f]["aging"]:
		return "Avanzamento già in corso."
	var info: Dictionary = Data.AGE_UP[next]
	var found := {}
	for b in buildings:
		if b.faction == f and b.built and b.type_id in info["needs"]:
			found[b.type_id] = true
	if found.size() < 2:
		var names: Array = []
		for t in info["needs"]:
			if Data.allowed_for(Data.BUILDINGS[t], f):
				names.append(Data.BUILDINGS[t]["name"])
		return "Servono due edifici fra: " + ", ".join(names) + "."
	if not can_afford(f, info["cost"]):
		return missing_text(f, info["cost"])
	return ""


func start_age_up(b: Building) -> bool:
	var f := b.faction
	var problem := age_up_problem(f)
	if problem != "":
		say(f, problem)
		return false
	pay(f, Data.AGE_UP[age(f) + 1]["cost"])
	factions[f]["aging"] = true
	b.queue.push_front("@eta")
	b.train_t = 0.0
	return true


func complete_age_up(b: Building) -> void:
	var f := b.faction
	factions[f]["aging"] = false
	factions[f]["age"] = mini(4, age(f) + 1)
	for q in buildings:
		if q.faction == f and not q.dead:
			q.rinnova()
	var name: String = Data.AGES[age(f) - 1]
	var who := Data.chi(f)
	if f == me:
		hud.show_message("%s entra nell'%s." % [who, name] + " Gli edifici si rinnovano e si rinforzano.")
	else:
		hud.show_message("Voci dalle valli: %s entra nell'%s." % [who, name])
	hud.sfx.play("era" if f == me else "campana")
	if autotest:
		print("  la fazione ", f, " entra nell'", name, " al minuto ", snappedf(game_time / 60.0, 0.1))
	hud.on_selection_changed()


# ================================================================ tecnologie

## Somma degli effetti di una chiave per la fazione (vedi Data.TECHS).
func fx(f: int, key: String) -> float:
	return factions[f]["fx"].get(key, 0.0)


func tech_known(f: int, id: String) -> bool:
	return factions[f]["techs"].get(id, 0) == 2


## "" se la ricerca si può avviare, altrimenti il motivo.
func tech_problem(f: int, id: String) -> String:
	var t: Dictionary = Data.TECHS[id]
	if factions[f]["techs"].has(id):
		return "Già ricercata." if tech_known(f, id) else "Ricerca in corso."
	if t.has("needs") and not tech_known(f, t["needs"]):
		return "Prima serve %s." % Data.TECHS[t["needs"]]["name"]
	if int(t["age"]) > age(f):
		return "Serve l'%s." % Data.AGES[int(t["age"]) - 1]
	if not can_afford(f, t["cost"]):
		return missing_text(f, t["cost"])
	return ""


func start_tech(b: Building, id: String) -> bool:
	if not b.built or Data.TECHS[id]["at"] != b.type_id or b.queue.size() >= 10:
		return false
	var problem := tech_problem(b.faction, id)
	if problem != "":
		say(b.faction, problem)
		return false
	pay(b.faction, Data.TECHS[id]["cost"])
	factions[b.faction]["techs"][id] = 1
	b.queue.append("#" + id)
	return true


func complete_tech(b: Building, id: String) -> void:
	factions[b.faction]["techs"][id] = 2
	somma_ricerche(b.faction)
	say(b.faction, "Ricerca completata: %s." % Data.TECHS[id]["name"])
	if b.faction == me:
		hud.sfx.play("costruito")


## Rifà i conti di tutte le ricerche che la fazione conosce.
func somma_ricerche(f: int) -> void:
	var fs: Dictionary = factions[f]
	fs["fx"] = {}
	fs["gather"] = {}
	for t in Data.TECHS:
		if not tech_known(f, t):
			continue
		var e: Dictionary = Data.TECHS[t]["fx"]
		for k in e:
			if k == "gather":
				for rt in e[k]:
					fs["gather"][rt] = fs["gather"].get(rt, 0.0) + e[k][rt]
			else:
				fs["fx"][k] = fs["fx"].get(k, 0.0) + float(e[k])


func gather_mult(f: int, rt: String) -> float:
	var m: float = 1.0 + 0.05 * (age(f) - 1) + factions[f]["gather"].get(rt, 0.0)
	if is_hungry(f):
		m *= Data.FAMINE_WORK
	return m * float(Data.fazione(f)["gather"].get(rt, 1.0)) * (1.0 + factions[f]["lavoro"]) * eventi.lavoro(f)


# ================================================================ mercato

func market_price(f: int, rt: String) -> int:
	return int(factions[f]["market"][rt])


func market_sell(f: int, rt: String) -> void:
	var res: Dictionary = factions[f]["res"]
	if res[rt] < 100.0:
		say(f, "Servono 100 di %s da vendere." % Data.RES_LABEL[rt].to_lower())
		return
	res[rt] -= 100.0
	res["argento"] += float(market_price(f, rt))
	factions[f]["market"][rt] = maxf(20.0, factions[f]["market"][rt] - Data.MARKET_STEP)


func market_buy(f: int, rt: String) -> void:
	var res: Dictionary = factions[f]["res"]
	var cost := float(market_buy_price(f, rt))
	if res["argento"] < cost:
		say(f, "Servono %d d'argento." % int(cost))
		return
	res["argento"] -= cost
	res[rt] += 100.0
	factions[f]["market"][rt] = minf(400.0, factions[f]["market"][rt] + Data.MARKET_STEP)


func market_buy_price(f: int, rt: String) -> int:
	return int(round(factions[f]["market"][rt] * 1.3))


func market_sell_special(f: int) -> void:
	var rt: String = Data.fazione(f)["special"]
	var res: Dictionary = factions[f]["res"]
	var amount := minf(20.0, floorf(res[rt]))
	if amount < 1.0:
		say(f, "Non hai %s da vendere." % Data.RES_LABEL[rt].to_lower())
		return
	res[rt] -= amount
	res["argento"] += amount * float(Data.SPECIAL_PRICE[rt])


func give_alms(f: int) -> void:
	var res: Dictionary = factions[f]["res"]
	if res["fede"] < Data.ALMS_FAITH:
		say(f, "Servono %d di fede." % int(Data.ALMS_FAITH))
		return
	res["fede"] -= Data.ALMS_FAITH
	res["cibo"] += Data.ALMS_FOOD


func _market_recover() -> void:
	for fs in factions:
		for rt in Data.MARKET_START:
			var base: float = Data.MARKET_START[rt]
			fs["market"][rt] = move_toward(fs["market"][rt], base, 0.5)


# ================================================================ stagioni

func season() -> int:
	if trucchi.attivo("inverno"):
		return Data.WINTER
	return int((game_time + season_offset) / Data.SEASON_LEN) % 4


func is_winter() -> bool:
	return season() == Data.WINTER


func year() -> int:
	return int((game_time + season_offset) / (Data.SEASON_LEN * 4.0)) + 1


func season_time_left() -> float:
	if trucchi.attivo("inverno"):
		return trucchi.manca("inverno")
	return Data.SEASON_LEN - fmod(game_time + season_offset, Data.SEASON_LEN)


func is_hungry(f: int) -> bool:
	return factions[f]["hungry"] > 0.0


## Cibo mangiato al secondo d'inverno.
func winter_eat(f: int) -> float:
	var g := 0
	for b in buildings:
		if b.faction == f and b.built and b.d.get("granary", false):
			g += 1
	return factions[f]["pop"] * Data.WINTER_EAT * (1.0 - Data.GRANARY_SAVE * mini(Data.GRANARY_MAX, g))


## Una volta al secondo: consumo invernale e carestia.
func _update_hunger() -> void:
	for f in Data.NEUTRALI:
		var fs: Dictionary = factions[f]
		if not is_winter():
			fs["hungry"] = 0.0
			continue
		var res: Dictionary = fs["res"]
		res["cibo"] = maxf(0.0, res["cibo"] - winter_eat(f))
		if res["cibo"] > 0.0:
			fs["hungry"] = 0.0
			continue
		fs["hungry"] += 1.0
		if int(fs["hungry"]) == 1:
			say(f, "Le scorte sono finite: i villici lavorano a rilento. Caccia, pesca, compra cibo o fai l'elemosina.")
		elif int(fs["hungry"]) == int(Data.FAMINE_GRACE):
			say(f, "Carestia! Le unità si indeboliscono.")
		if fs["hungry"] >= Data.FAMINE_GRACE and int(fs["hungry"]) % 4 == 0:
			for u in units.duplicate():
				if u.faction == f and not u.is_siege() and (u.is_worker() or u.hp > u.max_hp * 0.3):
					u.take_damage(1.0, null)


func _update_season() -> void:
	var s := season()
	if s == cur_season:
		return
	var first := cur_season == -1
	cur_season = s
	var winter := s == Data.WINTER
	suolo.imposta(s == 2, neve_a)
	_redraw_scenery()
	for c in pass_cells:
		if occ[c.y * W + c.x] == null:
			set_solid(c, winter)
	if winter:
		for u in units:
			if terrain_at(Data.cell_of(u.position)) == Data.T.PASS:
				var c := nearest_walkable(Data.cell_of(u.position), 6, u.faction)
				if c.x >= 0:
					u.position = Data.cell_center(c)
					u.reset_physics_interpolation()
		aval_t = 15.0
	if not first:
		var msg: String = {0: "Arriva la primavera: i passi alti sono di nuovo aperti.",
			1: "È estate.", 2: "È autunno: fai scorte e costruisci granai, l'inverno è vicino.",
			3: "È inverno: neve sulle valli, i passi alti sono chiusi, i campi non rendono e tutti mangiano le scorte."}[s]
		hud.show_message(msg)
		hud.sfx.play("neve" if winter else "stagione")
	if autotest:
		print("  stagione: ", Data.SEASONS[s], " al minuto ", snappedf(game_time / 60.0, 0.1))


func _update_avalanches(delta: float) -> void:
	for a in avalanches:
		a["t"] += delta
		if a["t"] >= 2.5 and not a["done"]:
			a["done"] = true
			effects.add_avalanche(a["p"])
			hud.sfx.qui("valanga", a["p"])
			for u in units_near(a["p"], 2.6 * Data.TILE):
				u.take_damage(Data.AVALANCHE_DAMAGE, null)
	avalanches = avalanches.filter(func(a): return a["t"] < 3.0)
	if not is_winter():
		return
	aval_t -= delta
	if aval_t > 0.0:
		return
	aval_t = Data.AVALANCHE_EVERY
	# preferisce i pendii dove ci sono unità: è lì che una valanga fa paura
	var cands: Array = []
	for u in units:
		if _near_terrain(Data.cell_of(u.position), Data.T.ROCK, 2):
			cands.append(u.position)
	var p: Vector2
	if not cands.is_empty():
		p = cands[rng.randi_range(0, cands.size() - 1)] + Vector2(rng.randf_range(-24, 24), rng.randf_range(-24, 24))
	else:
		var c: Vector2i = pass_cells[rng.randi_range(0, pass_cells.size() - 1)] if not pass_cells.is_empty() \
			else Vector2i(rng.randi_range(0, W - 1), rng.randi_range(0, H - 1))
		p = Data.cell_center(c)
	avalanches.append({"p": p, "t": 0.0, "done": false})
	effects.add_avalanche_warning(p)
	if fog.is_visible_pos(p):
		hud.show_message("Valanga! Allontana le unità dal pendio.")


# ================================================================ ricerche

func _rebuild_buckets() -> void:
	for b in buckets:
		b.clear()
	for u in units:
		if u.inside != null:
			continue
		var k := Vector2i(floori(u.position.x / BUCKET), floori(u.position.y / BUCKET))
		var m: Dictionary = buckets[u.faction]
		if m.has(k):
			m[k].append(u)
		else:
			m[k] = [u]


## only: solo le unità di questa fazione (-1 tutte). tranne: tutte meno quelle di questa fazione.
func units_near(p: Vector2, r: float, only := -1, tranne := -1) -> Array:
	var out: Array = []
	var x0 := floori((p.x - r) / BUCKET)
	var x1 := floori((p.x + r) / BUCKET)
	var y1 := floori((p.y + r) / BUCKET)
	for f in Data.NEUTRALI + 1:
		if (tranne >= 0 and not Data.nemici(f, tranne)) or (only >= 0 and f != only):
			continue
		var m: Dictionary = buckets[f]
		if m.is_empty():
			continue
		for ky in range(floori((p.y - r) / BUCKET), y1 + 1):
			for kx in range(x0, x1 + 1):
				var arr = m.get(Vector2i(kx, ky))
				if arr == null:
					continue
				for u in arr:
					if is_instance_valid(u) and not u.dead and u.inside == null and u.position.distance_to(p) <= r + u.radius:
						out.append(u)
	return out


## Quanto un'unità ferma in p è spinta via da chi le sta addosso.
func spinta(chi: Unit, in_marcia: bool, margine := -3.0) -> Vector2:
	var push := Vector2.ZERO
	var p := chi.position
	var r := chi.radius + 15.0 + margine
	var x0 := floori((p.x - r) / BUCKET)
	var x1 := floori((p.x + r) / BUCKET)
	var y0 := floori((p.y - r) / BUCKET)
	var y1 := floori((p.y + r) / BUCKET)
	for m: Dictionary in buckets:
		if m.is_empty():
			continue
		for ky in range(y0, y1 + 1):
			for kx in range(x0, x1 + 1):
				var arr = m.get(Vector2i(kx, ky))
				if arr == null:
					continue
				for o: Unit in arr:
					var diff := p - o.position
					var md := chi.radius + o.radius + margine
					var dl := diff.length_squared()
					if dl >= md * md or o == chi or o.dead or o.inside != null or (in_marcia and o.is_worker()):
						continue
					dl = sqrt(dl)
					if dl < 0.01:
						diff = Data.verso(chi.sid)
						dl = 1.0
					push += diff / dl * (md - dl)
	return push


## Danno di una freccia o di un colpo d'archibugio su un'unità: conta l'armatura, il pavese e chi si ripara dietro.
func danno_tiro(u: Unit, danno: float, buca := false) -> float:
	if u.d.get("arrow_proof", false):
		return 1.0
	if not buca:
		danno -= float(u.armor())
	if u.d.has("pierce_mult"):
		danno *= float(u.d["pierce_mult"])
	else:
		for v in units_near(u.position, 2.0 * Data.TILE, u.faction):
			if v.d.has("shield_aura") and v.position.distance_to(u.position) <= float(v.d["shield_aura"]["range"]) * Data.TILE:
				danno *= float(v.d["shield_aura"]["mult"])
				break
	return maxf(1.0, danno)


func nearest_enemy_unit(f: int, p: Vector2, r: float):
	var best = null
	var bd := INF
	for u in units_near(p, r, -1, f):
		if f == Data.NEUTRALI and not u.disturba():
			continue
		var dd: float = u.position.distance_squared_to(p)
		if dd < bd:
			bd = dd
			best = u
	return best


## Muro o porta nemica più vicina: serve a chi trova la strada sbarrata.
func nearest_wall(f: int, p: Vector2, r: float):
	var best = null
	var bd := r
	for b in buildings:
		if Data.nemici(b.faction, f) and not b.dead and b.is_wall():
			var dd: float = b.edge_distance(p)
			if dd < bd:
				bd = dd
				best = b
	return best


func nearest_enemy(f: int, p: Vector2, r: float, buildings_only := false):
	var best = null if buildings_only else nearest_enemy_unit(f, p, r)
	if best != null or f == Data.NEUTRALI:  # i difensori badano ai soldati, non agli edifici
		return best
	var bd := INF
	for b in buildings:
		if Data.nemici(b.faction, f) and not b.dead and not b.is_wall():
			var dd: float = b.edge_distance(p)
			if dd <= r and dd < bd:
				bd = dd
				best = b
	return best


func nearest_dropoff(f: int, rt: String, p: Vector2):
	var best = null
	var bd := INF
	for b in buildings:
		if b.faction == f and not b.dead and b.accepts(rt):
			var dd: float = b.edge_distance(p)
			if dd < bd:
				bd = dd
				best = b
	return best


func find_resource_near(rt: String, p: Vector2, r: float, exclude: Array):
	var best = null
	var bd := r
	var winter := is_winter()
	var lato := float(CERCA * Data.TILE)
	var qui := Data.cell_of(p) / CERCA
	for anello in range(0, ceili(r / lato) + 1):  # a cerchi: ci si ferma quando più lontano non può esserci niente di meglio
		if (anello - 1) * lato > bd:
			break
		for dy in range(-anello, anello + 1):
			for dx in range(-anello, anello + 1):
				if maxi(absi(dx), absi(dy)) != anello:
					continue
				for n in per_zona.get([rt, qui + Vector2i(dx, dy)], []):
					if n.dead or n in exclude or (winter and not n.winter_ok()):
						continue
					var dd: float = n.position.distance_to(p)
					if (dd < bd or (dd == bd and best != null and n.sid < best.sid)) and has_free_side(n.cell):
						bd = dd
						best = n
	return best


func find_free_farm(f: int, p: Vector2, r: float, exclude: Array, res := "cibo"):
	var best = null
	var bd := r
	for b in buildings:
		if b.faction != f or b.res_type != res or not b.built or b.dead or alive(b.farmer) or b in exclude:
			continue
		var dd: float = b.position.distance_to(p)
		if dd < bd:
			bd = dd
			best = b
	return best


func find_build_spot(t: String, near: Vector2i, rmin: int, rmax: int) -> Vector2i:
	var s := Data.lati(t)
	var farm: bool = Data.BUILDINGS[t].has("farm")
	for r in range(rmin, rmax + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := near + Vector2i(dx, dy) - s / 2
				if can_place(t, c) and raggiunte.has(c) and (farm or _margin_free(c, s, t == "duomo")):
					return c
	return Vector2i(-1, -1)


## Il Duomo è enorme: nelle valli strette può stare contro la roccia, l'acqua o il bosco, non contro altri edifici.
func _margin_free(c: Vector2i, s: Vector2i, contro_roccia := false) -> bool:
	for y in range(c.y - 1, c.y + s.y + 1):
		for x in range(c.x - 1, c.x + s.x + 1):
			var n := Vector2i(x, y)
			if not in_bounds(n):
				return false
			var o = occ[n.y * W + n.x]
			if o is Building or (o is Entity and not contro_roccia):
				return false
			var tt := terrain[n.y * W + n.x]
			if tt != Data.T.GRASS and tt != Data.T.FORD and not contro_roccia:
				return false
	return true


## Cosa c'è sotto il puntatore: vince ciò che si vede davanti, contando il disegno e non solo la base.
func entity_at(p: Vector2):
	var q := Arte.iso(p)
	var u = _unita_sotto(p, q)
	var e = _edificio_sotto(q)
	var r = _risorsa_sotto(p, q)
	if u != null and (e == null or _sta_davanti(u.position, e)):
		return u
	if e != null and e is Building and e.is_farm() and r != null:  # i campi stanno sotto a tutto
		return r
	if e != null and r != null:
		return r if _sta_davanti(r.position, e) else e
	if e != null or r != null:
		return e if e != null else r
	# nessun disegno: conta la casella, così anche la base di un edificio o di un cespuglio risponde
	for b in buildings:
		if not b.dead and b.rect().has_point(p) and (b.faction == me or b.visible):
			return b
	var c := Data.cell_of(p)
	if in_bounds(c):
		var o = occ[c.y * W + c.x]
		if (o is ResourceNode and fog.is_explored(c)) or (o is Luogo and o.visible):
			return o
	return null


## Una figura in p copre l'edificio, oppure sta dietro?
func _sta_davanti(p: Vector2, e) -> bool:
	if e is Building and e.is_farm():
		return true
	if e is Borgo:  # sono case sparse attorno a una piazza
		return p.x + p.y >= e.position.x + e.position.y
	var fine: Vector2 = e.rect().end
	return p.x >= fine.x or p.y >= fine.y


func _unita_sotto(p: Vector2, q: Vector2):
	var best = null
	var vicina = null
	var bd := INF
	# il gigante è altissimo: i suoi piedi possono essere molto lontani dal puntatore
	for u in units_near(p, 110.0) + (units.filter(func(v): return v.type_id == "martin" and v.inside == null) if trucchi.stato.has("martin") else []):
		if u.faction != me and not u.visible:
			continue
		var piedi := Arte.iso(u.position)
		if u.tocca(q - piedi) and (best == null or piedi.y > Arte.iso(best.position).y):
			best = u
		# un po' di tolleranza attorno alla figura: con le unità piccole la mano non è mai precisa
		var dd: float = Geometry2D.get_closest_point_to_segment(q, piedi, piedi - Vector2(0, 26)).distance_to(q)
		if dd <= u.radius and dd < bd:
			bd = dd
			vicina = u
	return best if best != null else vicina


func _edificio_sotto(q: Vector2):
	var davanti = null
	var y := -INF
	for b in buildings:
		if b.dead or not (b.faction == me or b.visible):
			continue
		var base := Arte.iso(b.position)
		var prof := base.y - (1000000.0 if b.is_farm() else 0.0)
		if prof > y and Arte.tocca(b.sprite_name(), b.modello(), q - base, b.progress):
			davanti = b
			y = prof
	for l in luoghi:
		var base := Arte.iso(l.position)
		if l.visible and base.y > y and Arte.tocca(l.sprite_name(), l.modello(), q - base):
			davanti = l
			y = base.y
	for l in borghi:
		for k in l.case_mie:
			var base := Arte.iso(k.position)
			if k.visible and base.y > y and Arte.tocca(k.disegno, k.disegno, q - base):
				davanti = l
				y = base.y
	return davanti


## La chioma di un albero sale di parecchie caselle sopra il tronco: si guardano quelle davanti al puntatore.
func _risorsa_sotto(p: Vector2, q: Vector2):
	var best = null
	var c := Data.cell_of(p)
	for dy in range(-3, 9):
		for dx in range(-3, 9):
			var n := c + Vector2i(dx, dy)
			if not in_bounds(n) or not fog.is_explored(n):
				continue
			var o = occ[n.y * W + n.x]
			if o is ResourceNode and not o.dead and (best == null or Arte.iso(o.position).y > Arte.iso(best.position).y) and o.tocca(q - Arte.iso(o.position)):
				best = o
	return best


# ================================================================ ciclo

func _physics_process(delta: float) -> void:
	if Rete.in_gioco() and not game_over:  # online si avanza solo quando sono arrivati gli ordini di tutti
		paused = not Rete.inst.passo(self)
	if paused or game_over:
		return
	tick += 1
	if autotest and tick % 450 == 0 and "--con-codici" in OS.get_cmdline_user_args() and tick / 450 <= int(OS.get_cmdline_user_args()[OS.get_cmdline_user_args().find("--con-codici") + 1]):  # prova: uno ogni quarto di minuto
		issue({"k": "trucco", "c": ["LaserLoris", "Leopoldox", "MartinGodOfWar", "MartinGodOfWar", "Anastasiaslavaukraini", "Musacatwoman", "grOSS", "BonaMILANESE", "Cipollotti666", "Rechdance",
			"Anitababywhite", "Perghemjack", "Olloseiunmito", "Isabellaswing", "Alviseviateatro", "Sosipower", "Leopoldox", "Patroclotech", "Liquidpioneer93", "Musacatwoman", "LaserLoris"][tick / 450 - 1]})
	_run_commands()
	if not trucchi.stato.is_empty():
		trucchi.passo()
	_rebuild_buckets()
	for fs in factions:
		fs["pop"] = 0
		fs["cap"] = 0
		fs["lavoro"] = 0.0
	for u in units:
		if not u.d.has("gratis"):
			factions[u.faction]["pop"] += 1
	for b in buildings:
		if b.built and not b.chiusa:
			factions[b.faction]["cap"] += int(b.d.get("pop", 0))
			if b.d.has("lavoro"):
				factions[b.faction]["lavoro"] = b.d["lavoro"]
	for fs in factions:
		fs["cap"] = mini(fs["cap"], Data.POP_LIMIT)
	var ogni := 16 / Data.NEUTRALI  # ognuno ha la vista aggiornata due volte al secondo
	if tick % ogni == 0:
		var f := (tick / ogni) % Data.NEUTRALI
		if not factions[f]["fuori"]:
			fog.update_faction(f)
	game_time += delta
	_update_season()
	_update_avalanches(delta)
	_update_snow(delta)
	end_t -= delta
	if end_t <= 0.0:
		end_t = 1.0
		_check_victory()
		_market_recover()
		_update_hunger()
		eventi.passo()
	if tick % int(Data.AUTOSALVA * Engine.physics_ticks_per_second) == 0:
		salva_auto.call_deferred()  # a passo finito, quando tutte le unità si sono mosse
	if autotest:
		_autotest_tick(delta)
	if shot_at > 0.0 and game_time >= shot_at:
		shot_at = -1.0
		_take_shot()


func _update_snow(delta: float) -> void:
	var prima := neve_a
	neve_a = move_toward(neve_a, 1.0 if is_winter() else 0.0, delta * 0.25)
	if prima == neve_a:
		return
	suolo.imposta(cur_season == 2, neve_a)
	if neve != (neve_a > 0.5):
		neve = neve_a > 0.5
		_redraw_scenery()


func _redraw_scenery() -> void:
	for lista in [buildings, resources, rupi, luoghi, borghi, paesaggi, case]:
		for e in lista:
			e.queue_redraw()


## Solo per i test: salva un'immagine della schermata e chiude.
func _take_shot() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--shot")
	var punto := Data.cell_center(base_cells[me])
	if args.size() > i + 4:
		punto = Vector2(float(args[i + 3]), float(args[i + 4]))
	if args.size() > i + 5:
		visuale.imposta_zoom(float(args[i + 5]))
	visuale.vai(Arte.iso(punto))
	var near := units.filter(func(u): return u.faction == me and u.position.distance_to(punto) < 300)
	select_entities(near.slice(0, 6))
	if "--plancia" in args:
		await load("res://scripts/prova_plancia.gd").new().prepara(self, args[args.find("--plancia") + 1])
	hud.help.visible = false
	RenderingServer.render_loop_enabled = true
	for k in 5:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args[i + 2])
	print("SCREENSHOT ", args[i + 2])
	get_tree().quit()


## È in gioco questo modo di vincere? Vedi Data.VITTORIE.
func vale(v: String) -> bool:
	return cfg.get("win", "tutte") in ["tutte", v]


## Il Duomo si costruisce solo se la sua vittoria è attiva e se non è già il luogo storico della partita.
func duomo_costruibile() -> bool:
	return vale("duomo") and not luoghi.any(func(l): return l.type_id == "duomo")


func duomo_di(f: int):
	for b in buildings:
		if b.type_id == "duomo" and b.faction == f and b.built and not b.dead:
			return b
	return null


## Secondi che mancano alla vittoria di una fazione col luogo storico o col Duomo; INF se non è avviata.
func manca(f: int) -> float:
	var m := INF
	if tenuta[f] > 0.0:
		m = Data.TENUTA_LUOGO - tenuta[f]
	if gloria[f] > 0.0:
		m = minf(m, Data.TENUTA_DUOMO - gloria[f])
	return m


func on_luogo_preso(l: Luogo, f: int) -> void:
	var prima := l.faction
	while not l.queue.is_empty():  # chi perde il luogo riprende ciò che aveva pagato
		cancel_train(l)
	l.train_t = 0.0
	l.rally = null
	l.faction = f
	l.queue_redraw()
	if l is Borgo:
		if f == me:
			hud.annuncia("%s è tuo: ti paga %s ogni secondo. Difendilo." % [l.d["name"], "cibo" if l.rendita == "cibo" else "argento"])
			hud.sfx.play("conquista")
		elif prima == me:
			hud.annuncia("%s ti ha tolto %s." % [Data.chi(f), l.d["name"]])
			hud.sfx.play("corno")
	elif f == me:
		hud.annuncia("%s è tuo: selezionalo per addestrare le sue unità speciali." % l.d["name"])
		hud.sfx.play("conquista")
	else:
		hud.annuncia("%s ha preso il luogo storico, %s." % [Data.chi(f), l.d["name"]])
		hud.sfx.play("corno")
	if l.selected:
		select_entities([] if prima == me else [l])
	if autotest:
		print("  ", l.type_id, " ", l.d["name"], " passa da ", prima, " a ", f, " al minuto ", snappedf(game_time / 60.0, 0.1))


## Una volta al secondo.
func _check_victory() -> void:
	for f in Data.NEUTRALI:
		if vale("luogo") and luoghi.any(func(l): return l.faction == f):
			tenuta[f] += 1.0
			if tenuta[f] == 1.0:
				hud.annuncia("%s tiene il luogo storico, %s: vince fra %d minuti se nessuno glielo toglie." % [
					Data.chi(f), luogo_di(f).d["name"], int(Data.TENUTA_LUOGO / 60.0)])
				hud.sfx.play("campana")
		else:
			tenuta[f] = 0.0
		gloria[f] = gloria[f] + 1.0 if duomo_costruibile() and duomo_di(f) != null else 0.0
	# chi arriva in fondo a un'attesa vince da solo contro tutti
	for f in Data.NEUTRALI:
		var di: String = Data.fazione(f)["del"]
		if tenuta[f] >= Data.TENUTA_LUOGO:
			_fine(_battuto_da(f), "%s è %s da un'intera stagione." % [luogo_di(f).d["name"], di], f)
			return
		if gloria[f] >= Data.TENUTA_DUOMO:
			_fine(_battuto_da(f), "Il Duomo %s ha resistito per una stagione." % di, f)
			return
	for f in Data.NEUTRALI:
		if factions[f]["fuori"]:
			continue
		var vivo: bool = units.any(func(u): return u.faction == f) or buildings.any(func(b): return \
			b.faction == f and b.built and not b.is_farm() and not b.is_wall())
		if vivo and not factions[f]["resigned"]:
			continue
		var come := "%s si arrende." % Data.chi(f) if factions[f]["resigned"] else "%s non ha più nulla: è finita." % Data.chi(f)
		factions[f]["fuori"] = true
		var restano := range(Data.NEUTRALI).filter(func(q): return not factions[q]["fuori"])
		if restano.is_empty() or not restano.any(func(q): return Data.nemici(q, restano[0])):
			_fine(f, come, restano[0] if not restano.is_empty() else -1)
			return
		if f == me and not autotest and not cfg.has("umani"):
			_fine(f, come)
			return
		_esce(f, come)
		if f == me and not autotest:
			hud.sei_fuori(come)


## Chi perde quando f raggiunge una vittoria speciale: chi gioca qui, se non sta con f, altrimenti un avversario.
func _battuto_da(f: int) -> int:
	if Data.nemici(f, me):
		return me
	return range(Data.NEUTRALI).filter(func(q): return Data.nemici(q, f))[0]


## Un avversario è fuori, ma la partita continua: i suoi se ne vanno e ciò che teneva torna libero.
func _esce(f: int, come: String) -> void:
	for l in luoghi + borghi:
		if l.faction == f:
			while not l.queue.is_empty():
				cancel_train(l)
			l.faction = Data.NEUTRALI
			l.presa = 0.0
			l.queue_redraw()
	eventi.stato[f]["rivolta"] = false
	for e in units.filter(func(u): return u.faction == f or u.contro == f):  # anche i suoi ribelli si disperdono
		e.sparisce = true
		e.die()
	for e in buildings.filter(func(b): return b.faction == f):
		e.die()
	hud.annuncia(come + " Avversari rimasti: %d." % (range(Data.NEUTRALI).filter(func(q): return Data.nemici(q, me) and not factions[q]["fuori"]).size()))
	hud.sfx.play("campana")
	if autotest:
		print("  ESCE la fazione ", f, " al minuto ", snappedf(game_time / 60.0, 0.1), ". ", come)


func _fine(perde: int, come: String, vince := -1) -> void:
	game_over = true
	vincitore = vince
	save_replay()
	if not autotest and not cfg.has("umani") and not "--inputtest" in OS.get_cmdline_user_args():
		Salvataggio.elimina(Salvataggio.AUTO)  # la partita è finita: niente da riprendere
	hud.show_end(perde, come)
	if autotest:
		print("FINE PARTITA: perde la fazione ", perde, " al minuto ", snappedf(game_time / 60.0, 0.1), ". ", come)
		_autotest_report()
		get_tree().quit()


func _autotest_tick(delta: float) -> void:
	stat_t += delta
	if stat_t >= 60.0:
		stat_t = 0.0
		_autotest_report()
		var args := OS.get_cmdline_user_args()
		if "--salva-al" in args and int(game_time / 60.0) == int(args[args.find("--salva-al") + 1]):
			(func():
				var t0 := Time.get_ticks_msec()
				print("SALVATA ", Salvataggio.salva(self, args[args.find("--salva-al") + 2]), " in ", Time.get_ticks_msec() - t0, " ms")).call_deferred()
	if game_time > 3600.0:
		print("AUTOTEST: tempo massimo raggiunto")
		get_tree().quit()


## Impronta dello stato: due computer in rete devono avere la stessa a ogni passo.
func state_hash() -> int:
	var a := []
	for u in units:
		a.append([u.sid, u.type_id, u.faction, u.position.x, u.position.y, u.hp, u.state])
	for b in buildings:
		a.append([b.sid, b.type_id, b.cell, b.hp, b.queue.size()])
	for l in luoghi + borghi:
		a.append([l.sid, l.faction, l.presa, l.queue.size()])
	for fs in factions:
		a.append(fs["res"].values())
	a.append([tenuta, gloria, eventi.impronta()])
	if not trucchi.stato.is_empty():
		a.append(trucchi.stato)
	return a.hash()


func _autotest_report() -> void:
	print("HASH %d %d" % [int(game_time / 60.0), state_hash()])
	var line := "[%d min]" % int(game_time / 60.0)
	for f in Data.NEUTRALI:
		var counts := {}
		for u in units:
			if u.faction == f:
				counts[u.type_id] = counts.get(u.type_id, 0) + 1
		var bcount := {}
		for b in buildings:
			if b.faction == f:
				bcount[b.type_id] = bcount.get(b.type_id, 0) + 1
		var work := {}
		for u in units:
			if u.faction == f and u.is_worker():
				var k: String = u.work_type() if u.work_type() != "" else "ozio"
				work[k] = work.get(k, 0) + 1
		var res: Dictionary = factions[f]["res"]
		line += " lavori %s" % [work]
		line += " era %d" % age(f)
		line += "  F%d pop %d/%d C%d L%d P%d A%d F%d  unità %s  edifici %s" % [f, factions[f]["pop"], factions[f]["cap"],
			res["cibo"], res["legno"], res["pietra"], res["argento"], res["fede"], counts, bcount]
	print(line)


func _process(_delta: float) -> void:
	if not headless:
		_accendi_zolle()
	if mouse_down and not box_active and mouse_screen.distance_to(drag_start_screen) > 6.0 and placing == "":
		box_active = true


## La mappa non scorre dai bordi mentre si legge un pannello.
func visuale_ferma() -> bool:
	return not cfg["started"] or game_over or hud.help_visible() or KeysPanel.aperto or CasellaCodici.aperta


func view_rect() -> Rect2:
	var sz := get_viewport().get_visible_rect().size / cam.zoom
	return Rect2(cam.position - sz * 0.5, sz)


func center_on(p: Vector2) -> void:
	visuale.vai(centro(p))


## Dove mettere la visuale perché un punto della mappa stia al centro della parte libera dalla plancia.
func centro(p: Vector2) -> Vector2:
	return Arte.iso(p) + Vector2(0, Hud.BOTTOM_H * 0.35 / visuale.zoom_b)


# ================================================================ selezione

func select_entities(arr: Array, additive := false) -> void:
	if not additive:
		active_type = 0
		_clear_selection()
	for e in arr:
		if alive(e) and not e in selected:
			selected.append(e)
			e.selected = true
			e.queue_redraw()
	hud.on_selection_changed()


func _clear_selection() -> void:
	for e in selected:
		if is_instance_valid(e):
			e.selected = false
			e.queue_redraw()
	selected.clear()


func sel_own_units() -> Array:
	return selected.filter(func(e): return e is Unit and e.faction == me and not e.dead)


func sel_own_workers() -> Array:
	return selected.filter(func(e): return e is Unit and e.faction == me and not e.dead and e.is_worker())


func sel_own_building():
	var bs := active_buildings()
	return bs[0] if not bs.is_empty() else null


## Tutti i propri edifici selezionati.
func sel_own_buildings() -> Array:
	return selected.filter(func(e): return e is Building and e.faction == me and not e.dead)


## Gli edifici selezionati del tipo attivo (Tab passa al tipo successivo).
func active_buildings() -> Array:
	var bs := sel_own_buildings()
	if bs.size() != selected.size() or bs.is_empty():
		return []
	var types := selected_types(bs)
	var t: String = types[active_type % types.size()]
	return bs.filter(func(b): return b.type_id == t)


func selected_types(bs: Array) -> Array:
	var types: Array = []
	for b in bs:
		if not b.type_id in types:
			types.append(b.type_id)
	return types


func _select_click(p: Vector2, additive: bool, double: bool) -> void:
	var e = entity_at(p)
	if e == null:
		if not additive:
			select_entities([])
		return
	if e is Unit and e.faction == me:
		if double:
			var vr := view_rect()
			var same := units.filter(func(u): return u.faction == me and u.type_id == e.type_id and vr.has_point(Arte.iso(u.position)))
			select_entities(same, additive)
			return
		if additive:
			if e in selected:
				e.selected = false
				e.queue_redraw()
				selected.erase(e)
				hud.on_selection_changed()
			elif sel_own_units().size() == selected.size():
				select_entities([e], true)
			return
		select_entities([e])
		return
	if e is Building and e.faction == me:
		if double:
			var vr := view_rect()
			select_entities(buildings.filter(func(b): return b.faction == me and b.type_id == e.type_id \
				and vr.has_point(Arte.iso(b.position))), additive)
			return
		if additive and sel_own_buildings().size() == selected.size():
			if e in selected:
				deselect(e)
			else:
				select_entities([e], true)
			return
	select_entities([e])


func _select_box(a: Vector2, b: Vector2, additive: bool) -> void:
	var r := Rect2(Arte.iso(a), Vector2.ZERO).expand(Arte.iso(b))
	var hit := units.filter(func(u): return u.faction == me and u.inside == null and r.grow(u.radius).has_point(Arte.iso(u.position)))
	if hit.is_empty() and additive:
		return
	if additive and sel_own_units().size() != selected.size():
		additive = false
	select_entities(hit, additive)


func select_all_military() -> void:
	select_entities(units.filter(func(u): return u.faction == me and u.inside == null and not u.is_worker() and not u.exploring and u.type_id != "gatto"))


func select_all_workers() -> void:
	select_entities(units.filter(func(u): return u.faction == me and u.inside == null and u.is_worker()))


func select_next_idle_worker() -> void:
	var idle := units.filter(func(u): return u.faction == me and u.is_worker() and u.is_idle())
	if idle.is_empty():
		hud.show_message("Nessun villico inattivo.")
		return
	idle_index = (idle_index + 1) % idle.size()
	var u = idle[idle_index]
	select_entities([u])
	center_on(u.position)


func select_idle_military() -> void:
	var idle := units.filter(func(u): return u.faction == me and u.is_military() and u.is_idle() and u.type_id != "gatto")
	if idle.is_empty():
		hud.show_message("Nessun soldato inattivo.")
		return
	select_entities(idle)


func select_town_center() -> void:
	for b in buildings:
		if b.faction == me and b.type_id == "municipio" and b.built:
			select_entities([b])
			center_on(b.position)
			return


func _group_key(n: int, save: bool, add: bool) -> void:
	var own := selected.filter(func(e): return alive(e) and e.faction == me)
	if save:
		groups[n] = own
		hud.show_message("Gruppo %d salvato (%d)." % [n, own.size()])
		return
	if add:
		var g: Array = groups.get(n, [])
		for e in own:
			if not e in g:
				g.append(e)
		groups[n] = g
		hud.show_message("Aggiunti al gruppo %d." % n)
		return
	var g: Array = groups.get(n, []).filter(func(e): return alive(e))
	groups[n] = g
	if g.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if last_group_key == n and now - last_group_time < 0.45:
		var c := Vector2.ZERO
		for e in g:
			c += e.position
		center_on(c / g.size())
	last_group_key = n
	last_group_time = now
	select_entities(g)


# ================================================================ comandi
## Il giocatore non tocca mai direttamente le unità: ogni clic diventa un ordine (un dizionario di soli
## numeri e testi) che entra in coda e viene eseguito al passo successivo. In rete basterà
## scambiarsi questi ordini; già ora servono a rivedere la partita.

func issue(c: Dictionary) -> void:
	if not replay.is_empty():
		return
	if Rete.in_gioco():
		if not factions[me]["fuori"]:
			Rete.inst.ordine(c)
		return
	c["f"] = me
	pending.append([tick + 1, c])


func _run_commands() -> void:
	if not replay.is_empty():
		var cmds: Array = replay["cmds"]
		while replay_i < cmds.size() and cmds[replay_i][0] <= tick:
			_execute(cmds[replay_i][1])
			replay_i += 1
		if replay_i >= cmds.size() and tick > replay["end"]:
			game_over = true
			hud.show_replay_end()
		return
	while not pending.is_empty() and pending[0][0] <= tick:
		var c: Dictionary = pending.pop_front()[1]
		cmd_log.append([tick, c])
		_execute(c)


func save_replay() -> void:
	if not replay.is_empty() or autotest or headless:
		return
	var file := FileAccess.open(REPLAY_FILE, FileAccess.WRITE)
	if file != null:
		file.store_var({"mappa": VERSIONE_MAPPE, "cfg": cfg, "cmds": cmd_log, "end": tick, "me": me, "hash": state_hash()})


static func load_replay() -> bool:
	if not FileAccess.file_exists(REPLAY_FILE):
		return false
	var v = FileAccess.open(REPLAY_FILE, FileAccess.READ).get_var()
	if typeof(v) != TYPE_DICTIONARY or not v.has("cmds") or v.get("mappa", 0) != VERSIONE_MAPPE:  # registrata su una mappa vecchia
		return false
	replay = v
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		barra = false
	if what == NOTIFICATION_WM_CLOSE_REQUEST and cfg["started"] and tick > 0 and not game_over:
		save_replay()
		salva_auto()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and Rete.inst != null and Rete.inst.fase != Rete.F.SALUTI:
		Rete.inst.lascia()


## Toglie dalle scelte del menu ciò che vale solo per la partita online appena finita.
static func scorda_online() -> void:
	for k in ["umani", "nomi", "popoli", "squadre", "sostituiti"]:
		cfg.erase(k)


## Salvataggio automatico: ogni tre minuti, quando si torna al menu e quando si chiude il gioco.
func salva_auto() -> void:
	if not Rete.in_gioco() and not cfg.has("umani") and not autotest and not headless and not "--inputtest" in OS.get_cmdline_user_args() and not "--shot" in OS.get_cmdline_user_args() and not "--mousetest" in OS.get_cmdline_user_args():
		Salvataggio.salva(self, Salvataggio.AUTO)


func salva_partita() -> void:
	if cfg.has("umani"):
		hud.show_message("Le partite online non si salvano.")
		return
	hud.show_message("Partita salvata. La ritrovi nel menu." if Salvataggio.salva(self) else "Non sono riuscito a salvare la partita.")


func _own(c: Dictionary, key := "ids") -> Array:
	var out: Array = []
	for id in c.get(key, []):
		var e = by_id.get(id)
		if alive(e) and e.faction == c["f"]:
			out.append(e)
	return out


func _own_units(c: Dictionary) -> Array:
	return _own(c).filter(func(e): return e is Unit and e.inside == null)


func _own_buildings(c: Dictionary) -> Array:
	return _own(c).filter(func(e): return e is Building)


## Dà un ordine a un'unità, subito o in fila dopo quelli già dati.
func _give(u: Unit, o: Dictionary, queue: bool) -> void:
	if queue and not (u.is_idle() and u.order_queue.is_empty()):
		# i cantieri di fila restano nella coda di costruzione
		if o["k"] == "build" and u.state == Unit.S.BUILD and u.order_queue.is_empty():
			u.cmd_build(o["t"], true)
		else:
			u.order_queue.append(o)
		return
	u.clear_orders()
	u.do_order(o)


func _execute(c: Dictionary) -> void:
	var f: int = c["f"]
	match c["k"]:
		"order":
			var t = by_id.get(c.get("t", 0))
			var us := _own_units(c)
			if c["o"] in ["move", "amove"]:
				_group_order(us, c["p"], c["o"], c.get("q", false))
			elif alive(t):
				for u in us:
					_give(u, {"k": c["o"], "t": t}, c.get("q", false))
		"patrol":
			for u in _own_units(c):
				if u.is_military():
					u.clear_orders()
					u.patrol = [u.position, c["p"]]
					u.patrol_i = 1
					u.cmd_move(c["p"], true)
		"explore":
			for u in _own_units(c):
				if u.type_id == "esploratore":
					u.clear_orders()
					u.cmd_stop()
					u.exploring = true
		"stop":
			for u in _own_units(c):
				u.clear_orders()
				u.cmd_stop()
		"delete":
			for e in _own(c):
				if alive(e) and not e is Luogo:
					if e is Building:
						_ricicla(e)
					e.die()
		"place":
			_place_cells(c)
		"train":
			train_many(_own_buildings(c), c["u"], c["n"])
		"tech":
			for b in _own_buildings(c).slice(0, 1):
				start_tech(b, c["id"])
		"age":
			for b in _own_buildings(c).slice(0, 1):
				if b.built and b.type_id == "municipio":
					start_age_up(b)
		"cancel":
			for b in _own_buildings(c):
				cancel_train(b, int(c.get("i", -1)), c.get("v", ""))
		"rally":
			var t = by_id.get(c.get("t", 0))
			for b in _own_buildings(c):
				b.rally = t if alive(t) else c["p"]
		"bell":
			ring_bell(f)
		"eject":
			for b in _own_buildings(c):
				b.eject_all()
		"sell":
			market_sell(f, c["r"])
		"buy":
			market_buy(f, c["r"])
		"sellspecial":
			market_sell_special(f)
		"alms":
			give_alms(f)
		"tasse":
			eventi.cambia_tasse(f)
		"concedi":
			eventi.concedi(f)
		"processione":
			eventi.processione(f)
		"chiudi_case":
			eventi.chiudi_tutte(f)
		"streghe":
			if c["c"] in ["processo", "grazia"]:
				eventi.scegli(f, c["c"])
		"quarantena":
			for b in _own_buildings(c):
				eventi.quarantena(b)
		"resign":
			factions[f]["resigned"] = true
		"trucco":
			if not cfg.has("umani"):  # online niente codici: sarebbero sleali verso gli altri
				trucchi.esegui(f, c["c"])
		"computer":  # chi giocava è caduto: i suoi li guida il computer
			if not f in sostituiti and not factions[f]["fuori"]:
				sostituiti.append(f)
				_al_computer(f)
				if f < Data.nomi.size():
					Data.nomi[f] = "Il computer"
	if f == me:
		hud.on_selection_changed()


func _group_order(us: Array, p: Vector2, kind: String, queue: bool) -> void:
	var n := us.size()
	if n == 0:
		return
	var cols := ceili(sqrt(float(n)))
	var rows := ceili(float(n) / float(cols))
	for i in n:
		var off := Vector2(float(i % cols) - (cols - 1) * 0.5, float(i / cols) - (rows - 1) * 0.5) * 26.0
		var dest := p + off
		if not walkable(Data.cell_of(dest), us[i].faction):
			dest = p
		_give(us[i], {"k": kind, "p": dest}, queue)


func group_move(us: Array, p: Vector2, attack: bool) -> void:
	_group_order(us, p, "amove" if attack else "move", false)


func _place_cells(c: Dictionary) -> void:
	var f: int = c["f"]
	var t: String = c["b"]
	if t == "duomo" and buildings.any(func(b): return b.type_id == t and b.faction == f):
		say(f, "Il Duomo è uno solo.")
		return
	if not Data.BUILDINGS.has(t) or not can_build(f, t):
		return
	var cost: Dictionary = Data.BUILDINGS[t]["cost"]
	var us := _own_units(c).filter(func(u): return u.builds())
	if us.is_empty():
		return
	var queue: bool = c.get("q", false)
	var placed := 0
	for cell in c["cells"]:
		if not can_place(t, cell, f):
			if c["cells"].size() == 1:
				say(f, "Non puoi costruire qui.")
			continue
		if not can_afford(f, cost):
			say(f, missing_text(f, cost))
			break
		pay(f, cost)
		var old = occ[cell.y * W + cell.x]
		if old is Building:
			old.die()
		var b := place_building(t, cell, f, false)
		for u in us:
			_give(u, {"k": "build", "t": b}, queue or placed > 0)
		placed += 1


## Campana: tutti i villici corrono al riparo nell'edificio più vicino che ha posto.
func ring_bell(f: int) -> void:
	var room := {}
	for b in buildings:
		if b.faction == f and b.garrison_room() > 0 and not b.d.get("lazzaretto", false):
			room[b] = b.garrison_room()
	for u in units:
		if u.faction != f or not u.is_worker() or u.inside != null or u.state == Unit.S.ENTER:
			continue
		var best = null
		var bd := INF
		for b in room:
			var dd: float = b.position.distance_to(u.position)
			if room[b] > 0 and dd < bd:
				bd = dd
				best = b
		if best == null:
			return
		room[best] -= 1
		u.clear_orders()
		u.cmd_enter(best)


# ---------------------------------------------------------------- dal mouse agli ordini

func _ids(list: Array) -> Array:
	return list.map(func(e): return e.sid)


func _order(us: Array, kind: String, target, p := Vector2.ZERO, queue := false) -> void:
	if not us.is_empty():
		issue({"k": "order", "o": kind, "ids": _ids(us), "t": target.sid if target != null else 0, "p": p, "q": queue})


const SI := Color(0.45, 1.0, 0.45)
const NO := Color(1.0, 0.35, 0.3)

func _right_click(p: Vector2, shift: bool, alt := false) -> void:
	var own := sel_own_units()
	var tgt = entity_at(p)
	if own.is_empty():
		var bs := active_buildings().filter(func(b): return b.built and b.d.has("trains"))
		if not bs.is_empty():
			var keep = tgt if tgt is ResourceNode or (tgt is Building and tgt.faction == me) else null
			issue({"k": "rally", "ids": _ids(bs), "t": keep.sid if keep != null else 0, "p": p})
			if keep != null:
				overlay.conferma(keep, SI)
			effects.add_marker(p, Color(0.5, 1.0, 0.5))
		return
	# sfondata la porta, il luogo si prende restandogli accanto
	if tgt is Paesaggio:
		tgt = null
	if tgt is Borgo and tgt.faction == me:
		tgt = null
	if tgt is Luogo and tgt.faction != me and tgt.porta_aperta():
		var qui := approach_point(tgt, own[0].position, me)
		_order(own, "amove", null, qui, shift)
		overlay.conferma(tgt, NO)
		effects.add_marker(qui, Color(1.0, 0.6, 0.3))
		return
	if tgt != null and not (tgt is ResourceNode) and tgt.faction != me and not Data.nemici(tgt.faction, me):
		tgt = null  # con gli alleati ci si va accanto
	if tgt != null and not (tgt is ResourceNode) and tgt.faction != me:
		_order(own, "attack", tgt, p, shift)
		overlay.conferma(tgt, NO)
		effects.add_marker(p, Color(1.0, 0.35, 0.3))
		return
	var workers := own.filter(func(u): return u.is_worker())
	var others := own.filter(func(u): return not u.is_worker())
	if tgt is Building and tgt.faction == me and alt and tgt.garrison_room() > 0:
		_order(own, "enter", tgt, p, shift)
		overlay.conferma(tgt, SI)
		others = []
	elif tgt is ResourceNode:
		_order(workers, "gather", tgt, p, shift)
		if workers.any(func(u): return u.can_gather(tgt.res_type)):
			overlay.conferma(tgt, SI)
	elif tgt is Building and tgt.faction == me and (not tgt.is_gate() or tgt.da_riparare()):
		if not workers.is_empty():
			overlay.conferma(tgt, SI)
		if not tgt.built:
			_order(workers, "build", tgt, p, shift)
		elif tgt.is_farm():
			_order(workers, "gather", tgt, p, shift)
		elif tgt.da_riparare():
			_order(workers.filter(func(u): return u.sa_riparare()), "repair", tgt, p, shift)
			others.append_array(workers.filter(func(u): return not u.sa_riparare()))
		else:
			_order(workers.filter(func(u): return u.carry > 0.0 and tgt.accepts(u.carry_type)), "return", tgt, p, shift)
			others.append_array(workers.filter(func(u): return not (u.carry > 0.0 and tgt.accepts(u.carry_type))))
	else:
		others = own
	_order(others, "move", null, p, shift)
	effects.add_marker(p, Color(0.5, 1.0, 0.5))


func start_placing(t: String) -> void:
	if sel_own_workers().is_empty():
		return
	if not can_build(me, t):
		var need := int(Data.BUILDINGS[t].get("age", 1))
		hud.show_message("%s: serve l'%s." % [Data.BUILDINGS[t]["name"], Data.AGES[need - 1]])
		return
	if not can_afford(me, Data.BUILDINGS[t]["cost"]):
		hud.show_message(missing_text(me, Data.BUILDINGS[t]["cost"]))
		return
	placing = t
	wall_from = Vector2i(-1, -1)
	attack_armed = false
	patrol_armed = false


func ghost_cell() -> Vector2i:
	var m := mouse_world()
	return Data.cell_of(m - Vector2(Data.lati(placing) - Vector2i.ONE) * Data.TILE * 0.5)


## Le caselle che verrebbero costruite adesso: una linea quando si trascina un muro.
func ghost_cells() -> Array:
	var b := ghost_cell()
	if wall_from.x < 0:
		return [b]
	var out: Array = []
	var n := maxi(absi(b.x - wall_from.x), absi(b.y - wall_from.y))
	for i in n + 1:
		var q := Vector2(wall_from).lerp(Vector2(b), float(i) / maxf(1.0, n))
		out.append(Vector2i(roundi(q.x), roundi(q.y)))
	return out


func _can_drag(t: String) -> bool:
	return Data.BUILDINGS[t].get("wall", false) and not Data.BUILDINGS[t].get("gate", false)


func _try_place(cells: Array, shift: bool) -> void:
	var t := placing
	var good := cells.filter(func(c): return can_place(t, c, me))
	if good.is_empty():
		hud.show_message("Non puoi costruire qui.")
		return
	var cost: Dictionary = Data.BUILDINGS[t]["cost"]
	if not can_afford(me, cost):
		hud.show_message(missing_text(me, cost))
		placing = ""
		return
	issue({"k": "place", "b": t, "cells": good, "ids": _ids(sel_own_workers()), "q": shift})
	if not shift:
		placing = ""


func execute_command(id: String, shift: bool) -> void:
	hud.bottom.lampo(id)
	var bs := active_buildings()
	var arg := id.get_slice(":", 1)
	match id.get_slice(":", 0):
		"build":
			start_placing(arg)
		"train":
			issue({"k": "train", "ids": _ids(bs), "u": arg, "n": 5 if shift else 1})
		"tech":
			issue({"k": "tech", "ids": _ids(bs), "id": arg})
		"age", "cancel", "eject", "quarantena":
			issue({"k": id, "ids": _ids(bs)})
		"sell", "buy":
			issue({"k": id.get_slice(":", 0), "r": arg})
		"sellspecial", "bell", "alms", "tasse", "concedi", "processione":
			issue({"k": id})
		"explore":
			issue({"k": "explore", "ids": _ids(sel_own_units())})
		"stop":
			issue({"k": "stop", "ids": _ids(sel_own_units())})
		"attackmove", "patrol":
			if not sel_own_units().is_empty():
				attack_armed = id == "attackmove"
				patrol_armed = id == "patrol"
				placing = ""
				hud.show_message(("Attacco-movimento" if attack_armed else "Pattuglia") + ": clic sinistro sul punto da raggiungere.")
		"delete":
			_delete_selected()
		"pagina":
			hud.pagina_milano = 1 - hud.pagina_milano
	hud.on_selection_changed()


## Chi distrugge un proprio edificio riprende una parte dei materiali, e per intero ciò che era ancora in coda.
func _ricicla(b: Building) -> void:
	while not b.queue.is_empty():
		cancel_train(b)
	refund(b.faction, riciclo([b]))


## I materiali che si riprendono distruggendo questi edifici.
func riciclo(bs: Array) -> Dictionary:
	var out := {}
	for b in bs:
		var costo: Dictionary = b.d["cost"]
		for r in costo:
			out[r] = float(out.get(r, 0.0)) + float(costo[r]) * Data.RICICLO
	return out


func riciclo_testo(bs: Array) -> String:
	var q := riciclo(bs)
	var parti: Array = []
	for r in Data.RES_ORDER:
		if q.get(r, 0.0) > 0.0:
			parti.append("%s %s" % [String.num(q[r], 1).trim_suffix(".0").replace(".", ","), Data.RES_LABEL[r].to_lower()])
	return ", ".join(parti)


var conferma: Array = []  # gli edifici da distruggere, in attesa del secondo clic
var conferma_fino := 0

func conferma_attiva() -> bool:
	return not conferma.is_empty() and Time.get_ticks_msec() < conferma_fino and conferma == _ids(_da_eliminare())


## I luoghi storici e i borghi conquistati non si distruggono.
func _da_eliminare() -> Array:
	return selected.filter(func(e): return alive(e) and e.faction == me and not e is Luogo)


## Le unità si congedano subito. Per gli edifici serve un secondo comando entro quattro secondi.
func _delete_selected() -> void:
	var chi := _da_eliminare()
	var bs := chi.filter(func(e): return e is Building)
	if chi.is_empty():
		return
	if not bs.is_empty() and not conferma_attiva():
		conferma = _ids(chi)
		conferma_fino = Time.get_ticks_msec() + 4000
		hud.show_message("Distruggere %s? Ripeti entro 4 secondi per confermare. Recuperi: %s." % [
			bs[0].display_name() if bs.size() == 1 else "%d edifici" % bs.size(), riciclo_testo(bs)])
		return
	conferma = []
	issue({"k": "delete", "ids": _ids(chi)})


## Avviso di attacco: corno, messaggio e segnale sulla minimappa, al massimo ogni 8 secondi.
func alert(p: Vector2) -> void:
	if game_time - alert_t < 8.0:
		return
	if view_rect().has_point(Arte.iso(p)):
		return
	alert_t = game_time
	alert_pos = p
	hud.sfx.play("corno")
	hud.show_message("Sei sotto attacco! (%s per guardare)" % Keys.label("allarme"))


# ================================================================ input

## Il gioco parte già a schermo intero (project.godot): così Godot gli apre una finestra sua.
static func a_schermo_intero() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


## "Exclusive" sul Mac nasconde anche la barra dei menu e il Dock, che coprirebbero i bordi della mappa.
static func schermo_intero(si: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN if si else DisplayServer.WINDOW_MODE_WINDOWED)
	Keys.intero = si
	Keys._save()


static func cambia_schermo() -> void:
	schermo_intero(not a_schermo_intero())


## Chiude il gioco come la crocetta della finestra: prima salva.
func esci() -> void:
	_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	if Rete.inst != null:
		await Rete.inst.saluta()
	get_tree().quit()


func _input(ev: InputEvent) -> void:
	# vale ovunque: menu, partita, partita finita. Non mentre si sceglie un tasto nuovo
	if ev is InputEventKey and ev.pressed and not ev.echo and not KeysPanel.aperto and not CasellaCodici.aperta:
		var fatto := Keys.action_for(ev.keycode)
		if fatto == "schermo" or (ev.keycode == KEY_F11 and fatto == ""):
			cambia_schermo()
			get_viewport().set_input_as_handled()
			return
	if ev is InputEventMouse:
		mouse_screen = ev.position
		visuale.mouse_dentro = true
	# una volta afferrata, la mappa segue la mano anche sopra la plancia
	if visuale.trascina:
		if ev is InputEventMouseMotion:
			visuale.tira(ev.relative)
			barra_usata = true
		elif ev is InputEventMouseButton and not ev.pressed:
			visuale.trascina = false
			get_viewport().set_input_as_handled()


func mouse_world() -> Vector2:
	return Arte.INV * (get_canvas_transform().affine_inverse() * mouse_screen)


func _unhandled_input(ev: InputEvent) -> void:
	if game_over:
		return
	if ev is InputEventMouseButton:
		_mouse_button(ev)
	elif ev is InputEventPanGesture:
		visuale.gesto(ev.delta)
	elif ev is InputEventMagnifyGesture:
		visuale.zooma(pow(ev.factor, 0.8 * Keys.zoom))
	elif ev is InputEventKey and Keys.action_for(ev.keycode) == "allarme" and not ev.echo:
		# tocco breve: vai all'ultimo attacco. Tenuto premuto: il clic sinistro trascina la mappa
		if ev.pressed:
			barra_usata = false
		elif barra and not barra_usata and alert_t > 0.0:
			center_on(alert_pos)
		barra = ev.pressed
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		_key(ev)


func _mouse_button(ev: InputEventMouseButton) -> void:
	var wp := mouse_world()
	var right := ev.button_index == MOUSE_BUTTON_RIGHT or (ev.button_index == MOUSE_BUTTON_LEFT and ev.ctrl_pressed)
	if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
		visuale.zooma(pow(1.1, _wheel(ev) * Keys.zoom))
		return
	if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
		visuale.zooma(pow(1.1, -_wheel(ev) * Keys.zoom))
		return
	if ev.button_index == MOUSE_BUTTON_MIDDLE:
		visuale.trascina = ev.pressed
		return
	if barra and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		visuale.trascina = true
		barra_usata = true
		return
	if right:
		if not ev.pressed:
			return
		if placing != "" or attack_armed or patrol_armed:
			_disarm()
			return
		_right_click(wp, ev.shift_pressed, ev.alt_pressed)
		return
	if ev.button_index != MOUSE_BUTTON_LEFT:
		return
	if ev.pressed:
		if placing != "":
			if _can_drag(placing):
				wall_from = ghost_cell()
			else:
				_try_place([ghost_cell()], ev.shift_pressed)
			return
		if attack_armed:
			attack_armed = ev.shift_pressed
			_order(sel_own_units(), "amove", null, wp, ev.shift_pressed)
			effects.add_marker(wp, Color(1.0, 0.6, 0.3))
			return
		if patrol_armed:
			patrol_armed = false
			issue({"k": "patrol", "ids": _ids(sel_own_units()), "p": wp})
			effects.add_marker(wp, Color(0.5, 0.7, 1.0))
			return
		mouse_down = true
		box_active = false
		drag_start = wp
		drag_start_screen = mouse_screen
		click_double = ev.double_click
	elif wall_from.x >= 0 and placing != "":
		var line := ghost_cells()
		wall_from = Vector2i(-1, -1)
		_try_place(line, ev.shift_pressed)
	elif mouse_down:
		mouse_down = false
		if box_active:
			_select_box(drag_start, wp, ev.shift_pressed)
		else:
			_select_click(wp, ev.shift_pressed, click_double)
		box_active = false


## Il trackpad del Mac manda tanti piccoli scatti, la rotella pochi e interi.
func _wheel(ev: InputEventMouseButton) -> float:
	return clampf(ev.factor, 0.05, 1.5) if ev.factor > 0.0 else 1.0


func _disarm() -> void:
	placing = ""
	wall_from = Vector2i(-1, -1)
	attack_armed = false
	patrol_armed = false


func _key(ev: InputEventKey) -> void:
	# il tasto "cancella" del Mac è Backspace
	var k := KEY_DELETE if ev.keycode == KEY_BACKSPACE else ev.keycode
	var ctrl := ev.ctrl_pressed or ev.meta_pressed
	if k == KEY_ESCAPE:
		if placing != "" or attack_armed or patrol_armed:
			_disarm()
		elif hud.help_visible():
			hud.toggle_help()
		else:
			select_entities([])
		return
	if k >= KEY_1 and k <= KEY_9:
		_group_key(k - KEY_0, ctrl, ev.shift_pressed and not ctrl)
		return
	if k in [KEY_0, KEY_KP_0] and Keys.action_for(k) == "":
		CasellaCodici.apri()
		return
	match Keys.action_for(k):
		"aiuto":
			hud.toggle_help()
			return
		"esercito":
			select_all_military()
			return
		"villici":
			select_all_workers()
			return
		"villico_inattivo":
			select_next_idle_worker()
			return
		"soldati_inattivi":
			select_idle_military()
			return
		"municipio":
			select_town_center()
			return
		"tipo_successivo":
			active_type += 1
			hud.on_selection_changed()
			return
		"salva":
			salva_partita()
			return
		"pausa":
			if Rete.in_gioco():
				Rete.inst.ordine({"k": "pausa"})
			else:
				paused = not paused
			return
		"elimina":
			_delete_selected()
			return
	if ctrl:
		return
	hud.refresh_commands_now()
	for cmd in hud.current_commands:
		if cmd["code"] == k:
			execute_command(cmd["id"], ev.shift_pressed)
			return


func minimap_command(world: Vector2, right: bool, shift := false) -> void:
	if not right and attack_armed:
		attack_armed = shift
		_order(sel_own_units(), "amove", null, world, shift)
		effects.add_marker(world, Color(1.0, 0.6, 0.3))
	elif not right and patrol_armed:
		patrol_armed = false
		issue({"k": "patrol", "ids": _ids(sel_own_units()), "p": world})
	elif right:
		if not sel_own_units().is_empty():
			_order(sel_own_units(), "move", null, world, shift)
			effects.add_marker(world, Color(0.5, 1.0, 0.5))
	else:
		center_on(world)


## Prossima meta di chi esplora da solo: la terra mai vista più vicina, con un pizzico di caso
## uguale su tutti i computer. Quando tutto è scoperto continua a girare per la valle.
func explore_point(u: Unit) -> Vector2:
	var best := Vector2i(-1, -1)
	var bs := INF
	for y in range(3, H, 6):
		for x in range(3, W, 6):
			var c := Vector2i(x, y)
			if fog.knows(u.faction, c) or c in u.explore_tried or not walkable(c, u.faction):
				continue
			var score := Data.cell_center(c).distance_to(u.position) + float((x * 31 + y * 17 + u.sid * 13) % 97) * 2.0
			if score < bs:
				bs = score
				best = c
	if best.x < 0:
		var k := tick + u.sid * 53
		best = nearest_walkable(Vector2i(6 + (k * 29) % (W - 12), 6 + (k * 41) % (H - 12)), 8, u.faction)
		if best.x < 0:
			return u.position
	else:
		u.explore_tried.append(best)
	return Data.cell_center(best)
