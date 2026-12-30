class_name Keys
extends RefCounted
## Tasti personalizzabili. Le modifiche si salvano in user://tasti.cfg.

const FILE := "user://tasti.cfg"
## azione: [descrizione, tasto iniziale]
const GLOBAL := {
	"esercito": ["Seleziona tutto l'esercito", KEY_F2],
	"villici": ["Seleziona tutti i villici", KEY_F3],
	"villico_inattivo": ["Villico inattivo successivo", KEY_PERIOD],
	"soldati_inattivi": ["Soldati inattivi", KEY_COMMA],
	"municipio": ["Vai al municipio", KEY_H],
	"tipo_successivo": ["Passa al tipo di edificio successivo", KEY_TAB],
	"allarme": ["Vai all'ultimo attacco subito", KEY_SPACE],
	"pausa": ["Pausa", KEY_P],
	"aiuto": ["Aiuto", KEY_I],
	"salva": ["Salva la partita", KEY_F5],
	"schermo": ["Schermo intero / finestra", KEY_ENTER],  # F11 sul Mac è del sistema: resta come tasto in più
	"elimina": ["Elimina la selezione", KEY_DELETE],
}
## Comandi dei pannelli: valgono solo quando il pulsante è visibile.
const PANEL := {
	"attackmove": ["Attacco-movimento", KEY_A],
	"stop": ["Fermati", KEY_S],
	"patrol": ["Pattuglia", KEY_R],
	"explore": ["Esplora liberamente", KEY_E],
	"age": ["Avanza d'era", KEY_A],
	"bell": ["Campana: villici al riparo", KEY_B],
	"eject": ["Fai uscire chi è al riparo", KEY_N],
	"cancel": ["Annulla l'ultima voce in coda", KEY_X],
}

## Sensibilità della visuale, regolabile nelle opzioni (1 = normale).
static var pan := 1.0
static var zoom := 1.0
static var vel_bordi := 1.0
static var bordi := true  # la mappa scorre quando il puntatore tocca il bordo dello schermo
static var intero := true  # si gioca a schermo intero; chi sceglie la finestra la ritrova
static var guida_vista := false  # la guida parte da sola solo la prima volta
static var volumi := {"Musica": 0.8, "Effetti": 0.8, "Ambiente": 0.8}  # 0 = muto, 1 = pieno
static var custom := {}
static var loaded := false


static func _load() -> void:
	if loaded:
		return
	loaded = true
	var c := ConfigFile.new()
	if c.load(FILE) == OK:
		for a in (c.get_section_keys("tasti") if c.has_section("tasti") else []):
			custom[a] = int(c.get_value("tasti", a))
		pan = c.get_value("visuale", "spostamento", 1.0)
		zoom = c.get_value("visuale", "zoom", 1.0)
		vel_bordi = c.get_value("visuale", "vel_bordi", 1.0)
		bordi = c.get_value("visuale", "bordi", true)
		intero = c.get_value("visuale", "intero", true)
		guida_vista = c.get_value("guida", "vista", false)
		for v in volumi:
			volumi[v] = c.get_value("suono", v, 0.8)


static func defaults() -> Dictionary:
	var d := {}
	for a in GLOBAL:
		d[a] = GLOBAL[a][1]
	for a in PANEL:
		d[a] = PANEL[a][1]
	for e in Data.BUILD_MENU:
		d["build:" + e[0]] = OS.find_keycode_from_string(e[1])
	return d


static func title(a: String) -> String:
	if GLOBAL.has(a):
		return GLOBAL[a][0]
	if PANEL.has(a):
		return PANEL[a][0]
	return "Costruisci: " + Data.BUILDINGS[a.substr(6)]["name"]


static func code(a: String) -> int:
	_load()
	if custom.has(a):
		return custom[a]
	if GLOBAL.has(a):
		return GLOBAL[a][1]
	if PANEL.has(a):
		return PANEL[a][1]
	for e in Data.BUILD_MENU:
		if "build:" + e[0] == a:
			return OS.find_keycode_from_string(e[1])
	return 0


static func label(a: String) -> String:
	return key_name(code(a))


static func key_name(k: int) -> String:
	var it := {KEY_PERIOD: ".", KEY_COMMA: ",", KEY_SPACE: "Spazio", KEY_DELETE: "Canc", KEY_ENTER: "Invio", KEY_MINUS: "-", KEY_PLUS: "+"}
	return it.get(k, OS.get_keycode_string(k))


static func action_for(k: int) -> String:
	for a in GLOBAL:
		if code(a) == k:
			return a
	return ""


## Azioni che entrerebbero in conflitto: stesso tasto e pannelli che possono comparire insieme.
static func conflict(a: String, k: int) -> String:
	if k == KEY_ESCAPE or (k >= KEY_0 and k <= KEY_9):
		return "tasto riservato"
	for o in defaults():
		if o == a or code(o) != k:
			continue
		# pattuglia ed esplorazione compaiono solo senza villici selezionati, le costruzioni solo con i villici
		if (a in ["patrol", "explore"] and o.begins_with("build:")) or (o in ["patrol", "explore"] and a.begins_with("build:")):
			continue
		if GLOBAL.has(a) or GLOBAL.has(o) or _panel(a) == _panel(o):
			var x: String = a.substr(6)
			var y: String = o.substr(6)
			if a.begins_with("build:") and o.begins_with("build:") \
					and Data.BUILDINGS[x].get("only", -1) != Data.BUILDINGS[y].get("only", -1) \
					and Data.BUILDINGS[x].has("only") and Data.BUILDINGS[y].has("only"):
				continue
			return title(o)
	# i tasti fissi degli edifici: addestramento e ricerche
	if GLOBAL.has(a) or _panel(a) == "edificio":
		if OS.get_keycode_string(k) in Data.TRAIN_KEYS + Data.TECH_KEYS:
			return "addestramento o ricerca"
	return ""


static func _panel(a: String) -> String:
	if a in ["age", "bell", "eject", "cancel"]:
		return "edificio"
	return "unità"


static func assign(a: String, k: int) -> void:
	_load()
	custom[a] = k
	_save()


static func reset() -> void:
	custom.clear()
	loaded = true
	_save()


static func _save() -> void:
	var prove := OS.get_cmdline_user_args()
	if "--inputtest" in prove or "--mousetest" in prove:  # le prove non lasciano preferenze
		return
	var c := ConfigFile.new()
	c.set_value("visuale", "spostamento", pan)
	c.set_value("visuale", "zoom", zoom)
	c.set_value("visuale", "vel_bordi", vel_bordi)
	c.set_value("visuale", "bordi", bordi)
	c.set_value("visuale", "intero", intero)
	c.set_value("guida", "vista", guida_vista)
	for v in volumi:
		c.set_value("suono", v, volumi[v])
	for a in custom:
		c.set_value("tasti", a, custom[a])
	c.save(FILE)
