class_name Mappa
extends RefCounted
## Le mappe del gioco: quattro valli del Trentino, in tre misure, e il Trentino intero.
## Ogni mappa è un file mappe/<nome>.json ricavato dalle quote satellitari Copernicus GLO-30 (officina/mappe-13/mappe.py).
## Una misura è un ritaglio della stessa valle: qui si legge il file, si ritaglia e si dice a tutti quanto è grande la mappa.

const ELENCO := {
	"adige": {"nome": "Val d'Adige", "desc": "Da Trento a Rovereto. Un fondovalle largo, il grande fiume con molti guadi e fino a sei luoghi storici."},
	"valsugana": {"nome": "Valsugana", "desc": "La valle della Brenta, aperta e lunga, con laghi, tre castelli e le miniere d'argento dei Mocheni."},
	"fiemme": {"nome": "Val di Fiemme", "desc": "Conche verdi attorno all'Avisio, fra il Lagorai e il Latemar. Tanto bosco e altopiani larghi."},
	"fassa": {"nome": "Val di Fassa", "desc": "Le Dolomiti: pareti rosa, valli che si incrociano e strettoie facili da difendere."},
	"trentino": {"nome": "Trentino intero", "desc": "Tutto il Trentino, con passi alpini chiusi d'inverno e dodici luoghi storici. Enorme: partite lunghe."},
}
const MISURE := {"piccola": "Piccola", "media": "Media", "grande": "Grande"}

static var _dati := {}
static var _quale := ""


static func dati() -> Dictionary:
	return _dati


## Quale mappa e quale misura chiede cfg, corrette se non esistono.
static func richiesta(cfg: Dictionary) -> Array:
	var id: String = cfg.get("mappa", "adige")
	if not ELENCO.has(id):
		id = "adige"
	var misura: String = cfg.get("misura", "media")
	if id == "trentino":
		misura = "unica"
	elif not MISURE.has(misura):
		misura = "media"
	return [id, misura]


## Le partite salvate prima che una mappa cambiasse riprendono sulla loro mappa di allora, in mappe/vecchie.
static func scegli(cfg: Dictionary, versione: int) -> void:
	var q := richiesta(cfg)
	var file := "res://mappe/%s.json" % q[0]
	for v in range(maxi(versione, 18), Game.VERSIONE_MAPPE):  # la prima mappa messa da parte dopo quel salvataggio
		if FileAccess.file_exists("res://mappe/vecchie/%s_%d.json" % [q[0], v]):
			file = "res://mappe/vecchie/%s_%d.json" % [q[0], v]
			break
	if _quale == file + "/" + q[1]:
		_misura()
		return
	_quale = file + "/" + q[1]
	var tutto: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	var m: Dictionary = tutto["misure"][q[1]]
	var r := Rect2i(int(m["x"]), int(m["y"]), int(m["w"]), int(m["h"]))
	var d := {"id": q[0], "nome": tutto["nome"], "misura": q[1], "ritaglio": r, "largo_intero": int(tutto["largo"]), "alto_intero": int(tutto["alto"]),
		"alias": tutto["alias"], "partenze": m["partenze"], "marce": m["marce"], "tra": m["tra"], "luoghi": {}, "paesaggi": {}, "fiumi": {},
		"borghi": [], "risorse": [], "nomi": [], "passi": []}
	for k in ["terreno", "monti", "dentro", "bosco", "strada_d"]:
		var righe: Array = []
		for y in range(r.position.y, r.end.y):
			righe.append(String(tutto[k][y]).substr(r.position.x, r.size.x))
		d[k] = righe
	for id in m["luoghi"]:
		d["luoghi"][id] = _sposta(tutto["luoghi"][id], 0, r)
	for id in tutto["paesaggi"]:
		d["paesaggi"][id] = _sposta(tutto["paesaggi"][id], 0, r)
	for n in tutto["fiumi"]:
		d["fiumi"][n] = tutto["fiumi"][n].map(func(v): return _sposta(v, 0, r)).filter(func(v): return _dentro(v, 0, r, 1))
	for v in [["borghi", 1, 4, 11], ["risorse", 2, 3, 4], ["nomi", 1, 3, 4], ["passi", 1, 3, 4]]:
		for e in tutto[v[0]]:
			var s := _sposta(e, v[1], r)
			if _dentro(s, v[1], r, v[2], v[3]):
				d[v[0]].append(s)
	_dati = d
	_misura()


static func _misura() -> void:
	var r: Rect2i = _dati["ritaglio"]
	Data.MAP_W = r.size.x
	Data.MAP_H = r.size.y
	Game.W = r.size.x
	Game.H = r.size.y


static func _sposta(v: Array, i: int, r: Rect2i) -> Array:
	var o := v.duplicate()
	o[i] = int(v[i]) - r.position.x
	o[i + 1] = int(v[i + 1]) - r.position.y
	return o


static func _dentro(v: Array, i: int, r: Rect2i, prima: int, dopo := -1) -> bool:
	if dopo < 0:
		dopo = prima
	return v[i] >= prima and v[i + 1] >= prima and v[i] < r.size.x - dopo and v[i + 1] < r.size.y - dopo


## Una griglia scritta a cifre, una riga per ogni riga della mappa.
static func griglia(nome: String) -> PackedByteArray:
	var out := PackedByteArray()
	for riga: String in _dati[nome]:
		out.append_array(riga.to_ascii_buffer())
	for i in out.size():
		out[i] -= 48
	return out


static func cella(v: Array) -> Vector2i:
	return Vector2i(int(v[0]), int(v[1]))


## Dove può nascere un villaggio: [paese, casella, popolo (-1 per tutti)].
static func partenze() -> Array:
	return _dati["partenze"].map(func(p): return [p[0], Vector2i(int(p[1]), int(p[2])), int(p[3])])


## L'angolo di un luogo storico o di un paesaggio.
static func posto(id: String) -> Vector2i:
	return cella(_dati["luoghi"][id] if _dati["luoghi"].has(id) else _dati["paesaggi"][id])


static func ha_luogo(id: String) -> bool:
	return _dati["luoghi"].has(id)


## Nome e descrizione di un luogo storico su questa mappa: lo stesso castello ha il nome del posto in cui si trova.
static func nome_luogo(id: String) -> Array:
	return _dati["alias"].get(id, [Data.LUOGHI[id]["name"], Data.LUOGHI[id]["desc"]])
